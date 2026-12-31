import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/open_records.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/dictionary_lookup.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/entry_actions.dart";
import "package:ciyue/ui/core/word_display/entry_floating_actions.dart";
import "package:ciyue/ui/core/word_display/mobile_word_browser.dart";
import "package:ciyue/ui/core/word_display/paging_buttons.dart";
import "package:ciyue/viewModels/home.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

class _FakeOpenRecordsRepository implements OpenRecordsRepository {
  @override
  Future<void> add(String word) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeInAppWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    return _FakeInAppWebViewWidget(params);
  }
}

class _FakeInAppWebViewWidget extends PlatformInAppWebViewWidget {
  // ignore: use_super_parameters
  _FakeInAppWebViewWidget(PlatformInAppWebViewWidgetCreationParams params)
    : super.implementation(params);

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) {
    throw UnimplementedError();
  }

  @override
  void dispose() {}
}

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
    InAppWebViewPlatform.instance = _FakeInAppWebViewPlatform();
  });

  const dictIds = [10];

  setUp(() async {
    for (final id in dictIds) {
      dictManager.dicts[id] = Mdict(path: "unused_$id")
        ..id = id
        ..title = "dict $id"
        ..port = 1;
    }
    settings.dictionarySwitchStyle = DictionarySwitchStyle.tag;
    settings.aiExplainWord = false;
    settings.eInkMode = false;
    settings.screenPaging = false;
    settings.mobileToolbarPreset = MobileToolbarPreset.bottomSingle;
    settings.showMobileTabControls = true;
    settings.entrySecondaryActionsPlacement =
        EntrySecondaryActionsPlacement.floating;
    await prefs.remove(entryFloatingStarPositionKey);
    entryAIActionsVisible.value = false;
  });

  tearDown(() {
    for (final id in dictIds) {
      dictManager.dicts.remove(id);
    }
    settings.eInkMode = false;
    settings.screenPaging = false;
    settings.entrySecondaryActionsPlacement =
        EntrySecondaryActionsPlacement.floating;
  });

  Widget buildTestWidget({
    required HomeModel homeModel,
    String initialWord = "apple",
  }) {
    final router = GoRouter(
      initialLocation: "/word/$initialWord",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) {
            final word = state.pathParameters["word"]!;
            return MobileWordBrowser(initialWord: word);
          },
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        homeModelProvider.overrideWith((ref) => homeModel),
        validDictIdsProvider.overrideWith((ref, word) async => dictIds),
        dictionaryLookupProvider.overrideWith(
          (ref, word) async =>
              const DictionaryLookupResult(entriesByDictionary: {}),
        ),
        wordContentProvider.overrideWith(
          (ref, params) async => "<div>content</div>",
        ),
        openRecordsRepositoryProvider.overrideWithValue(
          _FakeOpenRecordsRepository(),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }

  /// Use a phone-sized surface: in production the router only shows
  /// MobileWordBrowser below 600dp, while the default 800x600 test surface
  /// would additionally render the desktop AppBar back/forward buttons.
  void usePhoneSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    "renders Chrome bottom bar with back, forward, new tab, tabs badge",
    (tester) async {
      usePhoneSurface(tester);
      final homeModel = HomeModel();
      await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(MobileWordBottomBar), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
      expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);

      final backButton = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.arrow_back_rounded),
      );
      final forwardButton = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.arrow_forward_rounded),
      );
      expect(backButton.onPressed, isNull);
      expect(forwardButton.onPressed, isNull);

      expect(find.text("1"), findsOneWidget);
    },
  );

  testWidgets("hiding tab controls removes the new-tab and tab-count buttons", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.showMobileTabControls = false;

    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.add_rounded),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.text("1"),
      ),
      findsNothing,
    );
    // Navigation itself is untouched: back/forward stay in the bar.
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.arrow_back_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.arrow_forward_rounded),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets("hiding tab controls keeps the double-row bar balanced", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.mobileToolbarPreset = MobileToolbarPreset.bottomDouble;
    settings.showMobileTabControls = false;

    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.descendant(
        of: find.byKey(const ValueKey("bottomDoubleTopRow")),
        matching: find.byIcon(Icons.add_rounded),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey("bottomDoubleTopRow")),
        matching: find.byIcon(Icons.more_vert_rounded),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Row>(find.byKey(const ValueKey("bottomDoubleBottomRow")))
          .children
          .length,
      3,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    "hidden tab controls keep a tab overview entry in the overflow menu",
    (tester) async {
      usePhoneSurface(tester);
      settings.showMobileTabControls = false;

      final homeModel = HomeModel();
      homeModel.openWordInNewTab("apple");
      homeModel.openWordInNewTab("banana");

      await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text("Tabs"), findsOneWidget);
      await tester.tap(find.text("Tabs"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(MobileTabOverview), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "tab overview entry stays out of the menu with visible controls or one tab",
    (tester) async {
      usePhoneSurface(tester);
      final homeModel = HomeModel();
      await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Visible controls already offer the tab count button.
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("Tabs"), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Hidden controls with a single tab have nothing to switch between.
      await settings.setShowMobileTabControls(false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("Tabs"), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("screen paging adds the two paging buttons without overflowing", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.screenPaging = true;

    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(PagingButton), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets("e-ink mode alone keeps the paging buttons out", (tester) async {
    usePhoneSurface(tester);
    settings.eInkMode = true;
    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(PagingButton), findsNothing);
    expect(
      find.widgetWithIcon(IconButton, Icons.arrow_back_rounded),
      findsOneWidget,
    );
  });

  testWidgets("navigating in current tab enables back and forward", (
    tester,
  ) async {
    usePhoneSurface(tester);
    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    homeModel.navigateInCurrentTab("banana");
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final backButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.arrow_back_rounded),
    );
    expect(backButton.onPressed, isNotNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.arrow_back_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(homeModel.selectedWord, "apple");

    final forwardButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.arrow_forward_rounded),
    );
    expect(forwardButton.onPressed, isNotNull);

    await tester.tap(
      find.widgetWithIcon(IconButton, Icons.arrow_forward_rounded),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(homeModel.selectedWord, "banana");
  });

  testWidgets("tapping tab switcher toggles Tab Overview and shows open tabs", (
    tester,
  ) async {
    usePhoneSurface(tester);
    final homeModel = HomeModel();
    homeModel.openWordInNewTab("apple");
    homeModel.openWordInNewTab("banana");

    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MobileTabOverview), findsNothing);

    homeModel.toggleTabOverview();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MobileTabOverview), findsOneWidget);
    expect(find.text("apple"), findsOneWidget);
    expect(find.text("banana"), findsOneWidget);

    await tester.tap(find.text("apple"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MobileTabOverview), findsNothing);
    expect(homeModel.selectedWord, "apple");
  });

  testWidgets("tapping add button opens MobileNewTabPage and loads word", (
    tester,
  ) async {
    usePhoneSurface(tester);
    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MobileNewTabPage), findsNothing);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.add_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MobileNewTabPage), findsOneWidget);
    expect(homeModel.tabs.length, 2);

    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MobileNewTabPage), findsNothing);
    expect(homeModel.tabs.length, 1);
    expect(homeModel.selectedWord, "apple");
  });

  testWidgets(
    "submitting search on MobileNewTabPage transitions to WordDisplay without error",
    (tester) async {
      usePhoneSurface(tester);
      final homeModel = HomeModel();
      await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      homeModel.newTab();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(MobileNewTabPage), findsOneWidget);

      await tester.enterText(find.byType(SearchBar), "cherry");
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(MobileNewTabPage), findsNothing);
      expect(homeModel.selectedWord, "cherry");
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "exiting MobileWordBrowser closes all tabs so next word lookup starts fresh",
    (tester) async {
      usePhoneSurface(tester);
      final homeModel = HomeModel();
      late BuildContext rootContext;
      final router = GoRouter(
        initialLocation: "/",
        routes: [
          GoRoute(
            path: "/",
            builder: (context, state) {
              rootContext = context;
              return const Scaffold(body: Text("Home"));
            },
          ),
          GoRoute(
            path: "/word/:word",
            builder: (context, state) {
              final word = state.pathParameters["word"]!;
              return MobileWordBrowser(initialWord: word);
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeModelProvider.overrideWith((ref) => homeModel),
            validDictIdsProvider.overrideWith((ref, word) async => dictIds),
            dictionaryLookupProvider.overrideWith(
              (ref, word) async =>
                  const DictionaryLookupResult(entriesByDictionary: {}),
            ),
            wordContentProvider.overrideWith(
              (ref, params) async => "<div>content</div>",
            ),
            openRecordsRepositoryProvider.overrideWithValue(
              _FakeOpenRecordsRepository(),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      unawaited(rootContext.push("/word/apple"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(homeModel.tabs, ["apple"]);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(homeModel.tabs, isEmpty);
      expect(find.text("Home"), findsOneWidget);
    },
  );

  testWidgets("bookmark floats while pronunciation stays in the bottom bar", (
    tester,
  ) async {
    usePhoneSurface(tester);
    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(EntryFloatingActionsOverlay), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.byIcon(Icons.star_outline),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.star_outline),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.volume_up),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets("more menu placement puts the bookmark in the bottom bar menu", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.entrySecondaryActionsPlacement =
        EntrySecondaryActionsPlacement.overflow;

    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(EntryFloatingActionsOverlay), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.volume_up),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.star_outline),
      ),
      findsNothing,
    );

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text("Add to wordbook"), findsOneWidget);
    expect(find.byIcon(Icons.star_outline), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("bottom double preset stacks the actions into two rows", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.mobileToolbarPreset = MobileToolbarPreset.bottomDouble;

    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(
      tester.getSize(find.byType(MobileWordBottomBar)).height,
      greaterThanOrEqualTo(96),
    );
    expect(
      find.descendant(
        of: find.byType(MobileWordBottomBar),
        matching: find.byIcon(Icons.star_outline),
      ),
      findsNothing,
    );
    // Balanced 3 + 3 split: [+ N ⋮] above, [← → 🔊] below.
    expect(
      tester
          .widget<Row>(find.byKey(const ValueKey("bottomDoubleTopRow")))
          .children
          .length,
      3,
    );
    expect(
      tester
          .widget<Row>(find.byKey(const ValueKey("bottomDoubleBottomRow")))
          .children
          .length,
      3,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey("bottomDoubleTopRow")),
        matching: find.byIcon(Icons.more_vert_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey("bottomDoubleBottomRow")),
        matching: find.byIcon(Icons.arrow_back_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey("bottomDoubleBottomRow")),
        matching: find.byIcon(Icons.volume_up),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets("bottom double with paging puts one paging button per row", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.mobileToolbarPreset = MobileToolbarPreset.bottomDouble;
    settings.screenPaging = true;

    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      tester
          .widget<Row>(find.byKey(const ValueKey("bottomDoubleTopRow")))
          .children
          .length,
      4,
    );
    expect(
      tester
          .widget<Row>(find.byKey(const ValueKey("bottomDoubleBottomRow")))
          .children
          .length,
      4,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey("bottomDoubleTopRow")),
        matching: find.byType(PagingButton),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey("bottomDoubleBottomRow")),
        matching: find.byType(PagingButton),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    "screen paging keeps pronunciation alongside the paging buttons",
    (tester) async {
      usePhoneSurface(tester);
      settings.screenPaging = true;

      final homeModel = HomeModel();
      await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byType(PagingButton), findsNWidgets(2));
      expect(find.byIcon(Icons.volume_up), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(MobileWordBottomBar),
          matching: find.byIcon(Icons.star_outline),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("the bar overflow offers AI actions while the AI tab is active", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.mobileToolbarPreset = MobileToolbarPreset.bottomSingle;

    final homeModel = HomeModel();
    await tester.pumpWidget(buildTestWidget(homeModel: homeModel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // The entry publishes this asynchronously; set it directly for the menu.
    entryAIActionsVisible.value = true;
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
