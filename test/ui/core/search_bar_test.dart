import "dart:async";
import "dart:typed_data";

import "package:flutter/services.dart" show MethodChannel;
import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/search_bar.dart";
import "package:ciyue/viewModels/dictionary.dart";
import "package:ciyue/viewModels/home.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
  });

  for (final switchOwner in [true, false]) {
    testWidgets(
      switchOwner
          ? "late lookup cannot replace or cancel new owner"
          : "leaving home during permission prevents capture",
      (tester) async {
        const mic = MethodChannel("flutter.baseflow.com/permissions/methods");
        const speech = MethodChannel("ciyue/conversation");
        final messenger = tester.binding.defaultBinaryMessenger;
        final grant = Completer<Map<int, int>>();
        final captures = <Completer<Uint8List>>[];
        final opened = <String>[];
        var cancels = 0;
        var requests = 0;
        messenger.setMockMethodCallHandler(mic, (call) async {
          requests++;
          return grant.future;
        });
        messenger.setMockMethodCallHandler(speech, (call) async {
          switch (call.method) {
            case "tinyAvailable":
              return true;
            case "searchCapture":
              final capture = Completer<Uint8List>();
              captures.add(capture);
              return capture.future;
            case "cancelSearch":
              cancels++;
              return null;
            case "tinyDecode":
              return 'en\n[{"text":"new","start":0,"end":0.1}]';
          }
          throw StateError(call.method);
        });
        addTearDown(() {
          messenger.setMockMethodCallHandler(mic, null);
          messenger.setMockMethodCallHandler(speech, null);
        });
        final home = HomeModel();
        final showFirst = ValueNotifier(true);
        addTearDown(showFirst.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              historyModelProvider.overrideWith((ref) => _TestHistoryModel()),
              dictManagerModelProvider.overrideWith(
                (ref) => DictManagerModel(),
              ),
              homeModelProvider.overrideWith((ref) => home),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: ValueListenableBuilder<bool>(
                  valueListenable: showFirst,
                  builder: (_, first, child) => Column(
                    children: [
                      if (first)
                        WordSearchBarWithSuggestions(
                          key: const ValueKey("a"),
                          isHome: true,
                          word: "",
                          onWordSelected: (s) => opened.add("a:$s"),
                        ),
                      if (switchOwner)
                        WordSearchBarWithSuggestions(
                          key: const ValueKey("b"),
                          word: "",
                          onWordSelected: (s) => opened.add("b:$s"),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.mic_none).first);
        await tester.pump();
        expect(requests, 1);
        if (!switchOwner) home.homeTabActive.value = false;
        grant.complete({7: 1});
        await tester.pumpAndSettle();
        if (!switchOwner) {
          expect(captures, isEmpty);
          return;
        }
        expect(captures, hasLength(1));
        await tester.tap(find.byIcon(Icons.mic_none));
        await tester.pumpAndSettle();
        expect(captures, hasLength(2));
        showFirst.value = false;
        await tester.pump();
        captures.first.complete(Uint8List(3200));
        await tester.pumpAndSettle();
        expect(opened, isEmpty);
        expect(cancels, 1);
        captures.last.complete(Uint8List(3200));
        await tester.pumpAndSettle();
        expect(opened, ["b:new"]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }

  testWidgets("home search clears submitted text when auto-remove is enabled", (
    tester,
  ) async {
    settings.autoRemoveSearchWord = true;
    final controller = SearchController();
    addTearDown(controller.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: "/",
          builder: (context, state) => Scaffold(
            body: WordSearchBarWithSuggestions(
              word: "apple",
              controller: controller,
              isHome: true,
            ),
          ),
        ),
        GoRoute(
          path: "/word/:word",
          builder: (context, state) =>
              Scaffold(body: Text("opened:${state.pathParameters["word"]}")),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyModelProvider.overrideWith((ref) => _TestHistoryModel()),
          dictManagerModelProvider.overrideWith((ref) => DictManagerModel()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text("opened:apple"), findsOneWidget);
    expect(controller.text, "");
  });

  testWidgets(
    "search bar selects all text on open and does not refill text when cleared while view is open",
    (tester) async {
      final controller = SearchController();
      addTearDown(controller.dispose);

      Widget buildHost({required String word}) {
        return ProviderScope(
          overrides: [
            dictManagerModelProvider.overrideWith((ref) => DictManagerModel()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: WordSearchBarWithSuggestions(
                word: word,
                controller: controller,
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildHost(word: "apple"));
      expect(controller.text, "apple");

      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);

      // Verify text is selected on open (Issue #420 recommendation)
      expect(
        controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 5),
      );

      final clearButton = find.byTooltip("Clear text");
      expect(clearButton, findsOneWidget);
      await tester.tap(clearButton);
      await tester.pump();
      expect(controller.text, "");

      await tester.pumpWidget(buildHost(word: "apple"));
      await tester.pump();

      // Controller text should remain empty while the view is open (Issue #420 bug fix)
      expect(
        controller.text,
        "",
        reason: "Controller text must not be overwritten while view is open",
      );

      controller.closeView(null);
      await tester.pumpAndSettle();

      expect(controller.text, "apple");
    },
  );

  testWidgets("suggestions offer full-text search and navigate to its page", (
    tester,
  ) async {
    settings.enableHunspellMorphology = false;
    final controller = SearchController();
    addTearDown(controller.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: "/",
          builder: (context, state) => Scaffold(
            body: WordSearchBarWithSuggestions(
              word: "",
              controller: controller,
              isHome: true,
            ),
          ),
        ),
        GoRoute(
          path: "/full-text-search",
          builder: (context, state) =>
              Scaffold(body: Text("fts:${state.uri.queryParameters["query"]}")),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dictManagerModelProvider.overrideWith((ref) => DictManagerModel()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    controller.text = "apple";
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    final tile = find.text("Search in definitions: apple");
    expect(tile, findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text("fts:apple"), findsOneWidget);
  });

  testWidgets(
    "a burst of keystrokes only queries the last text (cancellable Timer)",
    (tester) async {
      // The debounce is a Timer, not a Future.delayed: a keystroke that
      // arrives inside the 100 ms window must cancel the pending query
      // before it starts, not merely throw its result away after it ran.
      settings.enableHunspellMorphology = false;
      final dictionary = _CountingMdict();
      dictManager.dictIds = [1];
      dictManager.dicts[1] = dictionary;
      dictManager.markLoaded();
      addTearDown(() {
        dictManager.dicts.clear();
        dictManager.dictIds = [];
      });

      final controller = SearchController();
      addTearDown(controller.dispose);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: "/",
            builder: (context, state) => Scaffold(
              body: WordSearchBarWithSuggestions(
                word: "",
                controller: controller,
                isHome: true,
              ),
            ),
          ),
          GoRoute(
            path: "/full-text-search",
            builder: (context, state) => const Scaffold(body: Text("fts")),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dictManagerModelProvider.overrideWith((ref) => DictManagerModel()),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();

      controller.text = "app";
      await tester.pump(const Duration(milliseconds: 50));
      controller.text = "apple";
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      // Only the last keystroke ran: one query, which searches both width
      // variants ("apple" then "ａｐｐｌｅ"), so two calls in total.
      expect(dictionary.searchCalls, 2);
      expect(dictionary.lastQuery, "ａｐｐｌｅ");
      expect(find.text("Search in definitions: apple"), findsOneWidget);
    },
  );

  testWidgets(
    "focus restored under suppression does not auto-open the suggestion view",
    (tester) async {
      final controller = SearchController();
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      suppressSearchSuggestionAutoOpen = false;
      searchSuggestionViewOpen = false;
      addTearDown(() => suppressSearchSuggestionAutoOpen = false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dictManagerModelProvider.overrideWith((ref) => DictManagerModel()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: WordSearchBarWithSuggestions(
                word: "apple",
                controller: controller,
                focusNode: focusNode,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The ⋮ menu arms suppression when it opens, then returns focus to the
      // search box on close; that focus gain must not open the suggestion view
      // over the sheet the menu launched.
      suppressSearchSuggestionAutoOpen = true;
      focusNode.requestFocus();
      await tester.pumpAndSettle();

      expect(suppressSearchSuggestionAutoOpen, isFalse);
      expect(controller.isOpen, isFalse);
      expect(searchSuggestionViewOpen, isFalse);

      // A later genuine focus gain still opens the view normally.
      focusNode.unfocus();
      await tester.pumpAndSettle();
      focusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
    },
  );
}

class _CountingMdict extends Mdict {
  // `id` is a `late` field on Mdict: the suggestion pipeline reads it for
  // the prefix-cache fingerprint, so a fake that leaves it unset throws a
  // LateInitializationError (swallowed by the debounce's catch) and the
  // query never reaches `search`.
  _CountingMdict() : super(path: "unused") {
    id = 1;
  }

  int searchCalls = 0;
  String? lastQuery;

  @override
  bool get isReady => true;

  @override
  Future<List<String>> search(
    String query, {
    int limit = defaultHeadwordSearchLimit,
  }) async {
    searchCalls++;
    lastQuery = query;
    return const [];
  }

  @override
  Future<String?> resolveExactKey(String word) async => null;

  @override
  Future<Map<String, String>> resolveKeys(Iterable<String> words) async =>
      const {};

  @override
  Future<List<DictionaryEntryData>> readExactEntries(
    Iterable<String> words, {
    Map<String, String>? resolvedKeys,
  }) async => const [];
}

class _TestHistoryModel extends HistoryModel {
  @override
  void addHistory(String word) {}

  @override
  Future<void> loadHistory() async {}
}
