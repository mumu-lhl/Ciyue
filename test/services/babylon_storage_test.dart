import "dart:io";

import "package:ciyue/services/babylon_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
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
