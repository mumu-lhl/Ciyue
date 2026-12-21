import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("Persian menus and prompt variables", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale("fa", "IR"),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(
          builder: (context) {
            final strings = AppLocalizations.of(context)!;
            expect(Directionality.of(context), TextDirection.rtl);
            final helper = strings.customExplainPromptHelper;
            expect(helper, contains(r"$sourceLanguage"));
            final writing = strings.writingCheckPromptHelper;
            expect(writing, contains(r"$targetLanguage"));
            return Text(strings.settings);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("تنظیمات"), findsOneWidget);
  });
}
