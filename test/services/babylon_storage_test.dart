import "dart:io";

import "package:ciyue/services/babylon_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "warm readers independently detect a replacement at the same path",
    () async {
      final root = Directory.systemTemp.createTempSync();
      addTearDown(() => root.delete(recursive: true));
      final dir = Directory("${root.path}/${'a' * 64}")..createSync();
      final base = File("${dir.path}/glossary").absolute.path;
      final file = File("$base.json")..writeAsStringSync("v1");
      final warm = (await BabylonRevision.capture(root, base))!;
      expect(await warm.changed(), isFalse);
      file.deleteSync();
      expect(await warm.changed(), isFalse);
      file.writeAsStringSync("v2");
      final fresh = (await BabylonRevision.capture(root, base))!;
      expect(await fresh.changed(), isFalse);
      expect(await warm.changed(), isTrue);
      expect(await BabylonRevision.capture(root, "$base-other"), isNull);
    },
  );

  test(
    "an inaccessible copy is retained and other copies still clear",
    () async {
      final root = Directory.systemTemp.createTempSync();
      addTearDown(() => root.delete(recursive: true));
      File copy(String name) {
        final dir = Directory("${root.path}/${name * 64}")..createSync();
        return File("${dir.path}/glossary.idx")..writeAsStringSync("abc");
      }

      final locked = copy("a");
      final free = copy("b");
      final result = await babylonUsage(root, (base) async {
        if ("$base.idx" == locked.absolute.path) {
          throw const FileSystemException("locked");
        }
        return false;
      }, clear: true);
      expect(result.failures, 1);
      expect(result.unused, 3);
      expect(locked.existsSync(), isTrue);
      expect(free.existsSync(), isFalse);
    },
  );

  test(
    "clear only private unused copies and preserve sources and links",
    () async {
      final temp = Directory.systemTemp.createTempSync();
      final root = Directory("${temp.path}/babylon")..createSync();
      String copy(String name) {
        final dir = Directory("${root.path}/$name")..createSync();
        final base = File("${dir.path}/glossary").absolute.path;
        for (final suffix in ["ifo", "idx", "dict"]) {
          File("$base.$suffix").writeAsStringSync("abc");
        }
        return base;
      }

      final active = copy("a" * 64);
      final orphan = copy("b" * 64);
      final pending = copy("c" * 64);
      final backup = copy("import-abc123.previous");
      final other = copy("unrelated");
      final source = File("${temp.path}/original.bgl")
        ..writeAsStringSync("source");
      final note = File("$orphan.txt")..writeAsStringSync("keep");
      pendingBabylonImports.add(pending);
      try {
        if (!Platform.isWindows) {
          Link("${root.path}/${'d' * 64}").createSync(File(other).parent.path);
        }
        Future<bool> registered(String base) async => base == active;
        final sizes = await babylonUsage(root, registered);
        expect(sizes.registered, 18);
        expect(sizes.unused, 18);
        expect((await babylonUsage(root, registered, clear: true)).unused, 18);
        expect(File("$orphan.idx").existsSync(), false);
        expect(File("$backup.idx").existsSync(), false);
        expect(File("$pending.idx").existsSync(), true);
        expect(File("$active.idx").existsSync(), true);
        removeBabylonCopy(root, active);
        removeBabylonCopy(root, other);
        expect(File(active).parent.existsSync(), false);
        expect(File("$other.idx").existsSync(), true);
        expect(source.readAsStringSync(), "source");
        expect(note.readAsStringSync(), "keep");
      } finally {
        pendingBabylonImports.remove(pending);
        temp.deleteSync(recursive: true);
      }
    },
  );
}
