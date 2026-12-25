import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:drift/drift.dart" show Value;
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart" hide expect, test;
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:test/test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel("plugins.flutter.io/path_provider"),
        (call) async => Directory.systemTemp.path,
      );

  test("createLoadedDictionary keeps the requested id and type", () {
    // The full-text index section and the properties page use the result
    // without calling initMetadata(), so `type` must be assigned here:
    // Mdict.type is read by FullTextSearchService.ensureBuilt.
    const cases = <(int, String)>[
      (1, "/tmp/sample"),
      (DictionaryType.stardict, "/tmp/sample"),
      (DictionaryType.zim, "/tmp/sample"),
      (DictionaryType.personal, "personal:7"),
    ];
    for (final (type, path) in cases) {
      final dictionary = createLoadedDictionary(path: path, type: type, id: 7);
      expect(dictionary.type, type, reason: "type $type");
      expect(dictionary.id, 7, reason: "id for type $type");
    }
  });

  test("MDict entries are wrapped in standards mode", () {
    final dictionary = Mdict(path: "/tmp/sample.mdx");
    expect(
      dictionary.wrapContentWithResources("<p>definition</p>"),
      "<!DOCTYPE html>\n<p>definition</p>",
    );

    dictionary.hasCss = true;
    dictionary.hasJs = true;
    final withResources = dictionary.wrapContentWithResources(
      "<p>definition</p>",
    );
    expect(withResources, startsWith("<!DOCTYPE html>\n"));
    expect(withResources, contains('href="sample.mdx.css"'));
    expect(withResources, contains('src="sample.mdx.js"'));
  });

  test(
    "BrowsableDictionary walks the key order and round-trips indexOf",
    () async {
      final directory = await Directory.systemTemp.createTemp(
        "ciyue_mdx_browse_",
      );
      final mdxFile = await _writeMdx(directory, [
        ("cherry", "<p>cherry definition</p>"),
        ("apple", "<p>apple definition</p>"),
        ("banana", "<p>banana definition</p>"),
      ]);
      final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
      await dictionaryListDao.add(path, "Browsable test");
      final dictionary = Mdict(path: path);

      addTearDown(() async {
        await dictionary.close();
        await dictionaryListDao.remove(path);
        await directory.delete(recursive: true);
      });

      await dictionary.init();

      expect(await dictionary.headwordCount(), 3);
      // The fixture writes its keys sorted, which is the order `wordAt` walks.
      expect(await dictionary.headwordAt(0), "apple");
      expect(await dictionary.headwordAt(2), "cherry");
      expect(await dictionary.headwordAt(3), isNull);
      expect(await dictionary.headwordAt(-1), isNull);

      for (var i = 0; i < 3; i++) {
        final headword = await dictionary.headwordAt(i);
        expect(await dictionary.indexOf(headword!), i, reason: headword);
      }
      expect(await dictionary.indexOf("missing"), isNull);
    },
  );

  test("indexOf walks the key block when no .cidx makes it sorted", () async {
    final directory = await Directory.systemTemp.createTemp(
      "ciyue_mdx_unsorted_",
    );
    // A dictionary whose author did not sort its keys: without a `.cidx`
    // the sequence is this order, so bisecting it would land anywhere.
    final mdxFile = await _writeMdx(directory, [
      ("cherry", "<p>cherry definition</p>"),
      ("apple", "<p>apple definition</p>"),
      ("banana", "<p>banana definition</p>"),
      ("Arbeit", "<p>arbeit definition</p>"),
    ], sortKeys: false);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Unsorted test");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    expect(await dictionary.headwordAt(0), "cherry");
    expect(await dictionary.indexOf("banana"), 2);
    expect(await dictionary.indexOf("Arbeit"), 3);
    expect(await dictionary.indexOf("arbeit"), isNull);
  });

  test("follows chained @@@LINK records", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("book", "<p>book definition</p>"),
      ("books", "@@@LINK=plural"),
      ("plural", "@@@LINK=book"),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("books");

    expect(entry?.content, "<p>book definition</p>");
  });

  test("resolves links without dropping duplicate-key definitions", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("book", "<p>book definition</p>"),
      ("other", "<p>other definition</p>"),
      ("books", "@@@LINK=book"),
      ("books", "@@@LINK=other"),
      ("books", "<p>variant definition</p>"),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("books");

    expect(
      entry?.content,
      allOf(
        contains("<p>book definition</p>"),
        contains("<p>other definition</p>"),
        contains("<p>variant definition</p>"),
        isNot(contains("@@@LINK=")),
      ),
    );
  });

  test("resolves concatenated @@@LINK records with separators", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("first", "<p>first definition</p>"),
      ("second", "<p>second definition</p>"),
      ("third", "<p>third definition</p>"),
      ("fourth", "<p>fourth definition</p>"),
      (
        "alias",
        "@@@LINK=first\n@@@LINK=second\r@@@LINK=third\u0000@@@LINK=fourth",
      ),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("alias");

    expect(
      entry?.content,
      allOf(
        contains("<p>first definition</p>"),
        contains("<p>second definition</p>"),
        contains("<p>third definition</p>"),
        contains("<p>fourth definition</p>"),
        isNot(contains("@@@LINK=")),
      ),
    );
  });

  test("keeps unresolved links instead of fuzzy matching", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("alias", "@@@LINK=boook"),
      ("book", "<p>book definition</p>"),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("alias");

    expect(entry?.content, "@@@LINK=boook");
  });

  test("trims whitespace around @@@LINK targets", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("book", "<p>book definition</p>"),
      ("alias", " \n@@@LINK= book \r\n"),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("alias");

    expect(entry?.content, "<p>book definition</p>");
  });

  test("stops cyclic @@@LINK records", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("a", "@@@LINK=b"),
      ("b", "@@@LINK=a"),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("a");

    expect(entry?.content, "@@@LINK=a");
  });

  // The cycle guard keys on the headword `resolveExactKey` returns, not on the
  // text after `@@@LINK=`. That is what makes the two spellings of one entry a
  // single node; keying on the link text instead would recurse until the test
  // times out, which is why these carry a timeout rather than hanging CI.
  test("stops a record that links to itself", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [("Haus", "@@@LINK=Haus")]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("Haus");

    expect(entry?.content, "@@@LINK=Haus");
  }, timeout: const Timeout(Duration(seconds: 15)));

  test(
    "stops two records that link to each other in different cases",
    () async {
      final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
      final mdxFile = await _writeMdx(directory, [
        ("Farbe", "@@@LINK=farbe"),
        ("farbe", "@@@LINK=Farbe"),
      ]);
      final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
      await dictionaryListDao.add(path, "Test dictionary");
      final dictionary = Mdict(path: path);

      addTearDown(() async {
        await dictionary.close();
        await dictionaryListDao.remove(path);
        await directory.delete(recursive: true);
      });

      await dictionary.init();

      final entry = await dictionary.readExactEntry("Farbe");

      expect(entry?.content, "@@@LINK=Farbe");
    },
    timeout: const Timeout(Duration(seconds: 15)),
  );

  test("stops a record that links to itself under another case", () async {
    // Only `Haus` exists; `haus` reaches it through the case variants. Should
    // the variants ever stop resolving, this still passes: the assertion is
    // "no recursion, raw text kept", and variant resolution has its own tests.
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [("Haus", "@@@LINK=haus")]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entry = await dictionary.readExactEntry("Haus");

    expect(entry?.content, "@@@LINK=haus");
  }, timeout: const Timeout(Duration(seconds: 15)));

  test("readExactEntries reads each distinct headword once", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("book", "<p>book definition</p>"),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entries = await dictionary.readExactEntries(["book", "Book", "BOOK"]);
    expect(entries, hasLength(1));
    expect(entries.single.headword, "book");
    expect(entries.single.content, "<p>book definition</p>");
  }, timeout: const Timeout(Duration(seconds: 15)));

  test(
    "readExactEntries keeps distinct spellings as separate entries",
    () async {
      final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
      final mdxFile = await _writeMdx(directory, [
        ("abend", "<p>evening (lowercase)</p>"),
        ("Abend", "<p>evening (capitalised)</p>"),
      ]);
      final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
      await dictionaryListDao.add(path, "Test dictionary");
      final dictionary = Mdict(path: path);

      addTearDown(() async {
        await dictionary.close();
        await dictionaryListDao.remove(path);
        await directory.delete(recursive: true);
      });

      await dictionary.init();

      // The all-caps query folds to the lowercase headword, so three
      // candidates yield two entries in first-seen order.
      final entries = await dictionary.readExactEntries([
        "abend",
        "Abend",
        "ABEND",
      ]);
      expect(entries.map((entry) => entry.headword), ["abend", "Abend"]);
      expect(entries[0].content, contains("lowercase"));
      expect(entries[1].content, contains("capitalised"));
    },
    timeout: const Timeout(Duration(seconds: 15)),
  );

  test("readExactEntries honours already-resolved keys", () async {
    final directory = await Directory.systemTemp.createTemp("ciyue_mdict_");
    final mdxFile = await _writeMdx(directory, [
      ("book", "<p>book definition</p>"),
    ]);
    final path = mdxFile.path.substring(0, mdxFile.path.length - 4);
    await dictionaryListDao.add(path, "Test dictionary");
    final dictionary = Mdict(path: path);

    addTearDown(() async {
      await dictionary.close();
      await dictionaryListDao.remove(path);
      await directory.delete(recursive: true);
    });

    await dictionary.init();

    final entries = await dictionary.readExactEntries(
      ["Book"],
      resolvedKeys: {"Book": "book"},
    );
    expect(entries, hasLength(1));
    expect(entries.single.headword, "book");
  }, timeout: const Timeout(Duration(seconds: 15)));

  test("findAllFileByExtension ignores an unreadable directory", () async {
    if (Platform.isWindows) {
      markTestSkipped(
        "chmod-based permission test is not supported on Windows",
      );
      return;
    }
    final uid = Process.runSync("id", ["-u"]).stdout.toString().trim();
    if (uid == "0") {
      markTestSkipped("permission checks do not apply when running as root");
      return;
    }
    final root = await Directory.systemTemp.createTemp("ciyue_scan_perm_");
    final locked = Directory("${root.path}/locked")..createSync();
    final child = Directory("${locked.path}/child")..createSync();
    File("${child.path}/a.mdx").writeAsStringSync("x");
    Process.runSync("chmod", ["000", locked.path]);
    try {
      final output = <String>[];
      await findAllFileByExtension(child, output, "mdx");
      expect(output, isEmpty);
    } finally {
      Process.runSync("chmod", ["700", locked.path]);
      await root.delete(recursive: true);
    }
  });

  testWidgets("failed MDD indexing rolls back and respects dialog ownership", (
    tester,
  ) async {
    late BuildContext importContext;
    final router = GoRouter(
      initialLocation: "/",
      routes: [
        GoRoute(
          path: "/",
          builder: (_, _) => const Scaffold(body: Text("root")),
        ),
        GoRoute(
          path: "/import",
          builder: (context, _) {
            importContext = context;
            return const Scaffold(body: Text("import page"));
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    unawaited(router.push("/import"));
    await tester.pumpAndSettle();
    expect(find.text("import page"), findsOneWidget);

    const triggerName = "fail_mdd_resource_insert";
    var existingId = -1;
    late Directory directory;
    late File mddFile;
    late String existingPath;

    Future<void> createFailingTrigger() => mainDatabase.customStatement(
      "CREATE TRIGGER $triggerName BEFORE INSERT ON mdd_audio_resource "
      "BEGIN SELECT RAISE(ABORT, 'boom'); END;",
    );

    Future<void> dropTrigger() =>
        mainDatabase.customStatement("DROP TRIGGER IF EXISTS $triggerName");

    Future<void> openLoadingDialog() async {
      unawaited(
        showDialog<void>(
          context: importContext,
          barrierDismissible: false,
          builder: (_) => const AlertDialog(content: Text("loading")),
        ),
      );
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
    }

    try {
      await tester.runAsync(() async {
        directory = await Directory.systemTemp.createTemp(
          "ciyue_mdd_rollback_",
        );
        mddFile = await _writeMdx(directory, [
          ("\\ID1.spx", "one"),
          ("\\ID2.spx", "two"),
        ], fileName: "audio.mdd");
        existingPath = "${directory.path}/existing.zip";
        existingId = await mddAudioListDao.add(existingPath, "Existing");
        await mddAudioResourceDao.add([
          MddAudioResourceCompanion(
            key: const Value("\\K.spx"),
            blockOffset: const Value(0),
            startOffset: const Value(0),
            endOffset: const Value(1),
            compressedSize: const Value(1),
            mddAudioListId: Value(existingId),
          ),
        ]);
        await createFailingTrigger();
      });

      // Default dismissDialog: false — a failure rolls back and keeps the page.
      await tester.runAsync(() async {
        await selectAudioMdd(importContext, [mddFile.path]);
      });
      await tester.pumpAndSettle();
      expect(find.text("import page"), findsOneWidget);

      await tester.runAsync(() async {
        expect(await mddAudioListDao.existMddAudio(mddFile.path), isFalse);
        expect(await mddAudioListDao.existMddAudio(existingPath), isTrue);
        expect(await mddAudioResourceDao.countByMddAudioID(existingId), 1);
        final resources = await mainDatabase
            .select(mainDatabase.mddAudioResource)
            .get();
        expect(
          resources.where((row) => row.mddAudioListId != existingId),
          isEmpty,
        );
        await dropTrigger();
      });

      // Retry on the same page without pushing another route.
      await tester.runAsync(() async {
        await selectAudioMdd(importContext, [mddFile.path]);
      });
      await tester.pumpAndSettle();
      expect(find.text("import page"), findsOneWidget);

      await tester.runAsync(() async {
        final rows = await mddAudioListDao.allOrdered();
        final row = rows.firstWhere((row) => row.path == mddFile.path);
        expect(await mddAudioResourceDao.countByMddAudioID(row.id), 2);
        await mddAudioResourceDao.remove(row.id);
        await mddAudioListDao.remove(row.id);
        await createFailingTrigger();
      });

      // dismissDialog: true — failure closes only the dialog, not the page.
      await openLoadingDialog();
      await tester.runAsync(() async {
        await selectAudioMdd(importContext, [
          mddFile.path,
        ], dismissDialog: true);
      });
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text("import page"), findsOneWidget);

      await tester.runAsync(() async {
        expect(await mddAudioListDao.existMddAudio(mddFile.path), isFalse);
        await dropTrigger();
      });

      // dismissDialog: true — success also closes only the dialog.
      await openLoadingDialog();
      await tester.runAsync(() async {
        await selectAudioMdd(importContext, [
          mddFile.path,
        ], dismissDialog: true);
      });
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text("import page"), findsOneWidget);

      await tester.runAsync(() async {
        final rows = await mddAudioListDao.allOrdered();
        final row = rows.firstWhere((row) => row.path == mddFile.path);
        expect(await mddAudioResourceDao.countByMddAudioID(row.id), 2);
      });
    } finally {
      await tester.runAsync(() async {
        await mainDatabase.customStatement(
          "DROP TRIGGER IF EXISTS $triggerName",
        );
        if (existingId > 0) {
          await mddAudioResourceDao.remove(existingId);
          await mddAudioListDao.remove(existingId);
        }
        final imported = (await mddAudioListDao.allOrdered())
            .where((row) => row.path == mddFile.path)
            .firstOrNull;
        if (imported != null) {
          await mddAudioResourceDao.remove(imported.id);
          await mddAudioListDao.remove(imported.id);
        }
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });
    }
  });
}

Future<File> _writeMdx(
  Directory directory,
  List<(String, String)> entries, {
  bool sortKeys = true,
  String fileName = "redirect.mdx",
}) async {
  final orderedEntries = sortKeys
      ? ([...entries]..sort((a, b) => a.$1.compareTo(b.$1)))
      : entries;
  final keyPayload = BytesBuilder();
  final recordPayload = BytesBuilder();
  var recordOffset = 0;

  for (final (key, value) in orderedEntries) {
    _writeUint32BE(keyPayload, recordOffset);
    keyPayload.add(utf8.encode(key));
    keyPayload.addByte(0);

    final valueBytes = utf8.encode(value);
    recordPayload.add(valueBytes);
    recordOffset += valueBytes.length;
  }

  final keyBlock = _block(keyPayload.toBytes());
  final keyInfo = BytesBuilder();
  _writeUint32BE(keyInfo, orderedEntries.length);
  keyInfo.add([0, 0]);
  _writeUint32BE(keyInfo, keyBlock.length);
  _writeUint32BE(keyInfo, keyBlock.length - 8);

  final recordBlock = _block(recordPayload.toBytes());
  final header = utf8.encode(
    '<Dictionary><Encoding="UTF-8" GeneratedByEngineVersion="1.0" '
    'Encrypted="No"/></Dictionary>\u0000',
  );

  final file = BytesBuilder();
  _writeUint32BE(file, header.length);
  file.add(header);
  _writeUint32LE(file, 0);

  _writeUint32BE(file, 1);
  _writeUint32BE(file, orderedEntries.length);
  _writeUint32BE(file, keyInfo.length);
  _writeUint32BE(file, keyBlock.length);
  file.add(keyInfo.toBytes());
  file.add(keyBlock);

  _writeUint32BE(file, 1);
  _writeUint32BE(file, orderedEntries.length);
  _writeUint32BE(file, 8);
  _writeUint32BE(file, recordBlock.length);
  _writeUint32BE(file, recordBlock.length);
  _writeUint32BE(file, recordBlock.length - 8);
  file.add(recordBlock);

  final result = File("${directory.path}/$fileName");
  return result.writeAsBytes(file.toBytes());
}

List<int> _block(List<int> payload) {
  final builder = BytesBuilder();
  _writeUint32LE(builder, 0);
  _writeUint32BE(builder, 0);
  builder.add(payload);
  return builder.toBytes();
}

void _writeUint32BE(BytesBuilder builder, int value) {
  final bytes = ByteData(4)..setUint32(0, value, Endian.big);
  builder.add(bytes.buffer.asUint8List());
}

void _writeUint32LE(BytesBuilder builder, int value) {
  final bytes = ByteData(4)..setUint32(0, value, Endian.little);
  builder.add(bytes.buffer.asUint8List());
}
