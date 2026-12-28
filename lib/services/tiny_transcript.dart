import "dart:convert";

class TinyTranscript {
  final String language;
  final String text;
  final int startMs, endMs;
  const TinyTranscript(this.language, this.text, this.startMs, this.endMs);

  factory TinyTranscript.parse(String wire, String requested, int durationMs) {
    final lines = wire.split("\n");
    final lang = lines.first;
    if (wire.isEmpty && requested == "auto") {
      return const TinyTranscript("", "", 0, 0);
    }
    if (!{"fa", "en"}.contains(lang) ||
        (requested != "auto" && lang != requested)) {
      throw const FormatException("Unexpected recognition language");
    }
    final words = <String>[];
    int? first;
    var last = 0;
    for (final line in lines.skip(1)) {
      for (final word in jsonDecode(line) as List) {
        final text = (word["text"] as String).trim();
        if (text.isEmpty) continue;
        words.add(text);
        first ??= ((word["start"] as num) * 1000).round();
        last = ((word["end"] as num) * 1000).round();
      }
    }
    final valid =
        first != null && first >= 0 && last > first && last <= durationMs;
    return TinyTranscript(
      lang,
      words.join(" "),
      valid ? first : 0,
      valid ? last : durationMs,
    );
  }
}
