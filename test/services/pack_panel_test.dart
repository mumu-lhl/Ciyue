import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart" show preferencesAllowList;
import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    prefs = await SharedPreferencesWithCache.create(
      cacheOptions: SharedPreferencesWithCacheOptions(
        allowList: preferencesAllowList,
      ),
    );
  });

  setUp(() async {
    await prefs.remove(offlineTranslationBackendKey);
    await setOfflineTranslationBackend(offlineSource.id);
  });

  testWidgets("toggling companion switch updates the shared backend", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Material(child: Scaffold(body: PackPanel())),
      ),
    );
    await tester.pumpAndSettle();

    expect(offlineTranslationBackend.value, offlineSource.id);
    final toggle = find.byType(SwitchListTile);
    expect(toggle, findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(offlineTranslationBackend.value, companionAppSource.id);
    expect(
      prefs.getString(offlineTranslationBackendKey),
      companionAppSource.id,
    );
  });
}
