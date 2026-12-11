import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/appearance/dictionary_custom_css.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  /// Opens the dialog and returns what it pops with, once the caller's future
  /// completes.
  Future<String?> openAndClose(
    WidgetTester tester, {
    required String typed,
    required bool save,
  }) async {
    String? result;
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                opened = true;
                result = await showDialog<String>(
                  context: context,
                  builder: (_) =>
                      const DictionaryCustomCssDialog(initialCss: "/* old */"),
                );
              },
              child: const Text("open"),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
    expect(opened, isTrue);

    await tester.enterText(find.byType(TextField), typed);
    // Find the dialog's buttons by type: the opener is a TextButton as well,
    // and the labels come from the generated localisations.
    await tester.tap(
      save ? find.byType(FilledButton) : find.byType(TextButton).last,
    );
    // The exit transition keeps building the dialog; a controller disposed as
    // soon as the dialog future completes is used here and throws.
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets("saving pops with the edited CSS and leaves no error", (
    tester,
  ) async {
    final result = await openAndClose(
      tester,
      typed: "html { color: red; }",
      save: true,
    );

    expect(tester.takeException(), isNull);
    expect(result, "html { color: red; }");
  });

  testWidgets("cancelling pops with nothing and leaves no error", (
    tester,
  ) async {
    final result = await openAndClose(tester, typed: "ignored", save: false);

    expect(tester.takeException(), isNull);
    expect(result, isNull);
  });
}
