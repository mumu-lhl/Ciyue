import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/auto_export.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  /// Opens the dialog and returns what it pops with.
  ///
  /// The button finders are scoped to the dialog: the page that opens it stays
  /// in the tree behind the modal barrier, and tapping that one silently does
  /// nothing, which would let a "closed" test pass without closing anything.
  Future<String?> openAndClose(
    WidgetTester tester, {
    String? typed,
    required bool confirm,
  }) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<String>(
                  context: context,
                  builder: (_) =>
                      const ExportFileNameDialog(initialName: "current"),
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

    if (typed != null) {
      await tester.enterText(find.byType(TextField), typed);
    }

    final dialogButtons = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextButton),
    );
    await tester.tap(confirm ? dialogButtons.last : dialogButtons.first);
    // The dialog keeps rebuilding through its exit transition; a controller
    // released too early is used here and throws.
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    return result;
  }

  testWidgets("confirming pops with the edited file name and leaves no error", (
    tester,
  ) async {
    final result = await openAndClose(
      tester,
      typed: "my-export",
      confirm: true,
    );

    expect(tester.takeException(), isNull);
    expect(result, "my-export");
  });

  testWidgets("closing pops with nothing and leaves no error", (tester) async {
    final result = await openAndClose(tester, confirm: false);

    expect(tester.takeException(), isNull);
    expect(result, isNull);
  });

  testWidgets("confirming without edits keeps the current file name", (
    tester,
  ) async {
    final result = await openAndClose(tester, confirm: true);

    expect(result, "current");
  });
}
