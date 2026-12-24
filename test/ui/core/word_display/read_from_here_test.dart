import "dart:async";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/open_records.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/dictionary_lookup.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/word_display.dart";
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

  setUp(() {
    dictManager.dicts[dictId] = Mdict(path: "unused_$dictId")
      ..id = dictId
      ..title = "dict $dictId"
      ..port = 1;
    settings.dictionarySwitchStyle = DictionarySwitchStyle.tag;
    settings.aiExplainWord = false;
    settings.showReadFromHereButton = true;
    settings.showSidebarIcon = false;
  });

  tearDown(() {
    dictManager.dicts.remove(dictId);
    MainPage.openReading = ({int? dictId, String? word}) {};
    activeEntryDictId = null;
  });

  testWidgets("read from here ignores another display's active dictionary", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const secondDictId = 20;
    dictManager.dicts[secondDictId] = Mdict(path: "unused_$secondDictId")
      ..id = secondDictId
      ..title = "dict $secondDictId"
      ..port = 1;
    addTearDown(() => dictManager.dicts.remove(secondDictId));
    settings.dictionarySwitchStyle = DictionarySwitchStyle.tag;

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
          builder: (context, state) => Scaffold(
            body: Column(
              children: [
                const Expanded(child: WordDisplay(word: "apple")),
                Expanded(
                  child: WordDisplay(
                    word: "apple",
                    onlyDictId: secondDictId,
                    customEntryActions: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeModelProvider.overrideWith((ref) => HomeModel()),
          validDictIdsProvider.overrideWith((ref, word) async {
            final lookup = await ref.watch(
              dictionaryLookupProvider(word).future,
            );
            return lookup.validDictionaryIds;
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
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // The second display (reading-mode style) built last and set the shared
    // active id; the lookup page's button must still use its own dictionary.
    expect(activeEntryDictId, secondDictId);
    await tester.tap(
      find.widgetWithIcon(IconButton, Icons.auto_stories_outlined),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(openedDictId, dictId);
    expect(openedWord, "Apple");
  });

  testWidgets("tab listener uses the current word's dictionary list", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const secondDictId = 20;
    const thirdDictId = 30;
    for (final id in [secondDictId, thirdDictId]) {
      dictManager.dicts[id] = Mdict(path: "unused_$id")
        ..id = id
        ..title = "dict $id"
        ..port = 1;
      addTearDown(() => dictManager.dicts.remove(id));
    }
    settings.dictionarySwitchStyle = DictionarySwitchStyle.tag;

    int? openedDictId;
    MainPage.openReading = ({int? dictId, String? word}) {
      openedDictId = dictId;
    };

    final router = GoRouter(
      initialLocation: "/word/one",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) => WordDisplay(
            word: state.pathParameters["word"]!,
            showBackButton: false,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeModelProvider.overrideWith((ref) => HomeModel()),
          validDictIdsProvider.overrideWith(
            (ref, word) async => word == "one"
                ? const [dictId, secondDictId]
                : const [dictId, thirdDictId],
          ),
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

    router.go("/word/two");
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text("dict $thirdDictId"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(
      find.widgetWithIcon(IconButton, Icons.auto_stories_outlined),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(openedDictId, thirdDictId);
  });

  for (final style in [
    DictionarySwitchStyle.tag,
    DictionarySwitchStyle.expansion,
  ]) {
    testWidgets(
      "read from here stays hidden while the next word's lookup is pending "
      "(${style.name})",
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        settings.dictionarySwitchStyle = style;
        final pending = Completer<List<int>>();

        final router = GoRouter(
          initialLocation: "/word/one",
          routes: [
            GoRoute(
              path: "/word/:word",
              builder: (context, state) => WordDisplay(
                word: state.pathParameters["word"]!,
                showBackButton: false,
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              homeModelProvider.overrideWith((ref) => HomeModel()),
              validDictIdsProvider.overrideWith((ref, word) {
                if (word == "one") return Future.value(const [dictId]);
                return pending.future;
              }),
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

        final readButton = find.widgetWithIcon(
          IconButton,
          Icons.auto_stories_outlined,
        );
        expect(readButton, findsOneWidget);

        router.go("/word/two");
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(readButton, findsNothing);

        pending.complete(const [dictId]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(readButton, findsOneWidget);
      },
    );
  }

  for (final style in [
    DictionarySwitchStyle.tag,
    DictionarySwitchStyle.expansion,
  ]) {
    testWidgets("read from here works in ${style.name} layout", (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      settings.dictionarySwitchStyle = style;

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
            builder: (context, state) => WordDisplay(
              word: state.pathParameters["word"]!,
              initialDictId: dictId,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeModelProvider.overrideWith((ref) => HomeModel()),
            validDictIdsProvider.overrideWith(
              (ref, word) async => const [dictId],
            ),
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
      unawaited(router.push("/word/apple"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final button = find.widgetWithIcon(
        IconButton,
        Icons.auto_stories_outlined,
      );
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(openedDictId, dictId);
      expect(openedWord, "apple");
      expect(find.text("home"), findsOneWidget);
    });
  }

  for (final style in [
    DictionarySwitchStyle.tag,
    DictionarySwitchStyle.expansion,
  ]) {
    testWidgets("wide home pane offers read from here in ${style.name}", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      settings.dictionarySwitchStyle = style;

      int? openedDictId;
      String? openedWord;
      MainPage.openReading = ({int? dictId, String? word}) {
        openedDictId = dictId;
        openedWord = word;
      };

      final router = GoRouter(
        initialLocation: "/word/apple",
        routes: [
          GoRoute(
            path: "/word/:word",
            builder: (context, state) => WordDisplay(
              word: state.pathParameters["word"]!,
              initialDictId: dictId,
              showBackButton: false,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeModelProvider.overrideWith((ref) => HomeModel()),
            validDictIdsProvider.overrideWith(
              (ref, word) async => const [dictId],
            ),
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

      final button = find.widgetWithIcon(
        IconButton,
        Icons.auto_stories_outlined,
      );
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(openedDictId, dictId);
      expect(openedWord, "apple");
    });
  }

  testWidgets("expansion layout offers one read button per dictionary", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const secondDictId = 20;
    dictManager.dicts[secondDictId] = Mdict(path: "unused_$secondDictId")
      ..id = secondDictId
      ..title = "dict $secondDictId"
      ..port = 1;
    addTearDown(() => dictManager.dicts.remove(secondDictId));
    settings.dictionarySwitchStyle = DictionarySwitchStyle.expansion;

    int? openedDictId;
    MainPage.openReading = ({int? dictId, String? word}) {
      openedDictId = dictId;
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
          builder: (context, state) => WordDisplay(
            word: state.pathParameters["word"]!,
            initialDictId: dictId,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeModelProvider.overrideWith((ref) => HomeModel()),
          validDictIdsProvider.overrideWith(
            (ref, word) async => const [dictId, secondDictId],
          ),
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
    unawaited(router.push("/word/apple"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final buttons = find.widgetWithIcon(
      IconButton,
      Icons.auto_stories_outlined,
    );
    expect(buttons, findsNWidgets(2));
    await tester.tap(buttons.at(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(openedDictId, secondDictId);
    expect(find.text("home"), findsOneWidget);
  });
}
