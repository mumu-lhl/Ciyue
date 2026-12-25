import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:archive/archive.dart";
import "package:ciyue/services/imports/text_encoding.dart";
import "package:ciyue/services/stardict_html.dart";
import "package:ciyue/services/stardict_order.dart";
import "package:crypto/crypto.dart";
import "package:html_unescape/html_unescape.dart";
import "package:markdown/markdown.dart" as md;
import "package:path/path.dart" as p;
import "package:xml/xml.dart";

part "slob.dart";
part "text_formats.dart";
part "wudict.dart";
part "yomitan.dart";

const _limit = 128 * 1024 * 1024;

void checkDictionarySize(int length) {
  if (length > _limit) throw const FormatException("File exceeds 128 MiB");
}

const _escape = HtmlEscape(HtmlEscapeMode.element);

String _html(String s) => _escape.convert(s).replaceAll("\n", "<br>");

Uint8List _read(String path, Map<String, Uint8List>? selection) {
  if (selection != null) {
    final bytes = selection[path];
    if (bytes == null) {
      throw const FormatException("Select .index with .dict or .dict.dz");
    }
    return _inflate(path, bytes);
  }
  final file = File(path);
  checkDictionarySize(file.lengthSync());
  return _inflate(path, file.readAsBytesSync());
}

Uint8List _inflate(String path, Uint8List bytes) {
  checkDictionarySize(bytes.length);
  return path.toLowerCase().endsWith(".dz") ||
          path.toLowerCase().endsWith(".gz")
      ? GZipDecoder().decodeBytes(
          bytes,
          verify: true,
          throwOnError: true,
          maxOutputSize: _limit,
        )
      : bytes;
}

/// Android's picker path is temporary. Keep the native ZIM intact so its
/// random-access index and embedded resources remain available after restart.
String storePickedZim(Uint8List bytes, String support) {
  checkDictionarySize(bytes.length);
  if (bytes.length < 80 ||
      ByteData.sublistView(bytes).getUint32(0, Endian.little) != 0x044d495a) {
    throw const FormatException("Invalid ZIM header");
  }
  final dir = Directory(p.join(support, "picked_zim"))
    ..createSync(recursive: true);
  final file = File(p.join(dir.path, "${sha256.convert(bytes)}.zim"));
  if (!file.existsSync()) {
    final stage = dir.createTempSync();
    try {
      File(p.join(stage.path, "book.zim"))
        ..writeAsBytesSync(bytes, flush: true)
        ..renameSync(file.path);
    } finally {
      stage.deleteSync(recursive: true);
    }
  }
  return file.path;
}

/// Run in a worker isolate. Only publish a complete StarDict triple, and
/// never use a user-supplied filename or an archive member as an output path.
String importDictionaryCopy(
  List<String> paths,
  String support, {
  Map<String, Uint8List>? selection,
}) {
  final hasDsl = paths.any(
    (item) =>
        RegExp(r"\.dsl(\.(dz|gz))?$", caseSensitive: false).hasMatch(item),
  );
  final files = paths
      .where(
        (s) => !RegExp(
          hasDsl ? r"(\.dict(\.dz)?|\.files\.zip)$" : r"\.dict(\.dz)?$",
          caseSensitive: false,
        ).hasMatch(s),
      )
      .toList();
  if (files.length != 1 || paths.length > 2) {
    throw const FormatException("Select one dictionary");
  }
  final path = files.single;
  final name = p
      .basename(path)
      .replaceFirst(RegExp(r"\.(dz|gz)$", caseSensitive: false), "");
  final ext = p.extension(name).toLowerCase();
  if (paths.length == 2 && ext != ".index" && ext != ".dsl") {
    throw const FormatException("Unexpected companion file");
  }
  final dict = _Book(p.basenameWithoutExtension(name));
  if (ext == ".zip") {
    final input = selection == null && path.toLowerCase().endsWith(".zip")
        ? InputFileStream(path)
        : InputMemoryStream(_read(path, selection));
    try {
      _yomitan(input, dict);
    } finally {
      input.closeSync();
    }
    return dict.save(support);
  }
  final data = _read(path, selection);
  switch (ext) {
    case ".dsl":
      final plain = path.replaceFirst(
        RegExp(r"\.(dz|gz)$", caseSensitive: false),
        "",
      );
      final companions = {
        "$path.files.zip",
        "$plain.files.zip",
        "${p.withoutExtension(plain)}.files.zip",
      };
      final chosen = paths.where((item) => item != path).firstOrNull;
      if (chosen != null &&
          !companions.any(
            (item) =>
                p.basename(item).toLowerCase() ==
                p.basename(chosen).toLowerCase(),
          )) {
        throw const FormatException("DSL resource file mismatch");
      }
      final companion =
          chosen ??
          (selection == null
              ? companions.where((item) => File(item).existsSync()).firstOrNull
              : null);
      if (companion != null) {
        final resources = _read(companion, selection);
        ZipDecoder().decodeBytes(resources, throwOnError: true);
        dict.resources = resources;
      }
      _dsl(decodeDictionaryText(data), dict);
    case ".md":
      _wudict(data, dict);
    case ".gls":
      _gls(decodeDictionaryText(data), dict);
    case ".xdxf":
      _xdxf(decodeDictionaryText(data), dict);
    case ".index":
      final stem = p.join(p.dirname(path), p.basenameWithoutExtension(name));
      final side = paths.where((s) => s != path).toList();
      final file = side.isEmpty
          ? (selection == null && File("$stem.dict.dz").existsSync()
                ? "$stem.dict.dz"
                : "$stem.dict")
          : side.single;
      if (p
              .basename(file)
              .toLowerCase()
              .replaceFirst(RegExp(r"\.dict(\.dz)?$"), "") !=
          p.basename(stem).toLowerCase()) {
        throw const FormatException("DictD file mismatch");
      }
      _dictd(utf8.decode(data), _read(file, selection), dict);
    case ".slob":
      _slob(data, dict);
    default:
      throw const FormatException("Unsupported file");
  }
  return dict.save(support);
}

class _Book {
  _Book(this.title);
  String title;
  Uint8List? resources;
  final entries = <String, List<String>>{};
  int size = 0;
  void add(String key, String body) {
    key = key.trim();
    if (key.isEmpty || body.trim().isEmpty) return;
    if (key.contains("\x00") || utf8.encode(key).length > 255) {
      throw const FormatException("Invalid StarDict key");
    }
    size += key.length + body.length;
    if (size > _limit || entries.length >= 1000000) {
      throw const FormatException("Dictionary too large");
    }
    (entries[key] ??= []).add(body);
  }

  String save(String support) {
    if (entries.isEmpty) throw const FormatException("Empty dictionary");
    final root = Directory(p.join(support, "converted_dictionaries"))
      ..createSync(recursive: true);
    final stage = root.createTempSync("import-");
    try {
      final base = p.join(stage.path, "book");
      final keys =
          entries.entries
              .map((entry) => (utf8.encode(entry.key), entry.value))
              .toList()
            ..sort((a, b) => compareStarDictKeys(a.$1, b.$1));
      final index = BytesBuilder(copy: false);
      final output = File("$base.dict").openSync(mode: FileMode.write);
      try {
        var offset = 0;
        final batch = BytesBuilder(copy: false);
        for (final (key, articles) in keys) {
          final body = utf8.encode(articles.join("<hr>"));
          index.add(key);
          index.addByte(0);
          index.add(
            (ByteData(8)
                  ..setUint32(0, offset)
                  ..setUint32(4, body.length))
                .buffer
                .asUint8List(),
          );
          batch.add(body);
          if (batch.length >= 1024 * 1024) {
            output.writeFromSync(batch.takeBytes());
          }
          offset += body.length;
        }
        if (batch.isNotEmpty) output.writeFromSync(batch.takeBytes());
      } finally {
        output.closeSync();
      }
      final bytes = index.takeBytes();
      File("$base.idx").writeAsBytesSync(bytes);
      final info =
          "StarDict's dict ifo file\nversion=2.4.2\nwordcount=${keys.length}\nidxfilesize=${bytes.length}\nbookname=${title.replaceAll(RegExp(r"[\r\n\x00]"), " ")}\nsametypesequence=h\n";
      File("$base.ifo").writeAsStringSync(info);
      final archive = resources;
      if (archive != null) File("$base.res.zip").writeAsBytesSync(archive);
      final digest = sha256.convert([
        if (archive != null) ...sha256.convert(archive).bytes,
        ...utf8.encode(info),
        ...sha256.convert(bytes).bytes,
        ...sha256.convert(File("$base.dict").readAsBytesSync()).bytes,
      ]);
      final target = p.join(root.path, digest.toString());
      if (!Directory(target).existsSync()) {
        stage.renameSync(target);
      } else {
        // Android can remove the StarDict triple but leave its directory.
        for (final suffix in [
          "dict",
          "idx",
          if (archive != null) "res.zip",
          "ifo",
        ]) {
          final source = File("$base.$suffix");
          final dest = File(p.join(target, "book.$suffix"));
          if (!dest.existsSync() || dest.lengthSync() != source.lengthSync()) {
            source.renameSync(dest.path);
          }
        }
      }
      return p.join(target, "book.ifo");
    } finally {
      if (stage.existsSync()) stage.deleteSync(recursive: true);
    }
  }
}
