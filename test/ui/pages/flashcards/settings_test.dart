import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/flashcards/providers.dart";
import "package:ciyue/ui/pages/flashcards/settings.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _FakeLimitNotifier extends FlashcardDailyLimitNotifier {
  _FakeLimitNotifier(this._value);

  int _value;

  @override
  int build() => _value;

  @override
  Future<void> setLimit(int value) async {
    _value = normalizeFlashcardDailyLimit(value);
    state = _value;
  }
}

void main() {
  testWidgets("keeps the limit field focused across the tablet breakpoint", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(520, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          flashcardDailyNewLimitProvider.overrideWith(
            () => _FakeLimitNotifier(20),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FlashcardSettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final field = find.byType(TextField);
    final fieldBox = find.byKey(const ValueKey("flashcardLimitField"));
    expect(tester.getSize(fieldBox).width, greaterThanOrEqualTo(360));

    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, "25");
    await tester.pump();

    final focusNode = tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode;
    expect(focusNode.hasFocus, isTrue);

    // Crossing the 360dp subtitle breakpoint swaps between the full-width
    // tablet field and the compact phone field.
    tester.view.physicalSize = const Size(420, 800);
    await tester.pump();

    expect(tester.getSize(fieldBox).width, 160);
    expect(tester.getSize(fieldBox).width, lessThan(360));
    expect(focusNode.hasFocus, isTrue);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      "25",
    );
    expect(tester.takeException(), isNull);
  });
}
