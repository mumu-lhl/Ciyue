import "dart:async";

import "package:ciyue/services/conversation.dart";
import "package:test/test.dart";

void main() {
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
  }) => session.turn(
    from: local ? "fa" : "en",
    local: local,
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
  });
}
