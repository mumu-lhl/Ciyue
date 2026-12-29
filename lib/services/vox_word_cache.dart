import "dart:io";
import "dart:typed_data";

/// A best-effort word-audio cache; only one operation owns the directory at a
/// time, including reads and explicit clearing.
class VoxWordCache {
  VoxWordCache(this.folder, {required this.limit, required this.valid});

  final Future<Directory> Function() folder;
  final int limit;
  final bool Function(Uint8List) valid;
  Future<void> _pending = Future<void>.value();

  Future<T> _serialize<T>(Future<T> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> clear() => _serialize(() async {
    final dir = await folder();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<Uint8List?> read(String key, bool Function() active) async {
    try {
      return await _serialize(() async {
        if (!active()) return null;
        final file = File("${(await folder()).path}/$key.wav");
        if (!active() || !await file.exists()) return null;
        if (await file.length() <= limit) {
          final data = await file.readAsBytes();
          if (valid(data)) return active() ? data : null;
        }
        // Never retry an invalid or oversized WAV on subsequent cache hits.
        if (active()) await file.delete();
        return null;
      });
    } catch (_) {
      // Unavailable storage is a cache miss, not a speech failure.
      return null;
    }
  }

  Future<void> save(
    String key,
    Uint8List data,
    int budget,
    bool Function() active,
  ) async {
    if (data.length > limit || data.length > budget || !valid(data)) return;
    try {
      await _serialize(() async {
        if (!active()) return;
        final dir = await folder();
        if (!active()) return;
        await dir.create(recursive: true);
        final file = File("${dir.path}/$key.wav");
        // Remove the previous copy first; it should not cause unrelated LRU eviction.
        if (await file.exists()) {
          if (!active()) return;
          await file.delete();
        }
        final files = <({File file, FileStat stat})>[];
        await for (final entry in dir.list(followLinks: false)) {
          if (entry is File) {
            files.add((file: entry, stat: await entry.stat()));
          }
        }
        files.sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
        var total = files.fold(data.length, (sum, f) => sum + f.stat.size);
        for (final item in files) {
          if (!active()) return;
          if (total <= budget) break;
          await item.file.delete();
          total -= item.stat.size;
        }
        if (!active()) return;
        final temp = File("${file.path}.part");
        try {
          await temp.writeAsBytes(data);
          if (active()) await temp.rename(file.path);
        } finally {
          if (await temp.exists()) await temp.delete();
        }
      });
    } catch (_) {
      // Playback should continue even if the temporary cache is unavailable.
    }
  }
}
