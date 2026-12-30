import "package:ciyue/services/lecture_subtitles.dart";
import "package:test/test.dart";

void main() {
  test(
    "SRT keeps capture gaps and hours independently of translation latency",
    () {
      final s = LectureSubtitles()
        ..add(60, 1020, "سلام")
        ..add(3600010, 3601020, "next");
      expect(
        s.render(vtt: false),
        "1\n00:00:00,060 --> 00:00:01,020\nسلام\n\n2\n01:00:00,010 --> 01:00:01,020\nnext\n\n",
      );
    },
  );
  test("WebVTT escapes markup and rejects overlapping or invalid cues", () {
    final s = LectureSubtitles()
      ..add(-1, 2, "bad")
      ..add(0, 0, "bad")
      ..add(0, 3000, "A & B\r\n\n<b>")
      ..add(10, 500, "bad");
    expect(s.render(vtt: false), contains("A & B &lt;b&gt;"));
    expect(
      s.render(vtt: true),
      "WEBVTT\n\n00:00:00.000 --> 00:00:03.000\nA &amp; B &lt;b&gt;\n\n",
    );
  });
  test("export survives history rotation and can be cleared", () {
    final s = LectureSubtitles();
    for (var i = 0; i < 120; i++) {
      s.add(i * 500, i * 500 + 500, "line");
    }
    expect(s.render(vtt: false).split(" --> ").length, 121);
    s.clear();
    expect(s.isEmpty, isTrue);
  });
}
