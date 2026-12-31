import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:math";

import "package:flutter/foundation.dart" show visibleForTesting;
import "package:flutter/services.dart";
import "package:ciyue/core/app_globals.dart" show storeInstalledItemDao, talker;
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:path/path.dart" as p;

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

/// A kept-alive translation session: the loopback server, the headless
/// WebView, the WASM worker and the loaded model survive between requests.
/// Repeated lookups of the same language pair skip the ~10s model load; a
/// different pair reuses the WebView but reloads the model, and an idle
/// session is torn down to release memory.
class _BergamotSession {
  _BergamotSession(
    this.server,
    this.view,
    this.controller,
    this.assets,
    this.installationMarks,
  );

  final HttpServer server;
  final HeadlessInAppWebView view;
  final InAppWebViewController controller;
  final Map<String, File> assets;

  /// Installed-at timestamp of every item backing [assets]. A pack update
  /// overwrites the same paths, so file checks cannot detect it; comparing
  /// these marks invalidates the loaded model instead.
  final Map<String, DateTime> installationMarks;
  Timer? idleTimer;
  bool disposed = false;

  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
    idleTimer?.cancel();
    await server.close(force: true);
    await view.dispose();
  }
}

_BergamotSession? _activeBergamotSession;
Future<void> _bergamotQueue = Future.value();
Duration _bergamotIdleTtl = const Duration(minutes: 5);

@visibleForTesting
set bergamotIdleTtl(Duration ttl) => _bergamotIdleTtl = ttl;

Future<T> _serializeBergamot<T>(Future<T> Function() action) {
  final previous = _bergamotQueue;
  final done = Completer<void>();
  _bergamotQueue = done.future;
  return previous.catchError((_) {}).then((_) async {
    try {
      return await action();
    } finally {
      done.complete();
    }
  });
}

Future<void> _discardBergamotSession(_BergamotSession session) async {
  if (identical(_activeBergamotSession, session)) {
    _activeBergamotSession = null;
  }
  await session.dispose();
}

/// Only model assets travel over loopback. Text and results stay inside
/// the JS bridge and the model worker.
Future<List<String>> translateLocally(
  List<String> texts,
  String source,
  String target,
) => _serializeBergamot(() => _translateLocally(texts, source, target));

Future<List<String>> _translateLocally(
  List<String> texts,
  String source,
  String target,
) async {
  if (texts.isEmpty) return [];
  final from = source == "auto"
      ? await identifyLanguage(texts.join("\n"))
      : source;
  talker.info("Bergamot: language=$from target=$target texts=${texts.length}");
  final route = translationRoute(from, target);
  talker.info("Bergamot: route=$route");
  if (route.isEmpty) return texts;

  final session = await _ensureBergamotSession(route);
  try {
    return await _runRoute(session, route, texts);
  } catch (e) {
    // The WebView or worker state is unknown after a failure (crashed page,
    // cancelled load, dead socket); tear the session down and retry once from
    // a cold start before giving up.
    talker.warning("Bergamot: session translation failed, retrying: $e");
    await _discardBergamotSession(session);
    final replacement = await _ensureBergamotSession(route);
    try {
      return await _runRoute(replacement, route, texts);
    } catch (_) {
      // The retry failed too; do not keep an untrusted session alive.
      await _discardBergamotSession(replacement);
      rethrow;
    }
  }
}

/// Returns the kept-alive session for [route], rebuilding it when the model
/// files have been uninstalled or updated, or the previous session was torn
/// down.
Future<_BergamotSession> _ensureBergamotSession(List<String> route) async {
  final existing = _activeBergamotSession;
  if (existing != null && !existing.disposed) {
    final runtimeDir = await installedBergamotRuntimeDir();
    var intact = runtimeDir != null;
    if (intact) {
      for (final name in bergamotRuntimeFiles) {
        if (!await File(p.join(runtimeDir, name)).exists()) {
          intact = false;
          break;
        }
      }
    }
    final marks = await _installationMarks(route);
    // Only items already recorded on the session can invalidate it: a route
    // switch to a different pair adds new keys but the worker reloads models
    // by itself, so the WebView must be kept.
    final changed = existing.installationMarks.entries.any(
      (entry) => marks[entry.key] != entry.value,
    );
    if (!intact || changed) {
      // A pack update overwrites the same paths, so the worker may still hold
      // the old model: reuse is unsafe either way.
      await _discardBergamotSession(existing);
    } else {
      // Acquire assets before cancelling the idle timer: a validation failure
      // (e.g. an uninstalled pair) must leave the teardown schedule intact.
      final assets = await _assetsForRoute(route);
      if (existing.disposed) {
        // The idle timer fired while the assets were being checked.
        await existing.dispose();
      } else {
        existing.idleTimer?.cancel();
        existing.assets
          ..clear()
          ..addAll(assets);
        existing.installationMarks
          ..clear()
          ..addAll(marks);
        return existing;
      }
    }
  }
  return _startBergamotSession(route);
}

/// Installed-at timestamps of the items backing [route], used to detect pack
/// updates that overwrite files in place.
Future<Map<String, DateTime>> _installationMarks(List<String> route) async {
  final wanted = {
    bergamotRuntimeItemId,
    for (final pair in route) "$bergamotPairPrefix$pair",
  };
  final marks = <String, DateTime>{};
  for (final row in await storeInstalledItemDao.all()) {
    if (wanted.contains(row.itemId)) {
      marks[row.itemId] = row.installedAt;
    }
  }
  return marks;
}

Future<_BergamotSession> _startBergamotSession(List<String> route) async {
  final assets = await _assetsForRoute(route);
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
      } else if (key == "local.js") {
        response.headers.contentType = ContentType("application", "javascript");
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
  final sw = Stopwatch()..start();
  InAppWebViewController controller;
  Map<String, DateTime> marks;
  try {
    await view.run().timeout(const Duration(seconds: 20));
    controller = await ready.future.timeout(const Duration(seconds: 20));
    // Inside the cleanup boundary: a database failure here must release the
    // server and WebView above.
    marks = await _installationMarks(route);
  } catch (_) {
    // The session object does not exist yet; release the raw resources so
    // repeated failures cannot leak servers or WebViews.
    await server.close(force: true);
    await view.dispose();
    rethrow;
  }
  talker.info("Bergamot: webview ready in ${sw.elapsedMilliseconds}ms");
  final session = _BergamotSession(server, view, controller, assets, marks);
  _activeBergamotSession = session;
  _scheduleIdleTeardown(session);
  return session;
}

/// Merges the runtime files with every pair file on [route] into the asset
/// map the loopback server serves.
Future<Map<String, File>> _assetsForRoute(List<String> route) async {
  final dirs = await installedBergamotDirs();
  final runtimeDir = dirs[bergamotRuntimeItemId];
  if (runtimeDir == null) throw StateError("Bergamot runtime not installed");
  final assets = <String, File>{};
  for (final name in bergamotRuntimeFiles) {
    final file = File(p.join(runtimeDir, name));
    if (!await file.exists()) throw StateError("Missing or damaged pack");
    assets[name] = file;
  }
  for (final pair in route) {
    final dir = dirs["$bergamotPairPrefix$pair"];
    if (dir == null) throw StateError("Unsupported language");
    if (!await pairFilesComplete(dir)) {
      throw StateError("Missing or damaged pack");
    }
    for (final name in (await pairFileNames(dir)).values) {
      assets[name] = File(p.join(dir, name));
    }
  }
  return assets;
}

void _scheduleIdleTeardown(_BergamotSession session) {
  session.idleTimer?.cancel();
  session.idleTimer = Timer(_bergamotIdleTtl, () {
    if (identical(_activeBergamotSession, session)) {
      _activeBergamotSession = null;
    }
    unawaited(session.dispose());
  });
}

Future<List<String>> _runRoute(
  _BergamotSession session,
  List<String> route,
  List<String> texts,
) async {
  final sw = Stopwatch()..start();
  var result = texts;
  for (final pair in route) {
    final codes = pair.split("-");
    final files = await modelFilesForPair(pair);
    if (files.isEmpty) throw StateError("Missing Bergamot model for $pair");
    talker.info("Bergamot: loading pair $pair");
    final answer = await session.controller
        .callAsyncJavaScript(
          functionBody:
              "return await window.runModel(source, target, sentences, files);",
          arguments: {
            "source": codes.first,
            "target": codes.last,
            "sentences": result,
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
  talker.info(
    "Bergamot: translated ${result.length} in ${sw.elapsedMilliseconds}ms",
  );
  _scheduleIdleTeardown(session);
  return result;
}
