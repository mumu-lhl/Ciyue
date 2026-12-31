import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:math";

import "package:flutter/services.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";

import "bergamot_script.dart";
import "language_packs.dart";

String normalizeLanguage(String code) {
  if (code == "zh_HK" || code == "zh_TW" || code.startsWith("zh-Hant")) {
    return "zh_hant";
  }
  if (code == "no") return "nb";
  return code.split("-").first;
}

List<String> translationRoute(String source, String target) {
  final from = normalizeLanguage(source);
  final to = normalizeLanguage(target);
  if (from == to) return [];
  if (from == "en" || to == "en") return ["$from-$to"];
  return ["$from-en", "en-$to"];
}

Future<String> identifyLanguage(String text) async {
  const channel = MethodChannel("ciyue/local-language");
  final id = await channel.invokeMethod<String>("identify", text);
  if (id == null || id == "und") throw StateError("Select a source language");
  return normalizeLanguage(id);
}

// Keep the event order explicit. The offline English-Persian model can
// attach the negation to the time clause instead of the main verb.
final _delayedEvent = RegExp(
  r"^It was not until ([^.!?;:,\n]+ [a-z]+ed) that ([^.!?;:\n]+)([.!]?)$",
  caseSensitive: false,
);

final _postponement = RegExp(
  r"(?<!\S)(سفر|جلسه|مراسم|مسابقه|قرار ملاقات) را عقب (ن?می[ ‌]?انداز(?:م|ی|د|یم|ید|ند))(?![آ-ی‌])",
);

String prepareBergamotInput(String text, String pair) {
  if (pair == "en-fa") {
    return text.replaceFirstMapped(_delayedEvent, (m) {
      final that = RegExp(r"\bthat\b", caseSensitive: false);
      if (that.hasMatch(m[1]!) || that.hasMatch(m[2]!)) return text;
      return "Only after ${m[1]}, ${m[2]}${m[3]}";
    });
  }
  if (pair == "fa-en") {
    return text.replaceAllMapped(
      _postponement,
      (m) => "${m[1]} را به تعویق ${m[2]}",
    );
  }
  return text;
}

/// One translation session per request. A worker holds at most one model
/// and is discarded before a second leg is loaded.
Future<List<String>> translateLocally(
  List<String> texts,
  String source,
  String target,
) async {
  if (texts.isEmpty) return [];
  final from = source == "auto"
      ? await identifyLanguage(texts.join("\n"))
      : source;
  final route = translationRoute(from, target);
  if (route.isEmpty) return texts;
  final assets = await localAssets(route);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final random = Random.secure();
  final token = base64Url.encode(
    List<int>.generate(24, (_) => random.nextInt(256)),
  );
  final prefix = "/$token/";
  final origin = "http://127.0.0.1:${server.port}";
  final ready = Completer<InAppWebViewController>();
  final view = HeadlessInAppWebView(
    initialUrlRequest: URLRequest(url: WebUri("$origin$prefix")),
    onLoadStop: (controller, url) {
      if (!ready.isCompleted && url.toString() == "$origin$prefix") {
        ready.complete(controller);
      }
    },
  );
  try {
    // Only serve the allowlisted, hash-verified files. No lookup text is
    // placed in a URL or sent to the server.
    server.listen((request) async {
      final response = request.response;
      try {
        final path = request.uri.path;
        if (request.method != "GET" ||
            request.headers.value("host") != "127.0.0.1:${server.port}" ||
            !path.startsWith(prefix)) {
          response.statusCode = 404;
          return;
        }
        final key = path.substring(prefix.length);
        response.headers.set("Cache-Control", "no-store");
        response.headers.set(
          "Content-Security-Policy",
          "default-src 'none'; script-src 'self' 'unsafe-eval'; worker-src 'self'; connect-src 'self'; frame-ancestors 'none'",
        );
        if (key.isEmpty) {
          response.headers.contentType = ContentType.html;
          response.write('<!doctype html><script src="local.js"></script>');
        } else if (key == "translator-worker.js" && assets.containsKey(key)) {
          response.headers.contentType = ContentType(
            "application",
            "javascript",
          );
          await response.addStream(assets[key]!.openRead());
          response.add(utf8.encode(bergamotWorkerHook));
        } else if (key == "local.js") {
          response.headers.contentType = ContentType(
            "application",
            "javascript",
          );
          response.write(bergamotScript);
        } else if (assets.containsKey(key)) {
          response.headers.contentType = ContentType(
            "application",
            key.endsWith(".js")
                ? "javascript"
                : key.endsWith(".wasm")
                ? "wasm"
                : "octet-stream",
          );
          await response.addStream(assets[key]!.openRead());
        } else {
          response.statusCode = 404;
        }
      } on IOException {
        // A cancelled WebView request closes its socket.
      } finally {
        try {
          await response.close();
        } on IOException {
          /* disconnected */
        }
      }
    });
    await view.run().timeout(const Duration(seconds: 20));
    final controller = await ready.future.timeout(const Duration(seconds: 20));
    var result = texts;
    for (final pair in route) {
      final codes = pair.split("-");
      final files = await modelFilesForPair(pair);
      if (files.isEmpty) throw StateError("Missing Bergamot model for $pair");
      final answer = await controller
          .callAsyncJavaScript(
            functionBody: "return await window.runModel(source, target, sentences, files);",
            arguments: {
              "source": codes.first,
              "target": codes.last,
              "sentences": files.isEmpty
                  ? result
                  : [
                      for (final text in result)
                        prepareBergamotInput(text, pair),
                    ],
              "files": files,
            },
          )
          .timeout(const Duration(minutes: 2));
      final values = answer?.value;
      if (values is! List || values.length != texts.length) {
        throw StateError("Local translation failed");
      }
      result = values.cast<String>().toList();
    }
    return result;
  } finally {
    await server.close(force: true);
    await view.dispose();
  }
}
