/// Process only Persian ASR output. Keep the recognizer's punctuation, and
/// leave ordinary counts alone: "یک" can also be an indefinite article.
String formatPersianRecognition(String text) {
  final normalized = text
      .replaceAll("ي", "ی")
      .replaceAll("ك", "ک")
      .replaceAllMapped(_plural, (m) => "${m[1]}‌${m[2]}")
      .replaceAllMapped(_percent, (m) => "${m[1]} درصد");
  return normalized.replaceAllMapped(_year, (m) {
    final parts = m[2]!.split(" و ");
    var value = parts.first == "دو هزار" ? 2000 : 1000;
    var limit = 1000;
    for (final part in parts.skip(1)) {
      final number = _numbers[part];
      if (number == null || number >= limit) return m[0]!;
      value += number;
      limit = number >= 100
          ? 100
          : number >= 20
          ? 10
          : 0;
    }
    return "${m[1]} ${String.fromCharCodes(value.toString().codeUnits.map((c) => c + 0x6f0 - 48))}";
  });
}

final _plural = RegExp(r"([آ-ی]{2,}) (ها|های|هایی)(?=\s|[،.؛!؟:]|$)");
final _percent = RegExp(
  r"(?<!\S)(صد|پنجاه|ده|بیست|سی|چهل|شصت|هفتاد|هشتاد|نود) در صد(?=\s|[،.؛!؟:]|$)",
);
const _numbers = {
  "یک": 1,
  "دو": 2,
  "سه": 3,
  "چهار": 4,
  "پنج": 5,
  "شش": 6,
  "هفت": 7,
  "هشت": 8,
  "نه": 9,
  "ده": 10,
  "یازده": 11,
  "دوازده": 12,
  "سیزده": 13,
  "چهارده": 14,
  "پانزده": 15,
  "شانزده": 16,
  "هفده": 17,
  "هجده": 18,
  "نوزده": 19,
  "بیست": 20,
  "سی": 30,
  "چهل": 40,
  "پنجاه": 50,
  "شصت": 60,
  "هفتاد": 70,
  "هشتاد": 80,
  "نود": 90,
  "صد": 100,
  "یکصد": 100,
  "دویست": 200,
  "سیصد": 300,
  "چهارصد": 400,
  "پانصد": 500,
  "ششصد": 600,
  "هفتصد": 700,
  "هشتصد": 800,
  "نهصد": 900,
};
final _year = RegExp(
  "(?<![آ-ی‌])(سال|دهه) ((?:دو )?هزار(?: و (?:${_numbers.keys.join("|")})){1,3})"
  r"(?![آ-ی‌]| (?:هزار|میلیون|میلیارد))",
);

/// Only accept a missing-letter repair if the second acoustic pass agrees
/// on the context and the replacement itself is in the offline lexicon.
class PersianLexicon {
  PersianLexicon(this.words);
  final Set<String> words;
  static final _word = RegExp(r"[آ-ی‌]+");

  String refine(String text, String Function() retry) {
    final tokens = _word.allMatches(text).toList();
    final candidates = <int>[];
    for (var i = 0; i < tokens.length; i++) {
      final word = tokens[i][0]!;
      if (word.length < 5 ||
          word.length > 16 ||
          word.contains("‌") ||
          words.contains(word)) {
        continue;
      }
      if (const ["ها", "های", "شان", "مان", "ترین", "تر", "ی"].any(
        (s) =>
            word.endsWith(s) &&
            words.contains(word.substring(0, word.length - s.length)),
      )) {
        continue;
      }
      candidates.add(i);
    }
    if (candidates.isEmpty || tokens.length < 3) return text;
    final alternate = retry();
    final other = _word.allMatches(alternate).toList();
    final extra = other.length - tokens.length;
    if (extra < 0 || extra > 1) return text;
    // A split changes all subsequent offsets. Require the remainder to
    // match exactly, and never discard intervening numbers or punctuation.
    for (final i in candidates) {
      if (extra == 1 &&
          alternate.substring(other[i].end, other[i + 1].start) != " ") {
        continue;
      }
      if (i > 0 && tokens[i - 1][0] != other[i - 1][0]) {
        continue;
      }
      if (i + 1 < tokens.length &&
          tokens[i + 1][0] != other[i + 1 + extra][0]) {
        continue;
      }
      if (extra == 1 &&
          tokens.indexed.any(
            (item) =>
                item.$1 != i &&
                item.$2[0] != other[item.$1 + (item.$1 > i ? 1 : 0)][0],
          )) {
        continue;
      }
      final replacement = other
          .skip(i)
          .take(extra + 1)
          .map((m) => m[0]!)
          .toList();
      if (!replacement.every(words.contains)) {
        continue;
      }
      final original = tokens[i][0]!;
      final joined = replacement.join();
      if (joined.length <= original.length ||
          joined.length > original.length + 2 ||
          original[0] != joined[0] ||
          original[original.length - 1] != joined[joined.length - 1]) {
        continue;
      }
      var cursor = 0;
      for (final letter in joined.codeUnits) {
        if (cursor < original.length && letter == original.codeUnitAt(cursor)) {
          cursor++;
        }
      }
      if (cursor == original.length) {
        return text.replaceRange(
          tokens[i].start,
          tokens[i].end,
          replacement.join(" "),
        );
      }
    }
    return text;
  }
}
