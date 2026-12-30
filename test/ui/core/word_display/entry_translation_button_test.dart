import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/entry_translation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  setUp(() {
    activeEntryTranslationController.value = null;
  });

  tearDown(() {
    activeEntryTranslationController.value = null;
  });

  testWidgets("floating translation button matches the small FAB style", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: Center(child: WordTranslateFloatingButton()),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.translate), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.bySemanticsLabel("Translate in page"), findsOneWidget);
    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.backgroundColor, isNotNull);
    expect(fab.heroTag, isNull);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets("app bar translation button hides without an active WebView", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          appBar: AppBar(actions: const [WordTranslateIconButton()]),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(IconButton), findsNothing);
    expect(find.byIcon(Icons.translate), findsNothing);
  });

  test("one-tap action prioritises selection, then restore, then full", () {
    expect(
      entryTranslationAction(hasSelection: true, translated: true),
      EntryTranslationAction.translateSelection,
    );
    expect(
      entryTranslationAction(hasSelection: true, translated: false),
      EntryTranslationAction.translateSelection,
    );
    expect(
      entryTranslationAction(hasSelection: false, translated: true),
      EntryTranslationAction.restore,
    );
    expect(
      entryTranslationAction(hasSelection: false, translated: false),
      EntryTranslationAction.translateFull,
    );
  });
}
