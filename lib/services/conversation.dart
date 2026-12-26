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
      if (source != "fa" && source != "en") return error;
      final to = source == "fa" ? "en" : "fa";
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

String lookupToken(String token) => token.replaceAll(
  RegExp(r"^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$", unicode: true),
  "",
);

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
    language = language == "en" ? "fa" : "en";
  }
}

typedef ConversationLine = ({
  String language,
  String original,
  String translation,
});

class ConversationHistory {
  final _lines = <ConversationLine>[];
  List<ConversationLine> get lines => List.unmodifiable(_lines);
  bool get isEmpty => _lines.isEmpty;
  void add(ConversationLine line) {
    if (_lines.length == 50) _lines.removeAt(0);
    _lines.add(line);
  }

  void clear() => _lines.clear();
}
