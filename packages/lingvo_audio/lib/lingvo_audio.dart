import "dart:ffi";
import "dart:io";
import "dart:isolate";
import "dart:typed_data";

import "package:ffi/ffi.dart";

@Native<
  Int32 Function(
    Pointer<Utf8>,
    Uint32,
    Uint32,
    Uint32,
    Pointer<Int16>,
    Pointer<Int32>,
  )
>(symbol: "ciyue_lingvo_clip")
external int _clip(
  Pointer<Utf8> path,
  int offset,
  int start,
  int frames,
  Pointer<Int16> pcm,
  Pointer<Int32> format,
);

bool isLingvoPack(String path) =>
    RegExp(r"\.(lsa|dat)$", caseSensitive: false).hasMatch(path);

class _Reader {
  _Reader(this.file);
  final RandomAccessFile file;
  Uint8List chunk = Uint8List(0);
  int cursor = 0;
  int offset = 0;
  int byte() {
    if (cursor == chunk.length) {
      chunk = file.readSync(65536);
      cursor = 0;
      if (chunk.isEmpty) throw const FormatException("Truncated Lingvo index");
    }
    offset++;
    return chunk[cursor++];
  }

  int short() => byte() | (byte() << 8);
  int word() => short() | (short() << 16);
  void expect(int value) {
    if (byte() != value) throw const FormatException("Invalid Lingvo archive");
  }
}

/// Files with a DAT extension are accepted only with an L9SA signature.
/// The first entry has no explicit frame offset.
class LingvoPack {
  LingvoPack._(this.path, this._offset, this._index);
  final String path;
  final int _offset;
  final Map<String, (int, int)> _index;
  int get length => _index.length;
  factory LingvoPack.open(String path) {
    final file = File(path).openSync();
    try {
      final r = _Reader(file);
      for (final b in [76, 0, 57, 0, 83, 0, 65, 0, 255]) {
        r.expect(b);
      }
      final count = r.word();
      if (count == 0 || count > 1000000 || count * 9 > file.lengthSync()) {
        throw const FormatException("Invalid Lingvo recording count");
      }
      final index = <String, (int, int)>{};
      for (var i = 0; i < count; i++) {
        final units = <int>[];
        while (true) {
          final ch = r.short();
          if (ch == 13) {
            r.expect(10);
            r.expect(0);
            break;
          }
          if (ch == 0 || units.length >= 4096 || r.offset > 67108864) {
            throw const FormatException("Invalid recording name");
          }
          units.add(ch);
        }
        final marker = r.byte();
        if (marker == 0) {
          r.expect(255);
        } else if (marker != 255) {
          throw const FormatException("Invalid Lingvo marker");
        }
        final start = i == 0 ? 0 : r.word();
        if (i != 0) r.expect(255);
        final frames = r.word();
        final name = String.fromCharCodes(units)
            .split(RegExp(r"[/\\]"))
            .last
            .replaceFirst(RegExp(r"\.[^.]+$"), "")
            .trim()
            .toLowerCase();
        if (name.isNotEmpty && frames > 0 && frames <= 2000000) {
          index.putIfAbsent(name, () => (start, frames));
        }
      }
      final offset = r.offset;
      for (final b in [79, 103, 103, 83]) {
        r.expect(b);
      }
      if (index.isEmpty) throw const FormatException("No Lingvo recordings");
      return LingvoPack._(path, offset, index);
    } finally {
      file.closeSync();
    }
  }

  Future<Uint8List?> read(String word) async {
    final entry = _index[word.trim().toLowerCase()];
    if (entry == null) return null;
    return _decode(path, _offset, entry);
  }

  static Future<Uint8List?> _decode(
    String path,
    int offset,
    (int, int) entry,
  ) => Isolate.run(() {
    final (start, frames) = entry;
    return using((arena) {
      final pcm = arena<Int16>(frames * 2);
      final format = arena<Int32>(2);
      final n = _clip(
        path.toNativeUtf8(allocator: arena),
        offset,
        start,
        frames,
        pcm,
        format,
      );
      if (n != frames) return null;
      final channels = format[0],
          rate = format[1],
          size = frames * channels * 2;
      final wav = Uint8List(44 + size);
      wav.setAll(0, "RIFF".codeUnits);
      wav.setAll(8, "WAVEfmt ".codeUnits);
      wav.setAll(36, "data".codeUnits);
      ByteData.sublistView(wav)
        ..setUint32(4, size + 36, Endian.little)
        ..setUint32(16, 16, Endian.little)
        ..setUint16(20, 1, Endian.little)
        ..setUint16(22, channels, Endian.little)
        ..setUint32(24, rate, Endian.little)
        ..setUint32(28, rate * channels * 2, Endian.little)
        ..setUint16(32, channels * 2, Endian.little)
        ..setUint16(34, 16, Endian.little)
        ..setUint32(40, size, Endian.little);
      wav.setRange(44, wav.length, pcm.cast<Uint8>().asTypedList(size));
      return wav;
    });
  });
}
