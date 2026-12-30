import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart";
import "package:ciyue/services/floating_window.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/ai_widgets.dart";
import "package:ciyue/ui/core/word_display/audio_waveform.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/entry_actions.dart";
import "package:ciyue/ui/core/word_display/entry_appbar_actions.dart";
import "package:ciyue/ui/core/word_display/entry_floating_actions.dart";
import "package:ciyue/ui/core/word_display/entry_pager.dart";
import "package:ciyue/ui/core/word_display/pager_context.dart";
import "package:ciyue/ui/core/word_display/paging_buttons.dart";
import "package:ciyue/ui/core/word_display/panel_header.dart";
import "package:ciyue/ui/core/word_display/utils.dart";
import "package:ciyue/ui/pages/main/home/app_bar.dart" show GroupSelectorButton;
import "package:ciyue/ui/pages/main/main.dart" show MainPage;
import "package:ciyue/utils.dart" as app_utils;
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

class ExpansionWordDisplay extends ConsumerStatefulWidget {
  final String word;
  final List<int> validDictIds;
  final SearchController? searchController;
  final WordPagerInfo? pagerInfo;
  final bool showBackButton;
  final Widget? bottomNavigationBar;

  /// Replaces the title search box without changing where it is drawn.
  final Widget Function(BuildContext context)? searchBarBuilder;

  /// Extra AppBar actions supplied by an embedded reader surface.
  final List<Widget> appBarActions;

  /// Lets the caller own the shared entry actions and browser history.
  final bool customEntryActions;

  /// True while the lookup for [word] is still running, so [validDictIds] may
  /// still be the previous word's list. The per-panel "read from here" entry
  /// is hidden until the answer belongs to the current word.
  final bool lookupPending;

  /// Whether the AppBar shows "N / total" next to the pager arrows.
  ///
  /// Reading mode reads one dictionary in its own order, so the number is a
  /// position rather than progress; it hides the counter and keeps it on the
  /// jump bar only, matching the tab layout.
  final bool showPagerCounter;

  /// True when this display is embedded in the desktop lookup popup: the
  /// same contract as the tab layout's popup flag — no title search box,
  /// no chat button, no AI buttons that would push a route.
  final bool inLookupPopup;

  const ExpansionWordDisplay({
    super.key,
    required this.word,
    required this.validDictIds,
    this.searchController,
    this.pagerInfo,
    this.showBackButton = true,
    this.bottomNavigationBar,
    this.searchBarBuilder,
    this.appBarActions = const [],
    this.customEntryActions = false,
    this.lookupPending = false,
    this.showPagerCounter = true,
    this.inLookupPopup = false,
  });

  @override
  ConsumerState<ExpansionWordDisplay> createState() =>
      _ExpansionWordDisplayState();
}

class _ExpansionWordDisplayState extends ConsumerState<ExpansionWordDisplay> {
  late List<Object> _panelIds;
  late List<bool> _isExpanded;
  late final SearchController _searchController;
  late final bool _ownsController;
  final ScrollController _scrollController = ScrollController();

  /// The expansion layout scrolls in Flutter rather than in a WebView, so its
  /// pager wraps this controller and is registered for the keys and buttons.
  late final ScrollControllerEntryPager _pager = ScrollControllerEntryPager(
    _scrollController,
  );

  Widget? _buildSearchBar(Settings settings) {
    // The popup has its own search field above this display; a second box
    // here would send its picks to the main window's selection instead.
    if (widget.inLookupPopup) return null;
    final custom = widget.searchBarBuilder?.call(context);
    if (custom != null) return custom;
    return buildTitle(
      widget.word,
      settings,
      controller: _searchController,
      onWordSelected: widget.showBackButton
          ? null
          : (word) => ref.read(homeModelProvider).selectedWord = word,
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

  /// The per-dictionary entry point. Each expanded dictionary knows its own
  /// id, unlike the AppBar, where only `validDictIds.first` was available.
  Widget? _buildReadFromHereButton(
    BuildContext context,
    int dictId,
    Settings settings,
  ) {
    if (widget.customEntryActions ||
        widget.lookupPending ||
        !settings.showReadFromHereButton ||
        widget.inLookupPopup) {
      return null;
    }
    return IconButton(
      tooltip: AppLocalizations.of(context)!.readFromHere,
      icon: const Icon(Icons.auto_stories_outlined, size: 20),
      onPressed: () {
        MainPage.openReading(
          dictId: dictId,
          word: storedHeadwordFor(ref, widget.word, dictId),
        );
        // The button lives on a pushed entry page, so switching the home tab
        // underneath is invisible until that page is popped.
        if (context.canPop()) context.pop();
      },
    );
  }

  @override
  void dispose() {
    clearExpansionEntryPager(_pager);
    _pager.dispose();
    _scrollController.dispose();
    if (_ownsController) {
      _searchController.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _ownsController = widget.searchController == null;
    _searchController = widget.searchController ?? SearchController();
    _panelIds = _getPanelIds(
      isAiExplainWordEnabled(settings),
      widget.validDictIds,
    );
    _isExpanded = List<bool>.filled(_panelIds.length, true);
    setExpansionEntryPager(_pager);
  }

  List<Object> _getPanelIds(bool includeAI, List<int> validDictIds) => [
    if (includeAI) "ai",
    ...validDictIds.map((id) => "dict:$id"),
  ];

  void _syncPanelState(bool includeAI, List<int> validDictIds) {
    final nextPanelIds = _getPanelIds(includeAI, validDictIds);
    if (listEquals(_panelIds, nextPanelIds)) return;

    final expandedById = <Object, bool>{};
    for (var index = 0; index < _panelIds.length; index++) {
      expandedById[_panelIds[index]] = _isExpanded[index];
    }

    _panelIds = nextPanelIds;
    _isExpanded = [
      for (final panelId in nextPanelIds) expandedById[panelId] ?? true,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final showAIExplain = isAiExplainWordEnabled(settings);
    final dictManager = ref.watch(dictManagerProvider);
    // A group switch reloads the dictionaries; rebuild the entry views so a
    // reused platform WebView cannot come back blank.
    final groupId = dictManager.groupId;
    _syncPanelState(showAIExplain, widget.validDictIds);

    final panels = <ExpansionPanel>[];
    int panelIndex = 0;

    if (showAIExplain) {
      panels.add(
        ExpansionPanel(
          headerBuilder: (context, isExpanded) {
            return ExpansionPanelHeader(
              title: "AI",
              style: settings.panelHeaderStyle,
              alignment: settings.panelHeaderAlignment,
            );
          },
          body: AIExplainView(word: widget.word),
          isExpanded: _isExpanded[panelIndex],
          canTapOnHeader: true,
        ),
      );
      panelIndex++;
    }

    for (final dictId in widget.validDictIds) {
      final expanded = _isExpanded[panelIndex];
      panels.add(
        ExpansionPanel(
          headerBuilder: (context, isExpanded) {
            return ExpansionPanelHeader(
              title: dictManager.dicts[dictId]!.title,
              style: settings.panelHeaderStyle,
              alignment: settings.panelHeaderAlignment,
              trailing: _buildReadFromHereButton(context, dictId, settings),
            );
          },
          // Lazy-load the WebView only when expanded; collapsed panels
          // keep a placeholder instead of instantiating N WebViews upfront.
          body: expanded
              ? KeyedSubtree(
                  key: ValueKey("dict_${dictId}_$groupId"),
                  child: buildWebView(widget.word, dictId, true),
                )
              : const SizedBox.shrink(),
          isExpanded: expanded,
          canTapOnHeader: true,
        ),
      );
      panelIndex++;
    }

    final isAIExplainTabSelected =
        showAIExplain && _isExpanded.isNotEmpty && _isExpanded[0];
    publishEntryAIActions(isAIExplainTabSelected && !widget.inLookupPopup);

    // Collapsed dict panels dispose their WebViews, so translation follows the
    // expanded panels in order and lets the layer pick the first one with a
    // registered WebView translation target.
    final aiPanelOffset = showAIExplain ? 1 : 0;
    final expandedDictIds = <int>[];
    for (var i = 0; i < widget.validDictIds.length; i++) {
      final panel = aiPanelOffset + i;
      if (panel < _isExpanded.length && _isExpanded[panel]) {
        expandedDictIds.add(widget.validDictIds[i]);
      }
    }

    final searchBar = _buildSearchBar(settings);
    final isDesktopScreen = app_utils.isLargeScreen(context);
    final customActions = widget.customEntryActions;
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
        ? IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _goBack(context),
          )
        : null;

    final locale = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final tintedHeader =
        settings.panelHeaderStyle == PanelHeaderStyle.tintedBackground;
    final panelList = ExpansionPanelList(
      // The Material defaults add 16 px above and below an expanded header
      // and a 16 px gap between expanded panels, so the title jumps when a
      // panel opens. Keep the headers in place.
      expandedHeaderPadding: EdgeInsets.zero,
      materialGapSize: 0,
      // The arrow sits outside the header builder, so its colour has to
      // follow the tinted surface from here.
      expandIconColor: tintedHeader ? scheme.onSecondaryContainer : null,
      expansionCallback: (int index, bool isExpanded) {
        setState(() {
          _isExpanded[index] = isExpanded;
        });
      },
      children: panels,
    );
    return Scaffold(
      appBar: AppBar(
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
            ? (searchBar ?? Text(widget.word, overflow: TextOverflow.ellipsis))
            : (widget.pagerInfo != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.word, overflow: TextOverflow.ellipsis),
                        Text(
                          "${widget.pagerInfo!.currentIndex + 1} / ${widget.pagerInfo!.totalCount}",
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    )
                  : Text(widget.word, overflow: TextOverflow.ellipsis)),
        actions: [
          ...widget.appBarActions,
          if (!useOverflow && !customActions && !widget.inLookupPopup)
            EntryDirectionMenuButton(
              direction: settings.entryDirection,
              onSelected: settings.setEntryDirection,
            ),
          if (!useOverflow && showGroupSelector)
            GroupSelectorButton(compact: !isDesktopScreen),
          if (settings.searchBarInAppBar &&
              widget.pagerInfo != null &&
              widget.showPagerCounter)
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
          if (!customActions && isDesktopScreen) ...[
            WordPronounceIconButton(word: widget.word),
            WordStarIconButton(word: widget.word),
            WordTranslateIconButton(dictIds: expandedDictIds),
            // The AI edit button pushes a route, which the popup has none
            // of, so no AI buttons are shown there at all.
            if (isAIExplainTabSelected && !widget.inLookupPopup) ...[
              RefreshAIExplainIconButton(word: widget.word),
              EditAIExplainIconButton(word: widget.word),
            ],
          ],
          // The chat button pushes "/chat?...": hidden in the popup, which
          // has no router to push onto.
          if (!useOverflow && !customActions && !widget.inLookupPopup)
            IconButton(
              tooltip: locale.aiChat,
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => context.push(
                "/chat?word=${Uri.encodeComponent(widget.word)}",
              ),
            ),
          if (!useOverflow && !customActions)
            IconButton(
              tooltip: locale.copy,
              icon: const Icon(Icons.copy),
              onPressed: () => app_utils.addToClipboard(context, widget.word),
            ),
          // Far right of the bar, matching the tab layout's entry page.
          // Reading mode needs these too: its jump bar pages entries, not the
          // WebView screen.
          if (settings.screenPaging && isDesktopScreen) ...[
            const PagingButton(screens: -1),
            const PagingButton(screens: 1),
          ],
          if (useOverflow)
            EntryOverflowButton(
              word: widget.word,
              direction: settings.entryDirection,
              onDirectionSelected: settings.setEntryDirection,
              onChat: () => context.push(
                "/chat?word=${Uri.encodeComponent(widget.word)}",
              ),
              onCopy: () => app_utils.addToClipboard(context, widget.word),
            ),
        ],
      ),
      bottomNavigationBar:
          widget.bottomNavigationBar ??
          ((!settings.searchBarInAppBar && searchBar != null)
              ? BottomAppBar(child: searchBar)
              : null),
      body: SafeArea(
        top: false,
        child: EntryFloatingActionsLayer(
          enabled:
              !isDesktopScreen &&
              !customActions &&
              widget.word.trim().isNotEmpty,
          word: widget.word,
          dictIds: expandedDictIds,
          hasBottomBar: widget.bottomNavigationBar != null,
          child: Stack(
            children: [
              SingleChildScrollView(
                controller: _scrollController,
                child: tintedHeader
                    ? Theme(
                        data: Theme.of(context).copyWith(
                          iconButtonTheme: IconButtonThemeData(
                            style: IconButton.styleFrom(
                              backgroundColor: scheme.secondaryContainer,
                            ),
                          ),
                        ),
                        child: panelList,
                      )
                    : panelList,
              ),
              const Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: FloatingAudioIndicator(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
