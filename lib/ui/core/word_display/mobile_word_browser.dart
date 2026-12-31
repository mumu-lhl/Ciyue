import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/search_bar.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/entry_actions.dart";
import "package:ciyue/ui/core/word_display/entry_translation.dart";
import "package:ciyue/ui/core/word_display/paging_buttons.dart";
import "package:ciyue/ui/core/word_display/word_display.dart";
import "package:ciyue/viewModels/home.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

/// A Chrome-style mobile browser container for word lookup on small screens.
/// Supports a bottom navigation bar with back/forward history, new tab, and tab switcher.
class MobileWordBrowser extends ConsumerStatefulWidget {
  final String initialWord;
  final int? initialDictId;

  const MobileWordBrowser({
    super.key,
    required this.initialWord,
    this.initialDictId,
  });

  @override
  ConsumerState<MobileWordBrowser> createState() => _MobileWordBrowserState();
}

class _MobileWordBrowserState extends ConsumerState<MobileWordBrowser> {
  @override
  void initState() {
    super.initState();
    _openInitialWord();
  }

  @override
  void didUpdateWidget(covariant MobileWordBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);

    // go_router keys the page by the matched route pattern ("/word/:word"),
    // not by the concrete location, so navigating from one word to another
    // reuses this State instead of rebuilding it. Without the update below,
    // the browser keeps showing the previous word — which is exactly what a
    // second process-text lookup hits now that the floating window reuses a
    // warm engine (the old code restarted the whole Dart app instead).
    if (oldWidget.initialWord == widget.initialWord &&
        oldWidget.initialDictId == widget.initialDictId) {
      return;
    }

    _openInitialWord();
  }

  void _openInitialWord() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final homeModel = ref.read(homeModelProvider);
      if (homeModel.tabs.isEmpty) {
        homeModel.ensureInitialWord(
          widget.initialWord,
          dictId: widget.initialDictId,
        );
      } else if (homeModel.selectedWord != widget.initialWord &&
          widget.initialWord.isNotEmpty) {
        final existingIndex = homeModel.tabs.indexOf(widget.initialWord);
        if (existingIndex != -1) {
          homeModel.switchToTab(existingIndex);
        } else {
          homeModel.closeAllTabs();
          homeModel.ensureInitialWord(
            widget.initialWord,
            dictId: widget.initialDictId,
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final homeModel = ref.watch(homeModelProvider);
    final activeWord = homeModel.selectedWord ?? widget.initialWord;
    final activeDictId = homeModel.activeDictId ?? widget.initialDictId;

    final canPopBack =
        !homeModel.isTabOverviewOpen &&
        !homeModel.canGoBack &&
        activeWord.isNotEmpty;

    return PopScope(
      canPop: canPopBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          homeModel.closeAllTabs();
          return;
        }

        if (homeModel.isTabOverviewOpen) {
          homeModel.setTabOverviewOpen(false);
        } else if (activeWord.isEmpty) {
          homeModel.closeTab(homeModel.activeTabIndex);
          if (homeModel.tabs.isEmpty && context.canPop()) {
            context.pop();
          }
        } else if (homeModel.canGoBack) {
          homeModel.goBack();
        }
      },
      child: homeModel.isTabOverviewOpen
          ? MobileTabOverview(homeModel: homeModel)
          : (activeWord.isEmpty
                ? MobileNewTabPage(homeModel: homeModel)
                : WordDisplay(
                    key: ValueKey(
                      "tab_${homeModel.activeTab?.id ?? activeWord}",
                    ),
                    word: activeWord,
                    initialDictId: activeDictId,
                    showBackButton: true,
                    bottomNavigationBar: MobileWordBottomBar(
                      homeModel: homeModel,
                      word: activeWord,
                    ),
                  )),
    );
  }
}

/// Dedicated New Tab page displayed when a newly created tab has no word yet.
class MobileNewTabPage extends ConsumerWidget {
  final HomeModel homeModel;

  const MobileNewTabPage({super.key, required this.homeModel});

  void _selectWord(WidgetRef ref, String word) {
    final normalized = word.trim();
    if (normalized.isEmpty) return;
    homeModel.selectedWord = normalized;
    unawaited(ref.read(openRecordsRepositoryProvider).add(normalized));
    ref.read(historyModelProvider).addHistory(normalized);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = AppLocalizations.of(context)!;
    final history = ref.watch(historyModelProvider).history;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () {
            homeModel.closeTab(homeModel.activeTabIndex);
            if (homeModel.tabs.isEmpty && context.canPop()) {
              context.pop();
            }
          },
        ),
        title: Text(locale.newTab),
      ),
      bottomNavigationBar: MobileWordBottomBar(homeModel: homeModel),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WordSearchBarWithSuggestions(
                word: "",
                autoFocus: true,
                isHome: true,
                onWordSelected: (word) => _selectWord(ref, word),
              ),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      locale.history,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      tooltip: locale.clearHistory,
                      icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                      onPressed: () async {
                        final confirm =
                            await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(locale.clearHistory),
                                content: Text(locale.clearHistoryConfirm),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(false),
                                    child: Text(locale.cancel),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(true),
                                    child: Text(locale.confirm),
                                  ),
                                ],
                              ),
                            ) ??
                            false;
                        if (confirm) {
                          ref.read(historyModelProvider).clearHistory();
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in history.take(12))
                      InputChip(
                        label: Text(item.word),
                        avatar: const Icon(Icons.history_rounded, size: 16),
                        onPressed: () => _selectWord(ref, item.word),
                        deleteIcon: const Icon(Icons.close_rounded, size: 16),
                        deleteButtonTooltipMessage: locale.delete,
                        onDeleted: () {
                          unawaited(
                            ref
                                .read(historyModelProvider)
                                .deleteHistory(item.id),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Chrome-style bottom bar on mobile screen.
class MobileWordBottomBar extends ConsumerStatefulWidget {
  final HomeModel homeModel;

  /// The word on screen. Empty on the new-tab page, where the entry actions
  /// have nothing to act on.
  final String word;

  const MobileWordBottomBar({
    super.key,
    required this.homeModel,
    this.word = "",
  });

  @override
  ConsumerState<MobileWordBottomBar> createState() =>
      _MobileWordBottomBarState();
}

class _MobileWordBottomBarState extends ConsumerState<MobileWordBottomBar> {
  bool? _isStared;
  Future<bool>? _starFuture;
  bool _starReadFailed = false;

  /// Controller captured when the overflow menu is built. Opening the menu
  /// pushes a route, which makes registered `isCurrent()` callbacks return
  /// false and clears the global `activeEntryTranslationController` before
  /// `onSelected` runs; reading the global there would silently do nothing.
  InAppWebViewController? _menuTranslationController;

  @override
  void initState() {
    super.initState();
    unawaited(_loadStar());
    wordbookRevision.addListener(_onWordbookChanged);
  }

  @override
  void dispose() {
    wordbookRevision.removeListener(_onWordbookChanged);
    super.dispose();
  }

  void _onWordbookChanged() => unawaited(_loadStar());

  @override
  void didUpdateWidget(covariant MobileWordBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.word != widget.word) {
      unawaited(_loadStar());
    }
  }

  /// Reads membership and reports whether the read succeeded. A failed read
  /// leaves [_isStared] unknown so the overflow toggle stays disabled and can
  /// be retried, instead of treating a saved word as unsaved.
  Future<bool> _loadStar({bool invalidate = true}) async {
    final word = widget.word;
    if (word.isEmpty) {
      _starFuture = null;
      _isStared = null;
      _starReadFailed = false;
      return true;
    }
    // Invalidate the previous word's membership before awaiting the read so a
    // menu opened in the meantime cannot act on stale state. An explicit
    // menu-open refresh keeps the shown value instead of briefly disabling it.
    if (invalidate) {
      _isStared = null;
      _starReadFailed = false;
    }
    final future = wordbookDao.wordExist(word);
    _starFuture = future;
    try {
      final value = await future;
      if (!mounted || !identical(_starFuture, future) || widget.word != word) {
        return true;
      }
      setState(() {
        _isStared = value;
        _starReadFailed = false;
      });
      return true;
    } catch (_) {
      if (!mounted || !identical(_starFuture, future) || widget.word != word) {
        return false;
      }
      setState(() {
        _isStared = null;
        _starReadFailed = true;
      });
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.word;
    final homeModel = widget.homeModel;
    final locale = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final eInkMode = ref.watch(
      settingsProvider.select((settings) => settings.eInkMode),
    );
    final screenPaging = ref.watch(
      settingsProvider.select((settings) => settings.screenPaging),
    );
    final preset = ref.watch(
      settingsProvider.select((settings) => settings.mobileToolbarPreset),
    );
    final showTabControls = ref.watch(
      settingsProvider.select((settings) => settings.showMobileTabControls),
    );
    final secondaryPlacement = ref.watch(
      settingsProvider.select(
        (settings) => settings.entrySecondaryActionsPlacement,
      ),
    );

    final showEntryActions = word.isNotEmpty;
    final showStarInMenu =
        showEntryActions &&
        secondaryPlacement == EntrySecondaryActionsPlacement.overflow;
    final showPaging = screenPaging;
    final twoRows =
        preset == MobileToolbarPreset.bottomDouble && showEntryActions;

    final navigation = <Widget>[
      IconButton(
        tooltip: locale.back,
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: homeModel.canGoBack ? () => homeModel.goBack() : null,
      ),
      IconButton(
        tooltip: locale.forward,
        icon: const Icon(Icons.arrow_forward_rounded),
        onPressed: homeModel.canGoForward ? () => homeModel.goForward() : null,
      ),
      // The tab controls are a matter of taste, not state: lookups reuse the
      // current tab, so readers who want a single-tab bar turn them off in
      // settings. A modified click from an external keyboard or mouse can
      // still open another tab, so the overflow menu offers the tab overview
      // once more than one tab exists.
      if (showTabControls) ...[
        IconButton(
          tooltip: locale.newTab,
          icon: const Icon(Icons.add_rounded),
          onPressed: () => homeModel.newTab(),
        ),
        Tooltip(
          message: locale.tabs,
          child: InkWell(
            onTap: () => homeModel.toggleTabOverview(),
            borderRadius: BorderRadius.circular(7),
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(
                  color: colorScheme.onSurfaceVariant,
                  width: 1.8,
                ),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                "${homeModel.tabs.length}",
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ],
      PopupMenuButton<String>(
        tooltip: locale.more,
        icon: const Icon(Icons.more_vert_rounded),
        // Retry a failed membership read (and refresh any external change) when
        // the menu opens; the shared wordbookRevision listener keeps toggles
        // from the floating button in sync while this bar stays mounted.
        onOpened: () {
          // Closing the menu returns focus to the entry's search box. Without
          // this, _onFocusChanged auto-opens the suggestion view on top of any
          // sheet/dialog launched by the menu (e.g. Translate entry).
          suppressSearchSuggestionAutoOpen = true;
          unawaited(_loadStar(invalidate: false));
        },
        onSelected: (value) {
          switch (value) {
            case "retry_star":
              unawaited(_loadStar());
              break;
            case "toggle_star":
              final current = _isStared;
              if (current == null) {
                unawaited(
                  ToastService.show(
                    locale.bookmarkRefreshFailed,
                    context,
                    type: ToastType.error,
                  ),
                );
                unawaited(_loadStar());
              } else {
                unawaited(
                  toggleStarWord(
                    context,
                    word,
                    currentStared: current,
                    onUpdated: () => unawaited(_loadStar()),
                  ),
                );
              }
              break;
            case "translate_entry":
              final controller = _menuTranslationController;
              if (controller != null) {
                unawaited(showEntryTranslation(context, controller));
              }
              break;
            case "refresh_ai":
              refreshAIExplanation(ref, word);
              break;
            case "edit_ai":
              editAIExplanation(context, ref, word);
              break;
            case "tab_overview":
              homeModel.toggleTabOverview();
              break;
            case "close_tab":
              homeModel.closeTab(homeModel.activeTabIndex);
              if (homeModel.tabs.isEmpty && context.canPop()) {
                context.pop();
              }
              break;
            case "close_other_tabs":
              homeModel.closeOtherTabs(homeModel.activeTabIndex);
              break;
            case "close_all_tabs":
              homeModel.closeAllTabs();
              if (context.canPop()) {
                context.pop();
              }
              break;
          }
        },
        itemBuilder: (context) {
          _menuTranslationController = activeEntryTranslationController.value;
          final canTranslate =
              showStarInMenu && _menuTranslationController != null;
          return [
            if (showStarInMenu) ...[
              if (_starReadFailed)
                PopupMenuItem(
                  value: "retry_star",
                  child: Row(
                    children: [
                      const Icon(Icons.refresh, size: 18),
                      const SizedBox(width: 8),
                      Text(locale.retry),
                    ],
                  ),
                )
              else
                PopupMenuItem(
                  value: "toggle_star",
                  enabled: _isStared != null,
                  child: Row(
                    children: [
                      Icon(
                        _isStared == true ? Icons.star : Icons.star_outline,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isStared == true
                            ? locale.removeFromWordbook
                            : locale.addToWordbook,
                      ),
                    ],
                  ),
                ),
              if (canTranslate)
                PopupMenuItem(
                  value: "translate_entry",
                  child: Row(
                    children: [
                      const Icon(Icons.translate, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        isEntryPageTranslated(
                              activeEntryTranslationController.value,
                            )
                            ? locale.removeEntryTranslation
                            : locale.translateEntry,
                      ),
                    ],
                  ),
                ),
              const PopupMenuDivider(height: 8),
            ],
            // The AI actions would make one row too crowded, so the bar offers
            // them here instead of as extra buttons.
            if (showEntryActions && entryAIActionsVisible.value) ...[
              PopupMenuItem(
                value: "refresh_ai",
                child: Row(
                  children: [
                    const Icon(Icons.refresh, size: 18),
                    const SizedBox(width: 8),
                    Text(locale.update),
                  ],
                ),
              ),
              PopupMenuItem(
                value: "edit_ai",
                child: Row(
                  children: [
                    const Icon(Icons.edit, size: 18),
                    const SizedBox(width: 8),
                    Text(locale.editAIExplanation),
                  ],
                ),
              ),
            ],
            if (!showTabControls && homeModel.tabs.length > 1)
              PopupMenuItem(
                value: "tab_overview",
                child: Row(
                  children: [
                    const Icon(Icons.tab_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(locale.tabs),
                  ],
                ),
              ),
            PopupMenuItem(
              value: "close_tab",
              child: Row(
                children: [
                  const Icon(Icons.close_rounded, size: 18),
                  const SizedBox(width: 8),
                  Text(locale.closeTab),
                ],
              ),
            ),
            if (homeModel.tabs.length > 1)
              PopupMenuItem(
                value: "close_other_tabs",
                child: Row(
                  children: [
                    const Icon(Icons.tab_unselected_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(locale.closeOtherTabs),
                  ],
                ),
              ),
            PopupMenuItem(
              value: "close_all_tabs",
              child: Row(
                children: [
                  const Icon(Icons.clear_all_rounded, size: 18),
                  const SizedBox(width: 8),
                  Text(locale.closeAllTabs),
                ],
              ),
            ),
          ];
        },
      ),
    ];

    final entryActions = <Widget>[
      if (showEntryActions) WordPronounceIconButton(word: word),
    ];

    final paging = <Widget>[
      if (showPaging) ...[
        const PagingButton(screens: -1, compact: true),
        const PagingButton(screens: 1, compact: true),
      ],
    ];

    final singleRow = <Widget>[...navigation, ...entryActions, ...paging];

    // The entry actions make the row longer than a narrow phone fits at the
    // default size, so the bottom bar presets use the compact metrics.
    final compact =
        eInkMode || preset == MobileToolbarPreset.bottomSingle || screenPaging;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
            width: 0.8,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: twoRows ? 96 : 54,
          child: IconButtonTheme(
            data: IconButtonThemeData(
              style: compact
                  ? IconButton.styleFrom(
                      minimumSize: const Size(36, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    )
                  : null,
            ),
            child: twoRows
                ? Column(
                    children: [
                      // Bottom row keeps back/forward; the rest (new tab, tab
                      // count, ⋮ — subject to the tab-controls setting) goes
                      // above, so neither row is lopsided. When screen paging
                      // is on, one paging button goes to each row.
                      Expanded(
                        child: Row(
                          key: const ValueKey("bottomDoubleTopRow"),
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            ...navigation.sublist(2),
                            if (showPaging) paging[0],
                          ],
                        ),
                      ),
                      Expanded(
                        child: Row(
                          key: const ValueKey("bottomDoubleBottomRow"),
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            ...navigation.sublist(0, 2),
                            ...entryActions,
                            if (showPaging) paging[1],
                          ],
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: singleRow,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Chrome-style tab overview / switcher page.
class MobileTabOverview extends ConsumerWidget {
  final HomeModel homeModel;

  const MobileTabOverview({super.key, required this.homeModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tabs = homeModel.wordTabs;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => homeModel.setTabOverviewOpen(false),
        ),
        title: Text("${locale.tabs} (${tabs.length})"),
        actions: [
          IconButton(
            tooltip: locale.newTab,
            icon: const Icon(Icons.add_rounded),
            onPressed: () {
              homeModel.newTab();
              homeModel.setTabOverviewOpen(false);
            },
          ),
          if (tabs.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == "close_all") {
                  homeModel.closeAllTabs();
                  if (context.canPop()) {
                    context.pop();
                  }
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: "close_all",
                  child: Row(
                    children: [
                      const Icon(Icons.clear_all_rounded, size: 18),
                      const SizedBox(width: 8),
                      Text(locale.closeAllTabs),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: tabs.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tab_rounded,
                    size: 64,
                    color: colorScheme.outlineVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    locale.noOpenTabs,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      homeModel.newTab();
                      homeModel.setTabOverviewOpen(false);
                    },
                    icon: const Icon(Icons.add),
                    label: Text(locale.newTab),
                  ),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.95,
              ),
              itemCount: tabs.length,
              itemBuilder: (context, index) {
                final tab = tabs[index];
                final isActive = index == homeModel.activeTabIndex;

                return Dismissible(
                  key: ValueKey(tab.id),
                  onDismissed: (_) {
                    homeModel.closeTab(index);
                    if (homeModel.tabs.isEmpty && context.canPop()) {
                      context.pop();
                    }
                  },
                  child: Card(
                    elevation: isActive ? 2 : 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isActive
                            ? colorScheme.primary
                            : colorScheme.outlineVariant,
                        width: isActive ? 2 : 1,
                      ),
                    ),
                    color: isActive
                        ? colorScheme.primaryContainer.withValues(alpha: 0.15)
                        : colorScheme.surfaceContainerLow,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => homeModel.switchToTab(index),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tab.currentWord.isEmpty
                                        ? locale.newTab
                                        : tab.currentWord,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: isActive
                                          ? colorScheme.primary
                                          : colorScheme.onSurface,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    homeModel.closeTab(index);
                                    if (homeModel.tabs.isEmpty &&
                                        context.canPop()) {
                                      context.pop();
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 12),
                            Expanded(
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      tab.currentWord.isEmpty
                                          ? Icons.search_rounded
                                          : Icons.menu_book_rounded,
                                      size: 32,
                                      color: isActive
                                          ? colorScheme.primary
                                          : colorScheme.outline,
                                    ),
                                    if (tab.history.length > 1) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        "${tab.history.length} ${locale.history}",
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
