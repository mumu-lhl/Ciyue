import "package:ciyue/core/app_globals.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group("language mapping", () {
    test("google codes", () {
      expect(mapLang(googleLangMap, "zh"), "zh-CN");
      expect(mapLang(googleLangMap, "zh_TW"), "zh-TW");
      expect(mapLang(googleLangMap, "en"), "en");
      expect(mapLang(googleLangMap, "auto"), "auto");
    });

    test("microsoft codes", () {
      expect(mapLang(microsoftLangMap, "zh"), "zh-Hans");
      expect(mapLang(microsoftLangMap, "zh_HK"), "zh-Hant");
      expect(mapLang(microsoftLangMap, "auto"), "");
    });

    test("deepl codes", () {
      expect(deeplTargetLang("zh"), "ZH");
      expect(deeplTargetLang("zh_TW"), "ZH");
      expect(deeplTargetLang("en"), "EN-US");
      expect(deeplTargetLang("pt"), "PT-BR");
      expect(deeplTargetLang("de"), "DE");
      expect(deeplSourceLang("auto"), "");
      expect(deeplSourceLang("en"), "EN");
      expect(deeplSourceLang("ja"), "JA");
    });

    test("baidu codes", () {
      expect(mapLang(baiduLangMap, "zh"), "zh");
      expect(mapLang(baiduLangMap, "zh_TW"), "cht");
      expect(mapLang(baiduLangMap, "ja"), "jp");
      expect(mapLang(baiduLangMap, "ko"), "kor");
      expect(mapLang(baiduLangMap, "fr"), "fra");
    });

    test("yandex codes", () {
      expect(mapLang(yandexLangMap, "zh"), "zh");
      expect(mapLang(yandexLangMap, "nb"), "no");
      expect(mapLang(yandexLangMap, "auto"), "");
    });

    test("deepl official codes use HANS/HANT", () {
      expect(deeplOfficialTargetLang("zh"), "ZH-HANS");
      expect(deeplOfficialTargetLang("zh_TW"), "ZH-HANT");
      expect(deeplOfficialTargetLang("zh_HK"), "ZH-HANT");
      expect(deeplOfficialTargetLang("en"), "EN-US");
      expect(deeplOfficialTargetLang("pt"), "PT-BR");
      expect(deeplOfficialSourceLang("auto"), "");
      expect(deeplOfficialSourceLang("zh"), "ZH-HANS");
      expect(deeplOfficialSourceLang("zh_TW"), "ZH-HANT");
      expect(deeplTargetLang("zh"), "ZH");
    });

    test("tencent codes", () {
      expect(mapLang(tencentLangMap, "zh"), "zh");
      expect(mapLang(tencentLangMap, "zh_TW"), "zh");
      expect(mapLang(tencentLangMap, "zh_HK"), "zh");
      expect(mapLang(tencentLangMap, "en"), "en");
    });

    test("joinFragments keeps CJK tight and spaces Latin", () {
      expect(joinFragments(["你好", "世界"]), "你好世界");
      expect(joinFragments(["こんにちは", "世界"]), "こんにちは世界");
      expect(joinFragments(["Hello ", "world"]), "Hello  world");
      expect(joinFragments(["Hello", "world"]), "Hello world");
      expect(joinFragments(["하나", "둘"]), "하나둘");
    });

    test("normalizeDetectedLanguage maps provider codes", () {
      expect(normalizeDetectedLanguage("zh-CN"), "zh");
      expect(normalizeDetectedLanguage("zh-Hans"), "zh");
      expect(normalizeDetectedLanguage("zh-TW"), "zh_TW");
      expect(normalizeDetectedLanguage("zh-Hant"), "zh_TW");
      expect(normalizeDetectedLanguage("zh-HK"), "zh_HK");
      expect(normalizeDetectedLanguage("en-US"), "en");
      expect(normalizeDetectedLanguage("ja"), "ja");
      expect(normalizeDetectedLanguage("xx-YY"), isNull);
      expect(normalizeDetectedLanguage(null), isNull);
      expect(normalizeDetectedLanguage(""), isNull);
    });
  });

  group("TranslationSourcesConfig", () {
    setUpAll(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      prefs = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: {
            "translationSourceOrder",
            "translationSourcesEnabled",
            "translationProvider",
          },
        ),
      );
    });

    setUp(() async {
      await prefs.remove("translationSourceOrder");
      await prefs.remove("translationSourcesEnabled");
    });

    test("default order contains all 30 sources", () {
      final order = TranslationSourcesConfig.loadOrder();
      expect(order.length, 30);
      expect(order.first, "yandexFree");
      expect(
        order,
        containsAll([
          "ai:gemini",
          "ai:deepseek",
          "ai:anthropic",
          "ai:agnes",
          "ai:aimlapi",
          "ai:martllm",
          "ai:trustedrouter",
          "ai:anubisrouter",
          "ai:aiapi-network",
          "ai:gmicloud",
          "ai:ollama",
          "google",
          "microsoft",
          "deeplFree",
          "baidu",
          "tencent",
          "volcengine",
          "yandexFree",
          "deeplx",
          "deepl",
          "googleCloud",
          "azure",
          "yandex",
        ]),
      );
    });

    test("default order puts preferred sources first, then free, AI, key", () {
      final order = TranslationSourcesConfig.loadOrder();
      // On the test host (non-Android) only yandexFree is in the preferred
      // set; bergamot and davidv are Android-only.
      expect(order.sublist(0, 7), [
        "yandexFree",
        "google",
        "microsoft",
        "deeplFree",
        "baidu",
        "tencent",
        "volcengine",
      ]);
      expect(order.sublist(7, 25).every((id) => id.startsWith("ai:")), isTrue);
      expect(order.sublist(25), [
        "deeplx",
        "deepl",
        "googleCloud",
        "azure",
        "yandex",
      ]);
    });

    test("Android default order puts bergamot, davidv, yandexFree first", () {
      final registry = <TranslationSource>[
        offlineSource,
        companionAppSource,
        ...allTranslationSources,
      ];
      expect(
        TranslationSourcesConfig.defaultOrder(registry: registry).sublist(0, 3),
        [offlineSource.id, companionAppSource.id, "yandexFree"],
      );
    });

    test("saved order equal to the old AI-first default migrates", () async {
      final expected = TranslationSourcesConfig.loadOrder();
      expect(expected.first, "yandexFree");
      final sources = allTranslationSources;
      final legacy = [
        for (final s in sources)
          if (s.isAi) s.id,
        for (final s in sources)
          if (!s.isAi && !s.requiresConfig) s.id,
        for (final s in sources)
          if (!s.isAi && s.requiresConfig) s.id,
      ];
      expect(legacy.first, startsWith("ai:"));
      await TranslationSourcesConfig.saveOrder(legacy);
      expect(TranslationSourcesConfig.loadOrder(), expected);
    });

    test("adding Bergamot migrates only the legacy AI-first default", () async {
      final registry = allTranslationSources
          .where((s) => s.id != offlineSource.id)
          .toList();
      final legacy = [
        for (final s in registry)
          if (s.isAi) s.id,
        for (final s in registry)
          if (!s.isAi && !s.requiresConfig) s.id,
        for (final s in registry)
          if (!s.isAi && s.requiresConfig) s.id,
      ];
      registry.insert(registry.indexWhere((s) => s.isAi), offlineSource);
      await TranslationSourcesConfig.saveOrder(legacy);
      expect(
        TranslationSourcesConfig.loadOrder(registry: registry),
        TranslationSourcesConfig.defaultOrder(registry: registry),
      );
      final custom = [legacy[1], legacy.first, ...legacy.skip(2)];
      await TranslationSourcesConfig.saveOrder(custom);
      expect(TranslationSourcesConfig.loadOrder(registry: registry), [
        ...custom,
        offlineSource.id,
      ]);
    });

    test("old default saved before MartLLM migrates", () async {
      // The exact order an existing user saved with 13 AI providers.
      const saved = [
        "ai:openai",
        "ai:gemini",
        "ai:deepseek",
        "ai:anthropic",
        "ai:openrouter",
        "ai:aimlapi",
        "ai:siliconflow",
        "ai:siliconflowcn",
        "ai:zhipu",
        "ai:xai",
        "ai:agnes",
        "ai:openai_compatible",
        "ai:ollama",
        "google",
        "microsoft",
        "deeplFree",
        "baidu",
        "tencent",
        "volcengine",
        "yandexFree",
        "deeplx",
        "deepl",
        "googleCloud",
        "azure",
        "yandex",
      ];
      final expected = TranslationSourcesConfig.loadOrder();
      await TranslationSourcesConfig.saveOrder(saved);
      expect(TranslationSourcesConfig.loadOrder(), expected);
    });

    test("customized order saved before a new provider is kept", () async {
      const saved = [
        "ai:gemini",
        "ai:openai",
        "ai:deepseek",
        "ai:anthropic",
        "ai:openrouter",
        "ai:aimlapi",
        "ai:siliconflow",
        "ai:siliconflowcn",
        "ai:zhipu",
        "ai:xai",
        "ai:agnes",
        "ai:openai_compatible",
        "ai:ollama",
        "google",
        "microsoft",
        "deeplFree",
        "baidu",
        "tencent",
        "volcengine",
        "yandexFree",
        "deeplx",
        "deepl",
        "googleCloud",
        "azure",
        "yandex",
      ];
      await TranslationSourcesConfig.saveOrder(saved);
      expect(TranslationSourcesConfig.loadOrder(), [
        ...saved,
        "ai:martllm",
        "ai:trustedrouter",
        "ai:anubisrouter",
        "ai:aiapi-network",
        "ai:gmicloud",
      ]);
    });

    test("saved order is respected and new sources appended", () async {
      await TranslationSourcesConfig.saveOrder(["baidu", "google"]);
      final order = TranslationSourcesConfig.loadOrder();
      expect(order.first, "baidu");
      expect(order[1], "google");
      expect(order.length, 30);
    });

    test("round-trip enabled list", () async {
      await TranslationSourcesConfig.saveEnabled(["google", "baidu"]);
      expect(TranslationSourcesConfig.loadEnabled(), ["google", "baidu"]);
    });

    test("unknown ids are filtered out", () async {
      await TranslationSourcesConfig.saveEnabled(["nope", "google"]);
      expect(TranslationSourcesConfig.loadEnabled(), ["google"]);
    });

    test("saved order and enabled lists are deduped", () async {
      await TranslationSourcesConfig.saveOrder([
        "google",
        "google",
        "baidu",
        "baidu",
      ]);
      final order = TranslationSourcesConfig.loadOrder();
      expect(order.where((id) => id == "google").length, 1);
      expect(order.where((id) => id == "baidu").length, 1);
      expect(order.first, "google");

      await TranslationSourcesConfig.saveEnabled(["google", "google"]);
      expect(TranslationSourcesConfig.loadEnabled(), ["google"]);
    });

    // Registry as seen on Android: both on-device sources inserted before AI.
    List<TranslationSource> androidRegistry() {
      final registry = allTranslationSources.toList();
      final insertAt = registry.indexWhere((s) => s.isAi);
      registry.insertAll(insertAt, [offlineSource, companionAppSource]);
      return registry;
    }

    test(
      "adding companion app migrates only the legacy AI-first default",
      () async {
        final registry = androidRegistry();
        final legacy = [
          for (final s in allTranslationSources)
            if (s.isAi) s.id,
          for (final s in allTranslationSources)
            if (!s.isAi && !s.requiresConfig) s.id,
          for (final s in allTranslationSources)
            if (!s.isAi && s.requiresConfig) s.id,
        ];
        await TranslationSourcesConfig.saveOrder(legacy);
        expect(
          TranslationSourcesConfig.loadOrder(registry: registry),
          TranslationSourcesConfig.defaultOrder(registry: registry),
        );

        final custom = [legacy[1], legacy.first, ...legacy.skip(2)];
        await TranslationSourcesConfig.saveOrder(custom);
        expect(TranslationSourcesConfig.loadOrder(registry: registry), [
          ...custom,
          offlineSource.id,
          companionAppSource.id,
        ]);
      },
    );
  });

  group("source registry", () {
    test("all sources have unique ids and names", () {
      final ids = allTranslationSources.map((s) => s.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final s in allTranslationSources) {
        expect(s.name, isNotEmpty);
        expect(translationSourceById(s.id)?.id, s.id);
      }
    });

    test("free sources need no config; key sources do", () {
      for (final id in [
        "google",
        "microsoft",
        "baidu",
        "tencent",
        "volcengine",
        "yandexFree",
        "deeplFree",
      ]) {
        final s = translationSourceById(id)!;
        expect(s.requiresConfig, isFalse, reason: id);
        expect(s.isConfigured, isTrue, reason: id);
      }
      for (final id in ["deeplx", "deepl", "googleCloud", "azure", "yandex"]) {
        expect(translationSourceById(id)!.requiresConfig, isTrue, reason: id);
      }
    });

    test("each AI provider is its own source", () {
      final aiSources = allTranslationSources.where((s) => s.isAi).toList();
      expect(aiSources.length, 18);
      expect(aiSources.first.id, "ai:openai");
      expect(translationSourceById("ai:deepseek")!.name, contains("DeepSeek"));
      expect(translationSourceById("ai:agnes")!.name, contains("Agnes AI"));
      expect(translationSourceById("ai:aimlapi")!.name, contains("AI/ML API"));
      expect(translationSourceById("ai:martllm")!.name, contains("MartLLM"));
      expect(
        translationSourceById("ai:trustedrouter")!.name,
        contains("TrustedRouter"),
      );
      expect(
        translationSourceById("ai:anubisrouter")!.name,
        contains("Anubis Router"),
      );
      expect(
        translationSourceById("ai:aiapi-network")!.name,
        contains("AI API (aiapi.network)"),
      );
      expect(translationSourceById("ai:gmicloud")!.name, contains("GMI Cloud"));
      for (final s in aiSources) {
        expect(s.requiresConfig, isTrue, reason: s.id);
      }
      expect(translationSourceById("google")!.isAi, isFalse);
    });

    test("legacy ai id migrates to the current provider source", () {
      expect(migrateSourceId("google"), "google");
      expect(migrateSourceId("ai:openai"), "ai:openai");
    });

    test("on-device sources are Bergamot and the companion app only", () {
      expect(offlineSource.isOnDevice, isTrue);
      expect(companionAppSource.isOnDevice, isTrue);
      expect(companionAppSource.id, "davidv");
      expect(companionAppSource.requiresConfig, isFalse);
      expect(companionAppSource.isAi, isFalse);
      for (final s in allTranslationSources) {
        if (s.id == offlineSource.id || s.id == companionAppSource.id) continue;
        expect(s.isOnDevice, isFalse, reason: s.id);
      }
    });
  });
}
