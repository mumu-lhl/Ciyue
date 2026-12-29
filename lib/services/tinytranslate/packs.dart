import "dart:io";

import "package:ciyue/core/http_client.dart";
import "package:crypto/crypto.dart";
import "package:dio/dio.dart";
import "package:path_provider/path_provider.dart";

import "catalogue.dart";

const tinyRuntime = "tinytranslate.wasm";
const tinyCore = "core.ttpack.gz";
String tinyCode(String code) => code == "nb" ? "no" : code;

Set<String> tinyPack(String code) {
  if (!tinyLanguages.containsKey(code)) throw ArgumentError.value(code);
  return {
    tinyRuntime,
    tinyCore,
    "$code.ttpack.gz",
    "${code}_in.ttpack.gz",
    "${code}_out.ttpack.gz",
  };
}

Future<Directory> tinyRoot() async => Directory(
  "${(await getApplicationSupportDirectory()).path}/tinytranslate/$tinyRevision",
);

Future<bool> matchesTiny(File file, String name) =>
    _matches(file, name, tinyFiles[name]!);

Future<bool> _matches(File file, String name, (int, String) entry) async {
  final (size, digest) = entry;
  if (!await file.exists() || await file.length() != size) return false;
  if (name == tinyRuntime) {
    return (await sha256.bind(file.openRead()).first).toString() == digest;
  }
  // The upstream Git tree identifies each compressed model by blob ID.
  Stream<List<int>> blob() async* {
    yield "blob $size\x00".codeUnits;
    yield* file.openRead();
  }

  return (await sha1.bind(blob()).first).toString() == digest;
}

enum TinyFailure { oversized }

class TinyStore {
  TinyStore(this.root, {this.client, this.manifest = tinyFiles});
  final Dio? client;
  final Map<String, (int, String)> manifest;

  Future<Set<String>> reusableShared() async => {
    for (final name in [tinyRuntime, tinyCore])
      if (await _matches(file(name), name, manifest[name]!)) name,
  };

  final Directory root;
  File file(String name) => File("${root.path}/$name");
  File get enabled => file("enabled");

  Future<Set<String>> installed() async {
    if (!await root.exists()) return {};
    final names = await root.list().map((f) => f.uri.pathSegments.last).toSet();
    return {
      for (final code in tinyLanguages.keys)
        if (names.containsAll(tinyPack(code))) code,
    };
  }

  static bool canToggle(bool active, Set<String> installed) =>
      active || installed.length >= 2;

  Future<void> activate(bool value) async {
    if (value) {
      if ((await installed()).length < 2) {
        throw StateError("Missing language pair");
      }
      await enabled.create();
    } else if (await enabled.exists()) {
      await enabled.delete();
    }
  }

  Future<void> install(
    String code,
    CancelToken token,
    void Function(double) progress,
  ) async {
    final names = tinyPack(code);
    await root.create(recursive: true);
    final staging = await root.createTemp();
    final total = names.fold<int>(0, (n, key) => n + manifest[key]!.$1);
    final verified = <String, File>{};
    var done = 0;
    try {
      for (final name in names) {
        final size = manifest[name]!.$1;
        if (!await _matches(file(name), name, manifest[name]!)) {
          final temp = File("${staging.path}/$name");
          final folder = name == tinyRuntime ? "web" : "models";
          await (client ?? AppHttp.dio).download(
            "https://raw.githubusercontent.com/dkaraush/tinytranslate/$tinyRevision/$folder/$name",
            temp.path,
            cancelToken: token,
            onReceiveProgress: (n, _) {
              if (n > size && !token.isCancelled) {
                token.cancel(TinyFailure.oversized);
              }
              if (!token.isCancelled) progress((done + n) / total);
            },
          );
          if (token.isCancelled) throw token.cancelError!;
          if (!await _matches(temp, name, manifest[name]!)) {
            throw const FormatException("Invalid model");
          }
          if (token.isCancelled) throw token.cancelError!;
          verified[name] = temp;
        }
        done += size;
        progress(done / total);
      }
      if (token.isCancelled) throw token.cancelError!;
      for (final entry in verified.entries) {
        await entry.value.rename(file(entry.key).path);
      }
    } finally {
      await staging.delete(recursive: true);
    }
  }

  Future<void> remove(String code) async {
    for (final name in tinyPack(code).difference({tinyCore, tinyRuntime})) {
      if (await file(name).exists()) await file(name).delete();
    }
    final remaining = await installed();
    if (remaining.length < 2) await activate(false);
    if (remaining.isEmpty && await root.exists()) {
      await root.delete(recursive: true);
    }
  }

  Future<Map<String, File>?> assets(String from, String to) async {
    if (!tinyLanguages.containsKey(from) ||
        !tinyLanguages.containsKey(to) ||
        !await enabled.exists()) {
      return null;
    }
    final codes = await installed();
    if (!codes.containsAll([from, to])) return null;
    final result = <String, File>{};
    for (final name in [
      tinyRuntime,
      tinyCore,
      "$from.ttpack.gz",
      "${from}_in.ttpack.gz",
      "$to.ttpack.gz",
      "${to}_out.ttpack.gz",
    ]) {
      if (!await _matches(file(name), name, manifest[name]!)) {
        throw StateError("Invalid TinyTranslate pack: $name");
      }
      result[name] = file(name);
    }
    return result;
  }
}
