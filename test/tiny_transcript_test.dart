import "package:flutter_test/flutter_test.dart";
import "package:ciyue/services/tiny_transcript.dart";

void main() {
  test("bilingual detection keeps timestamps across multiple results", () {
    final t = TinyTranscript.parse(
      'fa\n[{"text":"سلام","start":0.1,"end":0.3}]\n'
          '[{"text":"دنیا","start":0.4,"end":0.78}]',
      "auto",
      1000,
    );
    expect(t.language, "fa");
    expect(t.text, "سلام دنیا");
    expect((t.startMs, t.endMs), (100, 780));
  });

  test("silence is empty and never changes the selected language", () {
    expect(TinyTranscript.parse("", "auto", 1000).language, isEmpty);
    expect(TinyTranscript.parse("fa", "fa", 1000).text, isEmpty);
  });

  test("wrong or unknown languages cannot be used for translation", () {
    for (final lang in ["fr", "fa", ""]) {
      expect(
        () => TinyTranscript.parse(lang, "en", 1000),
        throwsFormatException,
      );
    }
  });

  test("invalid word times use the full capture window", () {
    final t = TinyTranscript.parse(
      'en\n[{"text":"word","start":0.2,"end":3.0}]',
      "en",
      500,
    );
    expect((t.startMs, t.endMs), (0, 500));
  });
}
