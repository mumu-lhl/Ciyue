import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart" show preferencesAllowList;
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/entry_translation_source_panel.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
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
    await prefs.remove(entryTranslationSourceKey);
    await prefs.remove(offlineTranslationBackendKey);
    await prefs.remove(entryTranslationConsentKey);
    offlineTranslationBackend.value = offlineSource.id;
    entryTranslationSource.value = entryTranslationSourceUnset;
  });

  Widget buildPanel() => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const Material(child: Scaffold(body: EntryTranslationSourcePanel())),
  );

  testWidgets("first off-device selection asks for consent before switching", (
    tester,
  ) async {
    await tester.pumpWidget(buildPanel());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Google").last);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(entryTranslationSource.value, entryTranslationSourceUnset);

    await tester.tap(find.text("Confirm"));
    await tester.pumpAndSettle();

    expect(entryTranslationSource.value, "google");
    expect(prefs.getString(entryTranslationSourceKey), "google");
  });

  testWidgets("choosing Not set clears the default source", (tester) async {
    await setEntryTranslationSource("google");
    await tester.pumpWidget(buildPanel());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Not set").last);
    await tester.pumpAndSettle();

    expect(entryTranslationSource.value, entryTranslationSourceUnset);
    expect(hasEntryTranslationSource, isFalse);
  });

  testWidgets("declining consent keeps the on-device source", (tester) async {
    await tester.pumpWidget(buildPanel());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Google").last);
    await tester.pumpAndSettle();

    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();

    expect(entryTranslationSource.value, entryTranslationSourceUnset);
  });
}
