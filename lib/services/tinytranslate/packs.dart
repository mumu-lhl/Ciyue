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

class DamagedTinyPack extends StateError {
  final String component;
  DamagedTinyPack(this.component)
    : super("Invalid TinyTranslate pack: $component");
}

class _StoreState {
  int readers = 0;
  bool writing = false;
  final verified = <String, (int, String, DateTime, DateTime)>{};
}

class TinyStore {
  static final _stores = <String, _StoreState>{};
  _StoreState get _state => _stores.putIfAbsent(
    root.absolute.uri.normalizePath().toString(),
    _StoreState.new,
  );

  Future<T> withAssets<T>(
    String from,
    String to,
    Future<T> Function(Map<String, File>) run,
    Future<T> Function() fallback,
  ) async {
    final state = _state;
    if (state.writing) throw StateError("TinyTranslate store is updating");
    state.readers++;
    try {
      final selected = await assets(from, to);
      if (selected != null) return await run(selected);
    } finally {
      state.readers--;
    }
    return fallback();
  }

  Future<void> _mutate(Future<void> Function() action) async {
    final state = _state;
    if (state.writing || state.readers != 0)
      throw StateError("TinyTranslate store in use");
    state.writing = true;
    state.verified.clear();
    try {
      await action();
    } finally {
      state.verified.clear();
      state.writing = false;
    }
  }

  Future<bool> _verified(String name) async {
    final target = file(name);
    final entry = manifest[name]!;
    final cache = _state.verified;
    final stat = await target.stat();
    final stamp = (stat.size, entry.$2, stat.modified, stat.changed);
    if (stat.type != FileSystemEntityType.file || stat.size != entry.$1) {
      cache.remove(name);
      return false;
    }
    if (cache[name] == stamp) return true;
    cache.remove(name);
    if (!await _matches(target, name, entry)) return false;
    final after = await target.stat();
    if (after.type != FileSystemEntityType.file ||
        (after.size, entry.$2, after.modified, after.changed) != stamp)
      return false;
    cache[name] = stamp;
    return true;
  }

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
      if (verified.isNotEmpty) {
        await _mutate(() async {
          for (final entry in verified.entries) {
            await entry.value.rename(file(entry.key).path);
          }
        });
      }
    } finally {
      await staging.delete(recursive: true);
    }
  }

  Future<void> remove(String code) => _mutate(() async {
    for (final name in tinyPack(code).difference({tinyCore, tinyRuntime})) {
      if (await file(name).exists()) await file(name).delete();
    }
    final remaining = await installed();
    if (remaining.length < 2) await activate(false);
    if (remaining.isEmpty && await root.exists()) {
      await root.delete(recursive: true);
    }
  });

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
      if (!await _verified(name)) {
        throw DamagedTinyPack(name);
      }
      result[name] = file(name);
    }
    return result;
  }
}
