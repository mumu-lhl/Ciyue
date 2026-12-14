import "dart:async";
import "dart:math";

import "package:ciyue/core/providers.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/models/hunspell.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/hunspell.dart";
import "package:ciyue/services/reading.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/entry_actions.dart";
import "package:ciyue/ui/core/word_display/pager_context.dart";
import "package:ciyue/ui/core/word_display/paging_buttons.dart";
import "package:ciyue/ui/core/word_display/webview_helpers.dart";
import "package:ciyue/ui/core/word_display/word_display.dart";
import "package:ciyue/utils.dart" as app_utils;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

/// How reading mode places the shared entry actions for one toolbar state.
///
/// `eInkMode` is an orthogonal global switch: it adds the screen-paging
/// buttons and tightens the icon metrics, matching the normal bottom bar.
/// Entry-level previous/next stays separate and always lives in the AppBar.
({
  bool barEntryActions,
  bool showPronunciation,
  bool twoRows,
  bool compact,
  bool showPaging,
  bool inlineSharedActions,
  bool chatCopyInBottomBar,
  bool overflowSharedActions,
})
readingToolbarLayout({
  required MobileToolbarPreset preset,
  required bool largeScreen,
  required bool eInkMode,
}) {
  final barEntryActions = preset != MobileToolbarPreset.floating;
  final twoRows = barEntryActions && preset == MobileToolbarPreset.bottomDouble;
  return (
    barEntryActions: barEntryActions,
    showPronunciation:
        barEntryActions && preset != MobileToolbarPreset.eInkPaging,
    twoRows: twoRows,
    compact:
        eInkMode ||
        preset == MobileToolbarPreset.bottomSingle ||
        preset == MobileToolbarPreset.eInkPaging,
    showPaging: eInkMode || preset == MobileToolbarPreset.eInkPaging,
    inlineSharedActions: largeScreen,
    chatCopyInBottomBar: !largeScreen && twoRows,
    overflowSharedActions: !largeScreen && !twoRows,
  );
}

/// Parses a 1-based entry number for the jump dialog.
///
/// Empty, non-numeric, zero, negative and out-of-range input all answer null:
/// the dialog then closes without moving the reader. The field used to clamp
/// these to the first/last entry, which silently jumped somewhere the user
/// did not ask for.
int? parseEntryNumber(String raw, int count) {
  final value = int.tryParse(raw.trim());
  if (value == null || value < 1 || value > count) return null;
  return value;
}

/// Which neighbouring entry a horizontal drag turns to: 1 forward, -1 back,
/// 0 for a drag too small to be a page turn.
///
/// A flick is judged by its velocity, so a short but fast swipe still turns
/// the page; a slow drag has no meaningful velocity and is judged by the
/// distance travelled. Left is forward, right is back, matching the direction
/// the gesture moves the page in a left-to-right book.
int readingSwipeStep({
  required double distance,
  required double velocity,
  double flipVelocity = 250,
  double flipDistance = 64,
}) {
  final flicked = velocity.abs() >= flipVelocity;
  if (!flicked && distance.abs() < flipDistance) return 0;
  return (flicked ? velocity : distance) < 0 ? 1 : -1;
}

/// Sequential reading of one dictionary.
///
/// The order is whatever the format stores — MDX's key order, StarDict's
/// `.idx`, a ZIM archive's dirents, a personal dictionary's `headword, id`.
/// Nothing here promises that order is alphabetical, the slider included: it
/// is a position, and the entry under the thumb is named by the preview text,
/// not by the number.
///
/// `index` is the only state that matters. The word is always re-read from
/// the dictionary (`headwordAt`), so a group switch, a dictionary pick and a
/// restored position cannot leave the two out of step.
class ReadingPage extends ConsumerStatefulWidget {
  /// Dictionary to start with. Falls back to the first browsable dictionary of
  /// the current group.
  final int? initialDictId;

  /// Word to start at instead of the restored position.
  final String? initialWord;

  /// Changes for every explicit open request, so asking for the same word
  /// twice still resets a tab that stays mounted.
  final int requestId;

  const ReadingPage({
    super.key,
    this.initialDictId,
    this.initialWord,
    this.requestId = 0,
  });

  @override
  ConsumerState<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends ConsumerState<ReadingPage> {
  /// Width of the window `_restorePosition` scans when the stored index no
  /// longer holds the stored word (the MDX order changes between sessions
  /// once `.cidx` is written).
  static const _restoreWindow = 200;

  LoadedDictionary? _dictionary;
  int _count = 0;
  int _index = 0;
  String? _word;
  String? _error;
  bool _loading = true;

  /// Slider position while the thumb is held; null when idle.
  int? _previewIndex;
  String? _previewWord;

  String _query = "";
  List<String> _results = const [];
  bool _searching = false;

  int? _pendingDictId;
  String? _pendingWord;

  /// Horizontal travel of the drag in progress, in logical pixels. Reset on
  /// every drag start so a cancelled drag cannot leak into the next one.
  double _swipeDistance = 0;

  @override
  void initState() {
    super.initState();
    _pendingDictId = widget.initialDictId;
    _pendingWord = widget.initialWord;
    unawaited(_attach());
  }

  @override
  void didUpdateWidget(covariant ReadingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new "read from here" request arrives as new widget fields; the tab
    // stays mounted, so initState never runs again.
    if (widget.requestId != oldWidget.requestId ||
        widget.initialDictId != oldWidget.initialDictId ||
        widget.initialWord != oldWidget.initialWord) {
      _pendingDictId = widget.initialDictId;
      _pendingWord = widget.initialWord;
      unawaited(_attach());
    }
  }

  /// Picks the dictionary, then the starting position.
  Future<void> _attach() async {
    final candidates = _browsableDictionaries();
    if (candidates.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _dictionary = null;
        _error = null;
        _count = 0;
        _word = null;
      });
      return;
    }

    final requestedId = _pendingDictId;
    final selected = candidates.firstWhere(
      (dict) => dict.id == requestedId,
      orElse: () => candidates.first,
    );

    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _dictionary = selected;
    });

    try {
      await selected.waitForLoading();
      final count = await (selected as BrowsableDictionary).headwordCount();
      var index = 0;
      final pendingWord = _pendingWord;
      if (pendingWord != null && pendingWord.isNotEmpty) {
        index = await _resolveIndex(selected, pendingWord);
      } else {
        index = await _restorePosition(selected, count);
      }
      final word = count > 0
          ? await (selected as BrowsableDictionary).headwordAt(index)
          : null;
      if (!mounted) return;
      setState(() {
        _count = count;
        _index = index;
        _word = word;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  /// The dictionaries reading mode may walk: the current group's, since only
  /// those are loaded. A dictionary outside the group would have to be loaded
  /// here, duplicating the manager's lifecycle, resource server and `.cidx`
  /// cache — switching the group is the app's existing way to read another
  /// one.
  List<LoadedDictionary> _browsableDictionaries() => browsableDictionaries();

  Future<int> _resolveIndex(LoadedDictionary dict, String word) async {
    final index = await (dict as BrowsableDictionary).indexOf(word);
    return index ?? 0;
  }

  /// Where the reader left off in [dict].
  ///
  /// The stored index cannot be trusted on its own: MDX walks the key block
  /// until `.cidx` exists and the sorted index after, so the same number can
  /// land on a different word. Validate, then look around, then fall back to
  /// the first occurrence of the word.
  Future<int> _restorePosition(LoadedDictionary dict, int count) async {
    if (count <= 0) return 0;
    final stored = await _readStoredPosition(dict.id);
    if (stored == null) return 0;

    final browsable = dict as BrowsableDictionary;
    final (storedIndex, storedWord) = stored;
    final clamped = storedIndex.clamp(0, count - 1);
    if (await browsable.headwordAt(clamped) == storedWord) return clamped;

    final start = (clamped - _restoreWindow).clamp(0, count);
    final end = (clamped + _restoreWindow).clamp(0, count);
    for (var i = start; i < end; i++) {
      if (await browsable.headwordAt(i) == storedWord) return i;
    }
    return await browsable.indexOf(storedWord) ?? 0;
  }

  Future<(int, String)?> _readStoredPosition(int dictId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString("readingPosition.$dictId");
      if (raw == null || raw.isEmpty) return null;
      final separator = raw.indexOf("|");
      if (separator <= 0) return null;
      final index = int.tryParse(raw.substring(0, separator));
      final word = raw.substring(separator + 1);
      if (index == null || word.isEmpty) return null;
      return (index, word);
    } catch (_) {
      return null;
    }
  }

  Future<void> _storePosition() async {
    final dict = _dictionary;
    final word = _word;
    if (dict == null || word == null || word.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString("readingPosition.${dict.id}", "$_index|$word");
    } catch (_) {
      // A missing cache directory must not break reading.
    }
  }

  /// Moves to [index] and loads its headword.
  Future<void> _goTo(int index) async {
    final dict = _dictionary;
    if (dict == null || _count <= 0) return;
    final clamped = index.clamp(0, _count - 1);
    final word = await (dict as BrowsableDictionary).headwordAt(clamped);
    if (!mounted || word == null) return;
    setState(() {
      _index = clamped;
      _word = word;
      _previewIndex = null;
      _previewWord = null;
    });
    await _storePosition();
  }

  /// Steps one entry forward or back, skipping headwords that repeat the one
  /// on screen.
  ///
  /// A repeated headword renders an identical page (MDX reads every record of
  /// that key into one entry), so landing on it would look like a dead button.
  /// Aliases — a *different* headword whose content is a copy — are not
  /// skipped: stepping past them would end the walk early.
  Future<void> _step(int direction) async {
    final dict = _dictionary;
    if (dict == null) return;
    final browsable = dict as BrowsableDictionary;
    final current = _word;
    final skipAliases =
        ref.read(settingsProvider).skipAliasEntries && dict is Mdict;
    // Each alias check costs a record read, so a long run of them is capped
    // rather than walked through: the reader asked to skip aliases, not to
    // scan the whole appendix in one tap.
    var aliasChecks = 0;
    var next = _index + direction;
    while (next >= 0 && next < _count) {
      final candidate = await browsable.headwordAt(next);
      if (candidate == null || candidate == current) {
        next += direction;
        continue;
      }
      if (skipAliases && aliasChecks < 32) {
        aliasChecks++;
        if (await dict.isAliasEntry(candidate)) {
          next += direction;
          continue;
        }
      }
      await _goTo(next);
      return;
    }
  }

  void _startSwipe(DragStartDetails _) {
    _swipeDistance = 0;
  }

  void _updateSwipe(DragUpdateDetails details) {
    _swipeDistance += details.primaryDelta ?? 0;
  }

  /// A swipe is one entry, the same walk as the previous/next buttons: the
  /// dictionary's own order, not a jump to a neighbouring headword by spelling.
  void _endSwipe(DragEndDetails details) {
    final step = readingSwipeStep(
      distance: _swipeDistance,
      velocity: details.primaryVelocity ?? 0,
    );
    _swipeDistance = 0;
    if (step == 0) return;
    unawaited(_step(step));
  }

  Future<void> _openRandom() async {
    final dict = _dictionary;
    if (dict == null || _count <= 0) return;
    // Two taps landing on the same entry read as a broken button.
    var index = _index;
    if (_count > 1) {
      for (var attempt = 0; attempt < 8 && index == _index; attempt++) {
        index = Random().nextInt(_count);
      }
    }
    await _goTo(index);
  }

  Future<void> _startPreview(int index) async {
    final dict = _dictionary;
    if (dict == null) return;
    final word = await (dict as BrowsableDictionary).headwordAt(index);
    if (!mounted) return;
    setState(() {
      _previewIndex = index;
      _previewWord = word;
    });
  }

  Future<void> _commitPreview() async {
    final index = _previewIndex;
    setState(() {
      _previewIndex = null;
      _previewWord = null;
    });
    if (index != null) await _goTo(index);
  }

  Future<void> _promptJump() async {
    final l10n = AppLocalizations.of(context)!;
    final count = _count;
    if (count <= 0) return;
    final controller = TextEditingController(text: "${_index + 1}");
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.jumpToEntry),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: l10n.entryNumberLabel(count),
            suffixText: "/ $count",
          ),
          onSubmitted: (text) =>
              Navigator.of(context).pop(parseEntryNumber(text, count)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .pop(parseEntryNumber(controller.text, count)),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (value == null) return;
    // The field is 1-based; the sequence is 0-based.
    await _goTo(value - 1);
  }

  /// Prefix search inside the one dictionary, then a variant resolution on
  /// submit so a traditional-spelling query still reaches a simplified
  /// headword.
  ///
  /// Prefix hits alone are what `search` can answer: `st:` variants map whole
  /// words, so they only appear after the morphology pass.
  Future<void> _search(String query) async {
    final dict = _dictionary;
    final trimmed = query.trim();
    if (dict == null || trimmed.isEmpty) {
      setState(() {
        _query = trimmed;
        _results = const [];
        _searching = false;
      });
      return;
    }
    setState(() {
      _query = trimmed;
      _searching = true;
    });
    final hits = await dict.search(trimmed, limit: 50);
    if (!mounted || _query != trimmed) return;
    setState(() {
      _results = hits;
      _searching = false;
    });
  }

  /// Resolves [query] to the headwords this dictionary actually stores,
  /// including the spelling variants the morphology engine knows.
  Future<void> _submitSearch() async {
    final dict = _dictionary;
    final query = _query.trim();
    if (dict == null || query.isEmpty) return;
    final settings = ref.read(settingsProvider);
    final stems = <String>[];
    if (settings.enableHunspellMorphology) {
      final exact = await dict.resolveExactKey(query);
      final wantsStems =
          settings.hunspellLookupMode == HunspellLookupMode.supplement ||
          exact == null;
      if (wantsStems) {
        try {
          stems.addAll(await hunspellManager.stems(query));
        } catch (_) {
          // Morphology is an optional aid.
        }
      }
    }
    // `resolveKeys` only resolves spellings — it reads no entry bodies, which
    // matters because the picker shows the words, not their text.
    final resolved = await dict.resolveKeys([query, ...stems]);
    final headwords = <String>[];
    for (final headword in resolved.values) {
      if (!headwords.contains(headword)) headwords.add(headword);
    }
    if (!mounted) return;
    if (headwords.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.noMatchingEntry)));
      return;
    }
    if (headwords.length == 1) {
      await _goTo(await _resolveIndex(dict, headwords.first));
      return;
    }
    final chosen = await _pickHeadword(headwords);
    if (chosen == null || !mounted) return;
    await _goTo(await _resolveIndex(dict, chosen));
  }

  Future<String?> _pickHeadword(List<String> headwords) {
    final l10n = AppLocalizations.of(context)!;
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.chooseEntryToRead,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (var i = 0; i < headwords.length; i++)
                    ListTile(
                      title: Text(headwords[i]),
                      subtitle: i == 0 ? Text(l10n.originalSpelling) : null,
                      onTap: () => Navigator.of(context).pop(headwords[i]),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Opens a word linked from the entry on screen without moving the reading
  /// position, and without adding it to history or open records.
  void _previewLinkedWord(String word) {
    final l10n = AppLocalizations.of(context)!;
    var current = word;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        current,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(sheetContext).textTheme.titleSmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        unawaited(_openInLookup(current));
                      },
                      child: Text(l10n.openInLookupPage),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: WordNavigationScope(
                  onOpenWord: (next) => setSheetState(() => current = next),
                  child: WordDisplay(
                    key: ValueKey("reading_preview_$current"),
                    word: current,
                    showBackButton: false,
                    inLookupPopup: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openInLookup(String word) async {
    if (!mounted) return;
    await context.push("/word/${Uri.encodeComponent(word)}");
  }

  Future<void> _pickDictionary() async {
    final candidates = _browsableDictionaries();
    if (candidates.length < 2) return;
    final l10n = AppLocalizations.of(context)!;
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.chooseDictionary,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final dict in candidates)
                    ListTile(
                      title: Text(dict.title),
                      trailing: dict.id == _dictionary?.id
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.of(context).pop(dict.id),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (chosen == null || chosen == _dictionary?.id) return;
    _pendingDictId = chosen;
    _pendingWord = null;
    await _attach();
  }

  Widget _buildSearchBar(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SearchBar(
        elevation: const WidgetStatePropertyAll(0),
        hintText: l10n.searchInThisDictionary,
        leading: const Icon(Icons.search, size: 20),
        trailing: [
          if (_searching)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                FocusScope.of(context).unfocus();
                unawaited(_search(""));
              },
            ),
        ],
        onChanged: (value) => unawaited(_search(value)),
        onSubmitted: (_) => unawaited(_submitSearch()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tabs = dictManager.dictIds.length;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_dictionary == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            tabs == 0 ? l10n.addDictionary : l10n.noDictionariesFound,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(l10n.errorDetails(_error!), textAlign: TextAlign.center),
        ),
      );
    }
    final word = _word;
    if (word == null || word.isEmpty || _count <= 0) {
      return Center(child: Text(l10n.noDictionariesFound));
    }

    final hasPrevious = _index > 0;
    final hasNext = _index < _count - 1;

    return WordNavigationScope(
      onOpenWord: _previewLinkedWord,
      // The entry's WebView only claims vertical drags and the long press that
      // starts a text selection, so a horizontal drag is free to be a page
      // turn here — the same hand-off the dictionary tabs rely on in lookup.
      // Dragging over the jump bar is not affected: the slider sits deeper in
      // the tree and wins the gesture arena.
      child: GestureDetector(
        onHorizontalDragStart: _startSwipe,
        onHorizontalDragUpdate: _updateSwipe,
        onHorizontalDragEnd: _endSwipe,
        child: Stack(
          children: [
            WordDisplay(
              key: ValueKey("reading_${_dictionary!.id}"),
              word: word,
              initialDictId: _dictionary!.id,
              onlyDictId: _dictionary!.id,
              showBackButton: false,
              syncSelectionOnOpen: false,
              searchBarBuilder: _buildSearchBar,
              pagerInfo: WordPagerInfo(
                currentIndex: _index,
                totalCount: _count,
                onPrevious: hasPrevious ? () => unawaited(_step(-1)) : null,
                onNext: hasNext ? () => unawaited(_step(1)) : null,
              ),
              appBarActions: [
                if (tabs > 1)
                  IconButton(
                    tooltip: _dictionary!.title,
                    icon: const Icon(Icons.menu_book_outlined, size: 20),
                    onPressed: () => unawaited(_pickDictionary()),
                  ),
                IconButton(
                  tooltip: l10n.randomWord,
                  icon: const Icon(Icons.shuffle, size: 20),
                  onPressed: () => unawaited(_openRandom()),
                ),
                ..._buildSharedAppBarActions(context, word),
              ],
              customEntryActions: true,
              bottomNavigationBar: _buildJumpBar(context),
            ),
            if (_results.isNotEmpty || _query.isNotEmpty)
              _buildResultOverlay(context),
          ],
        ),
      ),
    );
  }

  Widget _buildResultOverlay(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      top: kToolbarHeight,
      left: 0,
      right: 0,
      child: Material(
        elevation: 4,
        color: theme.colorScheme.surfaceContainerHigh,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: ListView(
            shrinkWrap: true,
            children: [
              if (_results.isEmpty)
                ListTile(
                  title: Text(AppLocalizations.of(context)!.noMatchingEntry),
                ),
              for (final hit in _results)
                ListTile(
                  dense: true,
                  title: Text(hit),
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    unawaited(_search(""));
                    unawaited(_jumpToWord(hit));
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _jumpToWord(String word) async {
    final dict = _dictionary;
    if (dict == null) return;
    final index = await (dict as BrowsableDictionary).indexOf(word);
    if (index == null) return;
    await _goTo(index);
  }

  /// AppBar actions reading mode adds itself: inline on a wide window, an
  /// overflow menu only when a narrow single-row bar has no room.
  List<Widget> _buildSharedAppBarActions(BuildContext context, String word) {
    final preset = ref.watch(
      settingsProvider.select((settings) => settings.mobileToolbarPreset),
    );
    final eInkMode = ref.watch(
      settingsProvider.select((settings) => settings.eInkMode),
    );
    final layout = readingToolbarLayout(
      preset: preset,
      largeScreen: app_utils.isLargeScreen(context),
      eInkMode: eInkMode,
    );
    if (layout.overflowSharedActions) {
      return [_buildOverflowMenu(context, word)];
    }
    if (layout.chatCopyInBottomBar) return const [];
    return [
      // A wide window has room for the word actions unless the chosen bottom
      // bar preset already holds them.
      if (!layout.barEntryActions) ...[
        WordPronounceIconButton(word: word),
        WordStarIconButton(word: word),
      ],
      _buildChatButton(context, word),
      _buildCopyButton(context, word),
      _buildInlineAIActions(word),
    ];
  }

  Widget _buildChatButton(BuildContext context, String word) {
    final l10n = AppLocalizations.of(context)!;
    return IconButton(
      tooltip: l10n.askAboutWord(word),
      icon: const Icon(Icons.chat_bubble_outline),
      onPressed: () =>
          unawaited(context.push("/chat?word=${Uri.encodeComponent(word)}")),
    );
  }

  Widget _buildCopyButton(BuildContext context, String word) {
    return IconButton(
      tooltip: AppLocalizations.of(context)!.copy,
      icon: const Icon(Icons.copy),
      onPressed: () => app_utils.addToClipboard(context, word),
    );
  }

  Widget _buildInlineAIActions(String word) {
    return ValueListenableBuilder<bool>(
      valueListenable: entryAIActionsVisible,
      builder: (context, visible, _) => visible
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RefreshAIExplainIconButton(word: word),
                EditAIExplainIconButton(word: word),
              ],
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildOverflowMenu(BuildContext context, String word) {
    final l10n = AppLocalizations.of(context)!;

    PopupMenuItem<String> item(String value, IconData icon, String label) =>
        PopupMenuItem<String>(
          value: value,
          child: Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(label)),
            ],
          ),
        );

    return ValueListenableBuilder<bool>(
      valueListenable: entryAIActionsVisible,
      builder: (context, aiVisible, _) => PopupMenuButton<String>(
        tooltip: l10n.more,
        icon: const Icon(Icons.more_vert, size: 20),
        onSelected: (value) async {
          switch (value) {
            case "chat":
              await context.push("/chat?word=${Uri.encodeComponent(word)}");
              break;
            case "copy":
              app_utils.addToClipboard(context, word);
              break;
            case "ai_refresh":
              refreshAIExplanation(ref, word);
              break;
            case "ai_edit":
              editAIExplanation(context, ref, word);
              break;
          }
        },
        itemBuilder: (context) => [
          if (aiVisible) ...[
            item("ai_refresh", Icons.refresh, l10n.update),
            item("ai_edit", Icons.edit, l10n.editAIExplanation),
          ],
          item("chat", Icons.chat_bubble_outline, l10n.askAboutWord(word)),
          item("copy", Icons.copy, l10n.copy),
        ],
      ),
    );
  }

  Widget _buildJumpBar(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final preset = ref.watch(
      settingsProvider.select((settings) => settings.mobileToolbarPreset),
    );
    final eInkMode = ref.watch(
      settingsProvider.select((settings) => settings.eInkMode),
    );
    final word = _word ?? "";
    final layout = readingToolbarLayout(
      preset: preset,
      largeScreen: app_utils.isLargeScreen(context),
      eInkMode: eInkMode,
    );
    final showEntryActions = word.isNotEmpty && layout.barEntryActions;
    final entryActions = <Widget>[
      if (showEntryActions) WordStarIconButton(word: word),
      if (showEntryActions && layout.showPronunciation)
        WordPronounceIconButton(word: word),
      // A narrow two-row bar has an empty upper row otherwise; the chat and
      // copy actions belong there rather than in a needless overflow menu.
      if (word.isNotEmpty && layout.chatCopyInBottomBar) ...[
        _buildChatButton(context, word),
        _buildCopyButton(context, word),
      ],
    ];

    final pagingActions = <Widget>[
      // E-ink readers need the screen paging buttons here too: the WebView
      // pages a screen at a time, and the jump bar replaced the bar that
      // normally carries them.
      if (layout.showPaging) const PagingButton(screens: -1, compact: true),
      if (layout.showPaging) const PagingButton(screens: 1, compact: true),
    ];
    final barActions = <Widget>[...entryActions, ...pagingActions];

    final maxValue = (_count - 1).toDouble();
    final hasSlider = maxValue > 0;
    if (!hasSlider && barActions.isEmpty) return const SizedBox.shrink();

    final sliderValue = (_previewIndex ?? _index).clamp(0, _count - 1);
    final previewIndex = _previewIndex;
    final jumpControls = <Widget>[
      if (hasSlider)
        Expanded(
          child: Slider(
            value: sliderValue.toDouble(),
            min: 0,
            max: maxValue,
            onChanged: (value) {
              final index = value.round();
              if (index != _previewIndex) {
                unawaited(_startPreview(index));
              }
            },
            onChangeEnd: (_) => unawaited(_commitPreview()),
          ),
        ),
      if (hasSlider)
        IconButton(
          tooltip: l10n.jumpToEntry,
          icon: const Icon(Icons.pin_outlined, size: 20),
          onPressed: () => unawaited(_promptJump()),
        ),
    ];
    final twoRows = hasSlider && layout.twoRows && barActions.isNotEmpty;
    final compact = layout.compact;

    return Material(
      color: theme.colorScheme.surfaceContainer,
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: compact
              ? IconButton.styleFrom(
                  minimumSize: const Size(36, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                )
              : null,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // While the thumb is held the word under it is the only thing
              // that says where the jump lands: the number itself means
              // nothing.
              if (hasSlider && previewIndex != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _previewWord ?? "",
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n.entryNumberLabel(previewIndex + 1),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              if (twoRows)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: barActions,
                    ),
                    Row(children: jumpControls),
                  ],
                )
              else
                Row(children: [...barActions, ...jumpControls]),
            ],
          ),
        ),
      ),
    );
  }
}
