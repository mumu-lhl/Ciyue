import "dart:typed_data";

/// Split at a quiet 20 ms frame near each boundary. Keep time in samples to
/// avoid rounding drift across long recordings.
Iterable<({int start, int end, Uint8List data})> speechWindows(
  Uint8List pcm, {
  bool shenava = false,
}) sync* {
  final maximum = 32000 * (shenava ? 18 : 12);
  if (pcm.length.isOdd) throw const FormatException("Incomplete PCM sample");
  final samples = ByteData.sublistView(pcm);
  var start = 0;
  while (start < pcm.length) {
    var end = pcm.length;
    if (end - start > maximum) {
      var minimum = double.infinity;
      for (var i = start + maximum; i >= start + 32000 * 9; i -= 640) {
        var energy = 0;
        for (var j = i - 640; j < i; j += 2) {
          energy += samples.getInt16(j, Endian.little).abs();
        }
        if (energy < minimum) {
          end = i;
          minimum = energy.toDouble();
        }
      }
    }
    yield (
      start: start ~/ 32,
      end: end ~/ 32,
      data: Uint8List.sublistView(pcm, start, end),
    );
    start = end;
  }
}

/// Reflow wrapped Persian prose for translation only. Keep the OCR transcript
/// untouched and retain short headings, paragraph breaks and numbered lines.
String bookTranslationInput(String text, String language) {
  if (language != "fa") return text;
  final lines = text.replaceAll("ي", "ی").replaceAll("ك", "ک").split("\n");
  final result = StringBuffer();
  final letter = RegExp(r"[آ-غف-ویگچپژک]");
  final startsWord = RegExp(r"^[آ-غف-ویگچپژک]");
  final endsWord = RegExp(r"[آ-غف-ویگچپژک،]$");
  var wrap = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (i > 0) result.write(wrap && startsWord.hasMatch(line) ? " " : "\n");
    result.write(line);
    wrap = endsWord.hasMatch(line) && letter.allMatches(line).length >= 24;
  }
  return result.toString();
}
