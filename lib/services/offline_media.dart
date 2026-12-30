import "dart:typed_data";

// Channel payloads may begin at an odd byte offset.
Int16List mediaSamples(Uint8List data) =>
    Uint8List.fromList(data).buffer.asInt16List();

/// Split at a quiet 20 ms frame near each boundary. Keep time in samples to
/// avoid rounding drift across long recordings.
Iterable<({int start, int end, Uint8List data})> speechWindows(
  Uint8List pcm, {
  bool shenava = false,
}) sync* {
  final maximum = 32000 * (shenava ? 18 : 12);
  if (pcm.length.isOdd) throw const FormatException("Incomplete PCM sample");
  final samples = ByteData.sublistView(pcm);
  var start = 0;
  while (start < pcm.length) {
    var end = pcm.length;
    if (end - start > maximum) {
      var minimum = double.infinity;
      for (var i = start + maximum; i >= start + 32000 * 9; i -= 640) {
        var energy = 0;
        for (var j = i - 640; j < i; j += 2) {
          energy += samples.getInt16(j, Endian.little).abs();
        }
        if (energy < minimum) {
          end = i;
          minimum = energy.toDouble();
        }
      }
    }
    yield (
      start: start ~/ 32,
      end: end ~/ 32,
      data: Uint8List.sublistView(pcm, start, end),
    );
    start = end;
  }
}

/// Reflow wrapped Persian prose for translation only. Keep the OCR transcript
/// untouched and retain short headings, paragraph breaks and numbered lines.
String bookTranslationInput(String text, String language) {
  if (language != "fa") return text;
  final lines = text.replaceAll("ي", "ی").replaceAll("ك", "ک").split("\n");
  final result = StringBuffer();
  final letter = RegExp(r"[آ-غف-ویگچپژک]");
  final startsWord = RegExp(r"^[آ-غف-ویگچپژک]");
  final endsWord = RegExp(r"[آ-غف-ویگچپژک،]$");
  var wrap = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (i > 0) result.write(wrap && startsWord.hasMatch(line) ? " " : "\n");
    result.write(line);
    wrap = endsWord.hasMatch(line) && letter.allMatches(line).length >= 24;
  }
  // Older printed prose often attaches the preposition to the next word.
  // Limit ambiguous بیک (also a title/name) to comparative constructions.
  final normalized = result
      .toString()
      .replaceAll(RegExp(r"(?<!\S)بمعن(?:ی|ای)(?=\s)"), "به معنای")
      .replaceAll(RegExp(r"‌را(?=\s)"), " را")
      .replaceAll(RegExp(r"‌دارای(?=\s)"), " دارای")
      .replaceAll(RegExp(r"(?<!\S)هدف و ?مشی معین(?![آ-ی‌])"), "هدف و روش مشخص")
      .replaceAllMapped(
        RegExp(r"(?<!\S)می[ ‌]?(دهی|دهید|کنی|کنید)(?![آ-ی‌])"),
        (m) => "می‌${m[1]}",
      )
      .replaceAllMapped(
        RegExp(
          r"(?<!\S)بیشتر بیک ([^.!؟؛،:\n]{1,90} شباهت (?:دارند|دارد)) تا بیک(?= )",
        ),
        (m) => "بیشتر به یک ${m[1]} تا به یک",
      )
      .replaceAllMapped(
        RegExp(r"(?<!\S)(ن?دارند|ن?داشتند)بلکه(?= )"),
        (m) => "${m[1]}، بلکه",
      );

  final reflexive = normalized.replaceAllMapped(
    RegExp(
      r"(?<!\S)خود را ([^.!؟؛،:\n]{1,90} )(می‌(?:دهی|کنی)د?)(?=[ ،.؛!؟]|$)",
    ),
    (m) {
      if (RegExp(r"(^|\s)(که|اما|وقتی|اگر|و)(\s|$)").hasMatch(m[1]!)) {
        return m[0]!;
      }
      final pronoun = m[2]!.endsWith("د") ? "خودتان" : "خودت";
      return "$pronoun را ${m[1]}${m[2]}";
    },
  );
  // At the start of a sentence a marked object can be mistaken for the
  // subject. Only expand the omitted plural subject with matching verbs.
  final expanded = reflexive.replaceAllMapped(
    RegExp(
      r"(^|[.!؟]\s+)(یک [^.!؟؛،\n]{1,100} را) نداشته و ندارند(?=[ ،.؛]|$)",
      multiLine: true,
    ),
    (m) => "${m[1]}آن‌ها ${m[2]} در گذشته نداشتند و اکنون هم ندارند",
  );

  // Keep the two sides of a comparison together. In older prose the verb
  // often falls between them, which can reverse the translated comparison.
  return expanded.replaceAllMapped(
    RegExp(
      r"(?<!\S)بلکه بیشتر به ([^.!؟؛،:\n]{1,80}) شباهت دارند تا به (?=\S)",
    ),
    (m) {
      final group = m[1]!.replaceAll(
        RegExp(r"(?<!\S)جمعیت دوستانه$"),
        "جمع دوستانه",
      );
      return "اما آن‌ها بیشتر شبیه $group هستند تا ";
    },
  );
}
