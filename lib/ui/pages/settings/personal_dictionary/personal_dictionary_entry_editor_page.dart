import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/services/personal_dictionary_service.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/personal_dictionary/personal_dictionary_entries_page.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:gpt_markdown/gpt_markdown.dart";
import "package:material_ui/material_ui.dart";

/// Splits a headwords field on commas, semicolons and new lines, trims
/// each part, drops empties, and de-duplicates while keeping the typed
/// order.
List<String> parsePersonalHeadwords(String text) {
  final seen = <String>{};
  final headwords = <String>[];
  for (final part in text.split(RegExp(r"[,，،;；؛\n]"))) {
    final headword = part.trim();
    if (headword.isEmpty || !seen.add(headword)) continue;
    headwords.add(headword);
  }
  return headwords;
}

class PersonalDictionaryEntryEditorPage extends ConsumerStatefulWidget {
  const PersonalDictionaryEntryEditorPage({
    super.key,
    required this.dictionaryId,
    this.articleId,
    this.service,
  });

  final int dictionaryId;

  /// Null for a new entry, the article id when editing an existing one.
  final int? articleId;

  /// Injected for widget tests; defaults to [personalDictionaryServiceProvider].
  final PersonalDictionaryService? service;

  @override
  ConsumerState<PersonalDictionaryEntryEditorPage> createState() =>
      _PersonalDictionaryEntryEditorPageState();
}

class _PersonalDictionaryEntryEditorPageState
    extends ConsumerState<PersonalDictionaryEntryEditorPage> {
  late final PersonalDictionaryService _service;
  final _headwordsController = TextEditingController();
  final _bodyController = TextEditingController();

  bool _isPreview = false;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _loadFailed = false;
  bool _notFound = false;
  bool _allowPop = false;
  String? _headwordsError;
  String? _bodyError;

  /// Field contents as last loaded or saved: leaving with anything else
  /// unsaved asks first.
  List<String>? _loadedHeadwords;
  String _initialHeadwords = "";
  String _initialBody = "";

  bool get _isNewEntry => widget.articleId == null;

  bool get _isDirty =>
      _headwordsController.text != _initialHeadwords ||
      _bodyController.text != _initialBody;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ref.read(personalDictionaryServiceProvider);
    // The PopScope's canPop only refreshes when this page rebuilds, and
    // typing into a TextField rebuilds just the field — without a listener
    // the back gesture would keep the stale "no changes" value and pop
    // without asking.
    _headwordsController.addListener(_onFieldsChanged);
    _bodyController.addListener(_onFieldsChanged);
    unawaited(_checkDictionary());
  }

  void _onFieldsChanged() {
    if (mounted) setState(() {});
  }

  /// A deep link can point at a dictionary that no longer exists; that is
  /// a not-found page, not an empty entry list that only fails at save.
  Future<void> _checkDictionary() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final exists = await _service.dictionaryExists(widget.dictionaryId);
      if (!mounted) return;
      if (!exists) {
        setState(() => _notFound = true);
        return;
      }
      if (!_isNewEntry) await _loadEntry();
    } catch (e, stackTrace) {
      talker.error("Failed to load personal dictionary entry", e, stackTrace);
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Asks before discarding unsaved changes. Returns after the user picks
  /// an action; the page only pops once [_allowPop] is set.
  Future<void> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context)!;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.personalDictionaryDiscardChanges),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.personalDictionaryDiscard),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _headwordsController.removeListener(_onFieldsChanged);
    _bodyController.removeListener(_onFieldsChanged);
    _headwordsController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _loadEntry() async {
    final entries = await _service.listEntries(widget.dictionaryId);
    final entry = entries.firstWhere((e) => e.articleId == widget.articleId);
    if (!mounted) return;
    _loadedHeadwords = entry.headwords;
    _initialHeadwords = entry.headwords.join(", ");
    _initialBody = entry.body;
    _headwordsController.text = _initialHeadwords;
    _bodyController.text = _initialBody;
  }

  Future<void> _save() async {
    if (_isSaving || _isLoading || _loadFailed) return;
    final l10n = AppLocalizations.of(context)!;
    // Imported headwords can contain literal separators. Editing only the
    // definition must not turn one such headword into several aliases.
    final original = _loadedHeadwords;
    final headwords =
        original != null && _headwordsController.text == _initialHeadwords
        ? original
        : parsePersonalHeadwords(_headwordsController.text);
    final body = _bodyController.text.trim();

    setState(() {
      _headwordsError = headwords.isEmpty
          ? l10n.personalDictionaryHeadwordsEmpty
          : null;
      _bodyError = body.isEmpty ? l10n.personalDictionaryBodyEmpty : null;
    });
    if (_headwordsError != null || _bodyError != null) return;

    setState(() => _isSaving = true);
    try {
      final conflict = await _service.findConflictingHeadword(
        widget.dictionaryId,
        headwords,
        exceptArticleId: widget.articleId,
      );
      if (!mounted) return;
      if (conflict != null) {
        setState(() {
          _isSaving = false;
          _headwordsError = l10n.personalDictionaryHeadwordAlreadyExists(
            conflict,
          );
        });
        return;
      }
      if (_isNewEntry) {
        await _service.createEntry(
          widget.dictionaryId,
          headwords: headwords,
          body: body,
        );
      } else {
        await _service.updateEntry(
          widget.articleId!,
          headwords: headwords,
          body: body,
        );
      }
    } catch (e, stackTrace) {
      talker.error("Failed to save personal entry", e, stackTrace);
      if (mounted) {
        setState(() => _isSaving = false);
        unawaited(
          ToastService.show(
            l10n.personalDictionaryOperationFailed,
            context,
            type: ToastType.error,
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    _allowPop = true;
    unawaited(ToastService.show(l10n.personalDictionaryEntrySaved, context));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    if (_notFound) return const PersonalDictionaryNotFoundPage();

    return PopScope(
      canPop: (!_isSaving && !_isDirty) || _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving && _isDirty) unawaited(_confirmDiscard());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isNewEntry
                ? l10n.personalDictionaryNewEntry
                : l10n.personalDictionaryEditEntry,
          ),
          actions: [
            IconButton(
              icon: Icon(
                _isPreview ? Icons.edit_outlined : Icons.preview_outlined,
              ),
              tooltip: _isPreview
                  ? l10n.personalDictionaryEdit
                  : l10n.personalDictionaryPreview,
              // While the entry is still loading there is nothing to
              // preview yet, and the tap would silently do nothing (the
              // body branch checks _isLoading first).
              onPressed: _isLoading || _loadFailed || _isSaving
                  ? null
                  : () {
                      setState(() => _isPreview = !_isPreview);
                    },
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: _isSaving || _isLoading || _loadFailed
                    ? null
                    : _save,
                child: Text(l10n.save),
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _loadFailed
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 40,
                            color: theme.colorScheme.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.personalDictionaryLoadFailed,
                            style: theme.textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _checkDictionary,
                            child: Text(l10n.retry),
                          ),
                        ],
                      ),
                    ),
                  )
                : _isPreview
                ? _bodyController.text.trim().isEmpty
                      // An empty body previews as a blank page; say so
                      // instead of showing nothing at all.
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              l10n.personalDictionaryEmptyPreview,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: EdgeInsets.only(
                            left: 16,
                            right: 16,
                            top: 16,
                            // See the Hunspell page: keep the last row clear of the navigation bar.
                            bottom:
                                16 + MediaQuery.viewPaddingOf(context).bottom,
                          ),
                          child: SelectionArea(
                            child: GptMarkdown(_bodyController.text),
                          ),
                        )
                : Padding(
                    padding: EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 16,
                      // See the Hunspell page: keep the last row clear of the navigation bar.
                      bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    child: Column(
                      children: [
                        TextField(
                          controller: _headwordsController,
                          readOnly: _isSaving,
                          decoration: InputDecoration(
                            labelText: l10n.personalDictionaryHeadwords,
                            hintText: l10n.personalDictionaryHeadwordsHint,
                            errorText: _headwordsError,
                            border: const OutlineInputBorder(),
                          ),
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: TextField(
                            controller: _bodyController,
                            readOnly: _isSaving,
                            decoration: InputDecoration(
                              labelText: l10n.personalDictionaryBody,
                              hintText: l10n.personalDictionaryBodyHint,
                              errorText: _bodyError,
                              border: const OutlineInputBorder(),
                              alignLabelWithHint: true,
                            ),
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
