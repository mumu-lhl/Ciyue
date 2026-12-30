import "dart:typed_data";

import "package:ciyue/services/online_pronunciation.dart";
import "package:ciyue/services/windows_pronunciation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "eSpeak accepts absolute drive roots but rejects drive-relative PATH",
    () {
      for (final root in [r"D:\", "D:/", r'"D:\"']) {
        expect(
          findWindowsEspeak({"PATH": root}, (_) => true),
          r"D:\espeak-ng.exe",
        );
      }
      expect(findWindowsEspeak({"PATH": "D:;D:folder"}, (_) => true), isNull);
    },
  );

  test("eSpeak discovery skips relative entries and prefers Program Files", () {
    final env = {
      "ProgramFiles(x86)": r"C:\Apps",
      "PATH": r';.;relative;C:unsafe;"D:\Speech tools";E:\Other',
    };
    expect(
      findWindowsEspeak(env, (_) => true),
      r"C:\Apps\eSpeak NG\espeak-ng.exe",
    );
    env.remove("ProgramFiles(x86)");
    expect(
      findWindowsEspeak(env, (_) => true),
      r"D:\Speech tools\espeak-ng.exe",
    );
    expect(findWindowsEspeak(env, (_) => false), isNull);
  });

  test("Windows uses the MP3 derivative for a Persian WAV recording", () {
    expect(
      WiktionaryPronunciationSource.commonsTranscodeUrl(
        "LL-Q9168 (fas)-Darafsh-نما.wav",
        preferMp3: true,
      ),
      endsWith("%D9%86%D9%85%D8%A7.wav.mp3"),
    );
  });

  test("voice selection never substitutes a different language", () {
    expect(windowsVoiceTag("fa-IR", ["en-US"]), isNull);
    expect(windowsVoiceTag("fa_ir", ["en-US", "fa-IR"]), "fa-IR");
    expect(windowsVoiceTag("ja-JP", ["en-US"]), isNull);
    expect(windowsVoiceTag("ru_RU", ["en-US", "ru-RU"]), "ru-RU");
    expect(windowsVoiceTag("en-US", ["en-GB", "en-US"]), "en-US");
  });

  test("eSpeak voice keys use the primary language subtag", () {
    expect(espeakVoiceFromLanguage("fa-IR"), "fa");
    expect(espeakVoiceFromLanguage("ja_JP"), "ja");
    expect(espeakVoiceFromLanguage("ru-RU"), "ru");
    expect(espeakVoiceFromLanguage("ar-SA"), "ar");
    expect(espeakVoiceFromLanguage("en"), "en");
    expect(espeakVoiceFromLanguage(""), "");
  });

  test("eSpeak fallback covers common languages but rejects unknown ones", () {
    for (final tag in [
      "fa-IR",
      "ja-JP",
      "ar-SA",
      "ru-RU",
      "zh-CN",
      "hi-IN",
      "el-GR",
    ]) {
      expect(espeakSupportsLanguage(tag), isTrue, reason: tag);
    }
    expect(espeakSupportsLanguage("xx-XX"), isFalse);
    expect(espeakSupportsLanguage(""), isFalse);
  });

  test("setup-only language tags have distinct, non-empty eSpeak voices", () {
    final voices = windowsEspeakSetupLanguages
        .map(espeakVoiceFromLanguage)
        .toList();
    expect(voices, isNotEmpty);
    expect(voices.every((voice) => voice.isNotEmpty), isTrue);
    expect(voices.toSet().length, voices.length);
  });

  test("Norwegian Bokmål uses the tag Windows reports", () {
    // Windows reports Bokmål as nb-NO and eSpeak names its voice nb, while
    // `no` is only an alias on eSpeak's side.
    expect(espeakVoiceFromLanguage("nb-NO"), "nb");
    expect(espeakSupportsLanguage("nb-NO"), isTrue);
    expect(windowsEspeakSetupLanguages, contains("nb-NO"));
  });

  test("streaming WAV sizes are replaced without changing PCM data", () {
    final data = Uint8List(48);
    final header = ByteData.sublistView(data);
    data.setAll(0, "RIFF".codeUnits);
    data.setAll(8, "WAVEfmt ".codeUnits);
    data.setAll(36, "data".codeUnits);
    data.setAll(44, [1, 2, 3, 4]);
    header.setUint32(4, 0x7fffffff, Endian.little);
    header.setUint32(40, 0x7ffff000, Endian.little);

    expect(finishEspeakWave(data), isNotNull);
    expect(header.getUint32(4, Endian.little), 40);
    expect(header.getUint32(40, Endian.little), 4);
    expect(data.sublist(44), [1, 2, 3, 4]);
    expect(finishEspeakWave(Uint8List(48)), isNull);
    expect(finishEspeakWave(data.sublist(0, 44)), isNull);
  });

  test("data chunk is found after an extra chunk moves it off offset 36", () {
    // "fmt "(16 payload) + "fact"(4 payload) + "data"(8 payload)
    final data = Uint8List(64);
    final header = ByteData.sublistView(data);
    data.setAll(0, "RIFF".codeUnits);
    data.setAll(8, "WAVEfmt ".codeUnits);
    header.setUint32(16, 16, Endian.little);
    data.setAll(36, "fact".codeUnits);
    header.setUint32(40, 4, Endian.little);
    data.setAll(48, "data".codeUnits);
    header.setUint32(52, 0x7ffff000, Endian.little);
    data.setAll(56, [9, 8, 7, 6, 5, 4, 3, 2]);

    final wav = finishEspeakWave(data);
    expect(wav, isNotNull);
    expect(header.getUint32(4, Endian.little), data.length - 8);
    expect(header.getUint32(52, Endian.little), 8);
    expect(wav!.sublist(56), [9, 8, 7, 6, 5, 4, 3, 2]);
  });

  test("a chunk with a placeholder size before data is rejected", () {
    final data = Uint8List(48);
    final header = ByteData.sublistView(data);
    data.setAll(0, "RIFF".codeUnits);
    data.setAll(8, "WAVEfmt ".codeUnits);
    header.setUint32(16, 0x7fffffff, Endian.little);
    data.setAll(36, "data".codeUnits);
    data.setAll(44, [1, 2, 3, 4]);

    expect(finishEspeakWave(data), isNull);
  });
}
