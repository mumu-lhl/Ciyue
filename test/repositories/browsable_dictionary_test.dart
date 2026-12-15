import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/database/app/app.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/personal_dictionary.dart";
import "package:ciyue/repositories/stardict.dart";
import "package:ciyue/repositories/zim.dart";
import "package:ciyue/services/personal_dictionary_service.dart";
import "package:drift/drift.dart" show driftRuntimeOptions;
import "package:drift/native.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart"
    hide expect, test, setUp, tearDown, group;
import "package:test/test.dart";

import "../zim_fixture.dart";

/// Sequential access ([BrowsableDictionary]) has one contract per format but
/// three different implementations behind it: a binary search over the sorted
/// MDX key list, `resolveIndex` for StarDict, a scan for ZIM's unsorted dirent
/// order, and two SQL queries for personal dictionaries. These tests pin the
/// contract for the three that build cheap fixtures; MDX shares `_writeMdx`
/// with `dictionary_test.dart` and is covered there.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel("plugins.flutter.io/path_provider"),
        (call) async => Directory.systemTemp.path,
      );

  group("personal dictionary", () {
    late AppDatabase database;
    late PersonalDictionary dictionary;

    setUp(() async {
      database = AppDatabase(NativeDatabase.memory());
      final service = PersonalDictionaryService(database);
      final id = await service.createDictionary("My Words");
      await service.createEntry(
        id,
        headwords: ["Apple", "apple fruit"],
        body: "A **red** fruit.",
      );
      await service.createEntry(id, headwords: ["application"], body: "App.");
      await service.createEntry(id, headwords: ["banana"], body: "Fruit.");
      dictionary = PersonalDictionary(path: "personal:$id", database: database);
      await dictionary.init();
    });

    tearDown(() async {
      await dictionary.close();
      await database.close();
    });

    test("walks headwords in display order", () async {
      expect(await dictionary.headwordCount(), 4);
      // `headword, id`: uppercase sorts before lowercase in SQLite's BINARY
      // collation, which is what prefix search uses too.
      expect(await dictionary.headwordAt(0), "Apple");
      expect(await dictionary.headwordAt(1), "apple fruit");
      expect(await dictionary.headwordAt(2), "application");
      expect(await dictionary.headwordAt(3), "banana");
    });

    test("out-of-range positions answer null instead of throwing", () async {
      expect(await dictionary.headwordAt(-1), isNull);
      expect(await dictionary.headwordAt(4), isNull);
      expect(await dictionary.headwordAt(999), isNull);
    });

    test("indexOf round-trips with headwordAt and folds spelling", () async {
      for (var i = 0; i < 4; i++) {
        final headword = await dictionary.headwordAt(i);
        expect(await dictionary.indexOf(headword!), i, reason: headword);
      }
      // `indexOf` goes through the same normalisation exact lookup uses, so a
      // query spelled in another case still finds the stored headword.
      expect(await dictionary.indexOf("APPLE"), 0);
      expect(await dictionary.indexOf("missing"), isNull);
    });
  });

  group("stardict", () {
    late Directory dir;
    late Stardict dictionary;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp("stardict_browsable");
      dictionary = Stardict(path: await _writeStardictFixture(dir))..id = 41;
      await dictionary.init();
    });

    tearDown(() async {
      await dictionary.close();
      await dir.delete(recursive: true);
    });

    test("walks the .idx entries in file order", () async {
      expect(await dictionary.headwordCount(), 2);
      expect(await dictionary.headwordAt(0), "apple");
      expect(await dictionary.headwordAt(1), "banana");
      expect(await dictionary.headwordAt(2), isNull);
      expect(await dictionary.headwordAt(-1), isNull);
    });

    test("indexOf resolves case and synonyms through resolveIndex", () async {
      expect(await dictionary.indexOf("banana"), 1);
      expect(await dictionary.indexOf("APPLE"), 0);
      // A `.syn` alias answers with the position of its target.
      expect(await dictionary.indexOf("fruit"), 0);
      expect(await dictionary.indexOf("missing"), isNull);
    });
  });

  group("zim", () {
    late Directory dir;
    late Zim dictionary;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp("zim_browsable");
      final builder = ZimFixtureBuilder()
        ..addArticle("Apple", "Apple", "<h1>Apple</h1>")
        ..addArticle("Banana", "Banana", "<h1>Banana</h1>")
        ..addArticle("Cherry", "Cherry", "<h1>Cherry</h1>");
      // `Zim` appends `.zim` itself, so the builder's path is stripped first.
      final base = (await builder.write(
        dir,
        "sample",
      )).replaceAll(RegExp(r"\.zim$"), "");
      dictionary = Zim(path: base)..id = 42;
      await dictionary.init();
    });

    tearDown(() async {
      await dictionary.close();
      await dir.delete(recursive: true);
    });

    test("walks the dirent order its wordAt exposes", () async {
      expect(await dictionary.headwordCount(), 3);
      final titles = <String>{};
      for (var i = 0; i < 3; i++) {
        titles.add((await dictionary.headwordAt(i))!);
      }
      // Dirent order is not alphabetical, so only the set is asserted.
      expect(titles, {"Apple", "Banana", "Cherry"});
      expect(await dictionary.headwordAt(3), isNull);
      expect(await dictionary.headwordAt(-1), isNull);
    });

    test("indexOf answers the article position, not the entry index", () async {
      for (final title in ["Apple", "Banana", "Cherry"]) {
        final index = await dictionary.indexOf(title);
        expect(index, isNotNull, reason: title);
        // Guards the two index spaces: a value from resolveIndex fed to
        // wordAt would answer another title, or throw.
        expect(await dictionary.headwordAt(index!), title);
      }
      expect(await dictionary.indexOf("missing"), isNull);
    });
  });
}

/// Writes a two-entry StarDict dictionary plus one `.syn` alias.
Future<String> _writeStardictFixture(Directory dir) async {
  const entries = <String, String>{
    "apple": "a fruit",
    "banana": "a yellow fruit",
  };

  final dictBytes = BytesBuilder();
  final idx = BytesBuilder();
  final wordIndex = <String, int>{};
  var index = 0;
  for (final entry in entries.entries) {
    wordIndex[entry.key] = index++;
    idx.add(utf8.encode(entry.key));
    idx.addByte(0);
    idx.add(_uint32BE(dictBytes.length));
    final body = utf8.encode(entry.value);
    idx.add(_uint32BE(body.length));
    dictBytes.add(body);
  }

  final syn = BytesBuilder()
    ..add(utf8.encode("fruit"))
    ..addByte(0)
    ..add(_uint32BE(wordIndex["apple"]!));

  final base = "${dir.path}/fixture";
  await File("$base.dict").writeAsBytes(dictBytes.takeBytes());
  await File("$base.idx").writeAsBytes(idx.takeBytes());
  await File("$base.syn").writeAsBytes(syn.takeBytes());
  await File("$base.ifo").writeAsString(
    "StarDict's dict ifo file\n"
    "version=2.4.2\n"
    "bookname=Fixture\n"
    "wordcount=2\n"
    "synwordcount=1\n",
  );
  return base;
}

List<int> _uint32BE(int value) =>
    (ByteData(4)..setUint32(0, value, Endian.big)).buffer.asUint8List();
