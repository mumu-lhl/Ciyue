import "dart:ui" show Locale;

import "package:ciyue/src/generated/i18n/app_localizations.dart";

/// Locales passed to `MaterialApp.supportedLocales`, with English first.
///
/// When the language setting is `"system"`, Flutter resolves the device's
/// preferred locales with `basicLocaleListResolution`, which falls back to
/// `supportedLocales.first` when none match. gen-l10n sorts locales
/// alphabetically, so passing its list verbatim made any unsupported device
/// language (e.g. `pt-BR`) open in Bengali (`bn`) instead of English (issue
/// #998). English also matches the ARB template's fallback for untranslated
/// strings.
final List<Locale> appSupportedLocales = <Locale>[
  const Locale("en"),
  ...AppLocalizations.supportedLocales.where(
    (locale) => locale.languageCode != "en",
  ),
];

/// Parses a language setting such as `zh`, `zh_HK`, or `zh_Seal` into the
/// [Locale] handed to `MaterialApp`.
///
/// A four-letter subtag is a script code. gen-l10n names the generated
/// class after `Locale.toString()`, so the script must be title-cased
/// (`Seal`, not `seal`) for `lookupAppLocalizations` to resolve it.
Locale? localeFromLanguageCode(String? code) {
  if (code == null || code.isEmpty || code == "system") {
    return null;
  }
  final parts = code.split("_");
  if (parts.length == 1) {
    return Locale(parts[0]);
  }
  final subtag = parts[1];
  if (subtag.length == 4) {
    return Locale.fromSubtags(
      languageCode: parts[0],
      scriptCode: subtag[0].toUpperCase() + subtag.substring(1).toLowerCase(),
    );
  }
  return Locale.fromSubtags(languageCode: parts[0], countryCode: subtag);
}

/// Language code for features that talk to AI or translation providers.
///
/// `zh_Seal` is a decorative Chinese script, not a language providers know,
/// so those features use `zh`. `pt_BR` collapses to `pt` so providers that
/// distinguish regional targets (e.g. DeepL's `PT-BR`) get a supported code;
/// UI localization keeps the full `pt_BR` locale.
String functionalLanguageCode(String code) => switch (code) {
  "zh_Seal" => "zh",
  "pt_BR" => "pt",
  _ => code,
};
