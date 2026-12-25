import "dart:convert";
import "dart:typed_data";

/// Decodes text by BOM: UTF-32 LE/BE, UTF-8, UTF-16 LE/BE, and plain
/// UTF-8 when there is no BOM — unless the bytes show the NUL interleave
/// of BOM-less UTF-16 (see [_sniffUtf16]). The UTF-32 check comes before
/// UTF-16 LE: its BOM starts with the UTF-16 LE BOM.
String decodeDictionaryText(Uint8List bytes) {
  if (bytes.length >= 4 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xFE &&
      bytes[2] == 0x00 &&
      bytes[3] == 0x00) {
    return _decodeUtf32(bytes.sublist(4), littleEndian: true);
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x00 &&
      bytes[1] == 0x00 &&
      bytes[2] == 0xFE &&
      bytes[3] == 0xFF) {
    return _decodeUtf32(bytes.sublist(4), littleEndian: false);
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3));
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: false);
  }
  final sniffedLittleEndian = _sniffUtf16(bytes);
  if (sniffedLittleEndian != null) {
    return _decodeUtf16(bytes, littleEndian: sniffedLittleEndian);
  }
  return utf8.decode(bytes);
}

/// Sniffs BOM-less UTF-16: ASCII-range UTF-16 text leaves a NUL byte in
/// every other position (odd positions for LE, even positions for BE),
/// which plain UTF-8 text essentially never does. Returns true for LE,
/// false for BE, null when no such interleave is detected.
bool? _sniffUtf16(Uint8List bytes) {
  final sampleLength = bytes.length.clamp(0, 1024);
  if (sampleLength < 4) return null;
  var evenNulls = 0;
  var oddNulls = 0;
  var evenTotal = 0;
  var oddTotal = 0;
  for (var i = 0; i < sampleLength; i++) {
    if (i.isEven) {
      evenTotal++;
      if (bytes[i] == 0) evenNulls++;
    } else {
      oddTotal++;
      if (bytes[i] == 0) oddNulls++;
    }
  }
  // Require a clear interleave: many NULs on one side, few on the other.
  if (oddNulls >= 2 &&
      oddNulls / oddTotal >= 0.3 &&
      oddNulls >= evenNulls * 4) {
    return true;
  }
  if (evenNulls >= 2 &&
      evenNulls / evenTotal >= 0.3 &&
      evenNulls >= oddNulls * 4) {
    return false;
  }
  return null;
}

String _decodeUtf16(Uint8List bytes, {required bool littleEndian}) {
  final data = ByteData.sublistView(bytes);
  final units = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    units.add(data.getUint16(i, littleEndian ? Endian.little : Endian.big));
  }
  return String.fromCharCodes(units);
}

String _decodeUtf32(Uint8List bytes, {required bool littleEndian}) {
  final data = ByteData.sublistView(bytes);
  final runes = <int>[];
  for (var i = 0; i + 3 < bytes.length; i += 4) {
    runes.add(data.getUint32(i, littleEndian ? Endian.little : Endian.big));
  }
  return String.fromCharCodes(runes);
}
