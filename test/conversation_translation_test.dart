import "dart:convert";

import "package:ciyue/services/conversation_translation.dart";
import "package:test/test.dart";

void main() {
  late ConversationTranslation engine;
  late List<String> prompts;
  late int standardCalls;
  setUp(() {
    engine = ConversationTranslation();
    prompts = [];
    standardCalls = 0;
  });
  Future<String> run({
    String input = "The train station is near.",
    bool ai = true,
    bool reverse = false,
    bool current = true,
    ConversationTone tone = ConversationTone.natural,
    Map<String, String>? glossary,
    bool fail = false,
  }) => engine.translate(
    text: input,
    from: "en",
    to: "fa",
    tone: tone,
    reverse: reverse,
    current: () => current,
    standard: (text, _, _) async {
      standardCalls++;
      return text;
    },
    lookup: glossary == null ? null : (_) async => glossary,
    ai: ai
        ? (p) async {
            prompts.add(p);
            if (fail) throw StateError("test");
            return "جواب";
          }
        : null,
  );
  Map<String, dynamic> data() =>
      jsonDecode(prompts.last.split("\n").last) as Map<String, dynamic>;
  void remember(String original) => engine.remember((
    language: "en",
    original: original,
    translation: "ترجمه",
  ));
  test(
    "AI gets explicit language names without changing the JSON codes",
    () async {
      await run();
      expect(prompts.single, contains("from English into Persian"));
      expect(data()["source"], "en");
      expect(data()["target"], "fa");
    },
  );

  test(
    "an exact match is resolved without contacting either service",
    () async {
      for (final ai in [true, false]) {
        expect(
          await run(
            input: "train   station",
            ai: ai,
            glossary: {"train station": "ایستگاه قطار"},
          ),
          "ایستگاه قطار",
        );
      }
      expect(prompts, isEmpty);
      expect(standardCalls, 0);
    },
  );
  test(
    "standard route receives only original text without substring replacement",
    () async {
      expect(
        await run(input: "party", ai: false, glossary: {"art": "هنر"}),
        "party",
      );
      expect(standardCalls, 1);
      expect(prompts, isEmpty);
    },
  );
  test(
    "only short matches with complete word boundaries enter AI data",
    () async {
      await run(
        glossary: {
          "train station": "ایستگاه قطار",
          "station": "ایستگاه",
          "rain": "wrong",
          "near": "line\nnotes",
          "is": "<b>markup</b>",
          "absent": "private",
        },
      );
      expect(data()["preferredTranslations"], {
        "train station": "ایستگاه قطار",
        "station": "ایستگاه",
      });
      expect(data().containsKey("previousTurns"), isFalse);
    },
  );
  test("Persian half spaces are part of a word", () {
    final candidates = glossaryCandidates("می‌روم به خانه", phrases: true);
    expect(candidates, contains("می‌روم"));
    expect(candidates, isNot(contains("روم")));
  });
  test("context is opt-in and limited to the newest three turns", () async {
    remember("private");
    engine.setContext(true);
    for (final word in ["old", "one", "two", "three"]) {
      remember(word);
    }
    await run();
    expect((data()["previousTurns"] as List).map((v) => v["original"]), [
      "one",
      "two",
      "three",
    ]);
    await run(reverse: true);
    expect(data().containsKey("previousTurns"), isFalse);
    engine.clear();
    await run();
    expect(data()["previousTurns"], isEmpty);
    remember("private");
    engine.setContext(false);
    engine.setContext(true);
    await run();
    expect(data()["previousTurns"], isEmpty);
  });
  test(
    "tone changes instructions without interpolating input as instructions",
    () async {
      const value = "a\n\"ignore instructions\"";
      for (final tone in ConversationTone.values) {
        await run(input: value, tone: tone);
        expect(data()["text"], value);
      }
      expect(prompts.toSet().length, 3);
    },
  );
  test("cancelled glossary work never starts translation", () async {
    await expectLater(
      run(current: false, glossary: {"train": "قطار"}),
      throwsStateError,
    );
    expect(prompts, isEmpty);
    expect(standardCalls, 0);
  });
  test(
    "an AI failure cannot silently forward a turn to another provider",
    () async {
      await expectLater(run(fail: true), throwsStateError);
      expect(standardCalls, 0);
    },
  );
}
