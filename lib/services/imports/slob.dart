part of "dictionary_import.dart";

class _Cursor {
  _Cursor(this.bytes) : data = ByteData.sublistView(bytes);
  final Uint8List bytes;
  final ByteData data;
  int pos = 0;
  int u8() => bytes[pos++];
  int u16() {
    pos += 2;
    return data.getUint16(pos - 2);
  }

  int u32() {
    pos += 4;
    return data.getUint32(pos - 4);
  }

  int u64() {
    pos += 8;
    return data.getUint64(pos - 8);
  }

  Uint8List take(int n) {
    pos += n;
    return Uint8List.sublistView(bytes, pos - n, pos);
  }

  String tiny() => utf8.decode(take(u8())).split("\x00").first;
  String text() => utf8.decode(take(u16()));
  int pointer(int start, int i) => data.getUint64(start + i * 8);
}

void _slob(Uint8List bytes, _Book book) {
  final r = _Cursor(bytes);
  if (ascii.decode(r.take(8)) != "!-1SLOB\x1f") {
    throw const FormatException("Invalid SLOB signature");
  }
  r.take(16);
  if (r.tiny().toLowerCase().replaceAll("-", "") != "utf8") {
    throw const FormatException("Expected UTF-8 SLOB");
  }
  final codec = r.tiny();
  final tags = r.u8();
  for (var i = 0; i < tags; i++) {
    final key = r.tiny(), value = r.tiny();
    if (key == "label" && value.isNotEmpty) book.title = value;
  }
  final types = List.generate(r.u8(), (_) => r.text().split(";").first);
  r.u32();
  final store = r.u64();
  if (r.u64() != bytes.length) throw const FormatException("Incomplete SLOB");
  final count = r.u32(), refs = r.pos;
  r.pos = store;
  final bins = r.u32(), table = r.pos;
  if (count > 1000000 ||
      refs + 8 * count > store ||
      table + 8 * bins > bytes.length) {
    throw const FormatException("Invalid SLOB table");
  }
  final groups = <int, List<(int, String)>>{};
  for (var i = 0; i < count; i++) {
    r.pos = refs + 8 * count + r.pointer(refs, i);
    final key = r.text(), bin = r.u32(), slot = r.u16();
    r.tiny();
    if (bin >= bins || r.pos > store) {
      throw const FormatException("Invalid SLOB reference");
    }
    (groups[bin] ??= []).add((slot, key));
  }
  for (final group in groups.entries) {
    r.pos = table + 8 * bins + r.pointer(table, group.key);
    final n = r.u32();
    final ids = r.take(n);
    final compressed = r.take(r.u32());
    final data = _Cursor(switch (codec) {
      "" => compressed,
      "zlib" => const ZLibDecoder().decodeBytes(
        compressed,
        verify: true,
        throwOnError: true,
        maxOutputSize: _limit,
      ),
      "bz2" => BZip2Decoder().decodeBytes(
        compressed,
        verify: true,
        throwOnError: true,
        maxOutputSize: _limit,
      ),
      "lzma2" => _rawLzma2(compressed),
      _ => throw FormatException("Unsupported SLOB compression: $codec"),
    });
    for (final (slot, key) in group.value) {
      final type = types[ids[slot]];
      if (!const {
        "text/plain",
        "text/html",
        "application/xhtml+xml",
      }.contains(type)) {
        continue;
      }
      data.pos = 4 * n + data.data.getUint32(4 * slot);
      final body = utf8.decode(data.take(data.u32()));
      book.add(key, type == "text/plain" ? _html(body) : body);
    }
  }
}

// SLOB stores raw LZMA2 blocks. Frame one block as an XZ stream without
// a content checksum, deriving the index size from the chunk headers.
Uint8List _rawLzma2(Uint8List bytes) {
  final r = _Cursor(bytes);
  var size = 0;
  while (true) {
    final c = r.u8();
    if (c == 0) break;
    if (c < 3) {
      final len = r.u16() + 1;
      size += len;
      r.take(len);
    } else if (c >= 128) {
      size += ((c & 31) << 16) + r.u16() + 1;
      final len = r.u16() + 1;
      if (c >= 224) r.u8();
      r.take(len);
    } else {
      throw const FormatException("Bad LZMA2 control");
    }
    if (size > _limit) throw const FormatException("Oversized LZMA2 stream");
  }
  if (r.pos != bytes.length) throw const FormatException("Trailing LZMA2 data");
  List<int> le(int v) =>
      (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List();
  List<int> checked(List<int> block) => [...block, ...le(getCrc32(block))];
  List<int> vli(int n) {
    final out = <int>[];
    while (n >= 128) {
      out.add(128 | (n & 127));
      n >>= 7;
    }
    return out..add(n);
  }

  final index = [0, 1, ...vli(12 + bytes.length), ...vli(size)];
  while (index.length % 4 != 0) {
    index.add(0);
  }
  final footer = [...le(index.length ~/ 4), 0, 0];
  final frame = BytesBuilder(copy: false)
    ..add([
      0xfd,
      0x37,
      0x7a,
      0x58,
      0x5a,
      0,
      ...checked([0, 0]),
      ...checked([2, 0, 33, 1, 28, 0, 0, 0]),
    ])
    ..add(bytes)
    ..add(List.filled((-bytes.length) % 4, 0))
    ..add([...checked(index), ...le(getCrc32(footer)), ...footer, 0x59, 0x5a]);
  return XZDecoder().decodeBytes(
    frame.takeBytes(),
    verify: true,
    throwOnError: true,
    maxOutputSize: _limit,
  );
}
