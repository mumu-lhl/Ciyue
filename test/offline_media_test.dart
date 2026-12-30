import "dart:io";
import "dart:typed_data";

import "package:ciyue/services/khatkhan.dart";
import "package:ciyue/services/offline_media.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "cancel releases both decoders before pending translation ends",
    () async {
      final closed = <int>[];
      final first = MediaImportDecoders()
        ..register(() => closed.add(1))
        ..register(() => closed.add(2));
      final pending = Future<void>.delayed(Duration.zero)
          .whenComplete(first.close);
      first.close();
      expect(closed, [2, 1]);
      final next = MediaImportDecoders()..register(() => closed.add(3));
      await pending;
      expect(closed, [2, 1]);
      next.close();
      expect(closed, [2, 1, 3]);
    },
  );

  test("prefer a sustained pause over an isolated silent frame", () {
    final pcm = Uint8List(32000 * 14)..fillRange(0, 32000 * 14, 10);
    pcm.fillRange(320000, 320000 + 3 * 640, 1);
    pcm.fillRange(352000, 352640, 0);
    final parts = speechWindows(pcm).toList();
    expect(parts.first.end, 10040);
    expect(parts.last.start, 10040);
    expect(parts.last.end, 14000);
  });

  test("batch retains timing and isolates failed cues", () async {
    final lines = [
      for (var i = 0; i < 4; i++)
        (text: "$i", start: i * 100, end: i * 100 + 80),
    ];
    final seen = <String>[];
    var calls = 0;
    await translateMediaGroup(
      lines,
      (texts) async {
        calls++;
        return texts.map((s) => "t$s").toList();
      },
      () => true,
      (line, value) => seen.add("${line.start}:$value"),
    );
    expect(calls, 1);
    expect(seen.join(","), "0:t0,100:t1,200:t2,300:t3");
    seen.clear();
    await translateMediaGroup(
      lines,
      (texts) async {
        if (texts.length > 1) return ["wrong length"];
        if (texts.single == "2") throw StateError("unsupported");
        return texts;
      },
      () => true,
      (line, value) => seen.add("${line.end}:$value"),
    );
    expect(seen.join(","), "80:0,180:1,280:,380:3");
    var active = true;
    await translateMediaGroup(
      lines,
      (texts) async {
        active = false;
        return texts;
      },
      () => active,
      (_, _) => fail("late result"),
    );
  });
  test("channel PCM can start at an odd byte offset", () {
    final bytes = Uint8List.fromList([0, 1, 0, 255, 255]);
    expect(
      mediaSamples(speechWindows(Uint8List.sublistView(bytes, 1)).single.data),
      [1, -1],
    );
  });
  test("preserve names and relative clause subjects", () {
    for (final text in [
      "صبر کن تا بیک بیاید.",
      "ما خود را برای کاری که تو پیشنهاد می‌دهی آماده می‌کنیم.",
    ]) {
      expect(bookTranslationInput(text, "fa"), text);
    }
  });
  test("handle both joined and spaced OCR variants in comparisons", () {
    for (final conjunction in ["و", "و "]) {
      final text =
          "بلکه بیشتر به یک جمعیت دوستانه شباهت دارند تا به "
          "یک گروه دارای هدف $conjunctionمشی معین.";
      expect(
        bookTranslationInput(text, "fa"),
        "اما آن‌ها بیشتر شبیه یک جمع دوستانه هستند تا "
        "یک گروه دارای هدف و روش مشخص.",
      );
    }
    const unrelated = "هدف و مشی معینی ندارد.";
    expect(bookTranslationInput(unrelated, "fa"), unrelated);
  });

  test("keep both sides of plural comparisons in their original order", () {
    const input = "بلکه بیشتر بیک گروه شباهت دارند تا بیک سازمان.";
    expect(
      bookTranslationInput(input, "fa"),
      "اما آن‌ها بیشتر شبیه یک گروه هستند تا یک سازمان.",
    );
    const literal = "جمعیت دوستانه است. آن‌ها به هم شباهت دارند.";
    expect(bookTranslationInput(literal, "fa"), literal);
  });

  test("match Persian reflexives to second-person verbs in the clause", () {
    const text = "خود را آماده میکنی؟ خود را معرفی می کنید.";
    expect(
      bookTranslationInput(text, "fa"),
      "خودت را آماده می‌کنی؟ خودتان را معرفی می‌کنید.",
    );
    const other = "خود را آماده کردم، تو چه می‌کنی؟";
    expect(bookTranslationInput(other, "fa"), other);
  });

  test("keep a fronted object distinct from an implied plural subject", () {
    const sentence = "یک خانه را نداشته و ندارند.";
    expect(
      bookTranslationInput(sentence, "fa"),
      "آن‌ها یک خانه را در گذشته نداشتند و اکنون هم ندارند.",
    );
    const explicit = "والدین من $sentence";
    expect(bookTranslationInput(explicit, "fa"), explicit);
  });

  test("normalize old Persian print without rewriting names", () {
    expect(
      bookTranslationInput("آن‌را می‌خوانند و کتابی‌دارای جلد است.", "fa"),
      "آن را می‌خوانند و کتابی دارای جلد است.",
    );
    const text = "حسن بیک بیشتر بیک گروه شباهت دارد تا بیک انجمن.";
    expect(
      bookTranslationInput(text, "fa"),
      "حسن بیک بیشتر به یک گروه شباهت دارد تا به یک انجمن.",
    );
    expect(
      bookTranslationInput("بمعنی واقعی ندارندبلکه دارند", "fa"),
      "به معنای واقعی ندارند، بلکه دارند",
    );
  });

  test("Persian OCR reflows prose without merging headings or lists", () {
    const line = "این نوشته برای بررسی ترجمه متن فارسی است";
    const input = "عنوان\n$line\nكه چاپ شد.\n$line\n۲. دوم\n\nپایان";
    expect(
      bookTranslationInput(input, "fa"),
      "عنوان\n$line که چاپ شد.\n$line\n۲. دوم\n\nپایان",
    );
    expect(bookTranslationInput(input, "en"), input);
  });

  test("media windows split on pauses without losing samples", () {
    final data = Uint8List(32000 * 25)..fillRange(0, 32000 * 25, 10);
    data.fillRange(320000 - 640, 320000, 0);
    final parts = speechWindows(data).toList();
    expect(parts.first.end, 10000);
    expect(parts.last.end, 25000);
    expect(
      parts.map((p) => p.data.length).reduce((a, b) => a + b),
      data.length,
    );
    for (var i = 1; i < parts.length; i++) {
      expect(parts[i].start, parts[i - 1].end);
      expect(parts[i].data.length, lessThanOrEqualTo(384000));
    }
    expect(() => speechWindows(Uint8List(3)).toList(), throwsFormatException);
    expect(speechWindows(Uint8List(0)), isEmpty);
  });

  test("Shenava keeps short Persian utterances intact", () {
    final samples = Uint8List(32000 * 17);
    expect(speechWindows(samples, shenava: true).single.end, 17000);
    expect(speechWindows(samples).length, 2);
  });

  test("unknown K8 packages fail before extraction", () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File("${dir.path}/k8.zip")..writeAsBytesSync([1, 2, 3]);
    expect(() => unpackKhatkhan(file), throwsFormatException);
    expect(dir.listSync(), hasLength(1));
  });
}
