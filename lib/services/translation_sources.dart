import "dart:convert";

import "package:ciyue/services/proton_translate.dart";
import "package:simple_secure_storage/simple_secure_storage.dart";

import "dart:io" show Platform;

import "package:ciyue/services/bergamot/local_engine.dart";

import "dart:math" as math;

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/http_client.dart";
import "package:ciyue/models/translation_result.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart"
    show ModelProviderManager, isAiProviderConfigured;
import "package:ciyue/services/offline_translator.dart" show offlineText;
import "package:ciyue/services/translation.dart";
import "package:material_ui/material_ui.dart";

/// Local Bergamot WASM engine, running inside this app on Android.
class OfflineTranslatorSource extends TranslationSource {
  const OfflineTranslatorSource();
  @override
  String get id => "bergamot";
  @override
  String get name => "Bergamot (offline)";
  @override
  bool get requiresConfig => false;
  @override
  bool get isConfigured => Platform.isAndroid;
  @override
  bool get isOnDevice => true;

  Future<List<String>> batch(List<String> texts, String from, String to) =>
      translateLocally(texts, from, to);

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    if (text.trim().isEmpty) return TranslationResult(text: text);
    final from = sourceLanguage == "auto"
        ? await identifyLanguage(text)
        : sourceLanguage;
    final lines = text.split("\n");
    final values = await batch(
      lines.where((line) => line.trim().isNotEmpty).toList(),
      from,
      targetLanguage,
    );
    var i = 0;
    return TranslationResult(
      text: lines
          .map((line) => line.trim().isEmpty ? line : values[i++])
          .join("\n"),
      detectedLanguage: sourceLanguage == "auto" ? from : null,
    );
  }
}

const offlineSource = OfflineTranslatorSource();

/// External `dev.davidv.translator` companion app, reached over AIDL.
/// The text leaves this app's process but stays on the same device (offline,
/// no per-use fee), so it is on-device in the [TranslationSource.isOnDevice]
/// sense.
class CompanionAppSource extends TranslationSource {
  const CompanionAppSource();
  @override
  String get id => "davidv";
  @override
  String get name => "Offline Translator (davidv)";
  @override
  bool get requiresConfig => false;
  @override
  bool get isConfigured => Platform.isAndroid;
  @override
  bool get isOnDevice => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    if (text.trim().isEmpty) return TranslationResult(text: text);
    return TranslationResult(
      text: await offlineText(text, sourceLanguage, targetLanguage),
    );
  }
}

const companionAppSource = CompanionAppSource();

/// Unified preference for the on-device offline translation backend.
const offlineTranslationBackendKey = "offlineTranslationBackend";
const legacyConversationExternalKey = "conversationExternal";

/// Explicitly chosen off-device source for entry translation, or absent to
/// follow [offlineTranslationBackend]. Only non-on-device sources are stored
/// here; choosing an on-device source delegates to [setOfflineTranslationBackend].
const entryTranslationSourceKey = "entryTranslationSource";

/// Set when the user explicitly chooses "Not set" as the default entry
/// translation source. Kept separate from [offlineTranslationBackendKey] so
/// clearing the entry default does not reset the shared on-device backend used
/// by the offline and conversation pages.
const entryTranslationSourceClearedKey = "entryTranslationSourceCleared";

/// Set once the user accepts the first-time off-device consent prompt.
const entryTranslationConsentKey = "entryTranslationOffDeviceConsent";

/// Shared selection of which on-device backend the offline translation UIs
/// use: [offlineSource.id] (Bergamot) or [companionAppSource.id] (davidv).
/// Centralizing it removes the four independent `external` booleans that used
/// to drift between entry translation, the offline page and conversation.
final offlineTranslationBackend = ValueNotifier<String>(offlineSource.id);

/// Resolves the backend from prefs, migrating the legacy `conversationExternal`
/// boolean (which was the only persisted toggle and defaulted to true in the
/// conversation page). Call once after `initPrefs()`.
void loadOfflineTranslationBackend() {
  final stored = prefs.getString(offlineTranslationBackendKey);
  if (stored != null &&
      (stored == companionAppSource.id || stored == offlineSource.id)) {
    offlineTranslationBackend.value = stored;
    return;
  }
  final legacy = prefs.getBool(legacyConversationExternalKey);
  offlineTranslationBackend.value = legacy == true
      ? companionAppSource.id
      : offlineSource.id;
}

/// Sentinel for "the user has not chosen a default entry translation source
/// yet". Distinct from any real source id so a fresh install can be told apart
/// from an explicit choice of Bergamot (the on-device default).
const entryTranslationSourceUnset = "";

/// Effective source for entry translation: either an explicit off-device
/// source (persisted in [entryTranslationSourceKey]), the shared on-device
/// backend, or [entryTranslationSourceUnset] when the user has never chosen
/// one. Lives here so switching the on-device backend keeps entry translation
/// in sync when no off-device source is selected.
final entryTranslationSource = ValueNotifier<String>(
  entryTranslationSourceUnset,
);

/// Serializes writes to the entry-source / shared-backend preferences. A single
/// token cannot satisfy both "a backend change must not cancel an in-flight
/// 'Not set' clear" and "a stale selection must not clobber a newer backend",
/// so run all three operations in arrival order without interleaving awaits.
/// When nothing is in flight, [write] starts synchronously (important for
/// callers that do not await the returned future).
Future<void>? _activeTranslationSourceWrite;

Future<void> _serializeTranslationSourceWrite(
  Future<void> Function() write,
) async {
  while (_activeTranslationSourceWrite != null) {
    try {
      await _activeTranslationSourceWrite;
    } catch (_) {}
  }
  final done = write();
  _activeTranslationSourceWrite = done;
  try {
    await done;
  } finally {
    _activeTranslationSourceWrite = null;
  }
}

/// Whether the user has an explicitly chosen, currently usable default entry
/// translation source. A stored off-device source whose key was later removed
/// does not count, so the one-tap gate guides the user to settings instead of
/// silently dispatching the shared backend. Legacy `conversationExternal`
/// migration sets [offlineTranslationBackend] in memory without writing a
/// preference, so those users are still guided to pick a source once.
bool get hasEntryTranslationSource {
  if (prefs.getBool(entryTranslationSourceClearedKey) == true) return false;
  final stored = prefs.getString(entryTranslationSourceKey);
  if (stored != null) {
    return translationSourceById(stored)?.isConfigured == true;
  }
  return prefs.getString(offlineTranslationBackendKey) != null;
}

void loadEntryTranslationSource() {
  final stored = prefs.getString(entryTranslationSourceKey);
  if (stored != null && translationSourceById(stored)?.isConfigured == true) {
    entryTranslationSource.value = stored;
  } else if (prefs.getBool(entryTranslationSourceClearedKey) == true) {
    entryTranslationSource.value = entryTranslationSourceUnset;
  } else if (prefs.getString(offlineTranslationBackendKey) != null) {
    entryTranslationSource.value = offlineTranslationBackend.value;
  } else {
    entryTranslationSource.value = entryTranslationSourceUnset;
  }
}

/// Switches entry translation to [id]. On-device ids delegate to the shared
/// backend (clearing any off-device override); off-device ids are persisted
/// explicitly and require prior consent from the caller.
Future<void> setEntryTranslationSource(String id) =>
    _serializeTranslationSourceWrite(() => _writeEntryTranslationSource(id));

Future<void> _writeEntryTranslationSource(String id) async {
  await prefs.remove(entryTranslationSourceClearedKey);
  // The two on-device backends are Android-only and absent from the registry
  // on desktop, but remain valid targets for the shared backend.
  if (id == offlineSource.id ||
      id == companionAppSource.id ||
      (translationSourceById(id)?.isOnDevice ?? false)) {
    await prefs.remove(entryTranslationSourceKey);
    await _writeOfflineTranslationBackend(id);
    entryTranslationSource.value = id;
    return;
  }
  assert(translationSourceById(id)?.isConfigured == true);
  await prefs.setString(entryTranslationSourceKey, id);
  entryTranslationSource.value = id;
}

/// Returns entry translation to the unset state (fresh-install behaviour)
/// without changing the shared on-device backend used by other pages.
Future<void> clearEntryTranslationSource() =>
    _serializeTranslationSourceWrite(_writeClearEntryTranslationSource);

Future<void> _writeClearEntryTranslationSource() async {
  await prefs.remove(entryTranslationSourceKey);
  await prefs.setBool(entryTranslationSourceClearedKey, true);
  entryTranslationSource.value = entryTranslationSourceUnset;
}

Future<void> setOfflineTranslationBackend(String id) =>
    _serializeTranslationSourceWrite(() => _writeOfflineTranslationBackend(id));

Future<void> _writeOfflineTranslationBackend(String id) async {
  assert(id == offlineSource.id || id == companionAppSource.id);
  offlineTranslationBackend.value = id;
  await prefs.setString(offlineTranslationBackendKey, id);
  // Follow the on-device backend unless an off-device source is active or an
  // explicit "Not set" choice is in effect.
  if (prefs.getBool(entryTranslationSourceClearedKey) != true &&
      (translationSourceById(entryTranslationSource.value)?.isOnDevice ??
          true)) {
    entryTranslationSource.value = id;
  }
}

bool get entryTranslationConsentAcknowledged =>
    prefs.getBool(entryTranslationConsentKey) ?? false;

Future<void> acknowledgeEntryTranslationConsent() async =>
    prefs.setBool(entryTranslationConsentKey, true);

/// Sources offered in the entry-translation source picker: all configured
/// sources, on-device first.
List<TranslationSource> availableEntryTranslationSources() {
  final all = allTranslationSources.where((s) => s.isConfigured).toList();
  return [
    ...all.where((s) => s.isOnDevice),
    ...all.where((s) => !s.isOnDevice),
  ];
}

/// A single translation source in the multi-source system.
///
/// Implementations are protocol adapters ported from kiss-translator
/// (https://github.com/fishjar/kiss-translator), LLM sources excluded.
abstract class TranslationSource {
  const TranslationSource();

  /// Stable id used in prefs (order/enabled lists).
  String get id;

  /// Display name shown in result cards and settings.
  String get name;

  /// Whether this source needs user configuration (API key / URL)
  /// before it can run.
  bool get requiresConfig;

  /// Whether this is an AI provider source (renders markdown output).
  bool get isAi => id.startsWith("ai:");

  /// Whether the text stays on this device (cross-process calls to a local
  /// companion app are still on-device: no network, no per-use fee).
  /// Used as the single criterion for offline availability and the first-time
  /// consent prompt before sending entry text off the device.
  bool get isOnDevice => false;

  bool get isConfigured;

  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  });
}

/// Map Ciyue's internal language codes (`auto`, `en`, `zh`, `zh_HK`,
/// `zh_TW`, `ja`, ...) to a provider's codes. Unknown codes pass through.
String mapLang(Map<String, String> table, String code) => table[code] ?? code;

/// Join translated sentence fragments. Providers split results into
/// fragments that carry their own spacing in space-separated
/// languages; blindly joining with " " inserts spurious spaces
/// between every fragment of Chinese/Japanese/Korean output.
String joinFragments(Iterable<String> fragments) {
  final list = fragments.toList();
  final joined = list.join();
  final hasCjk = joined.runes.any(
    (r) =>
        (r >= 0x2E80 && r <= 0x9FFF) || // CJK radicals + ideographs
        (r >= 0xF900 && r <= 0xFAFF) || // CJK compatibility ideographs
        (r >= 0x3040 && r <= 0x30FF) || // Hiragana + Katakana
        (r >= 0xAC00 && r <= 0xD7AF), // Hangul syllables
  );
  return hasCjk ? joined : list.join(" ");
}

/// Normalize a provider-reported detected language code (e.g.
/// "zh-CN", "zh-Hant", "en-US") to an app language code, or null
/// when it doesn't correspond to a language the app offers.
String? normalizeDetectedLanguage(String? code) {
  if (code == null || code.isEmpty) return null;
  final c = code.toLowerCase().replaceAll("_", "-");
  if (c == "zh" || c == "zh-cn" || c == "zh-hans") return "zh";
  if (c == "zh-tw" || c == "zh-hant") return "zh_TW";
  if (c == "zh-hk") return "zh_HK";
  final base = c.split("-").first;
  if (base == "no") return "nb";
  return languageMap.containsKey(base) ? base : null;
}

const googleLangMap = {"zh": "zh-CN", "zh_HK": "zh-TW", "zh_TW": "zh-TW"};

const microsoftLangMap = {
  "zh": "zh-Hans",
  "zh_HK": "zh-Hant",
  "zh_TW": "zh-Hant",
  "auto": "",
};

const deeplLangMap = {"zh": "ZH", "zh_HK": "ZH", "zh_TW": "ZH"};

/// DeepL uses region-specific codes for some target languages.
String deeplTargetLang(String code) {
  switch (code) {
    case "en":
      return "EN-US";
    case "pt":
      return "PT-BR";
    default:
      return mapLang(deeplLangMap, code).toUpperCase();
  }
}

String deeplSourceLang(String code) {
  if (code == "auto") return "";
  return mapLang(deeplLangMap, code).toUpperCase();
}

/// Language codes for the *official* DeepL API: plain "ZH" means
/// Simplified Chinese there, so Chinese variants need the explicit
/// ZH-HANS / ZH-HANT codes (unlike DeepL Free, which uses ZH plus a
/// regional variant).
String deeplOfficialTargetLang(String code) {
  switch (code) {
    case "zh":
      return "ZH-HANS";
    case "zh_HK":
    case "zh_TW":
      return "ZH-HANT";
    default:
      return deeplTargetLang(code);
  }
}

String deeplOfficialSourceLang(String code) {
  switch (code) {
    case "auto":
      return "";
    case "zh":
      return "ZH-HANS";
    case "zh_HK":
    case "zh_TW":
      return "ZH-HANT";
    default:
      return deeplSourceLang(code);
  }
}

const baiduLangMap = {
  "zh": "zh",
  "zh_HK": "cht",
  "zh_TW": "cht",
  "ja": "jp",
  "ko": "kor",
  "fr": "fra",
  "es": "spa",
  "bg": "bul",
  "ca": "cat",
  "nb": "nor",
  "hi": "mai",
  "fa": "per",
  "ta": "tam",
  "vi": "vie",
};

const tencentLangMap = {"zh": "zh", "zh_HK": "zh", "zh_TW": "zh"};

const volcengineLangMap = {"zh": "zh", "zh_HK": "zh", "zh_TW": "zh-Hant"};

const yandexLangMap = {
  "zh": "zh",
  "zh_HK": "zh",
  "zh_TW": "zh",
  "nb": "no",
  "auto": "",
};

/// Google Translate free web endpoint (client=gtx), as used by
/// kiss-translator's "Google" source.
class GoogleFreeSource extends TranslationSource {
  const GoogleFreeSource();

  @override
  String get id => "google";

  @override
  String get name => "Google";

  @override
  bool get requiresConfig => false;

  @override
  bool get isConfigured => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await AppHttp.get(
      "https://translate.googleapis.com/translate_a/single",
      query: {
        "client": "gtx",
        "dt": "t",
        "dj": 1,
        "ie": "UTF-8",
        "sl": mapLang(googleLangMap, sourceLanguage),
        "tl": mapLang(googleLangMap, targetLanguage),
        "q": text,
      },
    );
    final body = response.data;
    final sentences = body["sentences"] as List?;
    if (sentences == null) {
      throw Exception("Unexpected Google response");
    }
    final translated = joinFragments(
      sentences.map((s) => (s as Map)["trans"] as String? ?? ""),
    );
    return TranslationResult(
      text: translated,
      detectedLanguage: normalizeDetectedLanguage(body["src"] as String?),
    );
  }
}

/// Microsoft Edge translate endpoint (no auth), kiss-translator's
/// "Microsoft" source.
class MicrosoftFreeSource extends TranslationSource {
  const MicrosoftFreeSource();

  @override
  String get id => "microsoft";

  @override
  String get name => "Microsoft";

  @override
  bool get requiresConfig => false;

  @override
  bool get isConfigured => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await AppHttp.post(
      "https://edge.microsoft.com/translate/translatetext",
      query: {
        "from": mapLang(microsoftLangMap, sourceLanguage),
        "to": mapLang(microsoftLangMap, targetLanguage),
        "isEnterpriseClient": false,
      },
      data: jsonEncode([text]),
    );
    final body = response.data as List;
    final first = body.first as Map;
    final translations = first["translations"] as List;
    final translated = joinFragments(
      translations.map((t) => (t as Map)["text"] as String? ?? ""),
    );
    final detected =
        (first["detectedLanguage"] as Map?)?["language"] as String?;
    return TranslationResult(
      text: translated,
      detectedLanguage: normalizeDetectedLanguage(detected),
    );
  }
}

/// Baidu Translate web endpoint (fanyi.baidu.com/transapi).
class BaiduFreeSource extends TranslationSource {
  const BaiduFreeSource();

  @override
  String get id => "baidu";

  @override
  String get name => "Baidu";

  @override
  bool get requiresConfig => false;

  @override
  bool get isConfigured => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final form =
        "from=${Uri.encodeQueryComponent(mapLang(baiduLangMap, sourceLanguage))}"
        "&to=${Uri.encodeQueryComponent(mapLang(baiduLangMap, targetLanguage))}"
        "&query=${Uri.encodeQueryComponent(text)}"
        "&source=txt";
    final response = await AppHttp.post(
      "https://fanyi.baidu.com/transapi",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded; charset=UTF-8",
        "User-Agent":
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
            "AppleWebKit/537.36 (KHTML, like Gecko) "
            "Chrome/110.0.0.0 Safari/537.36",
      },
      data: form,
    );
    final body = response.data;
    final type = body["type"];
    if (type == 2) {
      final data = body["data"] as List;
      final translated = joinFragments(
        data.map((d) => (d as Map)["dst"] as String? ?? ""),
      );
      return TranslationResult(text: translated);
    } else if (type == 1) {
      // Dictionary-style result for single words.
      final result = json.decode(body["result"] as String) as Map;
      final content = (result["content"] as List).first as Map;
      final mean = ((content["mean"] as List).first as Map)["cont"] as Map;
      return TranslationResult(text: mean.keys.first as String);
    }
    throw Exception("Unexpected Baidu response: $body");
  }
}

/// Tencent TransMart web endpoint (transmart.qq.com/api/imt).
class TencentFreeSource extends TranslationSource {
  const TencentFreeSource();

  @override
  String get id => "tencent";

  @override
  String get name => "Tencent";

  @override
  bool get requiresConfig => false;

  @override
  bool get isConfigured => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await AppHttp.post(
      "https://transmart.qq.com/api/imt",
      headers: {
        "Content-Type": "application/json",
        "User-Agent":
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
            "AppleWebKit/537.36 (KHTML, like Gecko) "
            "Chrome/110.0.0.0 Safari/537.36",
        "Referer": "https://transmart.qq.com/zh-CN/index",
      },
      data: jsonEncode({
        "header": {
          "fn": "auto_translation",
          "client_key":
              "browser-chrome-110.0.0-Mac OS-"
              "df4bd4c5-a65d-44b2-a40f-42f34f3535f2-1677486696487",
        },
        "type": "plain",
        "model_category": "normal",
        "source": {
          "text_list": [text],
          "lang": mapLang(tencentLangMap, sourceLanguage),
        },
        "target": {"lang": mapLang(tencentLangMap, targetLanguage)},
      }),
    );
    final body = response.data;
    final list = body["auto_translation"] as List?;
    if (list == null || list.isEmpty) {
      throw Exception("Unexpected Tencent response");
    }
    return TranslationResult(text: joinFragments(list.cast<String>()));
  }
}

/// Volcengine (ByteDance) web translate endpoint (crx API).
class VolcengineFreeSource extends TranslationSource {
  const VolcengineFreeSource();

  @override
  String get id => "volcengine";

  @override
  String get name => "Volcengine";

  @override
  bool get requiresConfig => false;

  @override
  bool get isConfigured => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await AppHttp.post(
      "https://translate.volcengine.com/crx/translate/v1",
      data: jsonEncode({
        "source_language": mapLang(volcengineLangMap, sourceLanguage),
        "target_language": mapLang(volcengineLangMap, targetLanguage),
        "text": text,
      }),
    );
    final body = response.data;
    final translated = body["translation"] as String?;
    if (translated == null) {
      throw Exception("Unexpected Volcengine response");
    }
    return TranslationResult(text: translated);
  }
}

/// Yandex Translate free endpoint (translate.yandex.net, android srv).
class YandexFreeSource extends TranslationSource {
  const YandexFreeSource();

  @override
  String get id => "yandexFree";

  @override
  String get name => "Yandex (Free)";

  @override
  bool get requiresConfig => false;

  @override
  bool get isConfigured => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final random = math.Random();
    final idBuffer = StringBuffer();
    for (var i = 0; i < 32; i++) {
      idBuffer.write(random.nextInt(16).toRadixString(16));
    }
    final response = await AppHttp.post(
      "https://translate.yandex.net/api/v1/tr.json/translate",
      query: {
        "id": "${idBuffer.toString()}-0-0",
        "srv": "android",
        "source_lang": mapLang(yandexLangMap, sourceLanguage),
        "target_lang": mapLang(yandexLangMap, targetLanguage),
        "text": text,
      },
    );
    final body = response.data;
    final list = body["text"] as List?;
    if (list == null || list.isEmpty) {
      throw Exception("Unexpected Yandex response: $body");
    }
    return TranslationResult(text: list.first as String);
  }
}

/// DeepL free web endpoint (www2.deepl.com JSON-RPC, iOS client
/// impersonation + timestamp signature, as in kiss-translator).
/// Returns up to 3 alternative translations when available.
class DeepLFreeSource extends TranslationSource {
  const DeepLFreeSource();

  static int _requestId = 10000;

  @override
  String get id => "deeplFree";

  @override
  String get name => "DeepL (Free)";

  @override
  bool get requiresConfig => false;

  @override
  bool get isConfigured => true;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    // DeepL anti-bot check: the timestamp must be divisible by the
    // number of "i" characters in the text (+1).
    final iCount = "i".allMatches(text).length + 1;
    var timestamp = DateTime.now().millisecondsSinceEpoch;
    timestamp = timestamp + (iCount - (timestamp % iCount));
    _requestId++;

    final to = deeplTargetLang(targetLanguage);
    final body = {
      "jsonrpc": "2.0",
      "method": "LMT_handle_texts",
      "params": {
        "splitting": "newlines",
        "lang": {
          "target_lang": to,
          // The web endpoint expects "auto" for auto-detect, not ""
          // (the empty value is only for the official API, which
          // omits the field instead).
          "source_lang_user_selected": sourceLanguage == "auto"
              ? "auto"
              : deeplSourceLang(sourceLanguage),
        },
        "commonJobParams": {
          "wasSpoken": false,
          "transcribe_as": "",
          if (targetLanguage == "zh") "regionalVariant": "zh-Hans",
          if (targetLanguage == "zh_TW" || targetLanguage == "zh_HK")
            "regionalVariant": "zh-Hant",
        },
        "id": _requestId,
        "timestamp": timestamp,
        "texts": [
          {"text": text, "requestAlternatives": 3},
        ],
      },
    };

    final response = await AppHttp.post(
      "https://www2.deepl.com/jsonrpc",
      headers: {
        "Content-Type": "application/json",
        "Accept": "*/*",
        "x-app-os-name": "iOS",
        "x-app-os-version": "16.3.0",
        "Accept-Language": "en-US,en;q=0.9",
        "x-app-device": "iPhone13,2",
        "User-Agent": "DeepL-iOS/2.9.1 iOS 16.3.0 (iPhone13,2)",
        "x-app-build": "510265",
        "x-app-version": "2.9.1",
      },
      data: jsonEncode(body),
    );
    final result = (response.data as Map)["result"] as Map?;
    final texts = result?["texts"] as List?;
    if (texts == null || texts.isEmpty) {
      throw Exception("Unexpected DeepL response");
    }
    final first = texts.first as Map;
    final alternatives = (first["alternatives"] as List? ?? [])
        .map((a) => (a as Map)["text"] as String? ?? "")
        .where((t) => t.isNotEmpty)
        .toList();
    return TranslationResult(
      text: first["text"] as String,
      alternatives: alternatives,
    );
  }
}

class ProtonSource extends TranslationSource {
  const ProtonSource();

  static const _key = "protonTranslateApiKey";
  static const _configured = "protonTranslateConfigured";

  @override
  String get id => "proton";
  @override
  String get name => "Proton Translate API";
  @override
  bool get requiresConfig => true;
  @override
  bool get isConfigured => prefs.getBool(_configured) ?? false;

  Future<void> setKey(String value) async {
    final key = value.trim();
    if (key.isEmpty) {
      await SimpleSecureStorage.delete(_key);
    } else {
      await SimpleSecureStorage.write(_key, key);
    }
    await prefs.setBool(_configured, key.isNotEmpty);
  }

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final key = await SimpleSecureStorage.read(_key);
    if (key == null || key.isEmpty) {
      await prefs.setBool(_configured, false);
      throw StateError("Missing Lumo API key");
    }
    final result = await protonTranslate(
      key,
      text,
      sourceLanguage,
      targetLanguage,
    );
    return TranslationResult(
      text: result.text,
      detectedLanguage: sourceLanguage == "auto"
          ? normalizeDetectedLanguage(result.source)
          : null,
    );
  }
}

/// DeepL official API (api-free.deepl.com / api.deepl.com).
/// Free keys end with ":fx" and use the free endpoint.
class DeepLSource extends TranslationSource {
  const DeepLSource();

  @override
  String get id => "deepl";

  @override
  String get name => "DeepL";

  @override
  bool get requiresConfig => true;

  @override
  bool get isConfigured => (settings.deeplApiKey ?? "").isNotEmpty;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final key = settings.deeplApiKey!;
    final host = key.endsWith(":fx")
        ? "https://api-free.deepl.com"
        : "https://api.deepl.com";
    final source = deeplOfficialSourceLang(sourceLanguage);
    final response = await AppHttp.post(
      "$host/v2/translate",
      headers: {
        "Content-Type": "application/json",
        "Authorization": "DeepL-Auth-Key $key",
      },
      data: jsonEncode({
        "text": [text],
        "target_lang": deeplOfficialTargetLang(targetLanguage),
        if (source.isNotEmpty) "source_lang": source,
      }),
    );
    final translations = (response.data as Map)["translations"] as List;
    return TranslationResult(
      text: (translations.first as Map)["text"] as String,
    );
  }
}

/// Google Cloud Translation API (requires API key).
class GoogleCloudSource extends TranslationSource {
  const GoogleCloudSource();

  @override
  String get id => "googleCloud";

  @override
  String get name => "Google Cloud";

  @override
  bool get requiresConfig => true;

  @override
  bool get isConfigured => (settings.googleCloudApiKey ?? "").isNotEmpty;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await AppHttp.post(
      "https://translation.googleapis.com/language/translate/v2",
      headers: {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": settings.googleCloudApiKey!,
      },
      data: jsonEncode({
        "q": [text],
        "target": mapLang(googleLangMap, targetLanguage),
        "format": "text",
        if (sourceLanguage != "auto")
          "source": mapLang(googleLangMap, sourceLanguage),
      }),
    );
    final translations =
        ((response.data as Map)["data"] as Map)["translations"] as List;
    return TranslationResult(
      text: (translations.first as Map)["translatedText"] as String,
    );
  }
}

/// Microsoft Azure Translator (requires key + region).
class AzureSource extends TranslationSource {
  const AzureSource();

  @override
  String get id => "azure";

  @override
  String get name => "Azure";

  @override
  bool get requiresConfig => true;

  @override
  bool get isConfigured =>
      (settings.azureApiKey ?? "").isNotEmpty &&
      (settings.azureRegion ?? "").isNotEmpty;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final from = mapLang(microsoftLangMap, sourceLanguage);
    final response = await AppHttp.post(
      "https://api.cognitive.microsofttranslator.com/translate",
      query: {
        "api-version": "3.0",
        if (from.isNotEmpty) "from": from,
        "to": mapLang(microsoftLangMap, targetLanguage),
      },
      headers: {
        "Content-Type": "application/json",
        "Ocp-Apim-Subscription-Key": settings.azureApiKey!,
        "Ocp-Apim-Subscription-Region": settings.azureRegion!,
      },
      data: jsonEncode([
        {"Text": text},
      ]),
    );
    final body = response.data as List;
    final translations = (body.first as Map)["translations"] as List;
    return TranslationResult(
      text: (translations.first as Map)["text"] as String,
    );
  }
}

/// Yandex Cloud Translate API (requires API key + folder id).
class YandexCloudSource extends TranslationSource {
  const YandexCloudSource();

  @override
  String get id => "yandex";

  @override
  String get name => "Yandex Cloud";

  @override
  bool get requiresConfig => true;

  @override
  bool get isConfigured =>
      (settings.yandexApiKey ?? "").isNotEmpty &&
      (settings.yandexFolderId ?? "").isNotEmpty;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await AppHttp.post(
      "https://translate.api.cloud.yandex.net/translate/v2/translate",
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Api-Key ${settings.yandexApiKey!}",
      },
      data: jsonEncode({
        "folderId": settings.yandexFolderId!,
        "texts": [text],
        "targetLanguageCode": mapLang(yandexLangMap, targetLanguage),
        if (sourceLanguage != "auto")
          "sourceLanguageCode": mapLang(yandexLangMap, sourceLanguage),
      }),
    );
    final translations = (response.data as Map)["translations"] as List;
    return TranslationResult(
      text: (translations.first as Map)["text"] as String,
    );
  }
}

/// One AI provider as a translation source. Every provider configured
/// in AI Settings (model + API key) can be enabled independently, so a
/// translation can fan out to several LLMs at once.
class AiProviderSource extends TranslationSource {
  const AiProviderSource(this.providerId);

  /// The AI provider id, e.g. "openai", "deepseek".
  final String providerId;

  @override
  String get id => "ai:$providerId";

  @override
  String get name =>
      "AI · ${ModelProviderManager.modelProviders[providerId]?.displayedName ?? providerId}";

  @override
  bool get requiresConfig => true;

  @override
  bool get isConfigured {
    // Shared with every other AI entry point (ai.dart). A malformed
    // persisted config disables this one source instead of crashing
    // the whole translate flow (the helper coerces via toString).
    return isAiProviderConfigured(providerId);
  }

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) {
    return AITranslationService().translate(
      context,
      text: text,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      isRichOutput: settings.isRichOutput,
      providerOverride: providerId,
    );
  }
}

class DeepLXSource extends TranslationSource {
  const DeepLXSource();

  @override
  String get id => "deeplx";

  @override
  String get name => "DeepLX";

  @override
  bool get requiresConfig => true;

  @override
  bool get isConfigured => (settings.deeplxUrl ?? "").isNotEmpty;

  @override
  Future<TranslationResult> translate(
    BuildContext context, {
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) {
    return DeepLXTranslationService().translate(
      context,
      text: text,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      isRichOutput: settings.isRichOutput,
    );
  }
}

/// All available sources, in default display order, grouped by how
/// much setup they need: free sources first (they work with zero
/// configuration), then AI providers (configured once in AI
/// Settings), then the API-key sources and DeepLX (each needs its
/// own third-party credential or endpoint).
List<TranslationSource> get allTranslationSources => [
  const GoogleFreeSource(),
  const MicrosoftFreeSource(),
  const DeepLFreeSource(),
  const BaiduFreeSource(),
  const TencentFreeSource(),
  const VolcengineFreeSource(),
  const YandexFreeSource(),
  if (Platform.isAndroid) offlineSource,
  if (Platform.isAndroid) companionAppSource,
  for (final providerId in ModelProviderManager.modelProviders.keys)
    AiProviderSource(providerId),
  const DeepLXSource(),
  const DeepLSource(),
  const GoogleCloudSource(),
  const AzureSource(),
  const YandexCloudSource(),
  const ProtonSource(),
];

TranslationSource? translationSourceById(String id) {
  for (final s in allTranslationSources) {
    if (s.id == id) return s;
  }
  return null;
}

/// The legacy single "ai" source id maps to the currently selected
/// AI provider's source.
String migrateSourceId(String id) =>
    id == "ai" ? "ai:${settings.aiProvider}" : id;

/// User's multi-source configuration: which sources are enabled and in
/// what order results appear. Stored as JSON lists in prefs.
class TranslationSourcesConfig {
  static const _orderKey = "translationSourceOrder";
  static const _enabledKey = "translationSourcesEnabled";

  /// Sources surfaced first in the default display order so a fresh install
  /// can activate the reliable / on-device ones without scrolling. Only ids
  /// present in [registry] are included (Bergamot and the companion app are
  /// Android-only).
  static const _preferredDefaults = ["bergamot", "davidv", "yandexFree"];

  /// Default display order for all known sources: preferred ones first, then
  /// the rest in registry declaration order.
  static List<String> defaultOrder({List<TranslationSource>? registry}) {
    final ids = (registry ?? allTranslationSources).map((s) => s.id).toList();
    final preferred = <String>[
      for (final id in _preferredDefaults)
        if (ids.contains(id)) id,
    ];
    return [...preferred, ...ids.where((id) => !preferred.contains(id))];
  }

  /// Source ids in display order (all known sources).
  static List<String> loadOrder({List<TranslationSource>? registry}) {
    final sources = registry ?? allTranslationSources;
    final defaults = defaultOrder(registry: registry);
    try {
      final raw = prefs.getString(_orderKey);
      if (raw == null) return defaults;
      final saved = (json.decode(raw) as List)
          .cast<String>()
          .map(migrateSourceId)
          .toList();
      // Keep saved order (deduped — migration can produce repeats),
      // then append any new sources at the end.
      final ordered = <String>[];
      for (final id in saved) {
        if (defaults.contains(id) && !ordered.contains(id)) ordered.add(id);
      }
      for (final id in defaults) {
        if (!ordered.contains(id)) ordered.add(id);
      }
      // A saved order that is exactly the old AI-first default
      // arrangement was never a deliberate customization (at most an
      // accidental drag-and-drop back to the same spot) — adopt the
      // new free-first default instead of freezing the old layout.
      // Sources added after the order was saved are appended above, so
      // compare only the saved ids against the legacy layout. AI providers and
      // the Android-only on-device sources (Bergamot, companion app) may have
      // been added since then.
      final savedSet = saved.toSet();
      final onlyNewSourcesMissing = defaults
          .where((id) => !savedSet.contains(id))
          .every(
            (id) =>
                id.startsWith("ai:") ||
                id == offlineSource.id ||
                id == companionAppSource.id ||
                id == "proton",
          );
      if (onlyNewSourcesMissing &&
          _sameOrder(
            ordered.where(savedSet.contains).toList(),
            _legacyDefaultOrder(sources).where(savedSet.contains).toList(),
          )) {
        return defaults;
      }
      return ordered;
    } catch (_) {
      return defaults;
    }
  }

  /// The pre-free-first default arrangement (AI sources first, then
  /// free, then key-based), derived from the registry by category.
  /// Group-internal order is unchanged between the arrangements, so
  /// this reproduces the old default exactly.
  static List<String> _legacyDefaultOrder(List<TranslationSource> sources) {
    return [
      for (final s in sources)
        if (s.isAi) s.id,
      for (final s in sources)
        if (!s.isAi && !s.requiresConfig) s.id,
      for (final s in sources)
        if (!s.isAi && s.requiresConfig) s.id,
    ];
  }

  static bool _sameOrder(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Enabled source ids. Defaults to the legacy single provider so
  /// existing users see no behavior change.
  static List<String> loadEnabled() {
    try {
      final raw = prefs.getString(_enabledKey);
      if (raw == null) {
        final legacy = settings.translationProvider;
        if (legacy == "ai") return ["ai:${settings.aiProvider}"];
        return [
          if (translationSourceById(legacy) != null)
            legacy
          else
            "ai:${settings.aiProvider}",
        ];
      }
      final saved = (json.decode(raw) as List)
          .cast<String>()
          .map(migrateSourceId)
          .toList();
      final enabled = <String>[];
      for (final id in saved) {
        if (translationSourceById(id) != null && !enabled.contains(id)) {
          enabled.add(id);
        }
      }
      // Never end up with zero sources (e.g. every saved id became
      // unknown after an upgrade) — fall back to the legacy default.
      if (enabled.isEmpty) return ["ai:${settings.aiProvider}"];
      return enabled;
    } catch (_) {
      return ["ai:${settings.aiProvider}"];
    }
  }

  static Future<void> saveOrder(List<String> order) async {
    await prefs.setString(_orderKey, json.encode(order));
  }

  static Future<void> saveEnabled(List<String> enabled) async {
    await prefs.setString(_enabledKey, json.encode(enabled));
  }

  /// Sources to query, in display order: enabled and configured.
  /// Unconfigured key sources are returned separately so the UI can
  /// hint at why they were skipped.
  static ({List<TranslationSource> active, List<TranslationSource> skipped})
  resolve() {
    final order = loadOrder();
    final enabled = loadEnabled().toSet();
    final active = <TranslationSource>[];
    final skipped = <TranslationSource>[];
    for (final id in order) {
      if (!enabled.contains(id)) continue;
      final source = translationSourceById(id)!;
      if (source.isConfigured) {
        active.add(source);
      } else {
        skipped.add(source);
      }
    }
    return (active: active, skipped: skipped);
  }
}
