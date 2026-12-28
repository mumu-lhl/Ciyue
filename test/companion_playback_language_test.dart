import "package:ciyue/services/tts.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("digit-only speech resets the companion language after Persian", () {
    String select(String text, [String? saved]) =>
        companionPlaybackLanguage(companionLanguage(text), saved);

    expect(select("سلام"), "fa");
    expect(select("123"), "en");
    expect(select("۱۲۳", ""), "en");
    expect(select("123", "fa-IR"), "fa-IR");
  });
}
