import "package:ciyue/core/localization_delegates.dart";
import "package:ciyue/core/locale_utils.dart";
import "package:ciyue/models/language.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/appearance/language_selector.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  test("every locale the app ships has Material localizations", () {
    // Flutter translates most of the languages, but not all of them. A
    // locale it does not know leaves the widgets that depend on those
    // localizations without them, and they fail to build.
    const fallback = FallbackMaterialLocalizationsDelegate();

    for (final locale in AppLocalizations.supportedLocales) {
      final translated = GlobalMaterialLocalizations.delegate.isSupported(
        locale,
      );
      expect(
        translated || fallback.isSupported(locale),
        isTrue,
        reason:
            "The locale ${locale.toLanguageTag()} has no Material "
            "localizations: Flutter does not translate it and it is missing "
            "from the fallback list of FallbackMaterialLocalizationsDelegate.",
      );
    }
  });

  test("zh_Seal keeps its script subtag", () {
    expect(
      localeFromLanguageCode("zh_Seal"),
      Locale.fromSubtags(languageCode: "zh", scriptCode: "Seal"),
    );
    // The decorative script must not leak into provider-facing features.
    expect(functionalLanguageCode("zh_Seal"), "zh");
    expect(functionalLanguageCode("zh_HK"), "zh_HK");
  });

  test("regional UI locales normalize to provider-facing language codes", () {
    expect(localeFromLanguageCode("pt_BR"), const Locale("pt", "BR"));
    expect(functionalLanguageCode("pt_BR"), "pt");
    expect(functionalLanguageCode("pt"), "pt");
    expect(functionalLanguageCode("uk"), "uk");
    for (final code in ["pt", "uk"]) {
      expect(languageMap.containsKey(code), isTrue);
    }
  });

  testWidgets("zh_Seal builds with the real localization delegates", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: localeFromLanguageCode("zh_Seal"),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
          const FallbackMaterialLocalizationsDelegate(),
          const FallbackWidgetsLocalizationsDelegate(),
          const FallbackCupertinoLocalizationsDelegate(),
        ],
        home: Builder(
          builder: (context) => Text(AppLocalizations.of(context)!.home),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Text), findsOneWidget);
  });

  test("English is the first supported locale", () {
    expect(appSupportedLocales.first, const Locale("en"));
    expect(
      appSupportedLocales.map((locale) => locale.toString()).toSet(),
      AppLocalizations.supportedLocales
          .map((locale) => locale.toString())
          .toSet(),
    );
  });

  test("unsupported device locales fall back to English", () {
    for (final preferred in [
      const [Locale("ja")],
      const [Locale("ko", "KR")],
      const [Locale("it")],
      const [Locale("nl", "NL")],
      const [Locale("ja"), Locale("en")],
    ]) {
      expect(
        basicLocaleListResolution(preferred, appSupportedLocales),
        const Locale("en"),
        reason: "${preferred.first} has no UI translation",
      );
    }
  });

  test("supported device locales still resolve to their own language", () {
    expect(
      basicLocaleListResolution(const [
        Locale("fr", "CA"),
      ], appSupportedLocales),
      const Locale("fr"),
    );
    expect(
      basicLocaleListResolution(const [
        Locale("bn", "BD"),
      ], appSupportedLocales),
      const Locale("bn"),
    );
    expect(
      basicLocaleListResolution(const [
        Locale("pt", "BR"),
      ], appSupportedLocales),
      const Locale("pt", "BR"),
    );
    expect(
      basicLocaleListResolution(const [
        Locale("zh", "TW"),
      ], appSupportedLocales),
      const Locale("zh", "TW"),
    );
    expect(
      basicLocaleListResolution(const [
        Locale("en", "US"),
      ], appSupportedLocales),
      const Locale("en"),
    );
  });

  testWidgets("an unsupported device locale shows English UI", (tester) async {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.localesTestValue = const [Locale("ja")];
    addTearDown(binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: appSupportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(
          builder: (context) => Text(AppLocalizations.of(context)!.settings),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Localizations.localeOf(tester.element(find.byType(Text))),
      const Locale("en"),
    );
    expect(find.text("Settings"), findsOneWidget);
  });

  testWidgets("a pt-BR device locale shows Portuguese UI", (tester) async {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.localesTestValue = const [Locale("pt", "BR")];
    addTearDown(binding.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: appSupportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(
          builder: (context) => Text(AppLocalizations.of(context)!.settings),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Localizations.localeOf(tester.element(find.byType(Text))),
      const Locale("pt", "BR"),
    );
    expect(find.text("Configurações"), findsOneWidget);
  });

  test("the in-app language selector covers every shipped UI locale", () async {
    final locale = await AppLocalizations.delegate.load(const Locale("en"));
    final selectorCodes = supportedLanguageCodes.toSet();

    expect(selectorCodes.remove("system"), isTrue);
    expect(
      selectorCodes,
      appSupportedLocales.map((locale) => locale.toString()).toSet(),
    );
    for (final code in supportedLanguageCodes) {
      expect(
        nativeLanguageName(code, locale),
        isNot(code),
        reason: "$code is missing a native language name",
      );
    }
  });
}
