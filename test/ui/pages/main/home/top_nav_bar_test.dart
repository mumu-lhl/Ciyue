import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/localization_delegates.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/main/home/app_bar.dart";
import "package:ciyue/ui/pages/main/home/body.dart";
import "package:ciyue/ui/pages/main/home/search.dart";
import "package:ciyue/ui/pages/main/home/more_button.dart";
import "package:ciyue/ui/pages/main/home_top_nav_bar.dart";
import "package:ciyue/ui/pages/main/main.dart";
import "package:ciyue/utils.dart";
import "package:ciyue/viewModels/dictionary.dart";
import "package:ciyue/viewModels/home.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

class _TestHistoryModel extends HistoryModel {
  @override
  Future<void> loadHistory() async {}
}

class _TestDictManagerModel extends DictManagerModel {
  void refresh() => notifyListeners();
}

const _destinations = <(Icon, String)>[
  (Icon(Icons.home), "Home"),
  (Icon(Icons.translate), "Translate"),
  (Icon(Icons.book), "Word Book"),
  (Icon(Icons.settings), "Settings"),
];

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
  });

  Future<void> setSurface(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group("useDesktopLayout", () {
    Future<bool> measure(WidgetTester tester, Size size) async {
      await setSurface(tester, size);
      var result = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              result = useDesktopLayout(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets("wide landscape windows opt in", (tester) async {
      expect(await measure(tester, const Size(1280, 800)), isTrue);
    });

    testWidgets("portrait tablets keep the compact layout", (tester) async {
      expect(await measure(tester, const Size(800, 1280)), isFalse);
    });

    testWidgets("phones keep the compact layout", (tester) async {
      expect(await measure(tester, const Size(390, 844)), isFalse);
    });

    testWidgets("landscape phones still use the existing split view", (
      tester,
    ) async {
      // Same rule HomeBody had before this change: a landscape phone is wide
      // enough for the split view, but must not get the top navigation row.
      expect(await measure(tester, const Size(844, 390)), isTrue);
    });
  });

  group("useTopNavBar", () {
    Future<bool> measure(WidgetTester tester, Size size) async {
      await setSurface(tester, size);
      var result = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              result = useTopNavBar(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets("wide landscape windows opt in", (tester) async {
      expect(await measure(tester, const Size(1280, 800)), isTrue);
    });

    testWidgets("the screenshot-sized window opts in", (tester) async {
      expect(await measure(tester, const Size(1080, 590)), isTrue);
    });

    testWidgets("the default desktop window keeps the rail", (tester) async {
      expect(await measure(tester, const Size(800, 600)), isFalse);
    });

    testWidgets("landscape phones keep the rail", (tester) async {
      expect(await measure(tester, const Size(844, 390)), isFalse);
    });

    testWidgets("portrait tablets keep the bottom navigation bar", (
      tester,
    ) async {
      expect(await measure(tester, const Size(800, 1280)), isFalse);
    });
  });

  group("HomeTopNavBar", () {
    Future<void> pumpBar(
      WidgetTester tester, {
      required Size size,
      required ValueChanged<int> onSelected,
    }) async {
      await setSurface(tester, size);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale("en"),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: HomeTopNavBar(
              currentIndex: 0,
              destinations: _destinations,
              onDestinationSelected: onSelected,
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets("shows four destinations and one global chat entry", (
      tester,
    ) async {
      final selected = <int>[];
      await pumpBar(
        tester,
        size: const Size(1280, 800),
        onSelected: selected.add,
      );

      expect(find.text("Translate"), findsOneWidget);
      expect(find.text("Settings"), findsOneWidget);
      expect(find.byTooltip("AI Chat"), findsOneWidget);

      await tester.tap(find.text("Translate"));
      await tester.pumpAndSettle();
      expect(selected, [1]);
    });

    testWidgets("narrow large-screen windows fall back to icon-only entries", (
      tester,
    ) async {
      await pumpBar(tester, size: const Size(700, 600), onSelected: (_) {});
      expect(find.text("Translate"), findsNothing);
      expect(find.byTooltip("Translate"), findsOneWidget);
    });

    testWidgets("keeps the navigation row below the system status bar", (
      tester,
    ) async {
      const topPadding = 48.0;
      tester.view.padding = const FakeViewPadding(top: topPadding);
      addTearDown(tester.view.resetPadding);

      await pumpBar(tester, size: const Size(1280, 800), onSelected: (_) {});

      expect(
        tester.getTopLeft(find.byTooltip("AI Chat")).dy,
        greaterThanOrEqualTo(topPadding),
      );
      expect(
        tester.getSize(find.byType(HomeTopNavBar)).height,
        kToolbarHeight + topPadding,
      );
    });
  });

  group("navigation style toggle", () {
    testWidgets("top bar button asks for the side navigation", (tester) async {
      await setSurface(tester, const Size(1280, 800));
      var toggled = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale("en"),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: HomeTopNavBar(
              currentIndex: 0,
              destinations: _destinations,
              onDestinationSelected: (_) {},
              onToggleNavStyle: () => toggled++,
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip("Switch to side navigation"), findsOneWidget);
      await tester.tap(find.byTooltip("Switch to side navigation"));
      await tester.pumpAndSettle();
      expect(toggled, 1);
    });
  });

  group("extended navigation rail width", () {
    Future<NavigationRail> pumpRail(WidgetTester tester, Locale locale) async {
      // 800x500: landscape enough to extend the rail, but below the 900px
      // threshold that replaces it with the top navigation row.
      await setSurface(tester, const Size(800, 500));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            historyModelProvider.overrideWith((ref) => _TestHistoryModel()),
            dictManagerModelProvider.overrideWith((ref) => DictManagerModel()),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
              const FallbackMaterialLocalizationsDelegate(),
              const FallbackCupertinoLocalizationsDelegate(),
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Home(),
          ),
        ),
      );
      // Home keeps polling widgets alive, so pumpAndSettle never settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      return tester.widget<NavigationRail>(find.byType(NavigationRail));
    }

    testWidgets("short labels shrink the rail below the old 256px default", (
      tester,
    ) async {
      final rail = await pumpRail(tester, const Locale("zh"));
      expect(rail.minExtendedWidth, lessThan(256));
      expect(rail.minExtendedWidth, greaterThanOrEqualTo(200));
    });

    testWidgets("long labels stay within the old fixed width", (tester) async {
      final rail = await pumpRail(tester, const Locale("de"));
      expect(rail.minExtendedWidth, lessThanOrEqualTo(256));
      expect(rail.minExtendedWidth, greaterThanOrEqualTo(200));
    });
  });

  group("chat tooltips", () {
    testWidgets("global and word-scoped chat have different wordings", (
      tester,
    ) async {
      late AppLocalizations l10n;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale("en"),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(l10n.aiChat, "AI Chat");
      expect(l10n.askAboutWord("spiel"), 'Ask AI about "spiel"');
      expect(l10n.aiChat, isNot(l10n.askAboutWord("spiel")));
    });
  });

  group("HomeAppBar outside the top navigation layout", () {
    const groups = [
      DictGroupData(
        dictIds: "",
        hunspellIds: "",
        id: 1,
        name: "Default",
        order: 0,
      ),
      DictGroupData(
        dictIds: "",
        hunspellIds: "",
        id: 2,
        name: "English",
        order: 1,
      ),
      DictGroupData(
        dictIds: "",
        hunspellIds: "",
        id: 3,
        name: "German",
        order: 2,
      ),
    ];
    late List<DictGroupData> originalGroups;
    late int originalGroupId;
    late bool originalShowGroupName;

    setUp(() {
      originalGroups = dictManager.groups;
      originalGroupId = dictManager.groupId;
      originalShowGroupName = settings.showGroupNameInAppBar;
    });

    tearDown(() {
      dictManager.groups = originalGroups;
      dictManager.groupId = originalGroupId;
      settings.showGroupNameInAppBar = originalShowGroupName;
    });

    Future<_TestDictManagerModel> pumpAppBar(
      WidgetTester tester,
      Size size, {
      Locale locale = const Locale("en"),
    }) async {
      final dictManagerModel = _TestDictManagerModel();
      await setSurface(tester, size);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            historyModelProvider.overrideWith((ref) => _TestHistoryModel()),
            dictManagerModelProvider.overrideWith((ref) => dictManagerModel),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
              const FallbackMaterialLocalizationsDelegate(),
              const FallbackWidgetsLocalizationsDelegate(),
              const FallbackCupertinoLocalizationsDelegate(),
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(appBar: HomeAppBar()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return dictManagerModel;
    }

    testWidgets("split view leaves group and more to the word tab bar", (
      tester,
    ) async {
      await pumpAppBar(tester, const Size(800, 600));
      expect(find.byType(GroupSelectorButton), findsNothing);
      expect(find.byType(MoreButton), findsNothing);
      expect(find.byTooltip("AI Chat"), findsOneWidget);
    });

    testWidgets("compact layout keeps its group and more buttons", (
      tester,
    ) async {
      await pumpAppBar(tester, const Size(800, 1280));
      expect(find.byType(GroupSelectorButton), findsOneWidget);
      expect(find.byType(MoreButton), findsOneWidget);
    });

    testWidgets("large portrait tablet still shows the home search bar", (
      tester,
    ) async {
      // A portrait tablet is wide enough to count as a large screen but keeps
      // the compact layout (useDesktopLayout also requires landscape). Its
      // search box must live in the app bar, not the split view.
      await pumpAppBar(tester, const Size(800, 1280));
      expect(find.byType(HomeSearchBar), findsOneWidget);
    });

    testWidgets("compact layout shows the current group name", (tester) async {
      dictManager.groups = groups;
      dictManager.groupId = 2;
      await pumpAppBar(tester, const Size(390, 844));

      expect(find.text("English"), findsOneWidget);
      expect(find.byTooltip("Dictionary Groups: English"), findsOneWidget);
    });

    testWidgets("short group names do not reserve the full name width", (
      tester,
    ) async {
      dictManager.groups = const [
        DictGroupData(
          dictIds: "",
          hunspellIds: "",
          id: 1,
          name: "EN",
          order: 0,
        ),
      ];
      dictManager.groupId = 1;
      await pumpAppBar(tester, const Size(390, 844));

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.leadingWidth, isNotNull);
      expect(appBar.leadingWidth!, lessThan(100));
    });

    testWidgets("the default group name is localized", (tester) async {
      dictManager.groups = groups;
      dictManager.groupId = 1;
      await pumpAppBar(
        tester,
        const Size(390, 844),
        locale: const Locale("zh"),
      );

      expect(find.text("默认"), findsOneWidget);
    });

    testWidgets("the setting hides the group name", (tester) async {
      dictManager.groups = groups;
      dictManager.groupId = 2;
      settings.showGroupNameInAppBar = false;
      await pumpAppBar(tester, const Size(390, 844));

      expect(find.text("English"), findsNothing);
      expect(find.byIcon(Icons.collections_bookmark_outlined), findsOneWidget);
    });

    testWidgets("the name follows a group switch", (tester) async {
      dictManager.groups = groups;
      dictManager.groupId = 2;
      final dictManagerModel = await pumpAppBar(tester, const Size(390, 844));
      expect(find.text("English"), findsOneWidget);

      dictManager.groupId = 3;
      dictManagerModel.refresh();
      await tester.pump();

      expect(find.text("German"), findsOneWidget);
      expect(find.text("English"), findsNothing);
    });

    testWidgets("long names stay inside a narrow app bar", (tester) async {
      const longName = "A very long dictionary group name that cannot fit";
      dictManager.groups = const [
        DictGroupData(
          dictIds: "",
          hunspellIds: "",
          id: 1,
          name: longName,
          order: 0,
        ),
      ];
      dictManager.groupId = 1;
      await pumpAppBar(tester, const Size(390, 844));

      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text(longName));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets("tiny screens keep the search bar usable", (tester) async {
      dictManager.groups = groups;
      dictManager.groupId = 2;
      await pumpAppBar(tester, const Size(320, 640));

      expect(tester.takeException(), isNull);
      expect(find.text("English"), findsNothing);
      expect(find.byIcon(Icons.collections_bookmark_outlined), findsOneWidget);
    });

    testWidgets("wide layouts do not gain a group name", (tester) async {
      dictManager.groups = groups;
      dictManager.groupId = 2;
      await pumpAppBar(tester, const Size(800, 600));

      expect(find.text("English"), findsNothing);
    });
  });

  group("split view tab bar", () {
    Future<void> pumpHomeBody(WidgetTester tester) async {
      await setSurface(tester, const Size(1280, 800));
      final homeModel = HomeModel();
      addTearDown(homeModel.searchController.dispose);
      addTearDown(homeModel.searchBarFocusNode.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeModelProvider.overrideWith((ref) => homeModel),
            historyModelProvider.overrideWith((ref) => _TestHistoryModel()),
            dictManagerModelProvider.overrideWith((ref) => DictManagerModel()),
          ],
          child: MaterialApp(
            locale: const Locale("en"),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: HomeBody()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets("stays without tabs and hosts the home-wide controls", (
      tester,
    ) async {
      await pumpHomeBody(tester);
      expect(find.byTooltip("New Tab (Ctrl+T)"), findsOneWidget);
      expect(find.byType(GroupSelectorButton), findsOneWidget);
      expect(find.byType(MoreButton), findsOneWidget);
    });
  });
}
