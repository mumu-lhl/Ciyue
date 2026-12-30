import "dart:convert";
import "dart:io";

final protonWeb = Uri.https("translate.proton.me", "/");
final protonUsage = Uri.https("account.proton.me", "/translate/api-usage");
final _endpoint = Uri.https("translate-api.proton.me", "/v1/translate");

String _language(String code) => switch (code) {
  "nb" => "no",
  "zh" => "zh-Hans",
  "zh_TW" || "zh_HK" => "zh-Hant",
  _ => code.replaceAll("_", "-"),
};

Map<String, Object> protonRequest(String text, String from, String to) {
  if (text.trim().isEmpty ||
      utf8.encode(text).length > 128 * 1024 ||
      to.isEmpty ||
      to == "auto") {
    throw const FormatException("Invalid Proton Translate input");
  }
  return {
    "texts": [text],
    if (from != "auto" && from.isNotEmpty) "source": _language(from),
    "target": _language(to),
  };
}

typedef ProtonResult = ({String text, String? source});

ProtonResult parseProtonResponse(Object? body) {
  if (body case {"translations": [final Map item]}) {
    final text = item["text"];
    final source = item["source"];
    if (text is String &&
        text.trim().isNotEmpty &&
        (source == null || source is String)) {
      return (text: text, source: source as String?);
    }
  }
  throw const FormatException("Invalid Proton Translate response");
}

Future<ProtonResult> protonTranslate(
  String key,
  String text,
  String from,
  String to,
) async {
  final payload = protonRequest(text, from, to);
  if (key.trim().isEmpty) throw StateError("Missing Lumo API key");
  // Keep user text and the bearer token out of the shared HTTP logger.
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  Future<ProtonResult> send() async {
    final request = await client.postUrl(_endpoint);
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.headers.set(
      HttpHeaders.authorizationHeader,
      "Bearer ${key.trim()}",
    );
    request.add(utf8.encode(jsonEncode(payload)));
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException("Proton Translate HTTP ${response.statusCode}");
    }
    final raw = await response.transform(utf8.decoder).join();
    return parseProtonResponse(jsonDecode(raw));
  }

  try {
    return await send().timeout(const Duration(seconds: 55));
  } on HttpException {
    rethrow;
  } catch (_) {
    throw const HttpException("Proton Translate request failed");
  } finally {
    client.close(force: true);
  }
}
