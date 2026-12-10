import "dart:convert";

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
}
