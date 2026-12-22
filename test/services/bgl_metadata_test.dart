import "dart:convert";
import "dart:io";

import "package:ciyue/services/bgl.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "sorts StarDict bytes and rejects a short entry count before publishing",
    () async {
      final root = Directory.systemTemp.createTempSync();
      try {
        final source = File("${root.path}/input.bgl");
        final dest = "${root.path}/copy";
        void write(int count) {
          final blocks = [0xa3, 0, 17, 0, 0, 128, 0, 0x73, 0, 12, count];
          for (final word in ["a", "Z", "A", "ä", "Ä", "سلام"]) {
            final key = utf8.encode(word);
            blocks.addAll([1, key.length + 4, key.length, ...key, 0, 1, 120]);
          }
          source.writeAsBytesSync([18, 52, 0, 2, 0, 6, ...gzip.encode(blocks)]);
        }

        write(6);
        await convertBgl(source.path, dest, "test");
        final index = File("$dest/glossary.idx");
        final bytes = index.readAsBytesSync();
        var pos = 0;
        for (final key in ["A", "a", "Z", "Ä", "ä", "سلام"]) {
          final end = bytes.indexOf(0, pos);
          expect(utf8.decode(bytes.sublist(pos, end)), key);
          pos = end + 9;
        }
        write(7);
        try {
          await convertBgl(source.path, dest, "truncated");
          fail("Accepted a complete block with missing later entries");
        } on FormatException {
          expect(
            File("$dest/glossary.ifo")
                .readAsStringSync()
                .contains("bookname=test"),
            true,
          );
        }
      } finally {
        root.deleteSync(recursive: true);
      }
    },
  );
}
