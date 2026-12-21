import "dart:convert";
import "dart:io";

import "package:ciyue/services/bgl.dart";
import "package:dict_reader/dict_reader.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("Babylon import preserves aliases and Persian definitions", () async {
    final dir = Directory.systemTemp.createTempSync();
    try {
      final source = File("${dir.path}/sample.bgl");
      final output = "${dir.path}/out";
      for (final unicode in [true, false]) {
        final body = unicode ? utf8.encode("سلام") : [0xd3, 0xe1, 0xc7, 0xe3];
        final record = [1, 97, 0, body.length, ...body, 1, 98];
        final extended = [
          0,
          0,
          0,
          0,
          1,
          99,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          1,
          100,
          0,
          0,
          0,
          body.length,
          ...body,
        ];
        source.writeAsBytesSync([
          18,
          52,
          0,
          2,
          0,
          7,
          0,
          ...gzip.encode([
            1,
            record.length,
            ...record,
            11,
            extended.length,
            ...extended,
            if (unicode) ...[0x83, 0, 17, 128, 0] else ...[0x73, 0, 27, 77],
          ]),
        ]);
        await convertBgl(source.path, output, "sample");
        final reader = StarDictReader("$output/glossary");
        try {
          await reader.init();
          for (final word in ["a", "b", "c", "d"]) {
            expect((await reader.lookup(word)).single.content, "سلام");
          }
        } finally {
          await reader.close();
        }
        Directory(output).deleteSync(recursive: true);
      }
      source.writeAsBytesSync([
        18,
        52,
        0,
        1,
        0,
        6,
        ...gzip.encode([1, 20, 1]),
      ]);
      try {
        await convertBgl(source.path, output, "broken");
        fail("Accepted truncated record");
      } on FormatException {
        expect(Directory(output).existsSync(), false);
      }
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
