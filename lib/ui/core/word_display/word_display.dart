import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart";
import "package:ciyue/services/floating_window.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/e_ink.dart";
import "package:ciyue/ui/core/word_display/ai_widgets.dart";
import "package:ciyue/ui/core/word_display/audio_waveform.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/entry_actions.dart";
import "package:ciyue/ui/core/word_display/entry_appbar_actions.dart";
import "package:ciyue/ui/core/word_display/entry_safe_area.dart";
import "package:ciyue/ui/core/word_display/expansion_display.dart";
import "package:ciyue/ui/core/word_display/missing_word_suggestions.dart";
import "package:ciyue/ui/core/word_display/pager_context.dart";
import "package:ciyue/ui/core/word_display/paging_buttons.dart";
import "package:ciyue/ui/core/word_display/panel_header.dart";
import "package:ciyue/ui/core/word_display/utils.dart";
import "package:ciyue/ui/core/word_display/webview_helpers.dart";
import "package:ciyue/ui/pages/main/home/app_bar.dart" show GroupSelectorButton;
import "package:ciyue/ui/pages/main/main.dart" show MainPage;
import "package:ciyue/ui/pages/main/home/shortcuts.dart";
import "package:ciyue/utils.dart" as app_utils;
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

class WordDisplay extends ConsumerStatefulWidget {
  final String word;
  final WordPagerInfo? pagerInfo;
  final int? initialDictId;
  final bool showBackButton;
  final Widget? bottomNavigationBar;

  /// Replaces the title search box while keeping the layout decision about
  /// where that box goes (AppBar or bottom bar, per `searchBarInAppBar`).
  ///
  /// Reading mode uses this: its box searches one dictionary and jumps to a
  /// position instead of opening a word, so the default box — which reports
  /// picks through `homeModel.selectedWord`, a page the reading view does not
  /// render — would look dead.
  final Widget Function(BuildContext context)? searchBarBuilder;

  /// Extra AppBar actions, drawn before the shared ones.
  ///
  /// Reading mode puts its dictionary picker and random-word button here.
  final List<Widget> appBarActions;

  /// Lets the caller own the entry actions (pronunciation, star, AI, chat,
  /// copy) and browser history buttons.
  ///
  /// Reading mode replaces the bottom bar with its jump bar and reassembles
  /// those actions according to `mobileToolbarPreset`; leaving the shared
  /// buttons here would both duplicate them and crowd the AppBar. Search and
  /// pager controls are still drawn by this widget.
  final bool customEntryActions;

  /// Shows only this dictionary's entry, dropping the others the group would
  /// otherwise offer for the same headword.
  ///
  /// Reading mode walks a single dictionary and must show exactly what it is
  /// reading: the tab bar and the stacked expansion both belong to lookup,
  /// where every dictionary's answer is the point.
  final int? onlyDictId;

  /// When true, the page syncs [homeModelProvider]'s `selectedWord` to [word]
  /// when it is opened or its word changes.
  ///
  /// A pushed entry page shows `selectedWord` (so an in-page lookup can swap
  /// the entry in place instead of rebuilding the route), but it is also
  /// reached by plain navigation — a home history tap or a dictionary link —
  /// that never updates `selectedWord`, leaving the page stuck on the previous
  /// word. This flag lets the one caller that needs it (the `/word/:word`
  /// route, whose word comes straight from the URL) keep the two in step,
  /// matching what [MobileWordBrowser] already does for small screens. Every
  /// other caller manages `selectedWord` itself or shows a different word.
  final bool syncSelectionOnOpen;

  /// True when this display is embedded in the desktop lookup popup.
  ///
  /// The popup has no router, no tabs and no home pane, so the display
  /// must not touch the main window: it hides its title search box (the
  /// popup has its own) and its chat button (which would push a route),
  /// never takes over the shared tab controller or active-entry id, and
  /// reports a system back attempt through [onPopAttempt] instead of the
  /// router. The main window never sets this, so its behaviour is
  /// untouched.
  final bool inLookupPopup;

  /// Called when the system back gesture fires inside the popup, where
  /// there is no route to pop. Only used with [inLookupPopup].
  final VoidCallback? onPopAttempt;

  const WordDisplay({
    super.key,
    required this.word,
    this.pagerInfo,
    this.initialDictId,
    this.showBackButton = true,
    this.bottomNavigationBar,
    this.syncSelectionOnOpen = false,
    this.inLookupPopup = false,
    this.onPopAttempt,
    this.searchBarBuilder,
    this.appBarActions = const [],
    this.customEntryActions = false,
    this.onlyDictId,
  });

  @override
  ConsumerState<WordDisplay> createState() => _WordDisplayState();
}

class _WordDisplayState extends ConsumerState<WordDisplay> {
  final SearchController _searchController = SearchController();
  List<int>? _lastValidDictIds;

  /// The dictionary of the entry this display currently owns.
  ///
  /// Kept locally instead of reading [activeEntryDictId]: several displays are
  /// mounted at once (the lookup page, the wordbook, the reading tab), and the
  /// shared global only names whichever one built last. "Read from here" must
  /// start from this display's dictionary, not another tab's.
  int? _entryDictId;

  /// The dictionary list and AI-tab flag of the latest build.
  ///
  /// The tab listener is kept while [TabController] identity is stable, which
  /// includes a word change that keeps the tab count; reading the fields keeps
  /// it from applying the dictionary list of the build that attached it.
  List<int> _currentDictIds = const [];
  bool _currentAiExplain = false;

  /// Whether the lookup that owns [_currentDictIds] is still pending.
  ///
  /// While a new word loads, the retained list belongs to the previous word;
  /// the entry dict id stays empty until the new answer arrives.
  bool _dictIdsLoading = false;

  int? _lastDictSetVersion;

  /// A pushed entry page follows the tab's current word, so a lookup swaps the
  /// entry in place instead of replacing the route. Replacing it rebuilds the
  /// page the title search box lives in, and the search anchor that submitted
  /// the word does not survive being torn down that way: the framework trips
  /// its element assertions. The pane inside the home split view keeps taking
  /// the word from its parent, which already follows the selection.
  late String _word;

  /// Kept so that [dispose] can tell whether the shared one is still ours.
  TabController? _tabController;
  VoidCallback? _tabListener;

  /// The search box in the title bar, so Esc can move the focus into it and
  /// back to the entry.
  final FocusNode _searchFocusNode = FocusNode();

  /// Keeps the shared selection in step with the word this page was opened
  /// with.
  ///
  /// A pushed entry page shows [homeModelProvider]'s `selectedWord` (so an
  /// in-page lookup can swap the entry in place instead of rebuilding the
  /// route). But it is also reached by plain navigation — a home history tap
  /// or a dictionary link — that never updates `selectedWord`, leaving the
  /// page stuck on whatever word was looked up last. Sync the two whenever the
  /// route's word changes, which is exactly what [MobileWordBrowser] already
  /// does for the small-screen layout. The in-page swap sets `selectedWord`
  /// itself and does not change the route, so it is unaffected.
  @override
  void initState() {
    super.initState();
    _syncSelectedWord();
  }

  @override
  void didUpdateWidget(covariant WordDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.word != widget.word) {
      _syncSelectedWord();
    }
  }

  void _syncSelectedWord() {
    if (!widget.syncSelectionOnOpen) return;
    final word = widget.word.trim();
    if (word.isEmpty) return;
    // Deferred: Riverpod forbids modifying a provider from a widget
    // life-cycle (initState/didUpdateWidget) because the tree is still
    // building. The swap path sets `selectedWord` itself and does not change
    // the route, so it is never reverted by this sync.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(homeModelProvider).selectedWord = word;
    });
  }

  Widget? _buildSearchBar(Settings settings) {
    // The popup has its own search field above this display; a second box
    // here would send its picks to the main window's selection instead.
    if (widget.inLookupPopup) return null;
    // Reading mode brings its own box but keeps this method's placement.
    final override = widget.searchBarBuilder;
    if (override != null) return override(context);
    return buildTitle(
      _word,
      settings,
      controller: _searchController,
      focusNode: _searchFocusNode,
      // The home pane already shows the selected word, so a lookup here
      // swaps the current tab instead of pushing a standalone entry page.
      // A pushed word page keeps its own navigation behaviour.
      onWordSelected: widget.showBackButton
          ? null
          : (word) => ref.read(homeModelProvider).selectedWord = word,
    );
  }

  /// The neighbouring tabs stay alive, so "the last WebView created" is not
  /// the one on screen; Esc has to hand the focus to the visible one.
  void _syncActiveEntry(TabController controller) {
    final index = controller.index - (_currentAiExplain ? 1 : 0);
    final dictId = index >= 0 && index < _currentDictIds.length
        ? _currentDictIds[index]
        : null;
    activeEntryDictId = dictId;
    _entryDictId = _dictIdsLoading ? null : dictId;
  }

  /// Readings of a long word as several headwords, phrasal verbs, long vowels
  /// and, once they arrive, Hunspell's spelling corrections.
  ///
  /// The providers are watched separately on purpose: the first three are ready
  /// in milliseconds, while `suggest` takes hundreds, so the page shows them
  /// immediately and fills in spelling suggestions later. Nothing at all is
  /// drawn until one of them has something, which keeps the page looking as it
  /// always did for a word nobody can help with.
  Widget _buildMissingWordSuggestions(BuildContext context) {
    final splits = ref.watch(wordSplitsProvider(_word)).asData?.value;
    final phrases = ref.watch(phraseSuggestionsProvider(_word)).asData?.value;
    final longVowels = ref
        .watch(longVowelSuggestionsProvider(_word))
        .asData
        ?.value;
    final spelling = ref
        .watch(missingWordSpellingSuggestionsProvider(_word))
        .asData
        ?.value;
    if ((splits == null || splits.isEmpty) &&
        (phrases == null || phrases.isEmpty) &&
        (longVowels == null || longVowels.isEmpty) &&
        (spelling == null || spelling.isEmpty)) {
      return const SizedBox.shrink();
    }

    return MissingWordSuggestionsView(
      suggestions: MissingWordSuggestions(
        spellingSuggestions: spelling ?? const [],
        splits: splits ?? const [],
        phrases: phrases ?? const [],
        longVowelReadings: longVowels ?? const [],
      ),
      // The same path a dictionary link takes: it records the word in history
      // and opens it in the current tab, on both layouts.
      onSelected: (word) =>
          handleOpenWordNavigation(context, word, newTab: false),
    );
  }

  void _goBack(BuildContext context) {
    if (GoRouter.maybeOf(context)?.canPop() ?? false) {
      context.pop();
    } else if (runningInFloatingWindow) {
      unawaited(dismissFloatingWindow());
    } else if (GoRouter.maybeOf(context) != null) {
      context.go("/");
    }
  }

  @override
  void dispose() {
    if (_tabListener != null) {
      _tabController?.removeListener(_tabListener!);
    }
    // Only clear the shared controller when it is still the one this entry
    // handed over: a newer entry may have taken over already. A popup
    // display never owned it, so it must not clear the main window's.
    if (!widget.inLookupPopup && identical(dictTabController, _tabController)) {
      dictTabController = null;
    }
    // The node is disposed right below, so the global pointer has to let go
    // of it first: handing the focus to a disposed node is an assertion
    // failure.
    if (!widget.inLookupPopup &&
        identical(pageSearchFocusNode, _searchFocusNode)) {
      pageSearchFocusNode = null;
    }
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A pushed entry page owns its title search box. The pane inside the home
    // split view does not, so the home page's box stays the default there.
    // A popup display owns no box at all (see _buildSearchBar), so it must
    // not register its focus node as the page's either.
    if (widget.showBackButton && !widget.inLookupPopup) {
      pageSearchFocusNode = _searchFocusNode;
    }
    // A pushed entry page follows the tab's current word so a lookup swaps the
    // entry in place. The word-list pager is the exception: each page owns the
    // word it was built with, and following the tab would make every page show
    // whatever the home page last selected.
    final selected = widget.showBackButton && widget.pagerInfo == null
        ? ref.watch(homeModelProvider.select((model) => model.selectedWord))
        : null;
    _word = selected != null && selected.isNotEmpty ? selected : widget.word;
    final settings = ref.watch(settingsProvider);
    final showAIExplain = isAiExplainWordEnabled(settings);
    // The floating preset is the only one that keeps the action buttons off the
    // bottom bar, so it also keeps the AI actions floating.
    final floatingEntryActions =
        settings.mobileToolbarPreset == MobileToolbarPreset.floating;
    // The theme reaches an entry through a user script that only runs when the
    // WebView is created. The tab key below carries this flag, so a flip
    // rebuilds the views exactly like a dictionary-group switch does.
    final isDarkTheme =
        !(settings.themeMode == ThemeMode.light ||
            settings.themeMode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(context) == Brightness.light);
    // Switching the group reloads every dictionary. Drop the cached lookup
    // and entry HTML so every tab is queried again; otherwise the first tab
    // keeps the empty result cached while the switch was in flight.
    ref.listen(dictManagerModelProvider.select((model) => model.groupId), (
      previous,
      next,
    ) {
      if (previous != null && previous != next) {
        ref.invalidate(dictionaryLookupProvider);
        ref.invalidate(validDictIdsProvider);
        ref.invalidate(wordContentProvider);
      }
    });
    // Enabling or disabling a dictionary inside the same group changes the
    // lookup set without changing the group id. Watching the version rebuilds
    // this page, and this drops the ids of the previous set so a WebView is
    // never rebuilt with a dictionary that has already been removed.
    final dictSetVersion = ref.watch(dictSetVersionProvider);
    if (dictSetVersion != _lastDictSetVersion) {
      _lastDictSetVersion = dictSetVersion;
      _lastValidDictIds = null;
    }
    final validDictIdsAsync = ref.watch(validDictIdsProvider(_word));
    if (validDictIdsAsync.hasValue) {
      // Drop ids of dictionaries that are no longer loaded (group edit). A
      // loading AsyncValue can still carry the previous group's ids, and
      // building a WebView for one of those leaves it spinning forever.
      final known = validDictIdsAsync.requireValue
          .where((id) => dictManager.dicts.containsKey(id))
          .toList(growable: false);
      _lastValidDictIds = known.isEmpty ? null : known;
    }

    // Keep the current dictionary view in the tree while checking the next
    // word. The WebView's content provider retains the previous HTML until the
    // new entry arrives; switching to the generic loading scaffold here would
    // dispose the native WPE platform view on every word change.
    final displayedValidDictIdsAsync =
        validDictIdsAsync.isLoading && _lastValidDictIds != null
        ? AsyncData<List<int>>(_lastValidDictIds!)
        : validDictIdsAsync;

    return SearchEscapeCloser(
      focusNode: _searchFocusNode,
      controller: _searchController,
      child: withFloatingWindowBackHandler(
        context,
        displayedValidDictIdsAsync.when(
          data: (validDictIds) {
            // Reading mode walks one dictionary, so it must not fan the entry
            // out over every dictionary of the group that happens to hold the
            // same word — that is what the tab bar and the stacked copies are.
            //
            // It also must not ask the lookup whether the entry may be drawn.
            // Reading mode's word came out of this dictionary's own sequence,
            // so it exists there by construction; while the group is still
            // indexing — or when `dictionariesReady()` times out — the lookup
            // comes back empty and the reader would be told a word it just
            // read is "not found".
            final onlyDictId = widget.onlyDictId;
            if (onlyDictId != null) {
              final loaded = ref.watch(dictManagerProvider).dicts;
              validDictIds = loaded.containsKey(onlyDictId)
                  ? <int>[onlyDictId]
                  : const <int>[];
            }
            if (validDictIds.isEmpty && !showAIExplain) {
              _entryDictId = null;
              final searchBar = _buildSearchBar(settings);
              publishEntryAIActions(false);
              final showButtons =
                  floatingEntryActions &&
                  !widget.customEntryActions &&
                  !app_utils.isLargeScreen(context) &&
                  _word.trim().isNotEmpty;
              return Scaffold(
                appBar: buildAppBar(context, false, title: searchBar),
                floatingActionButton: showButtons ? Button(word: _word) : null,
                bottomNavigationBar:
                    widget.bottomNavigationBar ??
                    ((!settings.searchBarInAppBar && searchBar != null)
                        ? BottomAppBar(child: searchBar)
                        : null),
                body: EntrySafeArea(
                  hasFloatingActions: showButtons,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppLocalizations.of(context)!.notFound,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _word,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          _buildMissingWordSuggestions(context),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            final dictsLength = showAIExplain
                ? validDictIds.length + 1
                : validDictIds.length;
            final showTab = dictsLength > 1;

            final dictManager = ref.watch(dictManagerProvider);
            final isDesktopScreen = app_utils.isLargeScreen(context);

            // Keep a single dictionary entry in the same tab/expansion layout it
            // will use if the next word matches more dictionaries.
            if (!showTab && validDictIds.isEmpty) {
              // Only the AI explanation is on screen; there is no entry to
              // hand the focus back to.
              _entryDictId = null;
              if (!widget.inLookupPopup) activeEntryDictId = null;
              final searchBar = _buildSearchBar(settings);
              publishEntryAIActions(showAIExplain && !widget.inLookupPopup);
              return Scaffold(
                appBar: buildAppBar(
                  context,
                  showTab,
                  title: searchBar,
                  showAIButtons: showAIExplain,
                ),
                bottomNavigationBar:
                    widget.bottomNavigationBar ??
                    ((!settings.searchBarInAppBar && searchBar != null)
                        ? BottomAppBar(child: searchBar)
                        : null),
                floatingActionButton: isDesktopScreen
                    ? null
                    : Button(
                        word: _word,
                        showAIButtons:
                            showAIExplain &&
                            !widget.inLookupPopup &&
                            floatingEntryActions,
                        showWordButtons: floatingEntryActions,
                      ),
                body: EntrySafeArea(
                  hasFloatingActions: !isDesktopScreen && floatingEntryActions,
                  child: Stack(
                    children: [
                      showAIExplain
                          ? AIExplainView(word: _word)
                          : _buildWebView(validDictIds[0]),
                      const Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: FloatingAudioIndicator(),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (settings.dictionarySwitchStyle == DictionarySwitchStyle.tag) {
              int initialTabIndex = 0;
              if (widget.initialDictId != null) {
                final targetIndex = validDictIds.indexOf(widget.initialDictId!);
                if (targetIndex != -1) {
                  initialTabIndex = showAIExplain
                      ? targetIndex + 1
                      : targetIndex;
                }
              }

              // Rebuild the tab controller when the group changes, the
              // dictionary set is edited, or the theme flips: a reused
              // controller keeps the old index and the old WebView, which can
              // leave the page blank or in the previous colour scheme.
              final groupId = ref.watch(dictManagerProvider).groupId;
              return DefaultTabController(
                key: ValueKey(
                  "tab_group_${groupId}_${dictSetVersion}_$isDarkTheme",
                ),
                initialIndex: initialTabIndex,
                length: dictsLength,
                // An e-ink panel turns the slide into ghosting, so the
                // dictionary tabs are swapped in a single frame.
                animationDuration: settings.eInkMode ? Duration.zero : null,
                child: Builder(
                  builder: (context) {
                    final tabController = DefaultTabController.of(context);
                    // The shortcut that switches dictionaries lives outside the
                    // entry, so the tab bar hands its controller over — except
                    // in the popup, whose tabs the main window's shortcuts
                    // must never drive, and which must not clear the main
                    // window's controller when it closes.
                    if (!widget.inLookupPopup) {
                      _currentDictIds = validDictIds;
                      _currentAiExplain = showAIExplain;
                      _dictIdsLoading = validDictIdsAsync.isLoading;
                      if (!identical(_tabController, tabController)) {
                        if (_tabListener != null) {
                          _tabController?.removeListener(_tabListener!);
                        }
                        _tabController = tabController;
                        _tabListener = () => _syncActiveEntry(tabController);
                        tabController.addListener(_tabListener!);
                      }
                      dictTabController = tabController;
                      _syncActiveEntry(tabController);
                    }
                    final searchBar = _buildSearchBar(settings);

                    return ListenableBuilder(
                      listenable: tabController,
                      builder: (context, child) {
                        final isAIExplainTabSelected =
                            showAIExplain && tabController.index == 0;
                        publishEntryAIActions(
                          isAIExplainTabSelected && !widget.inLookupPopup,
                        );

                        return Scaffold(
                          appBar: buildAppBar(
                            context,
                            showTab,
                            title: searchBar,
                            showAIButtons: isAIExplainTabSelected,
                            validDictIds: validDictIds,
                          ),
                          bottomNavigationBar: widget.bottomNavigationBar,
                          floatingActionButton: isDesktopScreen
                              ? null
                              : Button(
                                  word: _word,
                                  showAIButtons:
                                      isAIExplainTabSelected &&
                                      !widget.inLookupPopup &&
                                      floatingEntryActions,
                                  showWordButtons: floatingEntryActions,
                                ),
                          body: EntrySafeArea(
                            hasFloatingActions:
                                !isDesktopScreen && floatingEntryActions,
                            child: Stack(
                              children: [
                                Column(
                                  children: [
                                    // A single matched dictionary hides the
                                    // tab bar, which would also hide its name.
                                    // Show the name on its own, without the
                                    // expand arrow of the expansion layout.
                                    if (!showTab && validDictIds.isNotEmpty)
                                      ExpansionPanelHeader(
                                        title:
                                            dictManager
                                                .dicts[validDictIds.first]
                                                ?.title ??
                                            "",
                                        style: settings.panelHeaderStyle,
                                        alignment:
                                            settings.panelHeaderAlignment,
                                      ),
                                    Expanded(
                                      child: buildTabView(
                                        context,
                                        validDictIds: validDictIds,
                                      ),
                                    ),
                                    if (settings.tabBarPosition ==
                                            TabBarPosition.bottom &&
                                        showTab)
                                      buildTabBar(context, validDictIds),
                                    if (!settings.searchBarInAppBar &&
                                        searchBar != null)
                                      searchBar,
                                  ],
                                ),
                                Positioned(
                                  left: 16,
                                  right: 16,
                                  bottom:
                                      (settings.tabBarPosition ==
                                              TabBarPosition.bottom &&
                                          showTab)
                                      ? 64
                                      : 16,
                                  child: const FloatingAudioIndicator(),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              );
            }

            // The expansion layout has no tab bar. Drop the controller left
            // over from the tab layout so the shortcut cannot switch a tab
            // that is no longer on screen — unless this is the popup, which
            // never owned the shared controller or entry id.
            if (!widget.inLookupPopup) {
              dictTabController = null;
              final dictId = validDictIds.isNotEmpty
                  ? validDictIds.first
                  : null;
              activeEntryDictId = dictId;
              _entryDictId = validDictIdsAsync.isLoading ? null : dictId;
            }

            publishEntryAIActions(false);
            return ExpansionWordDisplay(
              word: _word,
              validDictIds: validDictIds,
              lookupPending: validDictIdsAsync.isLoading,
              searchController: _searchController,
              pagerInfo: widget.pagerInfo,
              showBackButton: widget.showBackButton,
              bottomNavigationBar: widget.bottomNavigationBar,
              searchBarBuilder: widget.searchBarBuilder,
              appBarActions: widget.appBarActions,
              customEntryActions: widget.customEntryActions,
              showPagerCounter: widget.onlyDictId == null,
              inLookupPopup: widget.inLookupPopup,
            );
          },
          loading: () {
            publishEntryAIActions(false);
            // The entry's dictionary is not known until the lookup answers;
            // "read from here" must stay hidden instead of guessing from the
            // first loaded dictionary of the group.
            _entryDictId = null;
            final searchBar = _buildSearchBar(settings);
            final firstLoadedDictId = dictManager.dictIds.firstWhere(
              (id) => dictManager.dicts[id]?.isReady == true,
              orElse: () => -1,
            );
            if (!widget.inLookupPopup) {
              activeEntryDictId = firstLoadedDictId != -1
                  ? firstLoadedDictId
                  : null;
            }

            return Scaffold(
              appBar: buildAppBar(context, false, title: searchBar),
              bottomNavigationBar:
                  widget.bottomNavigationBar ??
                  ((!settings.searchBarInAppBar && searchBar != null)
                      ? BottomAppBar(child: searchBar)
                      : null),
              body: firstLoadedDictId != -1
                  ? _buildWebView(firstLoadedDictId)
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 200,
                              child: EInkAwareProgressBar(),
                            ),
                            if (dictManager.dicts.values.any(
                              (dict) => dict.isLoading,
                            )) ...[
                              const SizedBox(height: 16),
                              Text(
                                AppLocalizations.of(context)!
                                    .dictionaryIndexing,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            );
          },
          error: (err, stack) {
            publishEntryAIActions(false);
            _entryDictId = null;
            final searchBar = _buildSearchBar(settings);
            return Scaffold(
              appBar: buildAppBar(context, false, title: searchBar),
              bottomNavigationBar:
                  widget.bottomNavigationBar ??
                  ((!settings.searchBarInAppBar && searchBar != null)
                      ? BottomAppBar(child: searchBar)
                      : null),
              body: Center(
                child: Text(
                  AppLocalizations.of(context)!.errorDetails(err.toString()),
                ),
              ),
            );
          },
        ),
        onPopAttempt: widget.onPopAttempt,
      ),
    );
  }

  AppBar buildAppBar(
    BuildContext context,
    bool showTab, {
    Widget? title,
    bool showAIButtons = false,
    List<int> validDictIds = const [],
  }) {
    final settings = ref.watch(settingsProvider);
    final isDesktopScreen = app_utils.isLargeScreen(context);
    final locale = AppLocalizations.of(context)!;
    final customActions = widget.customEntryActions;
    // Desktop: show browser-like back/forward buttons (mobile has them in
    // the bottom bar). Uses the tab's word history.
    final homeModel = isDesktopScreen ? ref.watch(homeModelProvider) : null;
    final useOverflow =
        !isDesktopScreen && !customActions && !widget.inLookupPopup;
    final showGroupSelector =
        !customActions &&
        !widget.inLookupPopup &&
        settings.showSidebarIcon &&
        widget.showBackButton &&
        dictManager.groups.isNotEmpty;
    final leadingWithGroup = !isDesktopScreen && showGroupSelector;
    final leadingBackButton = widget.showBackButton
        ? BackButton(onPressed: () => _goBack(context))
        : null;
    return AppBar(
      leading: leadingWithGroup && leadingBackButton != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GroupSelectorButton(compact: true),
                leadingBackButton,
              ],
            )
          : leadingBackButton,
      leadingWidth: leadingWithGroup && leadingBackButton != null
          ? entryLeadingWithGroupWidth
          : null,
      automaticallyImplyLeading: false,
      title: settings.searchBarInAppBar
          ? (title ?? Text(_word, overflow: TextOverflow.ellipsis))
          : (widget.pagerInfo != null && widget.onlyDictId == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_word, overflow: TextOverflow.ellipsis),
                      Text(
                        "${widget.pagerInfo!.currentIndex + 1} / ${widget.pagerInfo!.totalCount}",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  )
                : Text(_word, overflow: TextOverflow.ellipsis)),
      actions: [
        // Reading mode supplies its own controls (dictionary picker, random
        // word); they go first so the shared ones keep their familiar order.
        ...widget.appBarActions,
        if (!useOverflow && !customActions && !widget.inLookupPopup)
          EntryDirectionMenuButton(
            direction: settings.entryDirection,
            onSelected: settings.setEntryDirection,
          ),
        // The embedded home pane keeps its group switcher in the word tab
        // bar, so drawing another one here would duplicate it. A standalone
        // word page has no tab bar and needs its own switcher.
        if (!useOverflow && showGroupSelector)
          GroupSelectorButton(compact: !isDesktopScreen),
        // Both a pushed entry page and the wide home pane offer this per
        // dictionary; reading mode (`customEntryActions`) and the popup must
        // not draw another one. The button pops only when it came from a
        // pushed page — the home pane has nothing to pop.
        if (!useOverflow &&
            !customActions &&
            settings.showReadFromHereButton &&
            !widget.inLookupPopup &&
            _entryDictId != null)
          IconButton(
            tooltip: locale.readFromHere,
            icon: const Icon(Icons.auto_stories_outlined, size: 20),
            onPressed: () {
              final dictId = _entryDictId!;
              MainPage.openReading(
                dictId: dictId,
                word: storedHeadwordFor(ref, _word, dictId),
              );
              // The button lives on a pushed entry page, so switching the
              // home tab underneath is invisible until that page is popped.
              if (context.canPop()) context.pop();
            },
          ),
        if (!customActions && isDesktopScreen && homeModel != null) ...[
          IconButton(
            tooltip: locale.back,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: homeModel.canGoBack
                ? () => _stepThroughHistory(back: true)
                : null,
          ),
          IconButton(
            tooltip: locale.forward,
            icon: const Icon(Icons.arrow_forward_rounded),
            onPressed: homeModel.canGoForward
                ? () => _stepThroughHistory(back: false)
                : null,
          ),
        ],
        // Reading mode reads one dictionary in its own order, so "12 / 438376"
        // is a position, not progress; it belongs on the jump bar only.
        if (settings.searchBarInAppBar &&
            widget.pagerInfo != null &&
            widget.onlyDictId == null)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(
                "${widget.pagerInfo!.currentIndex + 1} / ${widget.pagerInfo!.totalCount}",
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        if (widget.pagerInfo != null) ...[
          IconButton(
            tooltip: locale.previousWord,
            icon: const Icon(Icons.chevron_left),
            onPressed: widget.pagerInfo!.onPrevious,
          ),
          IconButton(
            tooltip: locale.nextWord,
            icon: const Icon(Icons.chevron_right),
            onPressed: widget.pagerInfo!.onNext,
          ),
        ],
        // The caller takes over these actions in reading mode: it owns the
        // jump bar and reassembles them from `mobileToolbarPreset`.
        if (!customActions && isDesktopScreen) ...[
          WordPronounceIconButton(word: _word),
          WordStarIconButton(word: _word),
          // The AI edit button pushes a route, which the popup has none
          // of, so no AI buttons are shown there at all.
          if (showAIButtons && !widget.inLookupPopup) ...[
            RefreshAIExplainIconButton(word: _word),
            EditAIExplainIconButton(word: _word),
          ],
        ],
        // The chat button pushes "/chat?...": hidden in the popup, which
        // has no router to push onto.
        if (!useOverflow && !customActions && !widget.inLookupPopup)
          IconButton(
            // The home top row offers a general chat; this one is scoped to
            // the word on screen, so the tooltip says which.
            tooltip: locale.askAboutWord(_word),
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () =>
                context.push("/chat?word=${Uri.encodeComponent(_word)}"),
          ),
        if (!useOverflow && !customActions)
          IconButton(
            tooltip: locale.copy,
            icon: const Icon(Icons.copy),
            onPressed: () => app_utils.addToClipboard(context, _word),
          ),
        // E-ink readers page the entry with the same keys. The buttons live at
        // the far right of the bar so they keep one position across words.
        // Reading mode needs these too: its jump bar pages entries, not the
        // WebView screen.
        if (settings.eInkMode && isDesktopScreen) ...[
          const PagingButton(screens: -1),
          const PagingButton(screens: 1),
        ],
        if (useOverflow)
          EntryOverflowButton(
            word: _word,
            direction: settings.entryDirection,
            onDirectionSelected: settings.setEntryDirection,
            onReadFromHere:
                settings.showReadFromHereButton && _entryDictId != null
                ? () {
                    final dictId = _entryDictId!;
                    MainPage.openReading(
                      dictId: dictId,
                      word: storedHeadwordFor(ref, _word, dictId),
                    );
                    if (context.canPop()) context.pop();
                  }
                : null,
            onChat: () =>
                context.push("/chat?word=${Uri.encodeComponent(_word)}"),
            onCopy: () => app_utils.addToClipboard(context, _word),
          ),
      ],
      bottom: (showTab && settings.tabBarPosition == TabBarPosition.top)
          ? buildTabBar(context, validDictIds)
          : null,
    );
  }

  /// The page renders [_word], which follows the tab's selection, so moving
  /// the index is enough: the entry swaps itself in place.
  void _stepThroughHistory({required bool back}) {
    final homeModel = ref.read(homeModelProvider);
    if (back) {
      homeModel.goBack();
    } else {
      homeModel.goForward();
    }
  }

  PreferredSizeWidget buildTabBar(
    BuildContext context,
    List<int> validDictIds,
  ) {
    final dictManager = ref.watch(dictManagerProvider);
    final settings = ref.watch(settingsProvider);

    // Use the same ids that DefaultTabController.length was computed from.
    // Watching validDictIdsProvider again here used to return the previous
    // group's ids while the switch was in flight; filtering those against the
    // newly loaded dicts left zero tabs and TabBar threw a RangeError.
    // Keep one tab per id so the count always matches the controller.
    return PreferredSize(
      preferredSize: const Size.fromHeight(48),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: [
          if (isAiExplainWordEnabled(settings)) Tab(text: "AI"),
          for (final id in validDictIds)
            Tab(text: dictManager.dicts[id]?.title ?? ""),
        ],
      ),
    );
  }

  Widget buildTabView(
    BuildContext context, {
    List<int> validDictIds = const [],
  }) {
    final settings = ref.watch(settingsProvider);
    // Switching the dictionary group reloads every dictionary, and the
    // platform WebView views cannot be reused across that switch — the first
    // one would come back blank. A theme flip has the same constraint: the
    // colour comes from a user script that runs only on creation. Include
    // both in the keys so all entries are rebuilt instead of reusing their
    // old views.
    final groupId = ref.watch(dictManagerProvider).groupId;
    final isDarkTheme =
        !(settings.themeMode == ThemeMode.light ||
            settings.themeMode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(context) == Brightness.light);
    final children = <Widget>[
      if (isAiExplainWordEnabled(settings))
        KeepAliveWidget(
          key: ValueKey("ai_tab_$groupId"),
          child: AIExplainView(word: _word),
        ),
      for (final id in validDictIds)
        KeepAliveWidget(
          key: ValueKey("dict_${id}_${groupId}_$isDarkTheme"),
          child: _buildWebView(id),
        ),
    ];
    return TabBarView(
      physics: widget.pagerInfo != null
          ? const NeverScrollableScrollPhysics()
          : null,
      children: children,
    );
  }

  Widget _buildWebView(int id) {
    return buildWebView(_word, id, false);
  }
}
