import "package:ciyue/services/android_speech.dart";
import "package:ciyue/services/tts.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("stable and preview voices keep the same playback controls", () {
    expect(isCompanion(stableCompanion), isTrue);
    expect(useSherpaPlayback(true, stableCompanion), isTrue);
    expect(engineLabel(stableCompanion), "SherpaTTS (Stable)");
    expect(isCompanion(null), isFalse);
    const both = [companionPackage, stableCompanion];
    expect(selectedEngine(both, companionPackage), companionPackage);
    expect(selectedEngine(both, stableCompanion), stableCompanion);
    expect(selectedEngine([companionPackage], stableCompanion), isNull);
  });

  test("companion selects a voice without changing ambiguous input", () {
    expect(companionLanguage("این یک متن فارسی است ۱۲"), "fa");
    expect(companionLanguage("English text ۱۲"), "en");
    expect(companionLanguage("سلام hi"), "fa");
    expect(companionLanguage("تأثیر"), "fa");
    expect(companionLanguage("تأثیر", detected: "ar"), isNull);
    expect(
      playbackTextFor(
        isAndroid: true,
        engine: stableCompanion,
        language: companionPlaybackLanguage(
          companionLanguage("یک hello text"),
          "fa-IR",
        ),
        text: "یک hello text",
      ),
      "یِکْ hello text",
    );
    expect(companionLanguage("۱۲۳!"), isNull);
    expect(companionLanguage("中文"), isNull);
    expect(companionLanguage("سلام https://example.com/hello"), "fa");
    expect(companionLanguage("هذه تجربة باللغة العربية"), isNull);
    expect(companionLanguage("سلام", detected: "ar"), isNull);
    expect(companionLanguage("text", detected: "fa"), "fa");
    expect(companionLanguage("text", detected: "fr"), isNull);
  });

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

  test("Persian speech handles standalone words around punctuation", () {
    expect(persianSpeechText("(یک) است: «یک»"), "(یِکْ) اَست: «یِکْ»");
    expect(persianSpeechText("است:"), "اَست:");
    expect(persianSpeechText("(یک)"), "(یِکْ)");
    // Compounds and existing vowel marks stay intact next to punctuation.
    expect(persianSpeechText("(یکشنبه) استاد:"), "(یکشنبه) استاد:");
    expect(persianSpeechText("(یِکْ)"), "(یِکْ)");
  });

  test("rate compensation applies only to SherpaTTS on Android", () {
    expect(sherpaRate(0.5, 1.3), lessThan(0.5));
    expect(
      playbackSpeechRateFor(
        isAndroid: true,
        engine: sherpaPackage,
        rate: 0.5,
        pitch: 1.3,
      ),
      sherpaRate(0.5, 1.3),
    );
    for (final input in [
      (isAndroid: true, engine: "com.google.android.tts"),
      (isAndroid: true, engine: null),
      (isAndroid: false, engine: sherpaPackage),
    ]) {
      expect(
        playbackSpeechRateFor(
          isAndroid: input.isAndroid,
          engine: input.engine,
          rate: 0.5,
          pitch: 1.3,
        ),
        0.5,
      );
    }
  });

  test("Persian normalization applies only to SherpaTTS on Android", () {
    const text = "يك کتاب است";
    const spoken = "یِکْ کتاب اَست";
    for (final language in ["fa", "fa-IR", "fa_IR", "fas", "FA"]) {
      expect(
        playbackTextFor(
          isAndroid: true,
          engine: sherpaPackage,
          language: language,
          text: text,
        ),
        spoken,
        reason: language,
      );
    }
    for (final input in [
      (isAndroid: true, engine: "com.google.android.tts", language: "fa-IR"),
      (isAndroid: true, engine: sherpaPackage, language: "en-US"),
      (isAndroid: true, engine: sherpaPackage, language: null),
      (isAndroid: false, engine: sherpaPackage, language: "fa-IR"),
    ]) {
      expect(
        playbackTextFor(
          isAndroid: input.isAndroid,
          engine: input.engine,
          language: input.language,
          text: text,
        ),
        text,
      );
    }
  });
}
