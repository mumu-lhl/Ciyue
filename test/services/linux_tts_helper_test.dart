import "dart:async";

import "package:audioplayers/audioplayers.dart";
import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/linux_tts.dart";
import "package:ciyue/services/linux_tts_driver.dart";
import "package:ciyue/services/tts.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:flutter_tts/flutter_tts.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

/// Fake Linux TTS driver: no processes, network, or audio.
class _FakeLinuxTtsDriver implements LinuxTtsDriver {
  SsipSpeakResult speakResult = SsipSpeakResult.success(null);
  List<String> languageList = [];
  Uint8List? wavResult;
  Completer<Uint8List?>? wavCompleter;
  Object? speakError;
  Completer<SsipSpeakResult>? pending;

  int speakCalls = 0;
  int wavCalls = 0;
  int stopCalls = 0;
  String? lastText;
  String? lastLanguage;
  double? lastRate;
  double? lastPitch;
  String? lastVoice;
  String? lastWavLanguage;

  @override
  Future<LinuxTtsAvailability> detect({bool refresh = false}) async =>
      const LinuxTtsAvailability(ssip: true, espeak: true);

  @override
  Future<List<String>> languages({bool refresh = false}) async => languageList;

  @override
  Future<List<LinuxVoice>> voices({String? language}) async => [];

  @override
  Future<SsipSpeakResult> speak(
    String text, {
    String? language,
    double? rate,
    double? pitch,
    String? voice,
  }) async {
    speakCalls++;
    lastText = text;
    lastLanguage = language;
    lastRate = rate;
    lastPitch = pitch;
    lastVoice = voice;
    if (speakError != null) throw speakError!;
    if (pending != null) return pending!.future;
    return speakResult;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<Uint8List?> synthesizeWav(
    String text, {
    String? language,
    String? voice,
    double? rate,
    double? pitch,
  }) async {
    wavCalls++;
    lastWavLanguage = language;
    if (wavCompleter != null) return wavCompleter!.future;
    return wavResult;
  }
}

class _WavPlayer extends Fake implements AudioPlayer {
  _WavPlayer({bool failCancel = false}) {
    events = StreamController<void>(
      sync: true,
      onCancel: () async {
        if (failCancel) throw StateError("cancel failed");
      },
    );
  }

  late final StreamController<void> events;
  final disposing = Completer<void>();
  final disposed = Completer<void>();
  Completer<void>? delay;
  bool failSource = false;
  int resumeCalls = 0;

  @override
  Stream<void> get onPlayerComplete => events.stream;
  @override
  Future<void> setSourceBytes(Uint8List bytes, {String? mimeType}) async {
    if (failSource) throw StateError("preparation failed");
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {
    disposing.complete();
    await delay?.future;
    await events.close();
    disposed.complete();
  }
}

class _PreviewSpeech extends Fake implements FlutterTts {
  final spoken = <String>[];

  @override
  Future<int> speak(String text, {bool focus = false}) async {
    spoken.add(text);
    return 1;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Duration previousPreparationTimeout;

  setUpAll(() async {
    // The WAV fallback plays through an AudioPlayer; mock its
    // channels (as the pronunciation chain tests do) so player
    // creation never surfaces an unhandled async error, and fail
    // the preparation wait fast.
    previousPreparationTimeout = AudioPlayer.preparationTimeout;
    AudioPlayer.preparationTimeout = const Duration(milliseconds: 100);
    final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    for (final name in [
      "xyz.luan/audioplayers",
      "xyz.luan/audioplayers.global",
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (MethodCall call) async => null,
      );
    }

    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
  });

  tearDownAll(() {
    AudioPlayer.preparationTimeout = previousPreparationTimeout;
  });

  late _FakeLinuxTtsDriver fake;

  setUp(() {
    fake = _FakeLinuxTtsDriver();
    linuxTtsDriverOverride = fake;
    settings.ttsLanguage = "en-US";
    settings.linuxTtsVoice = null;
    settings.ttsSpeechRate = 0.5;
    settings.ttsPitch = 1.0;
    ttsDisabledByCommandLine = false;
  });

  tearDown(() async {
    await TtsHelper.stop();
    TtsHelper.wavPlayerFactory = null;
    linuxTtsDriverOverride = null;
    ttsDisabledByCommandLine = false;
  });

  Future<void> play(_WavPlayer player, String text) async {
    fake.speakResult = SsipSpeakResult.failure("daemon down");
    fake.wavResult = Uint8List.fromList([82, 73, 70, 70]);
    TtsHelper.wavPlayerFactory = () => player;
    await TtsHelper.toggleSpeak(text);
    expect(TtsHelper.isSpeaking, isTrue);
  }

  test(
    "WAV stream error clears speech and disposes despite cancellation failure",
    () async {
      final player = _WavPlayer(failCancel: true);
      await play(player, "first");
      player.events.addError(StateError("playback failed"));
      await player.disposed.future.timeout(const Duration(seconds: 3));
      expect(TtsHelper.isSpeaking, isFalse);
    },
  );

  test(
    "native stop precedes delayed disposal and preserves replacement WAV",
    () async {
      final first = _WavPlayer()..delay = Completer<void>();
      await play(first, "first");
      var stops = 0;
      final cleanup = TtsHelper.stopNativePlayback(() async => stops++);
      await first.disposing.future.timeout(const Duration(seconds: 3));
      expect(stops, 1);
      final second = _WavPlayer();
      await play(second, "second");
      first.delay!.complete();
      await cleanup;
      expect(stops, 1);
      expect(TtsHelper.isSpeaking, isTrue);
      expect(second.disposing.isCompleted, isFalse);
      second.events.add(null);
      await second.disposed.future.timeout(const Duration(seconds: 3));
      expect(TtsHelper.isSpeaking, isFalse);
    },
  );

  test(
    "Linux stop issues native stop before awaiting delayed WAV disposal",
    () async {
      final first = _WavPlayer()..delay = Completer<void>();
      await play(first, "first");
      final stopsBefore = fake.stopCalls;
      final stopping = TtsHelper.stop();
      await first.disposing.future.timeout(const Duration(seconds: 3));
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (fake.stopCalls == stopsBefore) {
        if (DateTime.now().isAfter(deadline)) {
          fail("native stop was delayed by WAV disposal");
        }
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(fake.stopCalls, stopsBefore + 1);

      final second = _WavPlayer();
      await play(second, "second");
      final stopsAfterReplacement = fake.stopCalls;

      first.delay!.complete();
      await stopping;

      expect(fake.stopCalls, stopsAfterReplacement);
      expect(TtsHelper.isSpeaking, isTrue);
      expect(second.disposing.isCompleted, isFalse);
      second.events.add(null);
      await second.disposed.future.timeout(const Duration(seconds: 3));
      expect(TtsHelper.isSpeaking, isFalse);
    },
  );

  test("toggleSpeak speaks stripped text via SSIP", () async {
    await TtsHelper.toggleSpeak("**Hello** _world_");

    expect(fake.speakCalls, 1);
    expect(fake.lastText, "Hello world");
    expect(fake.lastLanguage, "en-US");
    expect(fake.lastRate, 0.5);
    expect(fake.lastPitch, 1.0);
    expect(fake.lastVoice, isNull);
    expect(fake.wavCalls, 0);
    expect(TtsHelper.isSpeaking, isTrue);
  });

  test("second tap on the same text stops speech", () async {
    await TtsHelper.toggleSpeak("Hello");
    expect(TtsHelper.isSpeaking, isTrue);
    final speakCalls = fake.speakCalls;
    final stopCallsBefore = fake.stopCalls;

    await TtsHelper.toggleSpeak("Hello");

    expect(fake.speakCalls, speakCalls);
    expect(fake.stopCalls, greaterThan(stopCallsBefore));
    expect(TtsHelper.isSpeaking, isFalse);
  });

  test("speaking a different text interrupts the previous one", () async {
    await TtsHelper.toggleSpeak("one");
    await TtsHelper.toggleSpeak("two");

    expect(fake.speakCalls, 2);
    expect(fake.lastText, "two");
    expect(TtsHelper.isSpeaking, isTrue);
  });

  test("stop clears state and stops the Linux backend", () async {
    await TtsHelper.toggleSpeak("Hello");
    expect(TtsHelper.isSpeaking, isTrue);

    final stopCallsBefore = fake.stopCalls;
    await TtsHelper.stop();

    expect(fake.stopCalls, greaterThan(stopCallsBefore));
    expect(TtsHelper.isSpeaking, isFalse);
  });

  test("preview supersedes a pending toggle without blocking replay", () async {
    final preview = _PreviewSpeech();
    flutterTts = preview;
    final first = Completer<SsipSpeakResult>();
    fake.pending = first;
    final pending = TtsHelper.toggleSpeak("Hello");
    await Future<void>.delayed(Duration.zero);
    expect(fake.speakCalls, 1);
    expect(TtsHelper.isSpeaking, isTrue);

    await TtsHelper.preview("Preview", () => true);
    expect(preview.spoken, ["Preview"]);
    first.complete(SsipSpeakResult.success(null));
    await pending;
    expect(TtsHelper.isSpeaking, isFalse);

    fake.pending = null;
    await TtsHelper.toggleSpeak("Hello");
    expect(fake.speakCalls, 2);
    expect(TtsHelper.isSpeaking, isTrue);
  });

  test("stale speech cannot interrupt replay of identical text", () async {
    final first = Completer<SsipSpeakResult>();
    fake.pending = first;
    final pending = TtsHelper.toggleSpeak("Hello");
    await Future<void>.delayed(Duration.zero);
    expect(fake.speakCalls, 1);
    await TtsHelper.stop();
    fake.pending = null;
    await TtsHelper.toggleSpeak("Hello");
    first.complete(SsipSpeakResult.failure("late failure"));
    await pending;

    expect(fake.speakCalls, 2);
    expect(fake.wavCalls, 0);
    expect(TtsHelper.isSpeaking, isTrue);
  });

  test("SSIP failure falls back to synthesized WAV", () async {
    fake.speakResult = SsipSpeakResult.failure("daemon down");
    fake.wavResult = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 1]);
    final player = _WavPlayer();
    TtsHelper.wavPlayerFactory = () => player;

    await TtsHelper.toggleSpeak("Hello");

    expect(fake.speakCalls, 1);
    expect(fake.wavCalls, 1);
    expect(fake.lastWavLanguage, "en-US");
    expect(player.resumeCalls, 1);
  });

  test("failed WAV preparation never resumes playback", () async {
    fake.speakResult = SsipSpeakResult.failure("daemon down");
    fake.wavResult = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 1]);
    final player = _WavPlayer()..failSource = true;
    TtsHelper.wavPlayerFactory = () => player;

    await TtsHelper.toggleSpeak("Hello");

    expect(player.resumeCalls, 0);
    expect(TtsHelper.isSpeaking, isFalse);
  });

  test("canceling during WAV synthesis prevents stale playback", () async {
    fake.speakResult = SsipSpeakResult.failure("daemon down");
    fake.wavCompleter = Completer<Uint8List?>();
    final player = _WavPlayer();
    TtsHelper.wavPlayerFactory = () => player;

    final speaking = TtsHelper.toggleSpeak("Hello");
    while (fake.wavCalls == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    await TtsHelper.stop();
    fake.wavCompleter!.complete(
      Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 1]),
    );
    await speaking;

    expect(player.resumeCalls, 0);
    expect(TtsHelper.isSpeaking, isFalse);
  });

  test("plain text speaking keeps headword punctuation", () async {
    await TtsHelper.toggleSpeak("__init__", stripMarkdown: false);

    expect(fake.lastText, "__init__");
  });

  test(
    "refreshLinuxTtsLanguages updates the list and default language",
    () async {
      fake.languageList = ["cmn", "en-US"];
      settings.ttsLanguage = null;
      ttsLanguages.clear();

      await refreshLinuxTtsLanguages();

      expect(ttsLanguages, ["cmn", "en-US"]);
      expect(settings.ttsLanguage, "en-US");
    },
  );

  test("both backends failing clears the speaking state", () async {
    fake.speakResult = SsipSpeakResult.failure("daemon down");
    fake.wavResult = null;
    var failures = 0;
    await TtsHelper.toggleSpeak("Hello", onUnavailable: () => failures++);

    expect(failures, 1);
    expect(fake.speakCalls, 1);
    expect(fake.wavCalls, 1);
    expect(TtsHelper.isSpeaking, isFalse);
  });

  test("command-line TTS disable never calls Linux TTS", () async {
    ttsDisabledByCommandLine = true;

    await TtsHelper.toggleSpeak("Hello");

    expect(fake.speakCalls, 0);
    expect(fake.wavCalls, 0);
    expect(TtsHelper.isSpeaking, isFalse);
  });
}
