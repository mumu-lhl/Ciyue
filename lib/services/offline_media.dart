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
