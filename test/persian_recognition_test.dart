import "dart:io";

import "package:ciyue/services/persian_recognition.dart";
import "package:ciyue/services/whisper.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("use only corroborated Persian repairs in their original context", () {
    final lexicon = PersianLexicon({
      "کتابخانه",
      "کتاب",
      "خانه",
      "کتابی",
      "میدان",
      "باران",
      "آزاد",
      "تهران",
    });
    expect(
      lexicon.refine("در کتابخنه، بمان", () => "در کتابخانه بمان"),
      "در کتابخانه، بمان",
    );
    expect(
      lexicon.refine("در کتابخنه، بمان", () => "در کتاب خانه بمان"),
      "در کتاب خانه، بمان",
    );
    expect(
      lexicon.refine("در کتابخنه، بمان", () => "در تهران بمان"),
      "در کتابخنه، بمان",
    );
    expect(
      lexicon.refine("در کتابخنه، بمان", () => "در کتابخانه باش"),
      "در کتابخنه، بمان",
    );
    expect(
      lexicon.refine("در میدان آزاد", () => fail("unneeded second pass")),
      "در میدان آزاد",
    );
  });

  test("spoken Persian years keep punctuation and surrounding words", () {
    expect(
      formatPersianRecognition("سال هزار و سیصد و هشتاد و نه، بهار."),
      "سال ۱۳۸۹، بهار.",
    );
    expect(formatPersianRecognition("سال دو هزار و پانزده"), "سال ۲۰۱۵");
    expect(formatPersianRecognition("دهه هزار و نهصد و شصت"), "دهه ۱۹۶۰");
    for (final text in [
      "هزار و هفت نفر",
      "سال ۲۰۲۵",
      "سال هزار و پنج و شش",
      "دو هزار تومان",
      "سال گذشته",
    ]) {
      expect(formatPersianRecognition(text), text);
    }
  });
  test(
    "normalize Persian letters, suffixes and percentages only in context",
    () {
      expect(
        formatPersianRecognition("كتاب هاي من، صد در صد"),
        "کتاب‌های من، صد درصد",
      );
      expect(
        formatPersianRecognition("Python 3.13 و شناسه ABC"),
        "Python 3.13 و شناسه ABC",
      );
    },
  );
  test(
    "full model must be complete, independently selectable and disableable",
    () {
      final root = Directory.systemTemp.createTempSync("persian-");
      addTearDown(() => root.deleteSync(recursive: true));
      final full = SpeechModel.shenavaFull;
      final light = SpeechModel.shenava;
      expect(full.archivePath("model.onnx"), "${full.model}/model.onnx");
      void add(SpeechModel model, String file) =>
          File("${root.path}/${model.model}/$file").createSync(recursive: true);
      add(full, "model.onnx");
      expect(installedSpeechDefaults(root.path).persian, isFalse);
      add(full, "tokens.txt");
      expect(installedSpeechDefaults(root.path).persian, isTrue);
      expect(installedPersianModel(root.path), full);
      expect(
        installedSpeechDefaults(root.path, useShenava: false).persian,
        isFalse,
      );
      for (final file in light.files) {
        add(light, file);
      }
      expect(installedPersianModel(root.path), light);
      expect(installedPersianModel(root.path, preferFull: true), full);
      File("${root.path}/${full.model}/tokens.txt").deleteSync();
      expect(installedPersianModel(root.path, preferFull: true), light);
    },
  );
}
