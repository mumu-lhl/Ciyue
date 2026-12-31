import "package:ciyue/services/offline_translation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("companionNeedsEnglishPivot covers non-English combinations", () {
    // ja→zh needs the pivot; en-involved pairs and "auto" (which the companion
    // detects itself) do not.
    expect(companionNeedsEnglishPivot("ja", "zh"), isTrue);
    expect(companionNeedsEnglishPivot("de", "fr"), isTrue);
    expect(companionNeedsEnglishPivot("zh_TW", "ja"), isTrue);
    expect(companionNeedsEnglishPivot("en", "zh"), isFalse);
    expect(companionNeedsEnglishPivot("zh", "en"), isFalse);
    expect(companionNeedsEnglishPivot("auto", "zh"), isFalse);
  });

  test(
    "deadline expiry preserves collected successes and skips the rest",
    () async {
      var now = DateTime(2026, 1, 1);
      final calls = <String>[];
      final result = await translateEntrySnippets(
        ["first", "second", "third"],
        "zh",
        translate: (text, target) async {
          calls.add(text);
          if (text == "first") return "第一";
          // Simulate a companion call hanging past the 60s failure window.
          now = now.add(const Duration(seconds: 61));
          throw StateError("unavailable");
        },
        now: () => now,
      );
      expect(result, ["第一", "", ""]);
      expect(calls, ["first", "second"]);
    },
  );

  test(
    "refused snippet before the deadline does not stop later snippets",
    () async {
      final calls = <String>[];
      final result = await translateEntrySnippets(
        ["bad", "good"],
        "zh",
        translate: (text, target) async {
          calls.add(text);
          if (text == "bad") throw StateError("language detection failed");
          return "好";
        },
        now: () => DateTime(2026, 1, 1),
      );
      expect(result, ["", "好"]);
      expect(calls, ["bad", "good"]);
    },
  );

  test("all-empty run throws so the caller shows failure", () async {
    await expectLater(
      translateEntrySnippets(
        ["|", "+="],
        "zh",
        translate: (_, _) async => throw StateError("unavailable"),
        now: () => DateTime(2026, 1, 1),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test(
    "cancellation during the first request stops further requests",
    () async {
      final calls = <String>[];
      var canceled = false;
      final result = await translateEntrySnippets(
        ["first", "second", "third"],
        "zh",
        translate: (text, target) async {
          calls.add(text);
          // Sheet dismissed while the first request is in flight.
          if (text == "first") canceled = true;
          return "译";
        },
        shouldCancel: () => canceled,
      );
      expect(calls, ["first"]);
      expect(result, ["译"]);
    },
  );
}
