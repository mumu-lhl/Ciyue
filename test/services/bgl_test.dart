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
        // Removing the registration can leave the converted files in place.
        if (unicode) {
          File("$output/glossary.idx").deleteSync();
        }
      }
      final extra = File("$output/notes.txt")..writeAsStringSync("keep");
      try {
        await convertBgl(source.path, output, "replacement");
        fail("Replaced unrelated files");
      } on FileSystemException {
        expect(extra.readAsStringSync(), "keep");
      }
      extra.deleteSync();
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
        expect(File("$output/glossary.dict").readAsStringSync(), "سلامسلام");
      }
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test("a Babylon charset of 0 falls back to the glossary language", () async {
    final dir = Directory.systemTemp.createTempSync();
    try {
      final source = File("${dir.path}/old.bgl");
      final output = "${dir.path}/out";
      for (final (language, text, bytes) in [
        (0x00, "café", [0x63, 0x61, 0x66, 0xe9]),
        (0x07, "слово", [0xf1, 0xeb, 0xee, 0xe2, 0xee]),
        (0x0b, "λέξη", [0xeb, 0xdd, 0xee, 0xe7]),
      ]) {
        // One entry from English and one to English, as four byte fields.
        for (final toEnglish in [false, true]) {
          final record = toEnglish
              ? [bytes.length, ...bytes, 0, 1, 97]
              : [1, 97, 0, bytes.length, ...bytes];
          source.writeAsBytesSync([
            18,
            52,
            0,
            2,
            0,
            6,
            ...gzip.encode([
              ...[1, record.length, ...record],
              ...[0xa3, 0, 0x07, 0, 0, 0, toEnglish ? language : 0],
              ...[0xa3, 0, 0x08, 0, 0, 0, toEnglish ? 0 : language],
              ...[0xa3, 0, 0x1a, 0, 0, 0, 0],
              ...[0xa3, 0, 0x1b, 0, 0, 0, 0],
            ]),
          ]);
          await convertBgl(source.path, output, "old");
          final reader = StarDictReader("$output/glossary");
          try {
            await reader.init();
            final (word, definition) = toEnglish ? (text, "a") : ("a", text);
            expect((await reader.lookup(word)).single.content, definition);
          } finally {
            await reader.close();
          }
        }
      }
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test("malformed Babylon language fields are ignored", () async {
    final dir = Directory.systemTemp.createTempSync();
    try {
      final source = File("${dir.path}/malformed.bgl");
      final output = "${dir.path}/out";
      // Empty and nine-byte payloads for source and target language fields.
      final malformed = [
        [0x63, 0, 0x07],
        [0x63, 0, 0x08],
        [0xf3, 0, 0x07, ...List.filled(8, 0), 0x0b],
        [0xf3, 0, 0x08, ...List.filled(8, 0), 0x0b],
      ];
      for (final (metadata, text, bytes) in [
        (
          [0x73, 0, 0x1a, 0x4d, 0x73, 0, 0x1b, 0x4d],
          "سلام",
          [0xd3, 0xe1, 0xc7, 0xe3],
        ),
        ([0x83, 0, 17, 128, 0], "سلام", utf8.encode("سلام")),
        (
          [0xa3, 0, 0x1a, 0, 0, 0, 0, 0xa3, 0, 0x1b, 0, 0, 0, 0],
          "café",
          [0x63, 0x61, 0x66, 0xe9],
        ),
      ]) {
        for (final toEnglish in [false, true]) {
          final record = toEnglish
              ? [bytes.length, ...bytes, 0, 1, 97]
              : [1, 97, 0, bytes.length, ...bytes];
          source.writeAsBytesSync([
            18,
            52,
            0,
            2,
            0,
            6,
            ...gzip.encode([
              ...[1, record.length, ...record],
              ...malformed.expand((field) => field),
              ...metadata,
            ]),
          ]);
          await convertBgl(source.path, output, "malformed");
          final reader = StarDictReader("$output/glossary");
          try {
            await reader.init();
            final (word, definition) = toEnglish ? (text, "a") : ("a", text);
            expect((await reader.lookup(word)).single.content, definition);
          } finally {
            await reader.close();
          }
        }
      }
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test("invalid Babylon headers leave no conversion directory", () async {
    final dir = Directory.systemTemp.createTempSync();
    try {
      final source = File("${dir.path}/bad.bgl");
      for (final bytes in <List<int>>[
        [18, 52],
        [18, 52, 0, 2, 0, 5, 0, 0],
        [18, 52, 0, 2, 0, 6, 0, 0],
        [
          18,
          52,
          0,
          2,
          0,
          6,
          ...gzip.encode([1, 20, 1]),
        ],
      ]) {
        source.writeAsBytesSync(bytes);
        try {
          await convertBgl(source.path, "${dir.path}/out", "bad");
          fail("Accepted invalid input");
        } on FormatException {
          expect(dir.listSync().length, 1);
        }
      }
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
