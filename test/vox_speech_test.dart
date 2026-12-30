import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/services/vox_speech.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:shared_preferences/shared_preferences.dart";

class _UnavailableTemporaryDirectory extends PathProviderPlatform {
  @override
  Future<String?> getTemporaryPath() async =>
      throw FileSystemException("Temporary storage unavailable");
}

class _TemporaryDirectory extends PathProviderPlatform {
  _TemporaryDirectory(this.path);
  final String path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

Uint8List pcm(int samples) {
  final bytes = Uint8List(44 + samples * 2)
    ..setAll(0, "RIFF".codeUnits)
    ..setAll(8, "WAVEfmt ".codeUnits)
    ..setAll(36, "data".codeUnits);
  ByteData.sublistView(bytes)
    ..setUint32(4, bytes.length - 8, Endian.little)
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, 48000, Endian.little)
    ..setUint32(28, 96000, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(40, samples * 2, Endian.little);
  return bytes;
}

void main() {
  test("disabled cache saves survive unavailable temporary storage", () async {
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _UnavailableTemporaryDirectory();
    addTearDown(() => PathProviderPlatform.instance = previous);
    final values = ["https://example.org", "true", "false", "neutral", "0"];
    SharedPreferences.setMockInitialValues({});
    expect(await VoxSpeech.saveSettings(values), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(VoxSpeech.key), values);
    await prefs.setStringList(VoxSpeech.key, [...values.take(4), "16"]);
    expect(await VoxSpeech.saveSettings(values), isFalse);
    expect(prefs.getStringList(VoxSpeech.key), values);
    await expectLater(VoxSpeech.clear(), throwsA(isA<FileSystemException>()));
  });

  // Widget bindings override HttpClient and interfere with loopback tests.
  test("resume without progress allows fallback", () async {
    final positions = StreamController<Duration>();
    final handled = VoxSpeech.playConversation(
      completed: Completer<void>().future,
      positions: positions.stream,
      current: () => true,
      resume: () async {},
      timeout: const Duration(minutes: 1),
    );
    positions.add(Duration.zero);
    expect(await handled.timeout(const Duration(seconds: 8)), isFalse);
    expect(positions.hasListener, isFalse);
    await positions.close();
  });

  test("short clip completion suppresses fallback without progress", () async {
    final handled = await VoxSpeech.playConversation(
      completed: Future<void>.value(),
      positions: const Stream<Duration>.empty(),
      current: () => true,
      resume: () async {},
      timeout: const Duration(seconds: 15),
    );
    expect(handled, isTrue);
  });

  test("cancelled turn suppresses fallback on player disposal", () async {
    final completion = Completer<void>();
    var active = true;
    final handled = VoxSpeech.playConversation(
      completed: completion.future,
      positions: const Stream<Duration>.empty(),
      current: () => active,
      resume: () async {},
      timeout: const Duration(seconds: 15),
    );
    active = false;
    completion.completeError(StateError("Disposed"));
    expect(await handled, isTrue);
  });

  test("missing completion after progress suppresses fallback", () async {
    final completion = Completer<void>();
    final handled = VoxSpeech.playConversation(
      completed: completion.future,
      positions: Stream.value(const Duration(milliseconds: 50)),
      current: () => true,
      resume: () async {},
      timeout: const Duration(milliseconds: 100),
    );
    expect(await handled.timeout(const Duration(seconds: 2)), isTrue);
    completion.complete();
  });

  test("resume failure allows platform fallback", () async {
    final completion = Completer<void>();
    final handled = await VoxSpeech.playConversation(
      completed: completion.future,
      positions: const Stream<Duration>.empty(),
      current: () => true,
      resume: () async => throw StateError("Cannot start"),
      timeout: const Duration(seconds: 15),
    );
    expect(handled, isFalse);
    completion.complete();
  });

  test("derive playback duration only from complete PCM frames", () {
    expect(VoxSpeech.duration(pcm(48000 * 20)), const Duration(seconds: 20));
    for (final offset in [4, 12, 16, 20, 24, 28, 32, 34, 36, 40]) {
      final bytes = pcm(2);
      bytes[offset] ^= 1;
      expect(VoxSpeech.wav(bytes), isFalse, reason: "offset $offset");
    }
    expect(VoxSpeech.wav(pcm(0)), isFalse);
  });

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
    final bytes = pcm(2);
    final started = Completer<void>();
    final release = Completer<void>();
    var live = true;
    server.listen((req) async {
      calls++;
      final body = await req.fold<List<int>>(
        [],
        (all, part) => all..addAll(part),
      );
      expect(req.contentLength, body.length);
      expect(jsonDecode(utf8.decode(body))["text"], "hello…");
      if (calls == 2) {
        started.complete();
        await release.future;
      }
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
    Future<Uint8List?> say(bool turn, bool enabled) => VoxSpeech.synthesize(
      "hello…",
      "en",
      conversation: turn,
      current: () => enabled && live,
    );
    expect(await say(true, true), isNull);
    expect(await say(false, false), isNull);
    expect(calls, 0);
    expect(await say(false, true), bytes);
    expect(calls, 1);
    final pending = say(false, true);
    await started.future.timeout(const Duration(seconds: 5));
    live = false;
    try {
      expect(await pending.timeout(const Duration(seconds: 3)), isNull);
    } finally {
      release.complete();
    }
    expect(calls, 2);
  });
  test("conversation audio always bypasses the enabled word cache", () async {
    final directory = await Directory.systemTemp.createTemp("vox-turn-");
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TemporaryDirectory(directory.path);
    addTearDown(() async {
      PathProviderPlatform.instance = previous;
      await directory.delete(recursive: true);
    });
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final bytes = pcm(2);
    var calls = 0;
    server.listen((request) async {
      calls++;
      await request.drain<void>();
      request.response.headers.contentType = ContentType("audio", "wav");
      request.response.add(bytes);
      await request.response.close();
    });
    SharedPreferences.setMockInitialValues({
      VoxSpeech.key: [
        "http://127.0.0.1:${server.port}",
        "false",
        "true",
        "neutral",
        "16",
      ],
    });
    for (var i = 1; i <= 2; i++) {
      expect(
        await VoxSpeech.synthesize(
          "hello",
          "en",
          conversation: true,
          current: () => true,
        ),
        bytes,
      );
      expect(calls, i);
      expect(
        await directory.list(recursive: true).where((e) => e is File).isEmpty,
        isTrue,
      );
    }
  });

  test(
    "unavailable word cache never prevents healthy server playback",
    () async {
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _UnavailableTemporaryDirectory();
      addTearDown(() => PathProviderPlatform.instance = previous);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final bytes = pcm(2);
      var calls = 0;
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
          "true",
          "neutral",
          "16",
        ],
      });
      expect(
        await VoxSpeech.synthesize(
          "hello",
          "en",
          conversation: false,
          current: () => true,
        ),
        bytes,
      );
      expect(calls, 1);
    },
  );
}
