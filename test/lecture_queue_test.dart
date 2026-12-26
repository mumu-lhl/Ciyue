import "dart:async";

import "package:ciyue/services/lecture_queue.dart";
import "package:test/test.dart";

void main() {
  late LectureQueue queue;
  late List<String> events;
  setUp(() {
    queue = LectureQueue("fa");
    events = [];
  });
  Future<void> send(
    String value, {
    Future<void>? recognition,
    Future<void>? translation,
    bool fail = false,
  }) => queue.enqueue(
    recognize: () async {
      events.add("listen $value");
      await recognition;
      return value;
    },
    translate: (text, from, to) async {
      events.add("$from $to $text");
      await translation;
      if (fail) throw StateError("offline");
      return "output $text";
    },
    publish: (line) => events.add(line.translation),
    failed: () => events.add("failed"),
  );
  test("serialize captions without switching languages", () async {
    final gate = Completer<void>();
    final first = send("one", translation: gate.future);
    final second = send("two");
    await Future<void>.delayed(Duration.zero);
    expect(events, containsAll(["listen one", "fa en one", "listen two"]));
    gate.complete();
    await Future.wait([first, second]);
    expect(events.where((e) => !e.startsWith("listen")), [
      "fa en one",
      "output one",
      "fa en two",
      "output two",
    ]);
  });
  test("interim text stays local and out of the translation history", () async {
    await queue.enqueue(
      recognize: () async {
        events.add("draft");
        return "draft";
      },
      interim: true,
      translate: (_, _, _) async => throw StateError("unexpected translation"),
      publish: (_) => events.add("published"),
      failed: () => events.add("failed"),
    );
    expect(events, ["draft"]);
  });
  test(
    "stop during speech recognition discards pending and queued audio",
    () async {
      final gate = Completer<void>();
      final first = send("one", recognition: gate.future);
      final second = send("two");
      await Future<void>.delayed(Duration.zero);
      queue.close();
      gate.complete();
      await Future.wait([first, second]);
      expect(events, ["listen one"]);
    },
  );
  test("stop during translation discards late subtitles", () async {
    final gate = Completer<void>();
    final first = send("one", translation: gate.future);
    await Future<void>.delayed(Duration.zero);
    queue.close();
    gate.complete();
    await first;
    expect(events, ["listen one", "fa en one"]);
  });
  test("translation failure stops the queue once", () async {
    await Future.wait([send("a", fail: true), send("b")]);
    expect(events.where((e) => !e.startsWith("listen")), ["fa en a", "failed"]);
  });
  test("blank transcript is ignored and English continues", () async {
    queue = LectureQueue("en");
    await send("");
    await send("ok");
    expect(events, ["listen ", "listen ok", "en fa ok", "output ok"]);
  });
}
