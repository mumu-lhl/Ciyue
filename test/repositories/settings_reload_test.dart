import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    // No allow list: Settings reads the whole preference set.
    prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
  });

  setUp(() async {
    // Start every case from an empty store. `prefs` keeps its own cache, so it
    // has to be refreshed after the store is cleared.
    await SharedPreferencesAsync().clear();
    await prefs.reloadCache();
  });

  // One more instance of the same store: this is what the settings page, in
  // the main engine, writes through.
  SharedPreferencesAsync otherIsolate() => SharedPreferencesAsync();

  test("picks up a value written by another isolate", () async {
    final settings = Settings();
    expect(settings.contentScale, 1.0);

    await otherIsolate().setDouble("contentScale", 1.5);
    await settings.reloadFromPrefs();

    expect(settings.contentScale, 1.5);
  });

  test("clamps a reloaded value the way the initial read does", () async {
    final settings = Settings();

    await otherIsolate().setDouble("contentScale", 9.0);
    await settings.reloadFromPrefs();

    expect(settings.contentScale, maxContentScale);
  });

  test("reloads fields other than the entry zoom", () async {
    final settings = Settings();
    expect(settings.eInkMode, isFalse);

    await otherIsolate().setBool("eInkMode", true);
    await settings.reloadFromPrefs();

    expect(settings.eInkMode, isTrue);
  });

  test("notifies the listeners once", () async {
    final settings = Settings();
    var notified = 0;
    settings.addListener(() => notified++);

    await settings.reloadFromPrefs();

    expect(notified, 1);
  });

  test("does not undo a value this isolate just wrote", () async {
    final settings = Settings();
    await settings.setContentScale(1.2);

    await settings.reloadFromPrefs();

    expect(settings.contentScale, 1.2);
  });

  test("defaults the mobile toolbar preset to bottom single", () {
    expect(Settings().mobileToolbarPreset, MobileToolbarPreset.bottomSingle);
  });

  test("persists the mobile toolbar preset", () async {
    final settings = Settings();
    await settings.setMobileToolbarPreset(MobileToolbarPreset.bottomDouble);

    expect(settings.mobileToolbarPreset, MobileToolbarPreset.bottomDouble);
    expect(Settings().mobileToolbarPreset, MobileToolbarPreset.bottomDouble);
  });

  test("migrates the removed floating preset to bottom single", () async {
    await otherIsolate().setString("mobileToolbarPreset", "floating");
    await prefs.reloadCache();

    final settings = Settings();
    expect(settings.mobileToolbarPreset, MobileToolbarPreset.bottomSingle);
    expect(settings.screenPaging, isFalse);
  });

  test("migrates eInkPaging to bottom single with screen paging on", () async {
    await otherIsolate().setString("mobileToolbarPreset", "eInkPaging");
    await prefs.reloadCache();

    final settings = Settings();
    expect(settings.mobileToolbarPreset, MobileToolbarPreset.bottomSingle);
    expect(settings.screenPaging, isTrue);
    expect(settings.eInkMode, isFalse);
  });

  test(
    "migrates eInkMode to screen paging when the new key is absent",
    () async {
      await otherIsolate().setBool("eInkMode", true);
      await prefs.reloadCache();

      final settings = Settings();
      expect(settings.eInkMode, isTrue);
      expect(settings.screenPaging, isTrue);
    },
  );

  test(
    "an explicit screenPaging value wins over the e-ink migration",
    () async {
      await otherIsolate().setBool("eInkMode", true);
      await otherIsolate().setBool("screenPaging", false);
      await prefs.reloadCache();

      final settings = Settings();
      expect(settings.eInkMode, isTrue);
      expect(settings.screenPaging, isFalse);
    },
  );

  test(
    "persists the migrated paging value so later e-ink changes keep it",
    () async {
      await otherIsolate().setBool("eInkMode", true);
      await prefs.reloadCache();

      final settings = Settings();
      expect(settings.screenPaging, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(await otherIsolate().getBool("screenPaging"), isTrue);

      await settings.setEInkMode(false);
      await settings.reloadFromPrefs();

      expect(settings.eInkMode, isFalse);
      expect(settings.screenPaging, isTrue);
    },
  );

  test(
    "replacing a legacy eInkPaging preset keeps the migrated paging value",
    () async {
      await otherIsolate().setString("mobileToolbarPreset", "eInkPaging");
      await prefs.reloadCache();

      final settings = Settings();
      expect(settings.screenPaging, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(await otherIsolate().getBool("screenPaging"), isTrue);

      await settings.setMobileToolbarPreset(MobileToolbarPreset.bottomDouble);
      await settings.reloadFromPrefs();

      expect(settings.mobileToolbarPreset, MobileToolbarPreset.bottomDouble);
      expect(settings.screenPaging, isTrue);
    },
  );

  test("defaults bookmark placement to floating and persists", () async {
    final settings = Settings();
    expect(
      settings.entrySecondaryActionsPlacement,
      EntrySecondaryActionsPlacement.floating,
    );

    await settings.setEntrySecondaryActionsPlacement(
      EntrySecondaryActionsPlacement.overflow,
    );

    expect(
      settings.entrySecondaryActionsPlacement,
      EntrySecondaryActionsPlacement.overflow,
    );
    expect(
      Settings().entrySecondaryActionsPlacement,
      EntrySecondaryActionsPlacement.overflow,
    );
  });

  test("action button labels default to on and persist", () async {
    final settings = Settings();
    expect(settings.showActionButtonLabels, isTrue);

    await settings.setShowActionButtonLabels(false);

    expect(settings.showActionButtonLabels, isFalse);
    expect(Settings().showActionButtonLabels, isFalse);
  });
}
