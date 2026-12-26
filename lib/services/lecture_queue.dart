import "package:ciyue/services/conversation.dart";

/// Native capture holds a slot until the corresponding future completes.
class LectureQueue {
  LectureQueue(this.from);
  final String from;
  bool _closed = false;
  Future<void> _tail = Future.value();

  void close() => _closed = true;

  Future<void> enqueue({
    required Future<String> Function() recognize,
    required TranslateTurn translate,
    required void Function(ConversationLine) publish,
    required void Function() failed,
  }) {
    return _tail = _tail.then((_) async {
      if (_closed) return;
      try {
        final original = (await recognize()).trim();
        if (_closed || original.isEmpty) return;
        final output = (await translate(
          original,
          from,
          from == "fa" ? "en" : "fa",
        ).timeout(const Duration(seconds: 65))).trim();
        if (_closed) return;
        if (output.isEmpty) throw StateError("Empty caption");
        publish((language: from, original: original, translation: output));
      } catch (_) {
        if (!_closed) {
          close();
          failed();
        }
      }
    });
  }
}
