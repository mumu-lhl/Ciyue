import "dart:io";
import "dart:typed_data";

import "package:ciyue/services/vox_speech.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  test("accept only HTTPS origins or local loopback", () {
    for (final value in [
      "http://example.org",
      "https://a:b@example.org",
      "https://example.org/test",
      "https://example.org?token=a",
    ]) {
      expect(VoxSpeech.endpoint(value), isNull);
    }
    expect(
      VoxSpeech.endpoint("https://voice.example.org/").toString(),
      "https://voice.example.org/v1/speech",
    );
    expect(VoxSpeech.endpoint("http://127.0.0.1:8765"), isNotNull);
  });

  test("keep Persian and mixed input on existing path", () {
    expect(VoxSpeech.english("hello", "en-US"), isTrue);
    expect(VoxSpeech.english("hello", "fa"), isFalse);
    expect(VoxSpeech.english("سلام hello", "en"), isFalse);
    expect(VoxSpeech.english("سلام", null), isFalse);
  });

  test("consent is separate and cancellation blocks playback", () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var calls = 0;
    final bytes = Uint8List(48)
      ..setAll(0, "RIFF".codeUnits)
      ..setAll(8, "WAVE".codeUnits);
    server.listen((req) async {
      calls++;
      await req.drain<void>();
      req.response.headers.contentType = ContentType("audio", "wav");
      req.response.add(bytes);
      await req.response.close();
    });
    SharedPreferences.setMockInitialValues({
      VoxSpeech.key: [
        "http://127.0.0.1:${server.port}",
        "true",
        "false",
        "neutral",
        "0",
      ],
    });
    Future<Uint8List?> say(bool turn, bool live) => VoxSpeech.synthesize(
      "hello",
      "en",
      conversation: turn,
      current: () => live,
    );
    expect(await say(true, true), isNull);
    expect(await say(false, false), isNull);
    expect(calls, 0);
    expect(await say(false, true), bytes);
    expect(calls, 1);
  });
}
