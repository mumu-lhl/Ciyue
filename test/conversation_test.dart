import "dart:async";
import "dart:io";

import "package:ciyue/services/whisper.dart";

import "package:ciyue/services/conversation.dart";
import "package:test/test.dart";

void main() {
  test(
    "conversation routes both recognizer locales and rejects unknown sources",
    () {
      expect(ConversationPair.locale("fa"), "fa-IR");
      expect(ConversationPair.locale("en"), "en-US");
      expect(ConversationPair.target("fa"), "en");
      expect(ConversationPair.target("en"), "fa");
      expect(ConversationPair.targets["de"], isNull);
    },
  );

  late Conversation session;
  late List<String> events;
  setUp(() {
    events = [];
    session = Conversation(
      offline: (value, from, to) async {
        events.add("local $from $to $value");
        return "hello";
      },
      online: (value, from, to) async {
        events.add("cloud $from $to $value");
        return "سلام";
      },
    );
  });
  Future<String?> turn({
    bool local = true,
    Future<String>? input,
    bool failVoice = false,
    String? detected,
  }) => session.turn(
    from: local ? "fa" : "en",
    local: local,
    detectedLanguage: detected == null ? null : () => detected,
    input: () => input ?? Future.value(local ? " سلام " : "hello"),
    onInput: (v) => events.add("input $v"),
    onOutput: (v) => events.add("result $v"),
    speak: (v, lang) async {
      if (failVoice) throw StateError("missing");
      events.add("play $lang $v");
    },
    inputError: "mic",
    translationError: "translation",
    voiceError: "voice",
  );
  test("translate each direction and speak the target language", () async {
    expect(await turn(), isNull);
    expect(await turn(local: false), isNull);
    expect(events, [
      "input سلام",
      "local fa en سلام",
      "result hello",
      "play en hello",
      "input hello",
      "cloud en fa hello",
      "result سلام",
      "play fa سلام",
    ]);
  });
  test("no network fallback if local model is missing", () async {
    session = Conversation(
      offline: (_, _, _) async => throw StateError("missing"),
      online: session.online,
    );
    expect(await turn(), "translation");
    expect(events, ["input سلام"]);
    expect(session.busy, isFalse);
  });
  test(
    "ignore overlapping requests and late recognition after cancellation",
    () async {
      final old = Completer<String>();
      final waiting = turn(input: old.future);
      await turn(local: false);
      session.cancel();
      final next = Completer<String>();
      final active = turn(input: next.future);
      old.complete("old");
      await waiting;
      expect(events, isEmpty);
      expect(session.busy, isTrue);
      next.complete("new");
      await active;
      expect(events.first, "input new");
    },
  );
  test("late translation cannot trigger playback", () async {
    final pending = Completer<String>();
    session = Conversation(
      offline: (_, _, _) => pending.future,
      online: session.online,
    );
    final waiting = turn();
    await Future<void>.delayed(Duration.zero);
    session.cancel();
    pending.complete("stale");
    await waiting;
    expect(events, ["input سلام"]);
  });
  test("empty speech is never sent and missing voice retains text", () async {
    expect(await turn(local: false, input: Future.value("  ")), "mic");
    expect(events, isEmpty);
    expect(await turn(failVoice: true), "voice");
    expect(events.last, "result hello");
  });
  test("strip punctuation without splitting Persian half spaces", () {
    expect(lookupToken("«می‌روم!»"), "می‌روم");
    expect(lookupToken("don't."), "don't");
    expect(lookupToken("..."), isEmpty);
    final long = "a${"." * 32000}b";
    expect(lookupToken("…$long…"), long);
  });

  test(
    "pre-12 devices keep online speech but cannot start local listening",
    () {
      for (final sdk in [24, 28, 30]) {
        final support = SpeechSupport(sdk, true);
        expect(support.legacy, isTrue);
        expect(support.canListen(local: true), isFalse);
        expect(support.canListen(local: false), isTrue);
        expect(support.packs, isFalse);
      }
    },
  );
  test("Android 12 and 12L require a real recognizer without pack queries", () {
    for (final sdk in [31, 32]) {
      expect(SpeechSupport(sdk, false).localMic, isFalse);
      expect(SpeechSupport(sdk, true).localMic, isTrue);
      expect(SpeechSupport(sdk, true).packs, isFalse);
    }
  });
  test("pack queries require Android 13 and local recognition", () {
    expect(const SpeechSupport(33, true).packs, isTrue);
    expect(const SpeechSupport(35, false).packs, isFalse);
    expect(const SpeechSupport(0, false).localMic, isFalse);
  });
  test("hands-free waits for playback and alternates until stopped", () async {
    final heard = <String>[];
    final playback = Completer<void>();
    final active = alternateTurns("fa", (lang) async {
      heard.add(lang);
      await playback.future;
      return heard.length < 4;
    });
    await Future<void>.delayed(Duration.zero);
    expect(heard, ["fa"]);
    playback.complete();
    await active;
    expect(heard, ["fa", "en", "fa", "en"]);
  });
  test("a failed first English turn does not start the second mic", () async {
    final heard = <String>[];
    await alternateTurns("en", (lang) async {
      heard.add(lang);
      return false;
    });
    expect(heard, ["en"]);
  });

  test(
    "Whisper overrides the selected direction before translation and playback",
    () async {
      expect(await turn(input: Future.value("hello"), detected: "en"), isNull);
      expect(events, contains("local en fa hello"));
      expect(events.last, "play fa hello");
    },
  );
  test("unexpected detected language never reaches the cloud", () async {
    expect(await turn(local: false, detected: "fr"), "mic");
    expect(events, isEmpty);
  });

  test("a corrupt Whisper download cannot be installed", () async {
    final folder = await Directory.systemTemp.createTemp("ciyue-whisper-");
    try {
      await File("${folder.path}/download").writeAsString("not a model");
      await expectLater(
        unpackSpeechModel(folder.path, SpeechModel.tiny),
        throwsFormatException,
      );
      expect(hasSpeechModel(folder.path, SpeechModel.tiny), isFalse);
    } finally {
      await folder.delete(recursive: true);
    }
  });

  test("session keeps the latest 50 turns and clears its contents", () {
    final history = ConversationHistory();
    for (var i = 0; i < 53; i++) {
      history.add((original: "$i", language: "fa", translation: "hello"));
    }
    expect(history.lines.length, 50);
    expect(history.lines.first.original, "3");
    expect(history.lines.last.original, "52");
    expect(() => history.lines.clear(), throwsUnsupportedError);
    history.clear();
    expect(history.isEmpty, isTrue);
  });

  test(
    "the Persian model uses its own files and cannot replace Whisper",
    () async {
      final folder = await Directory.systemTemp.createTemp("speech-check-");
      try {
        for (final name in ["tokens.txt", "model.int8.onnx"]) {
          await File("${folder.path}/$name").writeAsString("data");
        }
        expect(hasSpeechModel(folder.path, SpeechModel.shenava), isTrue);
        expect(hasSpeechModel(folder.path, SpeechModel.small), isFalse);
        expect(
          SpeechModel.shenava.archivePath("tokens.txt"),
          endsWith("/tokens.txt"),
        );
        expect(
          SpeechModel.tiny.archivePath("tokens.txt"),
          endsWith("/tiny-tokens.txt"),
        );
      } finally {
        await folder.delete(recursive: true);
      }
    },
  );
  test("reject a truncated Shenava archive before extraction", () async {
    final folder = await Directory.systemTemp.createTemp("shenava-check-");
    try {
      await File("${folder.path}/download").writeAsString("BZ");
      await expectLater(
        unpackSpeechModel(folder.path, SpeechModel.shenava),
        throwsFormatException,
      );
      expect(hasSpeechModel(folder.path, SpeechModel.shenava), isFalse);
    } finally {
      await folder.delete(recursive: true);
    }
  });

  const first = (
    language: "fa",
    original: "می‌روم به کیش",
    translation: "Going to Kish",
  );
  const second = (
    language: "en",
    original: "Good morning",
    translation: "صبح بخیر",
  );
  test("find phrases across directions and keep original spelling", () {
    final log = ConversationHistory()
      ..add(first)
      ..add(second);
    expect(log.search("مي روم  به كيش"), [first]);
    expect(log.search("GOING"), [first]);
    expect(log.search("صبح"), [second]);
    expect(log.search(""), [second, first]);
    expect(log.search("absent"), isEmpty);
    expect(
      log.transcript(),
      "1. FA → EN\nمی‌روم به کیش\nGoing to Kish\n\n2. EN → FA\nGood morning\nصبح بخیر",
    );
  });
  test("subtitles start at zero and never overlap", () {
    var clock = const Duration(seconds: 17);
    final log = ConversationHistory(elapsed: () => clock)..add(first);
    clock += const Duration(milliseconds: 750);
    log.add(second);
    expect(
      log.subtitles(),
      "1\n00:00:00,000 --> 00:00:00,750\nمی‌روم به کیش\nGoing to Kish\n\n2\n00:00:00,750 --> 00:00:02,750\nGood morning\nصبح بخیر\n\n",
    );
    log.clear();
    expect(log.subtitles(), isEmpty);
    expect(log.transcript(), isEmpty);
    log.add(second);
    expect(log.subtitles(), contains("00:00:00,000 --> 00:00:02,000"));
  });
  test("eviction reanchors SRT timing and excludes discarded text", () {
    var clock = Duration.zero;
    final log = ConversationHistory(elapsed: () => clock)..add(first);
    for (var i = 1; i <= 50; i++) {
      clock = Duration(seconds: i);
      log.add(second);
    }
    expect(log.subtitles(), startsWith("1\n00:00:00,000 --> 00:00:01,000"));
    expect(log.subtitles(), contains("50\n00:00:49,000 --> 00:00:51,000"));
    expect(log.transcript(), isNot(contains("Kish")));
    expect(log.subtitles(), isNot(contains("Kish")));
  });
  test("subtitle content cannot insert extra cues", () {
    final log = ConversationHistory(elapsed: () => Duration.zero)
      ..add((
        original: "hello\n\n2\n --> <b>",
        translation: "سلام",
        language: "en",
      ))
      ..add(first);
    expect(log.subtitles(), contains("hello 2 → &lt;b&gt;"));
    expect(log.subtitles(), contains("00:00:00,000 --> 00:00:00,001"));
  });
}
