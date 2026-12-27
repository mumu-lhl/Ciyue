import "dart:io";
import "dart:isolate";

import "package:archive/archive.dart";
import "package:ciyue/core/http_client.dart";
import "package:crypto/crypto.dart";
import "package:dio/dio.dart";
import "package:file_selector/file_selector.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

part "model_catalogue.dart";

typedef PackFile = ({String name, String url, String digest, int bytes});

const runtimeArchive = "bergamot-translator-0.4.9.tgz";
const runtimeUrl =
    "https://registry.npmjs.org/@browsermt/bergamot-translator/-/$runtimeArchive";
const runtimeDigest =
    "9011be93222d839d7448ffdf00549d53ce8f541fd782ffc79779d1756397c41f";

Future<Directory> packRoot() async => Directory(
  p.join((await getApplicationSupportDirectory()).path, "bergamot-v1"),
).create(recursive: true);

Future<bool> _matches(File f, String expected) async =>
    await f.exists() &&
    (await sha256.bind(f.openRead()).first).toString() == expected;

Future<Map<String, File>> localAssets(List<String> pairs) async {
  final root = await packRoot();
  final assets = <String, File>{};
  final entries = <String, String>{...runtimeFiles};
  for (final pair in pairs) {
    final files = modelCatalogue[pair];
    if (files == null) throw StateError("Unsupported language");
    for (final file in files) {
      entries[file.name] = file.digest;
    }
  }
  for (final entry in entries.entries) {
    final f = File(p.join(root.path, entry.key));
    if (!await _matches(f, entry.value)) {
      throw StateError("Missing or damaged pack");
    }
    assets[entry.key] = f;
  }
  return assets;
}

Future<bool> validPackFiles(Directory dir, Map<String, String> files) async {
  for (final entry in files.entries) {
    if (!await _matches(File(p.join(dir.path, entry.key)), entry.value)) {
      return false;
    }
  }
  return true;
}

Future<Set<String>> installedPairs() async {
  final dir = await packRoot();
  if (!await validPackFiles(dir, runtimeFiles)) return {};
  final installed = <String>{};
  for (final entry in modelCatalogue.entries) {
    if (await validPackFiles(dir, {
      for (final f in entry.value) f.name: f.digest,
    })) {
      installed.add(entry.key);
    }
  }
  return installed;
}

class PackSizeExceeded implements Exception {
  const PackSizeExceeded();
}

Future<void> removePair(String pair) async {
  final dir = await packRoot();
  for (final model in modelCatalogue[pair]!) {
    final f = File(p.join(dir.path, model.name));
    if (await f.exists()) await f.delete();
  }
}

// Keep the worker closure outside installPairs. Its surrounding scope holds
// the download token, callbacks and UI state, which cannot cross isolates.
Future<void> _extractInBackground(String source, String destination) =>
    Isolate.run(() => _unpackRuntime(source, destination));

Future<void> _unpackRuntime(String source, String destination) async {
  final archive = TarDecoder().decodeBytes(
    gzip.decode(await File(source).readAsBytes()),
  );
  for (final name in runtimeFiles.keys) {
    final asset = archive.findFile("package/worker/$name");
    if (asset == null) throw const FormatException("Invalid runtime");
    await File(p.join(destination, name)).writeAsBytes(asset.content);
  }
}

/// No network fallback when importing a user-selected set of files.
Future<void> installPairs(
  List<String> pairs,
  CancelToken cancel,
  void Function(int, int) progress, {
  List<XFile>? imports,
}) async {
  final root = await packRoot();
  final work = await root.createTemp("installation-");
  final files = pairs.expand((k) => modelCatalogue[k]!).toList();
  final total = files.length + 1;
  var done = 0;
  void checkpoint() {
    if (cancel.isCancelled) throw StateError("Cancelled");
  }

  Future<File> obtain(String name, String url, int limit) async {
    checkpoint();
    final f = File(p.join(work.path, name));
    if (imports == null) {
      await AppHttp.dio.download(
        url,
        f.path,
        cancelToken: cancel,
        onReceiveProgress: (count, _) {
          if (count > limit && !cancel.isCancelled) {
            cancel.cancel(const PackSizeExceeded());
          }
        },
      );
    } else {
      final input = imports.firstWhere((v) => v.name == name);
      if (await input.length() > limit) {
        throw const FormatException("Unexpected size");
      }
      await input.saveTo(f.path);
    }
    checkpoint();
    return f;
  }

  try {
    final runtimeReady = await Future.wait(
      runtimeFiles.entries.map(
        (e) => _matches(File(p.join(root.path, e.key)), e.value),
      ),
    );
    if (runtimeReady.contains(false)) {
      final tgz = await obtain(runtimeArchive, runtimeUrl, 3000000);
      if (!await _matches(tgz, runtimeDigest)) {
        throw const FormatException("Invalid runtime");
      }
      await _extractInBackground(tgz.path, work.path);
      for (final name in runtimeFiles.keys) {
        final script = File(p.join(work.path, name));
        if (!await _matches(script, runtimeFiles[name]!)) {
          throw const FormatException("Invalid script");
        }
        await script.rename(p.join(root.path, name));
      }
    }
    progress(++done, total);
    for (final model in files) {
      checkpoint();
      final target = File(p.join(root.path, model.name));
      if (!await _matches(target, model.digest)) {
        final raw = File(p.join(work.path, model.name));
        if (imports != null && imports.any((v) => v.name == model.name)) {
          await obtain(model.name, model.url, model.bytes);
        } else {
          final compressed = await obtain(
            "${model.name}.gz",
            model.url,
            model.bytes + 65536,
          );
          var length = 0;
          await compressed
              .openRead()
              .transform(gzip.decoder)
              .map((chunk) {
                length += chunk.length;
                if (length > model.bytes) {
                  throw const FormatException("Oversize model");
                }
                return chunk;
              })
              .pipe(raw.openWrite());
        }
        if (!await _matches(raw, model.digest)) {
          throw const FormatException("Invalid model");
        }
        checkpoint();
        await raw.rename(target.path);
      }
      progress(++done, total);
    }
  } finally {
    if (await work.exists()) await work.delete(recursive: true);
  }
}
