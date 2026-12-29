import "dart:async";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/open_records.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/dictionary_lookup.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/entry_appbar_actions.dart";
import "package:ciyue/ui/core/word_display/word_display.dart";
import "package:ciyue/ui/pages/main/home/app_bar.dart" show GroupSelectorButton;
import "package:ciyue/ui/pages/main/main.dart";
import "package:ciyue/viewModels/home.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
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
  ) => _FakeInAppWebViewWidget(params);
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

  const dictId = 10;

  late List<DictGroupData> originalGroups;
  late int originalGroupId;

  setUp(() {
    originalGroups = dictManager.groups;
    originalGroupId = dictManager.groupId;
    dictManager.dicts[dictId] = Mdict(path: "unused_$dictId")
      ..id = dictId
      ..title = "dict $dictId"
      ..port = 1;
    settings.dictionarySwitchStyle = DictionarySwitchStyle.tag;
    settings.aiExplainWord = false;
    settings.eInkMode = false;
    settings.showReadFromHereButton = true;
    settings.showSidebarIcon = false;
    settings.entryDirection = EntryDirection.auto;
  });

  tearDown(() {
    dictManager.dicts.remove(dictId);
    dictManager.groups = originalGroups;
    dictManager.groupId = originalGroupId;
    MainPage.openReading = ({int? dictId, String? word}) {};
  });

  void usePhoneSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget buildEntryApp({
    required GoRouter router,
    Locale locale = const Locale("en"),
  }) {
    return ProviderScope(
      overrides: [
        homeModelProvider.overrideWith((ref) => HomeModel()),
        validDictIdsProvider.overrideWith((ref, word) async {
          await ref.watch(dictionaryLookupProvider(word).future);
          return const [dictId];
        }),
        dictionaryLookupProvider.overrideWith(
          (ref, word) async => const DictionaryLookupResult(
            entriesByDictionary: {
              dictId: [DictionaryEntryData(headword: "Apple", content: "")],
            },
          ),
        ),
        wordContentProvider.overrideWith(
          (ref, params) async => "<div>content</div>",
        ),
        openRecordsRepositoryProvider.overrideWithValue(
          _FakeOpenRecordsRepository(),
        ),
      ],
      child: MaterialApp.router(
        locale: locale,
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }

  testWidgets("narrow tab entry moves shared actions into overflow", (
    tester,
  ) async {
    usePhoneSurface(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale("en"));
    int? openedDictId;
    String? openedWord;
    MainPage.openReading = ({int? dictId, String? word}) {
      openedDictId = dictId;
      openedWord = word;
    };

    final router = GoRouter(
      initialLocation: "/",
      routes: [
        GoRoute(
          path: "/",
          builder: (context, state) => const Scaffold(body: Text("home")),
        ),
        GoRoute(
          path: "/word/:word",
          builder: (context, state) =>
              WordDisplay(word: state.pathParameters["word"]!),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildEntryApp(router: router));
    await tester.pump();
    unawaited(router.push("/word/apple"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byIcon(Icons.format_textdirection_r_to_l), findsNothing);
    expect(find.byIcon(Icons.auto_stories_outlined), findsNothing);
    expect(find.byIcon(Icons.chat_bubble_outline), findsNothing);
    expect(find.byIcon(Icons.copy), findsNothing);
    expect(find.byKey(EntryOverflowButton.buttonKey), findsOneWidget);

    await tester.tap(find.byKey(EntryOverflowButton.buttonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(l10n.readFromHere), findsOneWidget);
    expect(find.text(l10n.askAboutWord("apple")), findsOneWidget);
    expect(find.text(l10n.copy), findsOneWidget);
    expect(find.text(l10n.entryDirectionMenu), findsOneWidget);
    expect(find.text(l10n.entryDirectionAuto), findsOneWidget);
    expect(find.text(l10n.entryDirectionRtl), findsOneWidget);
    expect(find.text(l10n.entryDirectionLtr), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);

    await tester.tap(find.text(l10n.entryDirectionRtl));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(settings.entryDirection, EntryDirection.rtl);

    await tester.tap(find.byKey(EntryOverflowButton.buttonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);

    await tester.tap(find.text(l10n.readFromHere));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(openedDictId, dictId);
    expect(openedWord, "Apple");
    expect(find.text("home"), findsOneWidget);
  });

  testWidgets("narrow expansion entry overflows actions and keeps panel read", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.dictionarySwitchStyle = DictionarySwitchStyle.expansion;
    final l10n = await AppLocalizations.delegate.load(const Locale("en"));

    final router = GoRouter(
      initialLocation: "/word/apple",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) =>
              WordDisplay(word: state.pathParameters["word"]!),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildEntryApp(router: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(Icons.format_textdirection_r_to_l), findsNothing);
    expect(find.byIcon(Icons.chat_bubble_outline), findsNothing);
    expect(find.byIcon(Icons.copy), findsNothing);
    expect(find.byIcon(Icons.auto_stories_outlined), findsOneWidget);
    expect(find.byKey(EntryOverflowButton.buttonKey), findsOneWidget);

    await tester.tap(find.byKey(EntryOverflowButton.buttonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(l10n.readFromHere), findsNothing);
    expect(find.text(l10n.askAboutWord("apple")), findsOneWidget);
    expect(find.text(l10n.copy), findsOneWidget);
    expect(find.text(l10n.entryDirectionAuto), findsOneWidget);
  });

  testWidgets("narrow group selector sits before the back button", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.showSidebarIcon = true;
    dictManager.groups = const [
      DictGroupData(
        dictIds: "$dictId",
        hunspellIds: "",
        id: 1,
        name: "English",
        order: 0,
      ),
    ];

    final router = GoRouter(
      initialLocation: "/word/apple",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) =>
              WordDisplay(word: state.pathParameters["word"]!),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildEntryApp(router: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final group = find.byType(GroupSelectorButton);
    final back = find.byType(BackButton);
    expect(group, findsOneWidget);
    expect(back, findsOneWidget);
    expect(
      tester.getRect(group).center.dx,
      lessThan(tester.getRect(back).center.dx),
    );
    expect(
      tester.widget<AppBar>(find.byType(AppBar).first).leadingWidth,
      entryLeadingWithGroupWidth,
    );
  });

  testWidgets(
    "RTL keeps the group on the leading edge before the back button",
    (tester) async {
      usePhoneSurface(tester);
      settings.showSidebarIcon = true;
      dictManager.groups = const [
        DictGroupData(
          dictIds: "$dictId",
          hunspellIds: "",
          id: 1,
          name: "English",
          order: 0,
        ),
      ];

      final router = GoRouter(
        initialLocation: "/word/apple",
        routes: [
          GoRoute(
            path: "/word/:word",
            builder: (context, state) =>
                WordDisplay(word: state.pathParameters["word"]!),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        buildEntryApp(router: router, locale: const Locale("fa")),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final group = find.byType(GroupSelectorButton);
      final back = find.byType(BackButton);
      expect(group, findsOneWidget);
      expect(back, findsOneWidget);
      expect(
        tester.getRect(group).center.dx,
        greaterThan(tester.getRect(back).center.dx),
      );
    },
  );

  testWidgets("hiding the sidebar icon leaves only the back button leading", (
    tester,
  ) async {
    usePhoneSurface(tester);
    dictManager.groups = const [
      DictGroupData(
        dictIds: "$dictId",
        hunspellIds: "",
        id: 1,
        name: "English",
        order: 0,
      ),
    ];

    final router = GoRouter(
      initialLocation: "/word/apple",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) =>
              WordDisplay(word: state.pathParameters["word"]!),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildEntryApp(router: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(GroupSelectorButton), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
  });

  for (final style in [
    DictionarySwitchStyle.tag,
    DictionarySwitchStyle.expansion,
  ]) {
    testWidgets(
      "${style.name} empty groups do not reserve the group leading slot",
      (tester) async {
        usePhoneSurface(tester);
        settings.showSidebarIcon = true;
        settings.dictionarySwitchStyle = style;
        dictManager.groups = const [];

        final router = GoRouter(
          initialLocation: "/word/apple",
          routes: [
            GoRoute(
              path: "/word/:word",
              builder: (context, state) =>
                  WordDisplay(word: state.pathParameters["word"]!),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(buildEntryApp(router: router));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(GroupSelectorButton), findsNothing);
        expect(
          style == DictionarySwitchStyle.expansion
              ? find.byIcon(Icons.arrow_back)
              : find.byType(BackButton),
          findsOneWidget,
        );
        expect(
          tester.widget<AppBar>(find.byType(AppBar).first).leadingWidth,
          isNot(entryLeadingWithGroupWidth),
        );
      },
    );
  }

  testWidgets("wide entry keeps shared actions flat without overflow", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: "/word/apple",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) =>
              WordDisplay(word: state.pathParameters["word"]!),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildEntryApp(router: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(EntryOverflowButton.buttonKey), findsNothing);
    expect(find.byIcon(Icons.format_textdirection_r_to_l), findsOneWidget);
    expect(find.byIcon(Icons.auto_stories_outlined), findsOneWidget);
    expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    expect(find.byIcon(Icons.copy), findsOneWidget);
  });
}
