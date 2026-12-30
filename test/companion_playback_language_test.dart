import "dart:async";

import "package:ciyue/models/audio.dart";
import "package:ciyue/viewModels/audio.dart" show wordVoiceResult;
import "package:ciyue/services/tts.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  for (final duringSelection in [false, true]) {
    final stage = duringSelection ? "selection" : "detection";
    test("stop during language $stage never starts speech", () async {
      final entered = Completer<void>();
      final resume = Completer<void>();
      var selections = 0;
      var spoken = false;
      final pending = runVoicePlayback(
        prepare: () async {
          if (!duringSelection) {
            entered.complete();
            await resume.future;
          }
          return "fa";
        },
        select: (_) async {
          selections++;
          if (duringSelection) {
            entered.complete();
            await resume.future;
          }
          return true;
        },
        speak: (_) async {
          spoken = true;
          return 1;
        },
      );
      await entered.future;
      TtsHelper.invalidatePendingSpeech();
      resume.complete();
      final result = await pending;
      expect(result, VoicePlayback.cancelled);
      expect(wordVoiceResult(result), PronunciationResult.cancelled);
      expect(selections, duringSelection ? 1 : 0);
      expect(spoken, isFalse);
    });
  }

  test("a rejected language remains an unavailable voice", () async {
    final result = await runVoicePlayback(
      prepare: () async => "fa",
      select: (_) async => false,
      speak: (_) async => fail("unexpected speech"),
    );
    expect(wordVoiceResult(result), PronunciationResult.unavailable);
  });

  test("cancelled voice requests do not signal unavailable speech", () async {
    expect(
      await speakWithVoice("سلام", isCancelled: () => true),
      VoicePlayback.cancelled,
    );
  });

  test("digit-only speech resets the companion language after Persian", () {
    String select(String text, [String? saved]) =>
        companionPlaybackLanguage(companionLanguage(text), saved);

    expect(select("سلام"), "fa");
    expect(select("123"), "en");
    expect(select("۱۲۳", ""), "en");
    expect(select("123", "fa-IR"), "fa-IR");
  });
}
