import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:path/path.dart" as p;

/// Runtime worker files expected inside the Bergamot runtime package.
/// These are engine filename conventions, not remote URLs.
const bergamotRuntimeFiles = <String>{
  "bergamot-translator-worker.js",
  "bergamot-translator-worker.wasm",
  "translator-worker.js",
};

const bergamotRuntimeItemId = "bergamot-runtime";
const bergamotPairPrefix = "bergamot-";

/// Entries for installed Bergamot Store items, keyed by item id.
Future<Map<String, String>> installedBergamotDirs() async {
  final rows = await storeInstalledItemDao.all();
  final dirs = <String, String>{};
  for (final row in rows) {
    if (row.type != "translationModel" ||
        row.format != "bergamot" ||
        !row.itemId.startsWith(bergamotPairPrefix)) {
      continue;
    }
    dirs[row.itemId] = row.installDir;
  }
  return dirs;
}

/// Install directory of the shared runtime, or null when it is not installed.
Future<String?> installedBergamotRuntimeDir() async {
  final dirs = await installedBergamotDirs();
  return dirs[bergamotRuntimeItemId];
}

/// Language pairs available locally: requires the runtime plus the pair's
/// model files to be installed from the Store.
Future<Set<String>> installedPairs() async {
  final dirs = await installedBergamotDirs();
  final runtimeDir = dirs[bergamotRuntimeItemId];
  if (runtimeDir == null) return {};
  for (final name in bergamotRuntimeFiles) {
    if (!await File(p.join(runtimeDir, name)).exists()) return {};
  }
  final installed = <String>{};
  for (final entry in dirs.entries) {
    if (entry.key == bergamotRuntimeItemId) continue;
    final pair = entry.key.substring(bergamotPairPrefix.length);
    if (await pairFilesComplete(entry.value)) {
      installed.add(pair);
    }
  }
  return installed;
}

/// Whether [pairDir] contains the decoded model files: `model`, `lex`, and
/// either a single `vocab` (unidirectional pairs) or the split `srcvocab` +
/// `trgvocab` pair (bidirectional pairs).
Future<bool> pairFilesComplete(String pairDir) async {
  final files = await pairFileNames(pairDir);
  if (!files.containsKey("model") || !files.containsKey("lex")) return false;
  return files.containsKey("vocab") ||
      (files.containsKey("srcvocab") && files.containsKey("trgvocab"));
}

/// `stem -> filename` map for files in [dir].
Future<Map<String, String>> pairFileNames(String dir) async {
  final directory = Directory(dir);
  if (!await directory.exists()) return const {};
  final names = <String, String>{};
  await for (final entity in directory.list()) {
    if (entity is File) {
      final name = p.basename(entity.path);
      names[name.split(".").first] = name;
    }
  }
  return names;
}

/// File-name map (`stem -> filename`) used by the Bergamot JS worker for
/// [pair], derived from the installed Store item directory.
Future<Map<String, String>> modelFilesForPair(String pair) async {
  final dirs = await installedBergamotDirs();
  final dir = dirs["$bergamotPairPrefix$pair"];
  return dir == null ? const {} : pairFileNames(dir);
}

/// Resolves the decoded runtime + model files for [pairs] from installed Store
/// items, ready to be served to the headless WebView. Throws if any file is
/// missing or damaged.
Future<Map<String, File>> localAssets(List<String> pairs) async {
  final dirs = await installedBergamotDirs();
  final runtimeDir = dirs[bergamotRuntimeItemId];
  if (runtimeDir == null) throw StateError("Bergamot runtime not installed");
  final assets = <String, File>{};
  for (final name in bergamotRuntimeFiles) {
    final file = File(p.join(runtimeDir, name));
    if (!await file.exists()) throw StateError("Missing or damaged pack");
    assets[name] = file;
  }
  for (final pair in pairs) {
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
