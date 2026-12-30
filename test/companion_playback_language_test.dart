import "package:ciyue/services/tts.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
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
