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
