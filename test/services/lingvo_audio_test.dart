import "dart:io";
import "dart:typed_data";

import "package:flutter_test/flutter_test.dart";
import "package:lingvo_audio/lingvo_audio.dart";

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync("lingvo-"));
  tearDown(() => dir.deleteSync(recursive: true));

  List<int> le(int n) =>
      (ByteData(4)..setUint32(0, n, Endian.little)).buffer.asUint8List();
  List<int> name(String word) => [
    for (final c in "$word.wav\r\n".codeUnits) ...[c & 255, c >> 8],
  ];
  for (final ext in ["lsa", "dat"]) {
    test(
      "Lingvo $ext seeks to the selected recording and returns PCM WAV",
      () async {
        final file = File("${dir.path}/persian.$ext");
        file.writeAsBytesSync([
          76,
          0,
          57,
          0,
          83,
          0,
          65,
          0,
          255,
          ...le(2),
          ...name("hello"),
          255,
          ...le(8000),
          ...name("سلام"),
          0,
          255,
          ...le(8000),
          255,
          ...le(8000),
          ...File("test/fixtures/lingvo_tones.ogg").readAsBytesSync(),
        ]);
        final pack = LingvoPack.open(file.path);
        expect(pack.length, 2);
        expect(await pack.read("missing"), isNull);
        // Two half-second sine waves at 440 Hz and 880 Hz.
        for (final (word, hz) in [("HELLO", 440), ("سلام", 880)]) {
          final bytes = (await pack.read(word))!;
          expect(bytes.length, 16044);
          expect(String.fromCharCodes(bytes.take(4)), "RIFF");
          expect(
            ByteData.sublistView(bytes).getUint32(24, Endian.little),
            16000,
          );
          final samples = Int16List.sublistView(bytes, 44);
          var crossings = 0;
          for (var i = 1; i < samples.length; i++) {
            if (samples[i - 1] < 0 && samples[i] >= 0) crossings++;
          }
          expect(crossings * 2, closeTo(hz, 6));
        }
      },
    );
  }
  test("unrelated DAT files are not treated as audio", () {
    final file = File("${dir.path}/other.dat")..writeAsBytesSync([0, 1, 2]);
    expect(() => LingvoPack.open(file.path), throwsFormatException);
  });
  test("truncated Vorbis stream returns null", () async {
    final ogg = File("test/fixtures/lingvo_tones.ogg").readAsBytesSync();
    final file = File("${dir.path}/truncated.lsa");
    file.writeAsBytesSync([
      76,
      0,
      57,
      0,
      83,
      0,
      65,
      0,
      255,
      ...le(1),
      ...name("hello"),
      255,
      ...le(8000),
      ...ogg.take(120),
    ]);
    final pack = LingvoPack.open(file.path);
    expect(await pack.read("hello"), isNull);
  });
  test("clip longer than the stream returns null", () async {
    final file = File("${dir.path}/toolong.lsa");
    file.writeAsBytesSync([
      76,
      0,
      57,
      0,
      83,
      0,
      65,
      0,
      255,
      ...le(1),
      ...name("hello"),
      255,
      ...le(20000),
      ...File("test/fixtures/lingvo_tones.ogg").readAsBytesSync(),
    ]);
    final pack = LingvoPack.open(file.path);
    expect(await pack.read("hello"), isNull);
  });
  String lsa(String filename, List<int> ogg) {
    final file = File("${dir.path}/$filename");
    file.writeAsBytesSync([
      76,
      0,
      57,
      0,
      83,
      0,
      65,
      0,
      255,
      ...le(1),
      ...name("hello"),
      255,
      ...le(8000),
      ...ogg,
    ]);
    return file.path;
  }

  test("comment count with the high bit set returns null", () async {
    final path = lsa(
      "comments.lsa",
      File("test/fixtures/lingvo_bad_comments.ogg").readAsBytesSync(),
    );
    final pack = LingvoPack.open(path);
    expect(await pack.read("hello"), isNull);
  });
  test("continued setup packet with unknown granule still decodes", () async {
    final path = lsa(
      "granule.lsa",
      File("test/fixtures/lingvo_unknown_granule.ogg").readAsBytesSync(),
    );
    final pack = LingvoPack.open(path);
    final bytes = await pack.read("hello");
    expect(bytes, isNotNull);
    expect(bytes!.length, 16044);
    expect(String.fromCharCodes(bytes.take(4)), "RIFF");
  });
  test("empty sparse codebook does not crash the decoder", () async {
    final path = lsa(
      "codebook.lsa",
      File("test/fixtures/lingvo_empty_codebook.ogg").readAsBytesSync(),
    );
    final pack = LingvoPack.open(path);
    // An empty sparse scalar codebook must not fault the native decoder; the
    // clip either decodes to silence or is rejected.
    await expectLater(pack.read("hello"), completes);
  });
  test("seek guard rejects a frame that fails to decode", () async {
    final file = File("${dir.path}/seek_guard.lsa");
    file.writeAsBytesSync([
      76,
      0,
      57,
      0,
      83,
      0,
      65,
      0,
      255,
      ...le(2),
      ...name("hello"),
      255,
      ...le(8000),
      ...name("x"),
      0,
      255,
      ...le(78981),
      255,
      ...le(50),
      ...File("test/fixtures/lingvo_seek_guard.ogg").readAsBytesSync(),
    ]);
    final pack = LingvoPack.open(file.path);
    expect(await pack.read("x"), isNull);
  });
}
