import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/services/vox_word_cache.dart";
import "package:test/test.dart";

bool valid(Uint8List bytes) => bytes.isNotEmpty && bytes.first == 1;
bool active() => true;

void main() {
  late Directory root;
  late VoxWordCache cache;

  setUp(() async {
    root = await Directory.systemTemp.createTemp("vox_cache_test");
    cache = VoxWordCache(
      () async => root,
      limit: 4 * 1024 * 1024,
      valid: valid,
    );
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test("concurrent saves never exceed the selected budget", () async {
    const budget = 16 * 1024 * 1024;
    final bytes = Uint8List(3 * 1024 * 1024)..[0] = 1;
    await Future.wait([
      for (int i = 0; i < 8; i++) cache.save("word$i", bytes, budget, active),
    ]);
    final files = await root.list().where((entry) => entry is File).toList();
    expect(files.length, 5);
    expect(files.every((file) => file.path.endsWith(".wav")), isTrue);
    final sizes = await Future.wait(
      files.map((file) => (file as File).length()),
    );
    expect(sizes.fold(0, (sum, size) => sum + size), lessThanOrEqualTo(budget));
  });

  test("replacing a key does not evict other words unnecessarily", () async {
    final bytes = Uint8List.fromList([1, 0, 0, 0]);
    await cache.save("other", bytes, 8, active);
    await cache.save("same", bytes, 8, active);
    await cache.save("same", Uint8List.fromList([1, 2, 3, 4]), 8, active);
    expect(await cache.read("other", active), bytes);
    expect(await cache.read("same", active), [1, 2, 3, 4]);
  });

  test("invalid cached audio is a miss and is removed", () async {
    final file = File("${root.path}/bad.wav");
    await file.writeAsBytes([0, 1, 2]);
    expect(await cache.read("bad", active), isNull);
    expect(await file.exists(), isFalse);
    await cache.save("bad", Uint8List.fromList([0, 1]), 8, active);
    expect(await file.exists(), isFalse);
  });

  test(
    "cancellation while waiting for the cache prevents a stale write",
    () async {
      final firstStarted = Completer<void>();
      final firstRelease = Completer<void>();
      var calls = 0, current = true;
      final delayed = VoxWordCache(
        () async {
          if (++calls == 1) {
            firstStarted.complete();
            await firstRelease.future;
          }
          return root;
        },
        limit: 4,
        valid: valid,
      );
      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      final first = delayed.save("first", bytes, 8, active);
      await firstStarted.future;
      final stale = delayed.save("stale", bytes, 8, () => current);
      current = false;
      firstRelease.complete();
      await Future.wait([first, stale]);
      expect(await delayed.read("first", active), bytes);
      expect(await delayed.read("stale", active), isNull);
      expect(await File("${root.path}/stale.wav.part").exists(), isFalse);
    },
  );

  test("clear runs after pending writes and leaves no cache entries", () async {
    final write = cache.save("one", Uint8List.fromList([1]), 8, active);
    final clear = cache.clear();
    await Future.wait([write, clear]);
    expect(await root.exists(), isFalse);
    expect(await cache.read("one", active), isNull);
  });

  test(
    "storage errors are misses and do not poison the operation queue",
    () async {
      var unavailable = true;
      final flaky = VoxWordCache(
        () async {
          if (unavailable) throw FileSystemException("unavailable");
          return root;
        },
        limit: 4,
        valid: valid,
      );
      final bytes = Uint8List.fromList([1, 2]);
      expect(await flaky.read("word", active), isNull);
      await flaky.save("word", bytes, 8, active);
      unavailable = false;
      await flaky.save("word", bytes, 8, active);
      expect(await flaky.read("word", active), bytes);
    },
  );
}
