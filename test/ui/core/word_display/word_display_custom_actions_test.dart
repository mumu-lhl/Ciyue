import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/open_records.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/dictionary_lookup.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/pager_context.dart";
import "package:ciyue/ui/core/word_display/paging_buttons.dart";
import "package:ciyue/ui/core/word_display/mobile_word_browser.dart";
import "package:ciyue/ui/core/word_display/word_display.dart";
import "package:ciyue/viewModels/home.dart";
import "package:ciyue/viewModels/audio.dart";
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
    settings.eInkMode = false;
    settings.screenPaging = false;
  });

  tearDown(() {
    dictManager.dicts.remove(dictId);
    settings.eInkMode = false;
    settings.screenPaging = false;
    settings.refresh();
  });

  testWidgets("custom entry actions suppress shared AppBar controls", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    settings.screenPaging = true;

    final router = GoRouter(
      initialLocation: "/word/apple",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) => WordDisplay(
            word: state.pathParameters["word"]!,
            initialDictId: dictId,
            onlyDictId: dictId,
            showBackButton: false,
            customEntryActions: true,
            appBarActions: const [Text("reading action")],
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

    expect(find.text("reading action"), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsNothing);
    expect(find.byIcon(Icons.star_outline), findsNothing);
    expect(find.byIcon(Icons.chat_bubble_outline), findsNothing);
    expect(find.byIcon(Icons.copy), findsNothing);
    // Screen paging still pages the entry a screen at a time; reading mode
    // keeps it.
    expect(find.byType(PagingButton), findsNWidgets(2));
    expect(
      find.widgetWithIcon(IconButton, Icons.arrow_back_rounded),
      findsNothing,
    );
    expect(
      find.widgetWithIcon(IconButton, Icons.arrow_forward_rounded),
      findsNothing,
    );
  });

  testWidgets("mobile pronunciation remains available without a definition", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 440);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: "/word/hello",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) =>
              MobileWordBrowser(initialWord: state.pathParameters["word"]!),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioModelProvider.overrideWith((ref) => AudioModel()),
          homeModelProvider.overrideWith((ref) => HomeModel()),
          validDictIdsProvider.overrideWith((ref, word) async => const []),
          wordSplitsProvider.overrideWith((ref, word) async => const []),
          phraseSuggestionsProvider.overrideWith((ref, word) async => const []),
          longVowelSuggestionsProvider.overrideWith(
            (ref, word) async => const [],
          ),
          missingWordSpellingSuggestionsProvider.overrideWith(
            (ref, word) async => List.generate(40, (i) => "suggestion-$i"),
          ),
          dictionaryLookupProvider.overrideWith(
            (ref, word) async =>
                const DictionaryLookupResult(entriesByDictionary: {}),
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
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text("Not found"), findsOneWidget);
    final speaker = find.byTooltip("Read Aloud");
    expect(speaker, findsOneWidget);
    final last = find.text("suggestion-39");
    await tester.ensureVisible(last);
    await tester.pump();
    expect(
      tester.getRect(last).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(MobileWordBottomBar)).top),
    );
  });

  testWidgets("onlyDictId draws the entry even when the lookup is empty", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: "/word/arbeit",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) => WordDisplay(
            word: state.pathParameters["word"]!,
            initialDictId: dictId,
            onlyDictId: dictId,
            showBackButton: false,
            customEntryActions: true,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeModelProvider.overrideWith((ref) => HomeModel()),
          // The lookup came back empty — a group still indexing, or
          // `dictionariesReady()` timing out. Reading mode's word came out of
          // this dictionary's own sequence, so the entry must still be drawn.
          validDictIdsProvider.overrideWith((ref, word) async => const []),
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

    final l10n = await AppLocalizations.delegate.load(const Locale("en"));
    expect(find.text(l10n.notFound), findsNothing);
    // The single matched dictionary keeps its own header instead of a tab bar.
    expect(find.text("dict $dictId"), findsOneWidget);
  });

  testWidgets("expansion reading hides its pager counter", (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    settings.dictionarySwitchStyle = DictionarySwitchStyle.expansion;

    final router = GoRouter(
      initialLocation: "/word/apple",
      routes: [
        GoRoute(
          path: "/word/:word",
          builder: (context, state) => WordDisplay(
            word: state.pathParameters["word"]!,
            initialDictId: dictId,
            onlyDictId: dictId,
            showBackButton: false,
            customEntryActions: true,
            appBarActions: const [Text("reading action")],
            pagerInfo: const WordPagerInfo(
              currentIndex: 33827,
              totalCount: 463312,
            ),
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

    expect(find.text("reading action"), findsOneWidget);
    expect(find.text("33828 / 463312"), findsNothing);
  });
}
