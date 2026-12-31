import "dart:async";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_router.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart";
import "package:ciyue/services/floating_window.dart";
import "package:ciyue/ui/core/sliding_indexed_stack.dart";
import "package:ciyue/ui/pages/main/home/app_bar.dart";
import "package:ciyue/ui/pages/main/home/drawer.dart";
import "package:ciyue/ui/pages/main/home/scaffold.dart";
import "package:ciyue/ui/pages/main/home_top_nav_bar.dart";
import "package:ciyue/ui/pages/main/reading/reading_page.dart";
import "package:ciyue/ui/pages/translate/translate_page.dart";
import "package:ciyue/ui/pages/main/settings.dart";
import "package:ciyue/ui/pages/main/wordbook.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:ciyue/services/toast.dart";
import "package:flutter/services.dart";
import "package:home_widget/home_widget.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/utils.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

class Home extends ConsumerStatefulWidget {
  const Home({super.key});

  @override
  ConsumerState<Home> createState() => _HomeState();
}

class MainPage {
  static void Function(int)? _setScreenIndex;
  static void Function({int? dictId, String? word})? _openReading;

  /// Text handed over by the entry context menu ("Translate"): the translate
  /// tab listens and fills its input box when this changes.
  static final pendingTranslateText = ValueNotifier<String?>(null);

  static void Function(int) get setScreenIndex => _setScreenIndex!;
  static set setScreenIndex(void Function(int) callback) =>
      _setScreenIndex = callback;

  /// Switches to the reading tab, optionally starting at [word] in [dictId].
  ///
  /// The word page's "read from here" button uses this; calling it without a
  /// word resumes wherever the reader left off.
  static void Function({int? dictId, String? word}) get openReading =>
      _openReading!;
  static set openReading(void Function({int? dictId, String? word}) callback) =>
      _openReading = callback;
}

class _HomeState extends ConsumerState<Home> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late String searchWord;
  int _selectedPage = 0;
  int get _currentIndex => _selectedPage;
  set _currentIndex(int index) {
    _selectedPage = index;
    ref.read(homeModelProvider).homeTabActive.value = index == 0;
  }

  // null = follow the automatic size rule; otherwise the reader's manual
  // choice for this run (horizontal top row / vertical rail).
  bool? _navStyleOverride;
  DateTime? _lastPressedAt;

  /// Reading mode mounts its WebView only once the tab has been opened, so a
  /// cold start does not pay for a page nobody is looking at (the sliding
  /// stack keeps every page alive from then on).
  bool _readingTabMounted = false;
  int? _readingDictId;
  String? _readingWord;

  /// Bumped for every "read from here" / random-word request. The reading tab
  /// stays mounted, so the same word requested twice must still reset it.
  int _readingRequestId = 0;

  /// Where reading mode sits in the destinations. Kept in one place because
  /// the pages list, the destinations list and the mount-on-first-open rule
  /// all depend on it.
  static const _readingTabIndex = 3;

  // Using FocusScope for each page within the SlidingIndexedStack.
  // Why?
  // The sliding stack keeps all child pages' states (including their FocusNodes) alive, even when invisible.
  // When returning from a pushed route (popping back to a page within the SlidingIndexedStack),
  // Flutter's focus restoration logic might incorrectly grant focus to a FocusNode
  // on an *inactive* (but still existing in the tree) page within the SlidingIndexedStack.
  // Wrapping each page in its own FocusScope creates distinct focus boundaries.
  // Setting canRequestFocus to false on inactive pages ensures that focus restoration
  // cannot reach into invisible pages, preventing the IME from popping up unexpectedly.
  List<Widget> get _pages => [
    FocusScope(canRequestFocus: _currentIndex == 0, child: const HomeScreen()),
    FocusScope(
      canRequestFocus: _currentIndex == 1,
      child: const AiTranslatePage(),
    ),
    FocusScope(
      canRequestFocus: _currentIndex == 2,
      child: const WordBookScreen(),
    ),
    FocusScope(
      canRequestFocus: _currentIndex == 3,
      child: _readingTabMounted
          ? ReadingPage(
              initialDictId: _readingDictId,
              initialWord: _readingWord,
              requestId: _readingRequestId,
              active: _currentIndex == 3,
            )
          : const SizedBox.shrink(),
    ),
    FocusScope(
      canRequestFocus: _currentIndex == 4,
      child: const SettingsScreen(),
    ),
  ];

  StreamSubscription<Uri?>? _widgetClickSubscription;

  void _handleWidgetClick(Uri? uri) {
    if (uri?.host == "search") {
      router.go("/");
      setState(() {
        _currentIndex = 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(homeModelProvider).focusSearchBar();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(settingsProvider);
    final ratio = MediaQuery.sizeOf(context).aspectRatio;
    final useDesktop = useDesktopLayout(context);
    // A manual toggle only overrides the size rule for this run; portrait
    // and compact layouts never show either of these navigation styles.
    final useTopNav =
        useDesktop && (_navStyleOverride ?? useTopNavBar(context));
    void toggleNavStyle() {
      final auto = useTopNavBar(context);
      setState(() {
        _navStyleOverride = !(_navStyleOverride ?? auto);
      });
    }

    final historyModel = ref.watch(historyModelProvider);
    ref.watch(homeModelProvider.select((value) => value.state));
    ref.watch(dictManagerModelProvider.select((value) => value.isEmpty));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) {
          return;
        }

        if (runningInFloatingWindow) {
          unawaited(dismissFloatingWindow());
          return;
        }

        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          Navigator.pop(context);
          return;
        }

        final now = DateTime.now();
        if (_lastPressedAt == null ||
            now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
          _lastPressedAt = now;
          unawaited(
            ToastService.show(
              AppLocalizations.of(context)!.pressAgainToExit,
              context,
              type: ToastType.info,
            ),
          );
          return;
        }
        unawaited(SystemNavigator.pop());
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          key: _scaffoldKey,
          // With a vertical rail the rail has to reach the very top of the
          // window, so the home app bar moves into the content column to its
          // right instead of spanning the full width above it.
          appBar: useTopNav
              ? HomeTopNavBar(
                  currentIndex: _currentIndex,
                  destinations: buildCommonDestinations(),
                  onDestinationSelected: _selectDestination,
                  onToggleNavStyle: toggleNavStyle,
                )
              : ratio > 1.0
              ? null
              : _currentIndex == 0
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight),
                  child:
                      (!dictManager.isEmpty || isAiExplainWordEnabled(settings))
                      ? const HomeAppBar()
                      : const SizedBox.shrink(),
                )
              : null,
          // The e-ink mode opens the group list through showGroupDrawer
          // instead, which does not slide the panel across the screen.
          drawer:
              _currentIndex == 0 &&
                  !historyModel.isSelecting &&
                  !settings.eInkMode
              ? const HomeDrawer()
              : null,
          // Top row: destinations live in the app bar and the page gets the
          // full width. Rail: it spans the full height, with the home app bar
          // as the first row of the content column to its right.
          body: useTopNav
              ? SlidingIndexedStack(index: _currentIndex, children: _pages)
              : ratio > 1.0
              ? Row(
                  children: [
                    NavigationRail(
                      extended: ratio > 1.5,
                      minExtendedWidth: _railExtendedWidth(context),
                      labelType: ratio > 1.5
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      destinations: [
                        for (final destination in buildCommonDestinations())
                          NavigationRailDestination(
                            icon: destination.$1,
                            label: Text(destination.$2),
                          ),
                      ],
                      selectedIndex: _currentIndex,
                      onDestinationSelected: _selectDestination,
                      leading: useDesktop
                          ? IconButton(
                              tooltip: AppLocalizations.of(context)!
                                  .switchToTopNavigation,
                              icon: const Icon(Icons.swap_horiz),
                              onPressed: toggleNavStyle,
                            )
                          : const SizedBox(),
                    ),
                    const VerticalDivider(thickness: 1, width: 1),
                    Expanded(
                      child: Column(
                        children: [
                          if (_currentIndex == 0 &&
                              (!dictManager.isEmpty ||
                                  isAiExplainWordEnabled(settings)))
                            const HomeAppBar(),
                          Expanded(
                            child: SlidingIndexedStack(
                              index: _currentIndex,
                              children: _pages,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : SlidingIndexedStack(index: _currentIndex, children: _pages),
          bottomNavigationBar: ratio <= 1.0
              ? NavigationBar(
                  onDestinationSelected: (int index) {
                    setState(() {
                      _currentIndex = index;
                      if (index == _readingTabIndex) _readingTabMounted = true;
                    });
                    FocusScope.of(context).unfocus();
                    if (index != 0) {
                      ref.read(homeModelProvider).searchBarFocusNode.unfocus();
                    } else {
                      ref
                          .read(homeModelProvider)
                          .searchBarFocusNode
                          .requestFocus();
                    }
                  },
                  selectedIndex: _currentIndex,
                  destinations: [
                    for (final destination in buildCommonDestinations())
                      _destination(context, destination),
                  ],
                )
              : null,
        ),
      ),
    );
  }

  void _selectDestination(int index) {
    if (index != 0) {
      FocusScope.of(context).unfocus();
    } else {
      ref.read(homeModelProvider).searchBarFocusNode.requestFocus();
    }
    setState(() {
      _currentIndex = index;
      if (index == _readingTabIndex) _readingTabMounted = true;
    });
  }

  List<(Icon, String)> buildCommonDestinations() {
    return [
      (const Icon(Icons.home), AppLocalizations.of(context)!.home),
      (const Icon(Icons.translate), AppLocalizations.of(context)!.translate),
      (const Icon(Icons.book), AppLocalizations.of(context)!.wordBook),
      (
        const Icon(Icons.auto_stories),
        AppLocalizations.of(context)!.readingMode,
      ),
      (const Icon(Icons.settings), AppLocalizations.of(context)!.settings),
    ];
  }

  /// The extended rail defaults to a fixed 256px, which leaves a large empty
  /// gap next to short labels (e.g. two-character Chinese). Size it from the
  /// longest translated label instead, keeping the old width as the cap so
  /// longer locales are no worse than before.
  double _railExtendedWidth(BuildContext context) {
    const double iconWidth = 24;
    const double gap = 12;
    const double horizontalPadding = 16;
    const double slack = 16;
    final textTheme = Theme.of(context).textTheme;
    final direction = Directionality.of(context);
    var labelWidth = 0.0;
    for (final destination in buildCommonDestinations()) {
      final painter = TextPainter(
        text: TextSpan(text: destination.$2, style: textTheme.labelMedium),
        textDirection: direction,
        maxLines: 1,
      )..layout();
      if (painter.width > labelWidth) {
        labelWidth = painter.width;
      }
    }
    final ideal = iconWidth + gap + horizontalPadding + labelWidth + slack;
    return ideal.clamp(200.0, 256.0).toDouble();
  }

  /// The navigation bar does not limit the number of lines of a label, so a
  /// long translation grows the bar past the bottom of the screen and the
  /// destinations disappear. A label that does not fit into a destination is
  /// therefore left out and shown in a tooltip on the icon instead.
  NavigationDestination _destination(
    BuildContext context,
    (Icon, String) item,
  ) {
    final (icon, label) = item;
    if (_labelFits(context, label)) {
      return NavigationDestination(icon: icon, label: label);
    }
    return NavigationDestination(
      icon: icon,
      // The label is rendered as a plain text without a line limit, so an
      // empty one keeps the bar at its normal height. The wording stays
      // reachable through the tooltip.
      label: "",
      tooltip: label,
    );
  }

  bool _labelFits(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: Theme.of(context).textTheme.labelMedium,
      ),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    // A destination is one share of the screen, so the room a label has comes
    // from the number of destinations rather than a fixed number: adding
    // reading mode made the old 70px constant wrong for both four and five.
    final destinations = buildCommonDestinations().length;
    final available =
        MediaQuery.sizeOf(context).width / destinations -
        16; // icon and padding inside a destination
    return painter.width <= available.clamp(40.0, 96.0);
  }

  @override
  void initState() {
    super.initState();

    ref.read(homeModelProvider).homeTabActive.value = _currentIndex == 0;
    MainPage.setScreenIndex = (int index) {
      setState(() {
        _currentIndex = index;
        if (index == _readingTabIndex) _readingTabMounted = true;
      });
    };

    MainPage.openReading = ({int? dictId, String? word}) {
      setState(() {
        _readingDictId = dictId;
        _readingWord = word;
        _readingRequestId++;
        _readingTabMounted = true;
        _currentIndex = _readingTabIndex;
      });
    };

    openTranslateWithText = (String text) {
      // Closing the entry's context menu (native on Android, popup on desktop)
      // hands focus back to its search box; suppress the suggestion view so it
      // does not cover the translate tab we are switching to.
      suppressSearchSuggestionAutoOpen = true;
      // On small screens a lookup pushes /word/:word above the shell; changing
      // the Home tab index alone leaves that covering route visible. Return to
      // the shell first (as the notification handler does), then select the
      // translate tab once the Home widget is back on screen.
      final wasOnShell = router.state.matchedLocation == "/";
      if (!wasOnShell) router.go("/");
      MainPage.pendingTranslateText.value = text;
      if (wasOnShell) {
        _selectDestination(1);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) MainPage.setScreenIndex(1);
        });
      }
    };

    if (Platform.isAndroid) {
      unawaited(
        HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetClick),
      );
      _widgetClickSubscription = HomeWidget.widgetClicked.listen(
        _handleWidgetClick,
      );
    }
  }

  @override
  void dispose() {
    openTranslateWithText = null;
    MainPage.pendingTranslateText.value = null;
    unawaited(_widgetClickSubscription?.cancel());
    super.dispose();
  }
}
