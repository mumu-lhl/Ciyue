import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/audio.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/viewModels/audio.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/entry_actions.dart";
import "package:ciyue/ui/core/word_display/entry_floating_actions.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

class _FakeAudioModel extends AudioModel {
  String? playedWord;

  @override
  bool isWordPlaying(String word) => false;

  @override
  Future<PronunciationResult> playWord(
    String word, {
    List<dynamic>? mddList,
  }) async {
    playedWord = word;
    return PronunciationResult.tts;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
  });

  setUp(() async {
    await SharedPreferencesAsync().clear();
    await prefs.reloadCache();
  });

  const actionKey = ValueKey(
    "entryFloatingAction_$entryFloatingStarPositionKey",
  );

  Widget buildOverlay({
    Key? overlayKey,
    TextDirection direction = TextDirection.ltr,
    VoidCallback? onTap,
  }) {
    return MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: EntryFloatingActionsOverlay(
            key: overlayKey,
            actions: [
              EntryFloatingActionSpec(
                positionKey: entryFloatingStarPositionKey,
                builder: (_) => FloatingActionButton.small(
                  heroTag: null,
                  onPressed: onTap,
                  child: const Icon(Icons.star_outline),
                ),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }

  void usePhoneSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets("defaults to the bottom trailing corner and keeps taps working", (
    tester,
  ) async {
    usePhoneSurface(tester);
    var taps = 0;
    await tester.pumpWidget(buildOverlay(onTap: () => taps++));
    await tester.pump();

    final rect = tester.getRect(find.byKey(actionKey));
    expect(rect.left, closeTo(326, 0.1));
    expect(rect.top, closeTo(780, 0.1));

    await tester.tap(find.byIcon(Icons.star_outline));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets("defaults to the bottom leading corner in RTL", (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(buildOverlay(direction: TextDirection.rtl));
    await tester.pump();

    final rect = tester.getRect(find.byKey(actionKey));
    expect(rect.left, closeTo(16, 0.1));
    expect(rect.top, closeTo(780, 0.1));
  });

  testWidgets("restores a stored normalized position", (tester) async {
    usePhoneSurface(tester);
    await prefs.setString(entryFloatingStarPositionKey, "0.5,0.25");
    await tester.pumpWidget(buildOverlay());
    await tester.pump();

    final rect = tester.getRect(find.byKey(actionKey));
    expect(rect.left, closeTo(0.5 * (390 - 48), 0.1));
    expect(rect.top, closeTo(0.25 * (844 - 48), 0.1));
  });

  testWidgets("a long press drags the button and remembers the position", (
    tester,
  ) async {
    usePhoneSurface(tester);
    var taps = 0;
    await tester.pumpWidget(buildOverlay(onTap: () => taps++));
    await tester.pump();

    final finder = find.byKey(actionKey);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(-150, -200));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(taps, 0);
    final dragged = tester.getRect(finder);
    expect(dragged.left, closeTo(326 - 150, 0.5));
    expect(dragged.top, closeTo(780 - 200, 0.5));
    expect(prefs.getString(entryFloatingStarPositionKey), isNotNull);

    // A fresh overlay reads the stored fraction back.
    await tester.pumpWidget(buildOverlay(overlayKey: const ValueKey("fresh")));
    await tester.pump();
    final restored = tester.getRect(find.byKey(actionKey));
    expect(restored.left, closeTo(dragged.left, 0.5));
    expect(restored.top, closeTo(dragged.top, 0.5));
  });

  testWidgets("dragging past the body edge clamps to the body bounds", (
    tester,
  ) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(buildOverlay());
    await tester.pump();

    final finder = find.byKey(actionKey);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(-1000, -1000));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    final rect = tester.getRect(finder);
    expect(rect.left, closeTo(0, 0.1));
    expect(rect.top, closeTo(0, 0.1));
    expect(prefs.getString(entryFloatingStarPositionKey), "0.0000,0.0000");
  });

  testWidgets("long press drags the real bookmark button without a tooltip", (
    tester,
  ) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: EntryFloatingActionsOverlay(
            actions: [
              EntryFloatingActionSpec(
                positionKey: entryFloatingStarPositionKey,
                builder: (_) => const WordStarFloatingButton(word: "find"),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    final finder = find.byKey(actionKey);
    final before = tester.getRect(finder);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(-120, -160));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    final after = tester.getRect(finder);
    expect(after.left, closeTo(before.left - 120, 0.5));
    expect(after.top, closeTo(before.top - 160, 0.5));
    expect(find.byType(Tooltip), findsNothing);
    expect(find.bySemanticsLabel("Word Book"), findsOneWidget);
  });

  testWidgets("a second floating action stacks above the first", (
    tester,
  ) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EntryFloatingActionsOverlay(
            actions: [
              EntryFloatingActionSpec(
                positionKey: entryFloatingStarPositionKey,
                builder: (_) => const SizedBox(width: 40, height: 40),
              ),
              EntryFloatingActionSpec(
                positionKey: entryFloatingTranslatePositionKey,
                builder: (_) => const SizedBox(width: 40, height: 40),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    final star = tester.getRect(
      find.byKey(
        const ValueKey("entryFloatingAction_$entryFloatingStarPositionKey"),
      ),
    );
    final translate = tester.getRect(
      find.byKey(
        const ValueKey(
          "entryFloatingAction_$entryFloatingTranslatePositionKey",
        ),
      ),
    );
    expect(translate.bottom, lessThan(star.top));
    expect(translate.left, closeTo(star.left, 0.1));
  });

  testWidgets("bottomInset keeps the default action above the tab bar", (
    tester,
  ) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EntryFloatingActionsOverlay(
            bottomInset: 48,
            actions: [
              EntryFloatingActionSpec(
                positionKey: entryFloatingStarPositionKey,
                builder: (_) => const SizedBox(width: 40, height: 40),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    final rect = tester.getRect(find.byKey(actionKey));
    expect(rect.bottom, lessThanOrEqualTo(844 - 48));
  });

  testWidgets("bar-less hosts get an overflow button in overflow placement", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.entrySecondaryActionsPlacement =
        EntrySecondaryActionsPlacement.overflow;
    addTearDown(() {
      settings.entrySecondaryActionsPlacement =
          EntrySecondaryActionsPlacement.floating;
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EntryFloatingActionsLayer(
              enabled: true,
              word: "apple",
              hasBottomBar: false,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
    expect(find.byIcon(Icons.star_outline), findsNothing);
  });

  testWidgets("bar-less hosts show AI actions while the AI panel is open", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.entrySecondaryActionsPlacement =
        EntrySecondaryActionsPlacement.floating;
    entryAIActionsVisible.value = true;
    addTearDown(() {
      entryAIActionsVisible.value = false;
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EntryFloatingActionsLayer(
              enabled: true,
              word: "apple",
              hasBottomBar: false,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
  });

  testWidgets("bar-less pronunciation floating action plays the word", (
    tester,
  ) async {
    usePhoneSurface(tester);
    settings.entrySecondaryActionsPlacement =
        EntrySecondaryActionsPlacement.floating;
    final audio = _FakeAudioModel();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [audioModelProvider.overrideWith((ref) => audio)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EntryFloatingActionsLayer(
              enabled: true,
              word: "apple",
              hasBottomBar: false,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.volume_up));
    await tester.pump();

    expect(audio.playedWord, "apple");
  });

  testWidgets("dropping a draggable action on pronunciation is rejected", (
    tester,
  ) async {
    usePhoneSurface(tester);
    final audio = _FakeAudioModel();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [audioModelProvider.overrideWith((ref) => audio)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EntryFloatingActionsOverlay(
              actions: [
                EntryFloatingActionSpec(
                  positionKey: entryFloatingStarPositionKey,
                  builder: (_) => const SizedBox(width: 40, height: 40),
                ),
                EntryFloatingActionSpec(
                  positionKey: entryFloatingPronouncePositionKey,
                  draggable: false,
                  builder: (_) => const WordPronounceIconButton(
                    word: "apple",
                    floating: true,
                  ),
                ),
              ],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final starFinder = find.byKey(actionKey);
    final pronFinder = find.byKey(
      const ValueKey("entryFloatingAction_$entryFloatingPronouncePositionKey"),
    );
    final before = tester.getRect(starFinder);
    final pron = tester.getRect(pronFinder);
    final gesture = await tester.startGesture(tester.getCenter(starFinder));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(Offset(0, pron.top - before.top));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    final after = tester.getRect(starFinder);
    expect(after.left, closeTo(before.left, 0.5));
    expect(after.top, closeTo(before.top, 0.5));
    expect(prefs.getString(entryFloatingStarPositionKey), isNull);

    await tester.tap(find.byIcon(Icons.volume_up));
    await tester.pump();
    expect(audio.playedWord, "apple");
  });

  testWidgets(
    "shrinking the layout during a drag keeps the displayed position",
    (tester) async {
      usePhoneSurface(tester);
      await tester.pumpWidget(buildOverlay());
      await tester.pump();

      final finder = find.byKey(actionKey);
      final gesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(const Offset(-100, -100));
      await tester.pump();
      tester.view.physicalSize = const Size(390, 600);
      await tester.pump();

      final displayed = tester.getRect(finder);
      expect(displayed.top, closeTo(600 - 48, 0.5));
      await gesture.up();
      await tester.pump();

      final released = tester.getRect(finder);
      expect(released.left, closeTo(displayed.left, 0.5));
      expect(released.top, closeTo(displayed.top, 0.5));
      expect(prefs.getString(entryFloatingStarPositionKey), isNotNull);

      await tester.pumpWidget(
        buildOverlay(overlayKey: const ValueKey("fresh")),
      );
      await tester.pump();
      final restored = tester.getRect(find.byKey(actionKey));
      expect(restored.left, closeTo(released.left, 0.5));
      expect(restored.top, closeTo(released.top, 0.5));
    },
  );

  testWidgets("a restored position overlapping pronunciation falls back", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await prefs.setString(entryFloatingStarPositionKey, "0.9532,0.75");

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EntryFloatingActionsOverlay(
            actions: [
              EntryFloatingActionSpec(
                positionKey: entryFloatingStarPositionKey,
                builder: (_) => const SizedBox(width: 40, height: 40),
              ),
              EntryFloatingActionSpec(
                positionKey: entryFloatingPronouncePositionKey,
                draggable: false,
                builder: (_) => const SizedBox(width: 40, height: 40),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    final star = tester.getRect(find.byKey(actionKey));
    final pron = tester.getRect(
      find.byKey(
        const ValueKey(
          "entryFloatingAction_$entryFloatingPronouncePositionKey",
        ),
      ),
    );
    expect(star.overlaps(pron), isFalse);
    expect(star.top, closeTo(300 - 48 - 16, 0.5));
  });

  testWidgets("resizing a three-action layout avoids fixed and saved slots", (
    tester,
  ) async {
    await prefs.setString(entryFloatingStarPositionKey, "0.96,0.5");
    await prefs.setString(entryFloatingTranslatePositionKey, "0.96,0.8125");
    tester.view.physicalSize = const Size(448, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget buildActions() => MaterialApp(
      home: Scaffold(
        body: EntryFloatingActionsOverlay(
          actions: [
            EntryFloatingActionSpec(
              positionKey: entryFloatingStarPositionKey,
              builder: (_) => const SizedBox(width: 40, height: 40),
            ),
            EntryFloatingActionSpec(
              positionKey: entryFloatingPronouncePositionKey,
              draggable: false,
              builder: (_) => const SizedBox(width: 40, height: 40),
            ),
            EntryFloatingActionSpec(
              positionKey: entryFloatingTranslatePositionKey,
              builder: (_) => const SizedBox(width: 40, height: 40),
            ),
          ],
          child: const SizedBox.expand(),
        ),
      ),
    );

    await tester.pumpWidget(buildActions());
    await tester.pump();
    tester.view.physicalSize = const Size(448, 304);
    await tester.pump();

    final star = tester.getRect(find.byKey(actionKey));
    final pron = tester.getRect(
      find.byKey(
        const ValueKey(
          "entryFloatingAction_$entryFloatingPronouncePositionKey",
        ),
      ),
    );
    final translate = tester.getRect(
      find.byKey(
        const ValueKey(
          "entryFloatingAction_$entryFloatingTranslatePositionKey",
        ),
      ),
    );
    expect(star.overlaps(pron), isFalse);
    expect(translate.overlaps(pron), isFalse);
    expect(translate.overlaps(star), isFalse);
  });

  testWidgets(
    "short layout keeps the default translation clear of pronunciation",
    (tester) async {
      tester.view.physicalSize = const Size(390, 160);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EntryFloatingActionsOverlay(
              actions: [
                EntryFloatingActionSpec(
                  positionKey: entryFloatingStarPositionKey,
                  builder: (_) => const SizedBox(width: 40, height: 40),
                ),
                EntryFloatingActionSpec(
                  positionKey: entryFloatingPronouncePositionKey,
                  draggable: false,
                  builder: (_) => const SizedBox(width: 40, height: 40),
                ),
                EntryFloatingActionSpec(
                  positionKey: entryFloatingTranslatePositionKey,
                  builder: (_) => const SizedBox(width: 40, height: 40),
                ),
              ],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      final pron = tester.getRect(
        find.byKey(
          const ValueKey(
            "entryFloatingAction_$entryFloatingPronouncePositionKey",
          ),
        ),
      );
      final translate = tester.getRect(
        find.byKey(
          const ValueKey(
            "entryFloatingAction_$entryFloatingTranslatePositionKey",
          ),
        ),
      );
      expect(translate.overlaps(pron), isFalse);
    },
  );

  testWidgets("a removed action during drag leaves no stale drag position", (
    tester,
  ) async {
    usePhoneSurface(tester);
    final translateKey = ValueKey(
      "entryFloatingAction_$entryFloatingTranslatePositionKey",
    );
    final pronKey = ValueKey(
      "entryFloatingAction_$entryFloatingPronouncePositionKey",
    );
    EntryFloatingActionSpec starSpec() => EntryFloatingActionSpec(
      positionKey: entryFloatingStarPositionKey,
      builder: (_) => const SizedBox(width: 40, height: 40),
    );
    EntryFloatingActionSpec translateSpec() => EntryFloatingActionSpec(
      positionKey: entryFloatingTranslatePositionKey,
      builder: (_) => const SizedBox(width: 40, height: 40),
    );
    EntryFloatingActionSpec pronSpec() => EntryFloatingActionSpec(
      positionKey: entryFloatingPronouncePositionKey,
      draggable: false,
      builder: (_) => const SizedBox(width: 40, height: 40),
    );

    Widget buildActions(List<EntryFloatingActionSpec> actions) => MaterialApp(
      home: Scaffold(
        body: EntryFloatingActionsOverlay(
          actions: actions,
          child: const SizedBox.expand(),
        ),
      ),
    );

    await tester.pumpWidget(
      buildActions([starSpec(), translateSpec(), pronSpec()]),
    );
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(translateKey)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(-120, -120));
    await tester.pump();

    // Translation disappears while its long press is active; the recognizer is
    // disposed without onLongPressEnd/Cancel, so only didUpdateWidget can prune.
    await tester.pumpWidget(buildActions([starSpec(), pronSpec()]));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    // Translation returns: it must use its saved/default slot and avoid the
    // fixed pronunciation action rather than the stale drag position.
    await tester.pumpWidget(
      buildActions([starSpec(), translateSpec(), pronSpec()]),
    );
    await tester.pump();

    final pron = tester.getRect(find.byKey(pronKey));
    final translate = tester.getRect(find.byKey(translateKey));
    expect(translate.overlaps(pron), isFalse);
    expect(translate.left, closeTo(326, 0.5));
  });

  testWidgets("edge-to-edge saved draggable actions keep their layout", (
    tester,
  ) async {
    usePhoneSurface(tester);
    // 780/796 and 732/796 round to four digits that reconstruct 48px apart with
    // a subpixel edge overlap; the tolerance must not reject this layout.
    await prefs.setString(entryFloatingStarPositionKey, "0.9532,0.9799");
    await prefs.setString(entryFloatingTranslatePositionKey, "0.9532,0.9196");

    Widget buildActions(Key key) => MaterialApp(
      home: Scaffold(
        body: EntryFloatingActionsOverlay(
          key: key,
          actions: [
            EntryFloatingActionSpec(
              positionKey: entryFloatingStarPositionKey,
              builder: (_) => const SizedBox(width: 40, height: 40),
            ),
            EntryFloatingActionSpec(
              positionKey: entryFloatingTranslatePositionKey,
              builder: (_) => const SizedBox(width: 40, height: 40),
            ),
          ],
          child: const SizedBox.expand(),
        ),
      ),
    );

    await tester.pumpWidget(buildActions(const ValueKey("first")));
    await tester.pump();
    final starKey = actionKey;
    final translateKey = ValueKey(
      "entryFloatingAction_$entryFloatingTranslatePositionKey",
    );
    final star = tester.getRect(find.byKey(starKey));
    final translate = tester.getRect(find.byKey(translateKey));
    expect(star.top, closeTo(780, 0.5));
    expect(translate.top, closeTo(732, 0.5));

    // A fresh overlay reloads from the four-digit saved fractions.
    await tester.pumpWidget(buildActions(const ValueKey("second")));
    await tester.pump();
    final restoredStar = tester.getRect(find.byKey(starKey));
    final restoredTranslate = tester.getRect(find.byKey(translateKey));
    expect(restoredStar.top, closeTo(star.top, 0.5));
    expect(restoredTranslate.top, closeTo(translate.top, 0.5));
  });
}
