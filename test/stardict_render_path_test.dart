import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/stardict.dart";
import "package:ciyue/ui/core/word_display/stardict_native_view.dart";
import "package:flutter_test/flutter_test.dart";

/// Writes a one-entry StarDict dictionary into [dir] and returns its base path.
///
/// [type] is the StarDict field type letter (`h` for HTML, `m` for plain text),
/// [withCss] puts a `cascade`-free `<name>.css` next to the `.ifo`, the shape
/// #849 links from every entry.
Future<String> writeDict(
  Directory dir, {
  required String name,
  required String type,
  required String text,
  bool withCss = false,
}) async {
  final record = BytesBuilder()
    ..addByte(type.codeUnitAt(0))
    ..add(utf8.encode(text))
    ..addByte(0);
  final recordBytes = record.takeBytes();

  final idx = BytesBuilder()
    ..add(utf8.encode("test"))
    ..addByte(0)
    ..add((ByteData(4)..setUint32(0, 0, Endian.big)).buffer.asUint8List())
    ..add(
      (ByteData(
        4,
      )..setUint32(0, recordBytes.length, Endian.big)).buffer.asUint8List(),
    );

  final base = "${dir.path}/$name";
  await File("$base.dict").writeAsBytes(recordBytes);
  await File("$base.idx").writeAsBytes(idx.takeBytes());
  await File("$base.ifo").writeAsString(
    "StarDict's dict ifo file\n"
    "version=2.4.2\n"
    "bookname=$name\n"
    "wordcount=1\n"
    "description=$name fixture\n",
  );
  if (withCss) {
    await File("$base.css").writeAsString("html, body { color: #c00; }\n");
  }
  return base;
}

void main() {
  late Directory dir;
  final opened = <Stardict>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp("stardict_render_path");
  });

  tearDown(() async {
    for (final dict in opened) {
      await dict.close();
    }
    opened.clear();
    await dir.delete(recursive: true);
  });

  /// Loads the dictionary at [base] and runs the lookup that populates the
  /// structured fields the native renderer reads.
  Future<(Stardict, List<DictionaryEntryData>)> load(String base) async {
    final dict = Stardict(path: base)..id = base.hashCode;
    opened.add(dict);
    await dict.init();
    final entries = await dict.readExactEntries(["test"]);
    expect(entries, isNotEmpty);
    return (dict, entries);
  }

  test("a dictionary that ships a stylesheet keeps the WebView", () async {
    final base = await writeDict(
      dir,
      name: "with-css",
      type: "m",
      text: "a plain text entry",
      withCss: true,
    );
    final (dict, entries) = await load(base);

    // The fixture only proves anything if the stylesheet is actually seen:
    // an unnoticed `.css` would make this test pass for the wrong reason.
    expect(dict.hasCss, isTrue);

    expect(nativeEntriesFor(dict, entries), isNull);
  });

  test("plain text entries without a stylesheet render natively", () async {
    final base = await writeDict(
      dir,
      name: "plain",
      type: "m",
      text: "a plain text entry",
    );
    final (dict, entries) = await load(base);

    expect(dict.hasCss, isFalse);

    final native = nativeEntriesFor(dict, entries);
    expect(native, isNotNull);
    expect(native!.single.headword, "test");
    expect(native.single.fields.single.type, "m");
  });

  test("HTML entries keep the WebView", () async {
    final base = await writeDict(
      dir,
      name: "html",
      type: "h",
      text: '<div class="hw">test</div>',
    );
    final (dict, entries) = await load(base);

    expect(nativeEntriesFor(dict, entries), isNull);
  });

  test("no entries means no native section", () async {
    final base = await writeDict(
      dir,
      name: "empty",
      type: "m",
      text: "a plain text entry",
    );
    final (dict, _) = await load(base);

    expect(nativeEntriesFor(dict, const []), isNull);
  });
}
