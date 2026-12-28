abstract final class ConversationPair {
  static const persian = "fa";
  static const english = "en";
  static const names = {persian: "Persian", english: "English"};
  static const locales = {persian: "fa-IR", english: "en-US"};
  static const targets = {persian: english, english: persian};

  static String target(String source) => targets[source]!;
  static String locale(String source) => locales[source]!;
}

typedef TranslateTurn = Future<String> Function(
  String text,
  String from,
  String to,
);

class Conversation {
  Conversation({required this.offline, required this.online});
  final TranslateTurn offline, online;
  int _revision = 0;
  bool busy = false;

  void cancel() {
    _revision++;
    busy = false;
  }

  // A cancelled recognition or translation may still complete after a new turn.
  Future<String?> turn({
    required String from,
    String Function()? detectedLanguage,
    required bool local,
    required Future<String> Function() input,
    required void Function(String) onInput,
    required void Function(String) onOutput,
    required Future<void> Function(String text, String language) speak,
    required String inputError,
    required String translationError,
    required String voiceError,
  }) async {
    if (busy) return null;
    busy = true;
    final id = ++_revision;

    var error = inputError;
    try {
      final text = (await input()).trim();
      if (id != _revision) return null;
      if (text.isEmpty) return error;
      final source = detectedLanguage?.call() ?? from;
      final to = ConversationPair.targets[source];
      if (to == null) return error;
      onInput(text);
      error = translationError;
      final output = (await (local ? offline : online)(
        text,
        source,
        to,
      ).timeout(const Duration(seconds: 65))).trim();
      if (id != _revision) return null;
      if (output.isEmpty) return error;
      onOutput(output);
      error = voiceError;
      await speak(output, to);
      return null;
    } catch (_) {
      return id == _revision ? error : null;
    } finally {
      if (id == _revision) busy = false;
    }
  }
}

final _wordCharacter = RegExp(r"[\p{L}\p{N}]", unicode: true);

String lookupToken(String token) {
  final matches = _wordCharacter.allMatches(token).iterator;
  if (!matches.moveNext()) return "";
  final start = matches.current.start;
  var end = matches.current.end;
  while (matches.moveNext()) {
    end = matches.current.end;
  }
  return token.substring(start, end);
}

class SpeechSupport {
  const SpeechSupport(this.sdk, this.recognition);
  final int sdk;
  final bool recognition;
  bool get legacy => sdk > 0 && sdk < 31;
  bool get localMic => sdk >= 31 && recognition;
  bool get packs => sdk >= 33 && localMic;
  bool canListen({required bool local}) => !local || localMic;
}

Future<void> alternateTurns(
  String first,
  Future<bool> Function(String) turn,
) async {
  var language = first;
  while (await turn(language)) {
    language = ConversationPair.target(language);
  }
}

typedef ConversationLine = ({
  String language,
  String original,
  String translation,
});

class ConversationHistory {
  ConversationHistory({Duration Function()? elapsed}) {
    final clock = Stopwatch()..start();
    _elapsed = elapsed ?? () => clock.elapsed;
  }
  late final Duration Function() _elapsed;
  final _times = <int>[];
  final _lines = <ConversationLine>[];
  List<ConversationLine> get lines => List.unmodifiable(_lines);
  bool get isEmpty => _lines.isEmpty;
  void add(ConversationLine line) {
    if (_lines.length == 50) {
      _lines.removeAt(0);
      _times.removeAt(0);
    }
    final ms = _elapsed().inMilliseconds;
    _times.add(
      _times.isEmpty ? ms : ms.clamp(_times.last + 1, 0x7fffffffffffffff),
    );
    _lines.add(line);
  }

  void clear() {
    _lines.clear();
    _times.clear();
  }

  List<ConversationLine> search(String query) {
    String normalize(String text) => text
        .toLowerCase()
        .replaceAll("ي", "ی")
        .replaceAll("ك", "ک")
        .replaceAll(RegExp(r"[\s\u200c]+"), " ")
        .trim();
    final key = normalize(query);
    return _lines.reversed
        .where(
          (line) =>
              key.isEmpty ||
              normalize(line.original).contains(key) ||
              normalize(line.translation).contains(key),
        )
        .toList();
  }

  String transcript() => _lines.indexed
      .map((entry) {
        final (index, line) = entry;
        final target = ConversationPair.target(line.language);
        final pair = "${line.language} → $target".toUpperCase();
        return "${index + 1}. $pair\n${line.original}\n${line.translation}";
      })
      .join("\n\n");

  String subtitles() {
    String stamp(int ms) {
      String two(int value) => value.toString().padLeft(2, "0");
      return "${two(ms ~/ 3600000)}:${two(ms ~/ 60000 % 60)}:${two(ms ~/ 1000 % 60)},${(ms % 1000).toString().padLeft(3, "0")}";
    }

    String clean(String text) => text
        .replaceAll(RegExp(r"\s+"), " ")
        .trim()
        .replaceAll("-->", "→")
        .replaceAll("<", "&lt;")
        .replaceAll(">", "&gt;");
    final out = StringBuffer();
    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      final start = _times[i] - _times.first;
      final reading = (line.translation.runes.length * 70).clamp(2000, 8000);
      final next = i + 1 < _times.length
          ? _times[i + 1] - _times.first
          : start + reading;
      final end = next < start + reading ? next : start + reading;
      out
        ..writeln(i + 1)
        ..writeln("${stamp(start)} --> ${stamp(end)}")
        ..writeln(clean(line.original))
        ..writeln(clean(line.translation))
        ..writeln();
    }
    return out.toString();
  }
}
