import "dart:async";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/repositories/stardict.dart";
import "package:ciyue/services/floating_window.dart";
import "package:ciyue/ui/core/e_ink.dart";
import "package:ciyue/ui/core/search_bar.dart";
import "package:ciyue/ui/core/word_display/entry_anchor.dart";
import "package:ciyue/ui/core/word_display/stardict_native_view.dart";
import "package:ciyue/ui/core/word_display/webview_helpers.dart";
import "package:ciyue/ui/core/word_display/webview_widgets.dart";
import "package:ciyue/utils.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

/// Maps `Alt` plus a number to a tab index in the dictionary tab bar.
///
/// Returns null when the key means nothing here: a number past the last
/// dictionary, or the AI tab when the AI explanation is not shown.
/// [number] is 0 for the AI tab and 1..9 for the dictionaries in the order
/// they are displayed. [dictionaryCount] counts the dictionaries only, the
/// AI tab is not one of them.
int? dictTabIndexForNumber({
  required int number,
  required bool aiExplainWord,
  required int dictionaryCount,
}) {
  if (number == 0) return aiExplainWord ? 0 : null;
  if (number > dictionaryCount) return null;
  return aiExplainWord ? number : number - 1;
}

/// Maps one step through the dictionary tab bar to a tab index.
///
/// [current] is the visible tab and [length] counts every tab, including the
/// AI one when it is shown. [step] is -1 or 1. The bar wraps at either end,
/// the way word tabs do with `Ctrl`+`Tab`. Returns null when there is nothing
/// to step between.
int? adjacentDictTabIndex({
  required int current,
  required int length,
  required int step,
}) {
  if (length <= 1) return null;
  final from = current.clamp(0, length - 1).toInt();
  return (from + step) % length;
}

Widget? buildTitle(
  String word,
  Settings settings, {
  required SearchController controller,
  FocusNode? focusNode,
  ValueChanged<String>? onWordSelected,
}) {
  if (settings.showSearchBarInWordDisplay) {
    return WordSearchBarWithSuggestions(
      word: word,
      controller: controller,
      focusNode: focusNode,
      onWordSelected: onWordSelected,
    );
  } else {
    return null;
  }
}

/// Guards the system back gesture for a window without a route stack.
///
/// [onPopAttempt] is the desktop lookup popup's own close: that window is a
/// second View in the same process, so the process-wide
/// [runningInFloatingWindow] flag (set only at the Android floating-window
/// entry) never covers it, and the "back closes" branch below would be dead
/// code there. When given, a back attempt closes through the callback
/// instead of the router.
Widget withFloatingWindowBackHandler(
  BuildContext context,
  Widget child, {
  VoidCallback? onPopAttempt,
}) {
  // The lookup popup runs a plain MaterialApp with no router, so there may
  // be no GoRouter ancestor at all: GoRouter.maybeOf returns null there
  // instead of throwing, and a popup with no route stack cannot pop.
  final canPop = GoRouter.maybeOf(context)?.canPop() ?? false;

  if (onPopAttempt != null) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onPopAttempt();
      },
      child: child,
    );
  }

  return PopScope(
    canPop: !runningInFloatingWindow || canPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && runningInFloatingWindow && !canPop) {
        unawaited(dismissFloatingWindow());
      }
    },
    child: child,
  );
}

Widget buildWebView(String word, int id, bool isExpansion) {
  return _WordContentView(word: word, dictId: id, isExpansion: isExpansion);
}

class _WordContentView extends ConsumerStatefulWidget {
  final String word;
  final int dictId;
  final bool isExpansion;

  const _WordContentView({
    required this.word,
    required this.dictId,
    required this.isExpansion,
  });

  @override
  ConsumerState<_WordContentView> createState() => _WordContentViewState();
}

class _WordContentViewState extends ConsumerState<_WordContentView> {
  String? _lastLinuxContent;

  @override
  void didUpdateWidget(_WordContentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dictId != oldWidget.dictId) _lastLinuxContent = null;
  }

  /// The instance decides the local server port. Disabling a dictionary and
  /// enabling it again reuses the id and can hand back the very same HTML, so
  /// content equality would keep the old WebView — one whose server is gone —
  /// and the tab would stay blank. Keying on the instance rebuilds the view
  /// only when the dictionary really changed.
  Key _entryViewKey() {
    final dict = ref.read(dictManagerProvider).dicts[widget.dictId];
    // The theme reaches a page through its user scripts, which only run when
    // the view is created. Keying on it rebuilds the view on a theme flip,
    // the same way a dictionary-group switch rebuilds the tab.
    final settings = ref.read(settingsProvider);
    final isLightTheme =
        settings.themeMode == ThemeMode.light ||
        settings.themeMode == ThemeMode.system &&
            MediaQuery.of(context).platformBrightness == Brightness.light;
    return ValueKey(
      "entry_${widget.dictId}_${identityHashCode(dict)}_$isLightTheme",
    );
  }

  Widget _buildContent(String content, String? anchor) {
    final instanceKey = _entryViewKey();
    if (Platform.isAndroid) {
      return WebviewAndroid(
        key: instanceKey,
        word: widget.word,
        content: content,
        dictId: widget.dictId,
        isExpansion: widget.isExpansion,
        anchor: anchor,
      );
    } else if (isDesktop()) {
      return WebviewWindows(
        key: instanceKey,
        word: widget.word,
        content: content,
        dictId: widget.dictId,
        isExpansion: widget.isExpansion,
        anchor: anchor,
      );
    } else {
      return FakeWebViewByAI(key: instanceKey, html: content);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Anchor requests are keyed by headword *and* dictionary: the anchor id
    // belongs to the entry the link was defined in, so a sibling dictionary
    // that happens to answer the same headword must not touch it.
    final pendingAnchor = ref.watch(
      pendingAnchorProvider.select(
        (pending) =>
            pending != null &&
                pending.word == widget.word &&
                pending.dictId == widget.dictId
            ? pending.anchor
            : null,
      ),
    );

    // StarDict sections render with native widgets when every matched entry is
    // on hand in structured form, none of them uses HTML fields and the
    // dictionary has no stylesheet to apply; anything else keeps the WebView
    // below.
    final settings = ref.watch(settingsProvider);
    final dict = ref.watch(dictManagerProvider).dicts[widget.dictId];
    if (dict is Stardict) {
      final lookup = ref.watch(dictionaryLookupProvider(widget.word)).value;
      final nativeEntries = lookup == null
          ? null
          : nativeEntriesFor(dict, lookup.entriesFor(widget.dictId));
      if (nativeEntries != null) {
        // The native renderer has no DOM and no element ids, so it cannot
        // honour an anchor. Drop the request instead of leaving it to be
        // applied to whatever entry is rendered next.
        if (pendingAnchor != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) ref.read(pendingAnchorProvider.notifier).clear();
          });
        }
        return StardictEntryListView(
          entries: nativeEntries,
          resourceDirectory: dict.dictionaryDirectory,
          dictId: widget.dictId,
          isExpansion: widget.isExpansion,
          resourceResolver: dict.readResourceFile,
          scale: settings.contentScale,
        );
      }
    }

    final contentAsync = ref.watch(
      wordContentProvider((word: widget.word, dictId: widget.dictId)),
    );

    // A group switch invalidates the lookup and briefly puts this provider
    // back into loading. Keep the previous entry on screen until the new
    // content arrives; swapping it for a spinner makes the page flash.
    final retainedContent = contentAsync.value;
    if (contentAsync.isLoading &&
        retainedContent != null &&
        retainedContent.isNotEmpty) {
      return _buildContent(retainedContent, pendingAnchor);
    }

    // Keep the Linux platform view mounted while the next word is looked up.
    // Recreating WPEBackend-FDO views can crash the WebProcess and leave a
    // blank texture; WebviewWindows reloads this retained view when content
    // changes.
    if (Platform.isLinux &&
        contentAsync.isLoading &&
        _lastLinuxContent != null &&
        _lastLinuxContent!.isNotEmpty) {
      return WebviewWindows(
        key: _entryViewKey(),
        content: _lastLinuxContent!,
        dictId: widget.dictId,
      );
    }

    return contentAsync.when(
      data: (content) {
        if (Platform.isLinux) _lastLinuxContent = content;
        return _buildContent(content, pendingAnchor);
      },
      loading: () {
        // A large ZIM spends minutes building its index on first open. Say
        // what is happening instead of showing a bare spinner.
        final initializing = dict?.isLoading ?? false;
        final l10n = AppLocalizations.of(context);
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 200, child: EInkAwareProgressBar()),
                if (initializing && l10n != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.dictionaryIndexing,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
        );
      },
      error: (err, stack) => Center(
        child: Text(AppLocalizations.of(context)!.errorDetails(err.toString())),
      ),
    );
  }
}

class KeepAliveWidget extends StatefulWidget {
  final Widget child;

  const KeepAliveWidget({super.key, required this.child});

  @override
  State<KeepAliveWidget> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<KeepAliveWidget>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// The spelling [dictId] actually stores for [word].
///
/// Reading mode walks one dictionary's own sequence, so it has to be handed
/// the headword that dictionary has — `Arbeit` for a typed `arbeit`,
/// `アルバイト` for the entry that actually holds it — or the position cannot
/// be found and the reader lands on entry 0 instead of the entry being looked
/// at. The lookup already resolved it; the raw word is only a fallback for the
/// frame before that lookup arrives.
String storedHeadwordFor(WidgetRef ref, String word, int dictId) {
  final entries = ref
      .read(dictionaryLookupProvider(word))
      .asData
      ?.value
      .entriesFor(dictId);
  if (entries == null || entries.isEmpty) return word;
  // `readExactEntries` keeps the candidate order, so the first header is the
  // one drawn at the top of that dictionary's panel.
  return entries.first.headword;
}
