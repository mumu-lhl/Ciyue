class LectureSubtitles {
  final _cues = <({int start, int end, String text})>[];
  bool get isEmpty => _cues.isEmpty;
  void clear() => _cues.clear();

  void add(int start, int end, String translation) {
    final text = translation.replaceAll(RegExp(r"[\r\n]+"), " ").trim();
    if (text.isEmpty ||
        start < 0 ||
        end <= start ||
        (_cues.isNotEmpty && start < _cues.last.end)) {
      return;
    }
    _cues.add((start: start, end: end, text: text));
  }

  String render({required bool vtt}) {
    String pad(int n) => n.toString().padLeft(2, "0");
    String stamp(int ms) {
      final t = Duration(milliseconds: ms);
      return "${pad(t.inHours)}:${pad(t.inMinutes % 60)}:${pad(t.inSeconds % 60)}${vtt ? "." : ","}${(ms % 1000).toString().padLeft(3, "0")}";
    }

    final out = StringBuffer(vtt ? "WEBVTT\n\n" : "");
    for (final (i, c) in _cues.indexed) {
      if (!vtt) out.writeln(i + 1);
      out.writeln("${stamp(c.start)} --> ${stamp(c.end)}");
      out.writeln(
        (vtt ? c.text.replaceAll("&", "&amp;") : c.text)
            .replaceAll("<", "&lt;")
            .replaceAll(">", "&gt;"),
      );
      out.writeln();
    }
    return out.toString();
  }
}
