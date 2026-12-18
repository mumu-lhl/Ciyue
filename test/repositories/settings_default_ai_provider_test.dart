import "dart:convert";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/ai_prompts.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/viewModels/ai_settings_view_model.dart";
import "package:ciyue/viewModels/home.dart";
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
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
  });

  setUp(() async {
    await SharedPreferencesAsync().clear();
    await prefs.reloadCache();
  });

  test("a fresh install starts on AI/ML API", () {
    expect(Settings().aiProvider, "aimlapi");
  });

  test("an explicitly chosen provider is kept", () async {
    await prefs.setString("aiProvider", "openai");
    expect(Settings().aiProvider, "openai");

    await prefs.setString("aiProvider", "deepseek");
    expect(Settings().aiProvider, "deepseek");
  });

  test("a user who configured the old OpenAI default without picking a "
      "provider stays on OpenAI", () async {
    await prefs.setString(
      "aiProviderConfigs",
      jsonEncode({
        "openai": {"model": "gpt-4o", "apiKey": "sk-test"},
      }),
    );
    expect(Settings().aiProvider, "openai");
  });

  group("saving a key through AI Settings", () {
    /// Types [apiKey] into AI Settings the way the settings page does and
    /// waits for the unawaited writes to reach the store.
    Future<void> enterApiKey(String apiKey) async {
      final homeModel = HomeModel();
      addTearDown(homeModel.searchController.dispose);
      addTearDown(homeModel.searchBarFocusNode.dispose);
      final viewModel = AISettingsViewModel(AIPrompts(), homeModel);
      addTearDown(viewModel.dispose);
      viewModel.setApiKey(apiKey);
      await pumpEventQueue();
    }

    test("a fresh install stays on AI/ML API after reloading", () async {
      await settings.reloadFromPrefs();
      expect(settings.aiProvider, "aimlapi");

      await enterApiKey("aiml-key");

      // Same path as the floating window's Settings.reloadFromPrefs().
      await settings.reloadFromPrefs();
      expect(settings.aiProvider, "aimlapi");
      expect(settings.getAiProviderConfig("aimlapi")["apiKey"], "aiml-key");

      // A cold start: a new Settings read back from the persisted store.
      expect(await SharedPreferencesAsync().getString("aiProvider"), "aimlapi");
      await prefs.reloadCache();
      final restarted = Settings();
      expect(restarted.aiProvider, "aimlapi");
      expect(restarted.getAiProviderConfig("aimlapi")["apiKey"], "aiml-key");
    });

    test("a saved provider choice is not overwritten", () async {
      await prefs.setString("aiProvider", "deepseek");
      await settings.reloadFromPrefs();

      await enterApiKey("deepseek-key");

      await settings.reloadFromPrefs();
      expect(settings.aiProvider, "deepseek");
      expect(Settings().aiProvider, "deepseek");
    });

    test("a user on the old OpenAI default keeps OpenAI", () async {
      await prefs.setString(
        "aiProviderConfigs",
        jsonEncode({
          "openai": {"model": "gpt-4o", "apiKey": "sk-test"},
        }),
      );
      await settings.reloadFromPrefs();
      expect(settings.aiProvider, "openai");

      await enterApiKey("sk-new");

      await settings.reloadFromPrefs();
      expect(settings.aiProvider, "openai");
      expect(settings.getAiProviderConfig("openai")["apiKey"], "sk-new");
    });
  });
}
