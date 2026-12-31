import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart" show preferencesAllowList;
import "package:ciyue/services/translation_sources.dart";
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
    await prefs.remove(legacyConversationExternalKey);
    await prefs.remove(entryTranslationSourceKey);
    await prefs.remove(entryTranslationSourceClearedKey);
    await prefs.remove(entryTranslationConsentKey);
    offlineTranslationBackend.value = offlineSource.id;
    entryTranslationSource.value = entryTranslationSourceUnset;
  });

  test("defaults to Bergamot when no preference exists", () {
    loadOfflineTranslationBackend();
    expect(offlineTranslationBackend.value, offlineSource.id);
  });

  test("migrates legacy conversationExternal=true to companion app", () async {
    await prefs.setBool(legacyConversationExternalKey, true);
    loadOfflineTranslationBackend();
    expect(offlineTranslationBackend.value, companionAppSource.id);
  });

  test("migrates legacy conversationExternal=false to Bergamot", () async {
    await prefs.setBool(legacyConversationExternalKey, false);
    loadOfflineTranslationBackend();
    expect(offlineTranslationBackend.value, offlineSource.id);
  });

  test("unified preference takes priority over legacy key", () async {
    await prefs.setBool(legacyConversationExternalKey, true);
    await prefs.setString(offlineTranslationBackendKey, offlineSource.id);
    loadOfflineTranslationBackend();
    expect(offlineTranslationBackend.value, offlineSource.id);
  });

  test("setOfflineTranslationBackend updates notifier and persists", () async {
    await setOfflineTranslationBackend(companionAppSource.id);
    expect(offlineTranslationBackend.value, companionAppSource.id);
    loadOfflineTranslationBackend();
    expect(offlineTranslationBackend.value, companionAppSource.id);
  });

  test("ignores unknown stored backend values", () async {
    await prefs.setString(offlineTranslationBackendKey, "unknown");
    loadOfflineTranslationBackend();
    expect(offlineTranslationBackend.value, offlineSource.id);
  });

  test("entry source stays unset until a preference is written", () async {
    loadOfflineTranslationBackend();
    loadEntryTranslationSource();
    expect(entryTranslationSource.value, entryTranslationSourceUnset);
    expect(hasEntryTranslationSource, isFalse);

    await setOfflineTranslationBackend(companionAppSource.id);
    loadEntryTranslationSource();
    expect(entryTranslationSource.value, companionAppSource.id);
    expect(hasEntryTranslationSource, isTrue);
  });

  test("entry source follows the on-device backend once set", () async {
    await setOfflineTranslationBackend(offlineSource.id);
    loadEntryTranslationSource();
    expect(entryTranslationSource.value, offlineTranslationBackend.value);

    await setOfflineTranslationBackend(companionAppSource.id);
    expect(entryTranslationSource.value, companionAppSource.id);
  });

  test("clearing the entry source keeps the shared backend", () async {
    await setOfflineTranslationBackend(companionAppSource.id);
    expect(hasEntryTranslationSource, isTrue);
    await clearEntryTranslationSource();
    expect(entryTranslationSource.value, entryTranslationSourceUnset);
    expect(hasEntryTranslationSource, isFalse);
    // The offline/conversation pages must keep their backend.
    expect(
      prefs.getString(offlineTranslationBackendKey),
      companionAppSource.id,
    );
    loadOfflineTranslationBackend();
    loadEntryTranslationSource();
    expect(offlineTranslationBackend.value, companionAppSource.id);
    expect(entryTranslationSource.value, entryTranslationSourceUnset);
  });

  test("an unconfigured stored source is equivalent to unset", () async {
    await prefs.setString(entryTranslationSourceKey, "deepl");
    expect(hasEntryTranslationSource, isFalse);
    loadEntryTranslationSource();
    expect(entryTranslationSource.value, entryTranslationSourceUnset);
  });

  test("choosing after clearing marks the source configured again", () async {
    await setOfflineTranslationBackend(companionAppSource.id);
    await clearEntryTranslationSource();
    expect(hasEntryTranslationSource, isFalse);
    await setEntryTranslationSource("google");
    expect(hasEntryTranslationSource, isTrue);
    expect(prefs.getBool(entryTranslationSourceClearedKey), isNull);
    loadEntryTranslationSource();
    expect(entryTranslationSource.value, "google");
  });

  test(
    "explicit off-device entry source persists and is not overwritten",
    () async {
      await setEntryTranslationSource("google");
      expect(entryTranslationSource.value, "google");
      expect(prefs.getString(entryTranslationSourceKey), "google");

      // Switching the on-device backend must not clobber an active off-device source.
      await setOfflineTranslationBackend(companionAppSource.id);
      expect(entryTranslationSource.value, "google");

      loadEntryTranslationSource();
      expect(entryTranslationSource.value, "google");
    },
  );

  test("switching back to an on-device source clears the override", () async {
    await setEntryTranslationSource("google");
    await setEntryTranslationSource(companionAppSource.id);
    expect(entryTranslationSource.value, companionAppSource.id);
    expect(prefs.getString(entryTranslationSourceKey), isNull);
    expect(offlineTranslationBackend.value, companionAppSource.id);
  });

  test(
    "a superseded on-device selection does not overwrite a newer choice",
    () async {
      final slow = setEntryTranslationSource(companionAppSource.id);
      final fast = setEntryTranslationSource("google");
      await Future.wait([slow, fast]);
      expect(entryTranslationSource.value, "google");
      expect(prefs.getString(entryTranslationSourceKey), "google");
      loadEntryTranslationSource();
      expect(entryTranslationSource.value, "google");
    },
  );

  test("a superseded clear does not re-arm the cleared flag", () async {
    final slow = clearEntryTranslationSource();
    final fast = setEntryTranslationSource("google");
    await Future.wait([slow, fast]);
    expect(entryTranslationSource.value, "google");
    expect(prefs.getBool(entryTranslationSourceClearedKey), isNull);
    expect(hasEntryTranslationSource, isTrue);
    loadEntryTranslationSource();
    expect(entryTranslationSource.value, "google");
  });

  test(
    "changing the shared backend keeps an explicitly cleared entry unset",
    () async {
      await setEntryTranslationSource("google");
      await clearEntryTranslationSource();
      await setOfflineTranslationBackend(companionAppSource.id);
      expect(entryTranslationSource.value, entryTranslationSourceUnset);
      expect(hasEntryTranslationSource, isFalse);
    },
  );

  test(
    "a concurrent backend change does not cancel an entry-source clear",
    () async {
      await setEntryTranslationSource("google");
      final clear = clearEntryTranslationSource();
      await setOfflineTranslationBackend(companionAppSource.id);
      await clear;
      expect(entryTranslationSource.value, entryTranslationSourceUnset);
      expect(hasEntryTranslationSource, isFalse);
      expect(offlineTranslationBackend.value, companionAppSource.id);
    },
  );

  test(
    "a pending entry selection does not overwrite a later backend choice",
    () async {
      await setEntryTranslationSource("google");
      final selection = setEntryTranslationSource(companionAppSource.id);
      await setOfflineTranslationBackend(offlineSource.id);
      await selection;
      expect(offlineTranslationBackend.value, offlineSource.id);
      expect(prefs.getString(offlineTranslationBackendKey), offlineSource.id);
      expect(entryTranslationSource.value, offlineSource.id);
    },
  );

  test("consent acknowledgement persists", () async {
    expect(entryTranslationConsentAcknowledged, isFalse);
    await acknowledgeEntryTranslationConsent();
    expect(entryTranslationConsentAcknowledged, isTrue);
  });

  test("off-device sources are listed after on-device sources only when configured", () {
    final sources = availableEntryTranslationSources();
    final onDevice = sources.where((s) => s.isOnDevice).toList();
    final offDevice = sources.where((s) => !s.isOnDevice).toList();
    expect(sources.take(onDevice.length).toList(), onDevice);
    expect(sources.skip(onDevice.length).toList(), offDevice);
    expect(offDevice.map((s) => s.id), contains("google"));
  });
}
