import "dart:io";

import "package:ciyue/services/bgl.dart";
import "package:ciyue/services/babylon_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "refreshes changed BGL, ignores identical scans and preserves good output",
    () async {
      final root = Directory.systemTemp.createTempSync();
      try {
        final file = File("${root.path}/source.bgl");
        final dest = "${root.path}/private";
        final article = File("$dest/glossary.dict");
        final metadata = File("$dest/glossary.json");
        void write(int character) {
          file.writeAsBytesSync([
            18,
            52,
            0,
            2,
            0,
            6,
            ...gzip.encode([0x83, 0, 17, 128, 0, 1, 5, 1, 97, 0, 1, character]),
          ]);
        }

        Future<bool> scan() async {
          final staged = await stageBgl(file.path, dest, "source");
          if (staged == null) return false;
          await publishBgl(staged, dest);
          return true;
        }

        write(120);
        final originalTime = file.lastModifiedSync();
        final size = file.lengthSync();
        expect(await scan(), true);
        expect(article.readAsStringSync(), "x");
        final revision = await readBabylonRevision("$dest/glossary");
        expect(revision, isNotNull);
        expect(await scan(), false);
        expect(await readBabylonRevision("$dest/glossary"), revision);
        write(121);
        file.setLastModifiedSync(originalTime);
        expect(file.lengthSync(), size);
        expect(await scan(), true);
        expect(article.readAsStringSync(), "y");
        expect(await scan(), false);
        expect(await readBabylonRevision("$dest/glossary"), isNot(revision));
        metadata.deleteSync();
        expect(await scan(), true);
        metadata.writeAsStringSync('{"version":0}');
        expect(await scan(), true);
        File("$dest/glossary.idx").deleteSync();
        expect(await scan(), true);
        for (final suffix in ["idx", "ifo", "dict"]) {
          final output = File("$dest/glossary.$suffix");
          final original = output.readAsBytesSync();
          final before = metadata.readAsStringSync();
          output.writeAsBytesSync(
            original.length > 1 ? original.sublist(0, 1) : [...original, 0],
          );
          expect(await scan(), true, reason: suffix);
          expect(output.readAsBytesSync(), original);
          expect(metadata.readAsStringSync(), isNot(before));
          expect(await scan(), false);
        }
        final good = metadata.readAsStringSync();
        file.writeAsBytesSync([1, 2, 3]);
        try {
          await scan();
          fail("Invalid update was accepted");
        } on FormatException {
          expect(article.readAsStringSync(), "y");
          expect(metadata.readAsStringSync(), good);
        }
      } finally {
        root.deleteSync(recursive: true);
      }
    },
  );
}
