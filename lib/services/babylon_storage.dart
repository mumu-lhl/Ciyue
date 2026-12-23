import "dart:io";

// The existing private path is also the ownership marker for older imports.
// Never traverse links or recursively delete an entire source directory.
final _key = RegExp(r"^[0-9a-f]{64}$");
final _backup = RegExp(r"^import-[A-Za-z0-9_-]+\.previous$");
final pendingBabylonImports = <String>{};

String _child(Directory parent, String name) =>
    parent.uri.resolve(name).toFilePath();

bool _realDirectory(Directory d) =>
    FileSystemEntity.typeSync(d.path, followLinks: false) ==
    FileSystemEntityType.directory;

bool isBabylonCopy(Directory root, String base) {
  final dir = File(base).parent;
  final name = dir.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
  return name != null &&
      _key.hasMatch(name) &&
      _child(Directory(_child(root, name)), "glossary") == base;
}

int _files(Directory root, Directory dir, {required bool remove}) {
  if (!_realDirectory(root) || !_realDirectory(dir)) return 0;
  var bytes = 0;
  for (final suffix in ["ifo", "idx", "dict", "json"]) {
    final file = File(_child(dir, "glossary.$suffix"));
    if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      continue;
    }
    final size = file.lengthSync();
    if (remove) file.deleteSync();
    bytes += size;
  }
  if (remove && dir.listSync(followLinks: false).isEmpty) dir.deleteSync();
  return bytes;
}

void removeBabylonCopy(Directory root, String base) {
  if (!isBabylonCopy(root, base) || pendingBabylonImports.contains(base)) {
    return;
  }
  _files(root, File(base).parent, remove: true);
}

// Recheck registration at clear time. A disabled dictionary is still registered.
// Do not yield between checking pending imports and removing the three files.
Future<({int registered, int unused, int failures})> babylonUsage(
  Directory root,
  Future<bool> Function(String) registered, {
  bool clear = false,
}) async {
  var active = 0, unused = 0, failures = 0;
  if (_realDirectory(root)) {
    await for (final dir in root.list(followLinks: false)) {
      if (dir is! Directory) continue;
      final name = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (!_key.hasMatch(name) && !_backup.hasMatch(name)) continue;
      final base = _child(dir, "glossary");
      var busy = false;
      try {
        busy = await registered(base) || pendingBabylonImports.contains(base);
        if (busy) {
          active += _files(root, dir, remove: false);
        } else {
          unused += _files(root, dir, remove: clear);
        }
      } on FileSystemException {
        // A failed registration check must never authorize deletion.
        if (clear && !busy) failures++;
      }
    }
  }
  return (registered: active, unused: unused, failures: failures);
}

/// Compare the small published source fingerprint, never the source BGL.
/// A legacy copy has no revision until its first refresh.
Future<String?> readBabylonRevision(String base) async {
  final metadata = File("$base.json");
  try {
    if (await FileSystemEntity.type(metadata.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await metadata.length() > 262144) {
      return null;
    }
    return await metadata.readAsString();
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
}

/// A warm engine holds the revision of its own reader until it reloads it.
/// An absent sidecar during the directory swap is not a new revision.
class BabylonRevision {
  BabylonRevision._(this.base, this._loaded);
  final String base;
  final String? _loaded;

  static Future<BabylonRevision?> capture(Directory root, String base) async {
    if (!isBabylonCopy(root, base)) return null;
    return BabylonRevision._(base, await readBabylonRevision(base));
  }

  Future<bool> changed() async {
    final revision = await readBabylonRevision(base);
    return revision != null && revision != _loaded;
  }
}
