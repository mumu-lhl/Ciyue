import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:charset/charset.dart";
import "package:ciyue/services/stardict_order.dart";
import "package:crypto/crypto.dart";
import "package:ciyue/services/babylon_storage.dart";

class _Block {
  _Block(this.bytes);
  final Uint8List bytes;
  int pos = 0;
  int get left => bytes.length - pos;
  Uint8List take(int n) {
    if (n > left) throw const FormatException("Truncated BGL record");
    pos += n;
    return Uint8List.sublistView(bytes, pos - n, pos);
  }

  int number(int n) => take(n).fold<int>(0, (v, b) => v * 256 + b);
  Uint8List field(int width) => take(number(width));
}

Iterable<(int, _Block)> _records(
  RandomAccessFile file,
  int end,
  Set<int> wanted,
) sync* {
  file.setPositionSync(0);
  var pos = 0;
  while (pos < end) {
    final tag = file.readByteSync();
    pos++;
    final code = tag >> 4;
    var size = code - 4;
    if (code < 4) {
      size = _Block(file.readSync(code + 1)).number(code + 1);
      pos += code + 1;
    }
    pos += size;
    if (pos > end) throw const FormatException("Invalid BGL size");
    if (!wanted.contains(tag & 15)) {
      file.setPositionSync(pos);
      continue;
    }
    if (size > 16 * 1024 * 1024) {
      throw const FormatException("Oversized BGL record");
    }
    yield (tag & 15, _Block(file.readSync(size)));
  }
}

Encoding _charset(int code) => switch (code) {
  0x41 || 0x42 => windows1252,
  0x43 => windows1250,
  0x44 => windows1251,
  0x45 => shiftJis,
  0x47 => gbk,
  0x48 => windows1257,
  0x49 => windows1253,
  0x4b => windows1254,
  0x4c => windows1255,
  0x4d => windows1256,
  0x4e => windows874,
  _ => throw FormatException("Unsupported Babylon charset $code"),
};

/// Older Babylon builders leave the charset at 0. The text then uses the code
/// page of the glossary language. Returns null for languages without one of
/// their own, such as English.
int? _languageCharset(int? language) => switch (language) {
  // Other Eastern European (0x14), Polish, Hungarian, Czech, Croatian,
  // Serbian, Slovak, Slovenian.
  0x14 || 0x1d || 0x1e || 0x1f || 0x23 || 0x24 || 0x25 || 0x28 => 0x43,
  // Russian (0x07), other Russian languages (0x16), Bulgarian, Ukrainian,
  // Belarusian, Macedonian.
  0x07 || 0x16 || 0x2a || 0x31 || 0x32 || 0x35 => 0x44,
  // Japanese (0x08), other Japanese languages (0x17).
  0x08 || 0x17 => 0x45,
  // Traditional Chinese.
  0x09 || 0x13 => 0x46,
  // Simplified Chinese.
  0x0a || 0x12 => 0x47,
  // Other Baltic languages (0x18), Lithuanian (0x20), Latvian (0x21).
  0x18 || 0x20 || 0x21 => 0x48,
  // Greek (0x0b), other Greek languages (0x19).
  0x0b || 0x19 => 0x49,
  // Korean (0x0c), other Korean dialects (0x1a).
  0x0c || 0x1a => 0x4a,
  // Turkish (0x0d), other Turkish dialects (0x1b), Esperanto (0x39).
  0x0d || 0x1b || 0x39 => 0x4b,
  // Hebrew.
  0x0e => 0x4c,
  // Arabic, Urdu, Persian.
  0x0f || 0x27 || 0x33 => 0x4d,
  // Thai (0x10), other Thai dialects (0x1c).
  0x10 || 0x1c => 0x4e,
  _ => null,
};

const _converterVersion = 3;
const _outputs = ["ifo", "idx", "dict"];

Future<bool> _matchesCopy(String destination, String signature) async {
  final metadata = File("$destination/glossary.json");
  if (await FileSystemEntity.type(metadata.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await metadata.length() > 262144) {
    return false;
  }
  try {
    final data = jsonDecode(await metadata.readAsString());
    if (data is! Map<String, dynamic> ||
        data["signature"] != signature ||
        data["revision"] is! String) {
      return false;
    }
    for (final suffix in _outputs) {
      final file = File("$destination/glossary.$suffix");
      final expected = data[suffix];
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          expected is! int ||
          expected <= 0 ||
          await file.length() != expected) {
        return false;
      }
    }
    return true;
  } on FormatException {
    return false;
  }
}

Future<String> _fingerprint(File input) async {
  final before = await input.stat();
  final digest = await sha256.bind(input.openRead()).first;
  final after = await input.stat();
  if (before.modified != after.modified || before.size != after.size) {
    throw const FileSystemException("Babylon source changed while reading");
  }
  return jsonEncode({
    "version": _converterVersion,
    "source": input.absolute.path,
    "modified": after.modified.microsecondsSinceEpoch,
    "size": after.size,
    "sha256": digest.toString(),
  });
}

Future<void> convertBgl(String source, String destination, String title) async {
  final staged = await stageBgl(source, destination, title, force: true);
  if (staged == null) return;
  await publishBgl(staged, destination);
}

/// Run on the worker. Never close an active reader just to check the source.
Future<String?> stageBgl(
  String source,
  String destination,
  String title, {
  bool force = false,
}) async {
  final input = File(source);
  final signature = await _fingerprint(input);
  if (await FileSystemEntity.isLink(destination)) {
    throw FileSystemException("Unexpected Babylon directory link", destination);
  }
  if (!force && await _matchesCopy(destination, signature)) return null;
  final header = await input.open();
  late final int offset;
  try {
    final b = _Block(await header.read(6));
    if (b.number(3) != 0x123400 || !{1, 2}.contains(b.number(1))) {
      throw const FormatException("Invalid Babylon signature");
    }
    offset = b.number(2);
    if (offset < 6 || offset >= await header.length()) {
      throw const FormatException("Invalid gzip offset");
    }
    await header.setPosition(offset);
    if (_Block(await header.read(2)).number(2) != 0x1f8b) {
      throw const FormatException("Invalid Babylon gzip signature");
    }
  } finally {
    await header.close();
  }
  final parent = Directory(destination).parent;
  await parent.create(recursive: true);
  final dir = await parent.createTemp("import-");
  try {
    // Character set metadata may follow entries. Keep the inflated stream
    // on disk for two passes, including when media blocks are large.
    final raw = File("${dir.path}/blocks");
    var total = 0;
    await input
        .openRead(offset)
        .transform(gzip.decoder)
        .map((chunk) {
          total += chunk.length;
          if (total > 1024 * 1024 * 1024) {
            throw const FormatException("BGL exceeds 1 GiB");
          }
          return chunk;
        })
        .pipe(raw.openWrite());
    final file = raw.openSync();
    try {
      _write(file, total, "${dir.path}/glossary", title);
    } finally {
      file.closeSync();
    }
    raw.deleteSync();
    if (await _fingerprint(input) != signature) {
      throw const FileSystemException(
        "Babylon source changed during conversion",
      );
    }
    // Rebuilding a damaged copy must invalidate warm readers even when
    // the source itself has not changed.
    final manifest = jsonEncode({
      "signature": signature,
      "revision": dir.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
      for (final suffix in _outputs)
        suffix: File("${dir.path}/glossary.$suffix").lengthSync(),
    });
    await File("${dir.path}/glossary.json")
        .writeAsString(manifest, flush: true);
    return dir.path;
  } catch (_) {
    if (await dir.exists()) await dir.delete(recursive: true);
    rethrow;
  }
}

// A removed registration or interrupted import may leave a partial copy.
// Never recursively remove a destination containing unrelated files.
Future<void> publishBgl(String path, String destination) async {
  final staged = Directory(path);
  final backupBase = File("$path.previous/glossary").uri.toFilePath();
  pendingBabylonImports.add(backupBase);
  try {
    await _publish(staged, destination);
  } finally {
    pendingBabylonImports.remove(backupBase);
    if (await staged.exists()) await staged.delete(recursive: true);
  }
}

Future<void> _publish(Directory staged, String destination) async {
  final current = Directory(destination);
  if (!await current.exists()) {
    await staged.rename(destination);
    return;
  }
  if (await FileSystemEntity.isLink(destination)) {
    throw FileSystemException("Unexpected Babylon directory link", destination);
  }
  const generated = {
    "glossary.ifo",
    "glossary.idx",
    "glossary.dict",
    "glossary.json",
  };
  await for (final entity in current.list(followLinks: false)) {
    if (entity is! File || !generated.contains(entity.uri.pathSegments.last)) {
      throw FileSystemException(
        "Unexpected file in Babylon directory",
        entity.path,
      );
    }
  }
  final backup = await current.rename("${staged.path}.previous");
  try {
    await staged.rename(destination);
  } catch (_) {
    await backup.rename(destination);
    rethrow;
  }
  try {
    await backup.delete(recursive: true);
  } on FileSystemException {
    // Publishing succeeded. Storage can retry removing the old copy later.
  }
}

void _write(RandomAccessFile file, int end, String base, String title) {
  int? source, target, sourceLanguage, targetLanguage;
  var fallback = 0x41;
  var unicode = false;
  int? declaredEntries;
  for (final (type, b) in _records(file, end, const {0, 3})) {
    if (type == 0) {
      if (b.left > 0 && b.number(1) == 8) fallback = b.number(1);
    } else if (b.left >= 2) {
      switch (b.number(2)) {
        case 0x07:
          if (b.left < 1 || b.left > 8) {
            throw const FormatException("Invalid source language");
          }
          sourceLanguage = b.number(b.left);
        case 0x08:
          if (b.left < 1 || b.left > 8) {
            throw const FormatException("Invalid target language");
          }
          targetLanguage = b.number(b.left);
        case 0x0c:
          if (b.left < 1 || b.left > 8) {
            throw const FormatException("Invalid entry count");
          }
          declaredEntries = b.number(b.left);
        case 0x11:
          // Big-endian metadata fields vary in width. Bit 15 signals UTF-8.
          if (b.left < 1 || b.left > 8) {
            throw const FormatException("Invalid Babylon flags");
          }
          unicode = (b.number(b.left) & 0x8000) != 0;
        case 0x1a:
          source = b.number(1);
        case 0x1b:
          target = b.number(1);
      }
    }
  }
  Encoding encoding(int? charset, int? language) {
    if (unicode) return utf8;
    if (charset == 0) charset = _languageCharset(language);
    return _charset(charset ?? fallback);
  }

  final from = encoding(source, sourceLanguage);
  final to = encoding(target, targetLanguage);
  var entries = 0;
  final index = <(Uint8List, int, int)>[];
  final articles = File("$base.dict").openSync(mode: FileMode.write);
  var offset = 0;
  try {
    for (final (type, b) in _records(file, end, const {1, 7, 10, 11, 13})) {
      entries++;
      final long = type == 11;
      String key(int width) => from.decode(b.field(width)).trim();
      final words = {key(long ? 5 : 1)};
      if (long) {
        final count = b.number(4);
        for (var i = 0; i < count; i++) {
          words.add(key(4));
        }
      }
      final def = b.field(long ? 4 : 2);
      if (!long) {
        while (b.left > 0) {
          words.add(key(1));
        }
      }
      // The main HTML ends before Babylon's optional annotation fields.
      final marker = def.indexOf(0x14);
      final html = utf8.encode(
        to
            .decode(marker < 0 ? def : def.sublist(0, marker))
            .replaceAll("\x00", ""),
      );
      if (html.isEmpty) continue;
      for (final word in words) {
        if (word.isEmpty || word.contains("\x00")) continue;
        if (index.length >= 2000000) {
          throw const FormatException("Too many BGL keys");
        }
        index.add((utf8.encode(word), offset, html.length));
      }
      articles.writeFromSync(html);
      offset += html.length;
    }
  } finally {
    articles.closeSync();
  }
  if (index.isEmpty) throw const FormatException("No Babylon entries");
  // Some dictionaries under-report the count. Only a shortfall signals loss.
  if (declaredEntries != null && entries < declaredEntries) {
    throw const FormatException("Missing Babylon entries");
  }
  index.sort((a, b) {
    final order = compareStarDictKeys(a.$1, b.$1);
    return order == 0 ? a.$2.compareTo(b.$2) : order;
  });
  final idx = File("$base.idx");
  final out = idx.openSync(mode: FileMode.write);
  try {
    final tail = ByteData(9);
    for (final (key, start, length) in index) {
      tail.setUint32(1, start);
      tail.setUint32(5, length);
      out.writeFromSync(key);
      out.writeFromSync(tail.buffer.asUint8List());
    }
  } finally {
    out.closeSync();
  }
  final name = title.replaceAll(RegExp(r"[\r\n]"), " ");
  File("$base.ifo").writeAsStringSync(
    "StarDict's dict ifo file\nversion=2.4.2\n"
    "wordcount=${index.length}\nidxfilesize=${idx.lengthSync()}\n"
    "bookname=$name\nsametypesequence=h\n",
  );
}
