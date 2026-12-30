// Run with Dart and the Sherpa native libraries on the loader path.
// Pass the extracted Shenava Koochik INT8 directory including test_wavs.
import "dart:io";
import "dart:typed_data";

import "package:ciyue/services/whisper.dart";

Int16List _samples(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  for (var i = 12; i + 8 <= bytes.length;) {
    final size = data.getUint32(i + 4, Endian.little);
    if (data.getUint32(i) == 0x64617461) {
      return Int16List.view(bytes.buffer, i + 8, size ~/ 2);
    }
    i += 8 + size + (size & 1);
  }
  throw FormatException("No WAV data in $path");
}

Future<void> main(List<String> args) async {
  final dir = args.single;
  final session = SpeechSession();
  final results = <int, String>{};
  try {
    final load = Stopwatch()..start();
    await session.preparePersian(dir);
    stdout.writeln("prepare ms=${load.elapsedMilliseconds}");
    for (final i in [1, 0, 1, 0, 1, 1]) {
      final pcm = _samples("$dir/test_wavs/$i.wav");
      final watch = Stopwatch()..start();
      final result = await session.decodeSpeech(
        dir,
        pcm,
        "fa",
        persianDir: dir,
      );
      stdout.writeln("clip=$i ms=${watch.elapsedMilliseconds}");
      if (result.text.isEmpty ||
          result.language != "fa" ||
          results.putIfAbsent(i, () => result.text) != result.text) {
        throw StateError("Unexpected recognition for clip $i");
      }
    }
    if (results[0] == results[1]) throw StateError("Stale transcript");
  } finally {
    await session.close();
  }
}
