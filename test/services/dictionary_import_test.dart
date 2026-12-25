import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:archive/archive.dart";
import "package:ciyue/services/imports/dictionary_import.dart";
import "package:dict_reader/dict_reader.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync("formats-"));
  tearDown(() => temp.deleteSync(recursive: true));
  String file(String name, List<int> data) =>
      (File("${temp.path}/$name")..writeAsBytesSync(data)).path;
  Future<String> read(List<String> files, String key) async {
    final ifo = importDictionaryCopy(files, temp.path);
    final reader = StarDictReader(ifo.substring(0, ifo.length - 4));
    try {
      await reader.init();
      return (await reader.lookup(key)).single.content;
    } finally {
      await reader.close();
    }
  }

  test("reimport restores missing files and preserves StarDict order", () {
    final path = file(
      "order.dsl",
      utf8.encode("ß\n  a\nÄ\n  b\nz\n  c\nZ\n  d"),
    );
    final ifo = importDictionaryCopy([path], temp.path);
    final base = ifo.substring(0, ifo.length - 4);
    for (final suffix in ["ifo", "idx", "dict"]) {
      File("$base.$suffix").deleteSync();
    }
    expect(importDictionaryCopy([path], temp.path), ifo);
    expect(File(ifo).existsSync(), isTrue);
    expect(File("$base.dict").lengthSync(), greaterThan(0));
    final index = File("$base.idx").readAsBytesSync();
    var offset = 0;
    for (final key in ["Z", "z", "Ä", "ß"]) {
      final end = index.indexOf(0, offset);
      expect(utf8.decode(index.sublist(offset, end)), key);
      offset = end + 9;
    }
    expect(offset, index.length);
  });

  test("wudict markdown and gzip keep aliases, tables and redirects", () async {
    const text = """# Pocket
wudict: 1.3
from: en

## go
## went

**Move** [fast](entry://fast)

> ## nested

Heading
-------

| word |
| --- |
| test |

## gone

see: GO
""";
    for (final name in ["a.wudict.md", "a.wudict.md.gz", "a.md.gz"]) {
      final bytes = utf8.encode(text);
      final path = file(
        name,
        name.endsWith(".gz") ? gzip.encode(bytes) : bytes,
      );
      final html = await read([path], "went");
      expect(html, contains("<strong>Move</strong>"));
      expect(html, contains("<table>"));
      expect(html, contains("entry://fast"));
      expect(await read([path], "gone"), html);
    }
  });
  test(
    "reject ordinary Markdown, unsupported versions and false ZIM files",
    () {
      for (final line in ["Notes", "wudict: 2"]) {
        expect(
          () => importDictionaryCopy([
            file(
              "bad.wudict.md",
              utf8.encode("# Title\n$line\n\n## Entry\nbody"),
            ),
          ], temp.path),
          throwsFormatException,
        );
      }
      expect(
        () => storePickedZim(Uint8List(80), temp.path),
        throwsFormatException,
      );
    },
  );
  test("UTF-16 dictzip DSL aliases, formatting and references", () async {
    const text = '#NAME "FA"\ncolo(u)r\nرنگ\n\t[b]~[/b] <<red>> {{comment}}';
    final path = file(
      "fa.dsl.dz",
      gzip.encode([
        255,
        254,
        for (final c in text.codeUnits) ...[c & 255, c >> 8],
      ]),
    );
    for (final word in ["color", "colour", "رنگ"]) {
      expect(
        await read([path], word),
        contains('<b>color</b> <a href="entry://red">red</a>'),
      );
    }
  });
  test(
    "DSL resources stay in the ZIP and unsafe paths never become URLs",
    () async {
      final path = file(
        "example.dsl.dz",
        gzip.encode(
          utf8.encode(
            "term\n [s]fig 1.png[/s] [s]a.ogg[/s] [s]../private.jpg[/s]",
          ),
        ),
      );
      final zip = Archive()..addFile(ArchiveFile.bytes("fig 1.png", [1, 2, 3]));
      final bytes = ZipEncoder().encodeBytes(zip);
      final side = file("example.dsl.files.zip", bytes);
      final html = await read([path, side], "term");
      expect(html, contains('src="res/fig%201.png"'));
      expect(html, contains('src="res/a.ogg"'));
      expect(html, isNot(contains('src="res/..')));
      final ifo = importDictionaryCopy([path], temp.path);
      expect(
        File(ifo.replaceFirst(".ifo", ".res.zip")).readAsBytesSync(),
        bytes,
      );
      expect(
        () => importDictionaryCopy([
          path,
          file("another.dsl.files.zip", bytes),
        ], temp.path),
        throwsFormatException,
      );
    },
  );
  test("DSL title tabs and alternate resource ZIP names from Android", () {
    final bytes = ZipEncoder().encodeBytes(
      Archive()..addFile(ArchiveFile.bytes("a.png", [1])),
    );
    for (final side in ["example.files.zip", "example.dsl.dz.files.zip"]) {
      final selection = {
        "example.dsl.dz": Uint8List.fromList(
          gzip.encode(utf8.encode('#NAME\t"Demo"\nterm\n [s]a.png[/s]')),
        ),
        side: bytes,
      };
      final ifo = importDictionaryCopy(
        selection.keys.toList(),
        temp.path,
        selection: selection,
      );
      expect(File(ifo).readAsStringSync(), contains("bookname=Demo"));
      expect(
        File(ifo.replaceFirst(".ifo", ".res.zip")).readAsBytesSync(),
        bytes,
      );
    }
  });
  test("DSL nested articles keep their own lookup keys", () async {
    final path = file(
      "phrases.dsl",
      utf8.encode("look\n  [i]verb[/i]\n  @ ~ up\n  search\n  @\n  end"),
    );
    expect(await read([path], "look up"), "search");
    expect(await read([path], "look"), contains("entry://look%20up"));
  });
  test("compressed XDXF aliases and nested markup", () async {
    final path = file(
      "demo.xdxf.dz",
      gzip.encode(
        utf8.encode(
          "<xdxf><ar><k>one</k><k>1</k><def><b>یک</b></def></ar></xdxf>",
        ),
      ),
    );
    expect(await read([path], "1"), contains("<b>یک</b>"));
  });
  test("DictD uses byte offsets with compressed and plain data", () async {
    final index = file("demo.index", utf8.encode("one\tC\tE\n"));
    final data = utf8.encode("xxیک");
    expect(await read([index, file("demo.dict", data)], "one"), "یک");
    file("demo.dict.dz", gzip.encode(data));
    expect(await read([index], "one"), "یک");
  });
  test("DictD gzip index keeps its stem and finds the companion", () async {
    final data = utf8.encode("xxیک");
    final index = file("gz.index.gz", gzip.encode(utf8.encode("one\tC\tE\n")));
    expect(await read([index, file("gz.dict", data)], "one"), "یک");
  });
  test("GLS preserves HTML, alternatives and duplicate senses", () async {
    final path = file(
      "demo.gls",
      utf8.encode(
        "### Glossary title: Demo\r\n### Glossary section:\r\na|A1\r\n<b>first</b>\r\n\r\na\r\nsecond",
      ),
    );
    expect(await read([path], "A1"), "<b>first</b>");
    expect(await read([path], "a"), "<b>first</b><hr>second");
  });
  test("GLS skips multiline headers and respects RTL metadata", () async {
    final path = file(
      "fa.gls",
      utf8.encode(
        "### Description: Demo\nsecond line\n### Target language: Persian\n### Glossary section:\nbook|book\nکتاب",
      ),
    );
    expect(await read([path], "book"), '<div dir="rtl">کتاب</div>');
  });
  test("Jitendex keeps forms separate and orders banks numerically", () async {
    final zip = Archive();
    void add(String name, Object value) =>
        zip.addFile(ArchiveFile.bytes(name, utf8.encode(jsonEncode(value))));
    add("index.json", {"title": "Examples", "format": 3});
    add("term_bank_10.json", [
      [
        "cat",
        "",
        "",
        "",
        0,
        ["last"],
        0,
        "",
      ],
    ]);
    add("tag_bank_1.json", [
      ["n", "pos", 0, "noun", 0],
    ]);
    Map<String, Object> node(String tag, String role, Object content) => {
      "tag": tag,
      "data": {"content": role},
      "content": content,
    };
    add("term_bank_2.json", [
      [
        "cat",
        "",
        "n",
        "",
        0,
        [
          {
            "type": "structured-content",
            "content": node("ul", "sense-groups", [
              node("li", "sense-group", node("div", "sense-note", "pet")),
              node("li", "sense-group", [
                node("div", "example-sentence", "a cat"),
                node("div", "xref", {
                  "tag": "a",
                  "href": "?query=dog",
                  "content": "dog",
                }),
              ]),
              node("li", "forms", "cats"),
            ]),
          },
        ],
        0,
        "",
      ],
    ]);
    final path = file("examples.zip", ZipEncoder().encodeBytes(zip));
    final html = await read([path], "cat");
    expect(html, contains("n (noun)"));
    expect(html, contains("entry://dog"));
    expect(html, contains("<aside"));
    expect("<section>".allMatches(html).length, 2);
    expect(html, contains("cats"));
    expect(html, contains("last"));
    expect(html.indexOf("cats"), lessThan(html.indexOf("last")));
  });
  test("Yomitan structured content, readings, frequency and pitch", () async {
    final archive = Archive();
    void add(String name, Object data) =>
        archive.addFile(ArchiveFile.bytes(name, utf8.encode(jsonEncode(data))));
    add("index.json", {"title": "test", "format": 3});
    add("term_bank_1.json", [
      [
        "犬",
        "いぬ",
        "",
        "",
        1,
        [
          {
            "type": "structured-content",
            "content": {"tag": "b", "content": "dog & pup"},
          },
        ],
        1,
        "",
      ],
    ]);
    add("term_meta_bank_1.json", [
      ["犬", "freq", 12],
      [
        "犬",
        "pitch",
        {
          "reading": "いぬ",
          "pitches": [
            {"position": 2},
          ],
        },
      ],
    ]);
    final path = file("demo.zip", ZipEncoder().encodeBytes(archive));
    expect(await read([path], "いぬ"), contains("<b>dog &amp; pup</b>"));
    expect(await read([path], "犬"), contains("Frequency: 12"));
    expect(await read([path], "犬"), contains("Pitch: 2"));
  });
  for (final codec in ["", "zlib", "bz2", "lzma2"]) {
    test("SLOB $codec reads bin offsets and content types", () async {
      final bin = [0, 0, 0, 0, 0, 0, 1, 44, ...utf8.encode("abc" * 100)];
      final compressed = switch (codec) {
        "zlib" => zlib.encode(bin),
        "bz2" => BZip2Encoder().encodeBytes(bin),
        // Python lzma.compress with FORMAT_RAW and FILTER_LZMA2.
        "lzma2" => base64Decode("4AEzAA9dAABpfp/zyTt4ihVU01HAAAA="),
        _ => bin,
      };
      List<int> u32(int n) =>
          (ByteData(4)..setUint32(0, n)).buffer.asUint8List();
      final header = [
        ...ascii.encode("!-1SLOB\x1f"),
        ...List.filled(16, 0),
        5,
        ...ascii.encode("utf-8"),
        codec.length,
        ...ascii.encode(codec),
        0,
        1,
        0,
        10,
        ...ascii.encode("text/plain"),
        ...u32(1),
      ];
      final refs = [
        ...u32(1),
        ...List.filled(8, 0),
        0,
        3,
        ...ascii.encode("key"),
        ...List.filled(7, 0),
      ];
      final store = [
        ...u32(1),
        ...List.filled(8, 0),
        ...u32(1),
        0,
        ...u32(compressed.length),
        ...compressed,
      ];
      final start = header.length + 16 + refs.length;
      final path = file("demo.slob", [
        ...header,
        ...u32(0),
        ...u32(start),
        ...u32(0),
        ...u32(start + store.length),
        ...refs,
        ...store,
      ]);
      expect(await read([path], "key"), "abc" * 100);
    });
  }
  test("picker bytes do not require filesystem access", () async {
    final selection = {
      "fa.index": utf8.encode("one\tA\tE\n"),
      "fa.dict": utf8.encode("یک"),
    };
    final ifo = importDictionaryCopy(
      selection.keys.toList(),
      temp.path,
      selection: selection,
    );
    expect(File(ifo.replaceFirst(".ifo", ".dict")).readAsStringSync(), "یک");
    expect(
      () => importDictionaryCopy(
        ["fa.index"],
        temp.path,
        selection: {"fa.index": selection["fa.index"]!},
      ),
      throwsFormatException,
    );
  });
  test("invalid input leaves no converted copy", () {
    for (final ext in ["slob", "zip", "gls", "dsl", "xdxf", "index"]) {
      final path = file("bad.$ext", [1, 2, 3]);
      expect(() => importDictionaryCopy([path], temp.path), throwsA(anything));
    }
    expect(temp.listSync().whereType<Directory>(), isEmpty);
  });
}
