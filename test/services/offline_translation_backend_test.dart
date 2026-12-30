import "package:ciyue/core/app_globals.dart";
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
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          offlineTranslationBackendKey,
          legacyConversationExternalKey,
        },
      ),
    );
  });

  setUp(() async {
    await prefs.remove(offlineTranslationBackendKey);
    await prefs.remove(legacyConversationExternalKey);
    offlineTranslationBackend.value = offlineSource.id;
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
}
