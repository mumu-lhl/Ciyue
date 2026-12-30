import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/cloud_sync/configuration.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  test("preferences allowlist loads every startup setting", () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    await initPrefs();

    for (final key in ["giviaFiles", "giviaMic"]) {
      await prefs.setBool(key, true);
      expect(prefs.getBool(key), isTrue);
      await prefs.remove(key);
      expect(prefs.getBool(key), isNull);
    }
    expect(Settings.new, returnsNormally);
    expect(preferencesAllowList, contains("dictionaryDarkReaderEnabled"));
    expect(preferencesAllowList, contains("searchPaneWidth"));
    expect(preferencesAllowList, contains("linuxTtsVoice"));
    expect(preferencesAllowList, contains("aiExplainWordManual"));
    expect(preferencesAllowList, contains("aiExplainSourceLanguage"));
    expect(preferencesAllowList, contains("aiExplainSourceLanguageMode"));
    // The Linux voice pref round-trips through the allowlisted
    // cache: set persists, clearing removes the key.
    await settings.setLinuxTtsVoice("test-voice");
    expect(settings.linuxTtsVoice, "test-voice");
    expect(prefs.getString("linuxTtsVoice"), "test-voice");
    await settings.setLinuxTtsVoice(null);
    expect(settings.linuxTtsVoice, isNull);
    expect(prefs.getString("linuxTtsVoice"), isNull);
    expect(
      preferencesAllowList,
      containsAll(CloudSyncConfigurationStore.preferenceKeys),
    );
    await prefs.setString(
      CloudSyncConfigurationStore.providerKey,
      CloudSyncProvider.sftp.name,
    );
    expect(
      prefs.getString(CloudSyncConfigurationStore.providerKey),
      CloudSyncProvider.sftp.name,
    );
  });
}
