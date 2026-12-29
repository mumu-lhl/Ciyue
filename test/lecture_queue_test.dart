import "dart:async";

import "package:ciyue/services/lecture_queue.dart";
import "package:fake_async/fake_async.dart";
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
  Future<void> draft(Future<String> result) => queue.enqueue(
    recognize: () async => "سلام",
    interim: true,
    translate: (text, from, to) {
      events.add("request $from $to");
      return result;
    },
    displayPreview: events.add,
    publish: (_) => events.add("published"),
    failed: () => events.add("failed"),
  );
  test(
    "failed recognition of a snapshot preserves the final segment",
    () async {
      await queue.enqueue(
        recognize: () async => throw TimeoutException("preview"),
        interim: true,
        translate: (_, _, _) async => "unexpected",
        publish: (_) => events.add("unexpected"),
        failed: () => events.add("failed"),
      );
      await send("final");
      await queue.drained;
      expect(events, ["listen final", "fa en final", "output final"]);
    },
  );

  test("translated drafts are provisional and do not publish", () async {
    await draft(Future.value("hello"));
    await Future<void>.delayed(Duration.zero);
    expect(events, ["request fa en", "hello"]);
  });
  test("a slow draft never delays or overwrites final output", () async {
    final waiting = Completer<String>();
    await draft(waiting.future);
    await draft(Future.value("duplicate"));
    await send("final");
    waiting.complete("stale");
    await Future<void>.delayed(Duration.zero);
    expect(events, [
      "request fa en",
      "listen final",
      "fa en final",
      "output final",
    ]);
  });
  test("stopping suppresses pending translations of partial speech", () async {
    final waiting = Completer<String>();
    await draft(waiting.future);
    queue.close();
    waiting.complete("late");
    await Future<void>.delayed(Duration.zero);
    expect(events, ["request fa en"]);
  });
  test("draft failure does not stop final translation", () async {
    final waiting = Completer<String>();
    await draft(waiting.future);
    waiting.completeError(StateError("provider unavailable"));
    await send("final");
    expect(events.last, "output final");
    expect(events, isNot(contains("failed")));
  });
  test("draining waits for the last translated caption", () async {
    final gate = Completer<void>();
    final last = send("last", translation: gate.future);
    final drain = queue.drained.then((_) => events.add("drained"));
    await Future<void>.delayed(Duration.zero);
    expect(events, isNot(contains("drained")));
    gate.complete();
    await Future.wait([last, drain]);
    expect(events.sublist(events.length - 2), ["output last", "drained"]);
  });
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
  test(
    "a stalled preview releases its slot without publishing late text",
    () async {
      queue = LectureQueue("fa", timeout: Duration.zero);
      final stalled = Completer<String>();
      await draft(stalled.future);
      await Future<void>.delayed(Duration.zero);
      await draft(Future.value("fresh"));
      stalled.complete("stale");
      await Future<void>.delayed(Duration.zero);
      expect(events, ["request fa en", "request fa en", "fresh"]);
    },
  );

  test("a timed out preview retains the decoder until it settles", () async {
    queue = LectureQueue("fa", timeout: Duration.zero);
    final gate = Completer<String>();
    await queue.enqueue(
      recognize: () => gate.future,
      interim: true,
      translate: (_, _, _) async => "unexpected",
      publish: (_) => fail("preview published"),
      failed: () => fail("preview stopped lecture"),
    );
    final next = send("final");
    await Future<void>.delayed(Duration.zero);
    expect(events, isEmpty);
    gate.complete("late");
    await next;
    expect(events, ["listen final", "fa en final", "output final"]);
  });

  test("each final gets its full recognition deadline without overlap", () {
    fakeAsync((clock) {
      queue = LectureQueue("fa");
      final firstGate = Completer<void>();
      final secondGate = Completer<void>();
      unawaited(send("one", recognition: firstGate.future));
      clock.flushMicrotasks();
      clock.elapse(const Duration(seconds: 3));
      unawaited(send("two", recognition: secondGate.future));
      clock.elapse(const Duration(seconds: 57));
      expect(events, ["listen one"]);
      firstGate.complete();
      clock.flushMicrotasks();
      expect(events, containsAll(["output one", "listen two"]));
      clock.elapse(const Duration(seconds: 10));
      expect(events, isNot(contains("failed")));
      secondGate.complete();
      clock.flushMicrotasks();
      expect(events.where((event) => event.startsWith("listen")), [
        "listen one",
        "listen two",
      ]);
      expect(events.where((event) => event.startsWith("output")), [
        "output one",
        "output two",
      ]);
      expect(events, isNot(contains("failed")));
    });
  });

  test("a stalled recognizer fails once and releases drain", () async {
    queue = LectureQueue("fa", timeout: Duration.zero);
    final stalled = Completer<void>();
    final first = send("one", recognition: stalled.future);
    final second = send("two");
    await Future.wait([first, second, queue.drained])
        .timeout(const Duration(seconds: 2));
    stalled.complete();
    await Future<void>.delayed(Duration.zero);
    expect(events, ["listen one", "failed"]);
  });
}
