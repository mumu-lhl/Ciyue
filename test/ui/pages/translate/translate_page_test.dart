import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/image_ocr.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/translate/translate_page.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
    await settings.reloadFromPrefs();
  });

  tearDown(() => ImageOcr.debugIsSupportedOverride = null);

  Future<void> pumpTranslatePage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: AiTranslatePage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("shows the image OCR entry only where OCR is supported", (
    tester,
  ) async {
    ImageOcr.debugIsSupportedOverride = () => false;
    await pumpTranslatePage(tester);
    expect(find.byKey(const Key("translateImageOcr")), findsNothing);

    ImageOcr.debugIsSupportedOverride = () => true;
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpTranslatePage(tester);
    expect(find.byKey(const Key("translateImageOcr")), findsOneWidget);

    await tester.tap(find.byKey(const Key("translateImageOcr")));
    await tester.pumpAndSettle();
    expect(find.text("Choose from gallery"), findsOneWidget);
  });
}
