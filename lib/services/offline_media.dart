import "dart:typed_data";

/// Owns the decoder lifetimes of one import, including translation waits.
class MediaImportDecoders {
  final _closers = <void Function()>[];

  void register(void Function() close) => _closers.add(close);

  void close() {
    while (_closers.isNotEmpty) {
      _closers.removeLast()();
    }
  }
}

// Channel payloads may begin at an odd byte offset.
Int16List mediaSamples(Uint8List data) =>
    Uint8List.fromList(data).buffer.asInt16List();

/// Prefer sustained pauses over isolated quiet frames. Keep time in samples to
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
      var minimum = 1 << 30;
      final limit = start + maximum;
      final lookAhead = pcm.length - limit >= 640 ? 640 : 0;
      int? newer, newest;
      for (var i = limit + lookAhead; i >= start + 32000 * 9 - 640; i -= 640) {
        var energy = 0;
        for (var j = i - 640; j < i; j += 2) {
          energy += samples.getInt16(j, Endian.little).abs();
        }
        // If the file ends mid-frame, reuse the last complete frame as context.
        if (i == limit && lookAhead == 0) newer = energy;
        // Score the middle frame twice, so short gaps still count.
        if (newer != null && newest != null) {
          final score = energy + 2 * newer + newest;
          if (score < minimum) {
            minimum = score;
            end = i + 640;
          }
        }
        newest = newer;
        newer = energy;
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

typedef MediaLine = ({String text, int start, int end});

/// Keep one translation session per small group, preserving the original cue
/// positions even if the engine rejects a group or returns a malformed list.
Future<void> translateMediaGroup(
  List<MediaLine> lines,
  Future<List<String>> Function(List<String>) translate,
  bool Function() active,
  void Function(MediaLine, String) emit,
) async {
  if (lines.isEmpty || !active()) return;
  if (lines.length > 1) {
    List<String>? outputs;
    try {
      outputs = await translate([for (final line in lines) line.text]);
    } catch (_) {
      // Retry separately to isolate an unsupported sentence.
    }
    if (!active()) return;
    if (outputs != null &&
        outputs.length == lines.length &&
        outputs.every((s) => s.trim().isNotEmpty)) {
      for (var i = 0; i < lines.length; i++) {
        emit(lines[i], outputs[i].trim());
      }
      return;
    }
  }
  for (final line in lines) {
    if (!active()) return;
    var output = "";
    try {
      output = (await translate([line.text])).single.trim();
    } catch (_) {
      // Keep the transcript and its timing if translation is unavailable.
    }
    if (!active()) return;
    emit(line, output);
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
