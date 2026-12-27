import "package:ciyue/services/tts.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("Sherpa rate is neutral at normal pitch and stays bounded", () {
    expect(sherpaRate(0.5, 1), 0.5);
    expect(sherpaRate(0.5, 1.3), lessThan(0.5));
    expect(sherpaRate(0.5, 0.8), greaterThan(0.5));
    expect(sherpaRate(1, 0.5), 1);
    expect(sherpaRate(0.1, 2), 0.1);
  });

  test("Persian speech preserves compounds and existing vowel marks", () {
    const text = "يك کتاب است. یکشنبه، استاد، یِک، keyboard";
    final spoken = persianSpeechText(text);
    expect(spoken, "یِکْ کتاب اَست. یکشنبه، استاد، یِک، keyboard");
    expect(persianSpeechText(spoken), spoken);
  });
}
