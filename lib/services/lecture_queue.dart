import "dart:async";

import "package:ciyue/services/conversation.dart";

/// Native capture holds a slot until the corresponding future completes.
class LectureQueue {
  LectureQueue(this.from, {this.timeout = const Duration(seconds: 65)});
  final Duration timeout;
  final String from;
  bool _closed = false;
  int _revision = 0;
  bool _previewBusy = false;

  Future<void> _preview(
    int revision,
    String text,
    TranslateTurn translate,
    void Function(String) display,
  ) async {
    if (_previewBusy || text.isEmpty || revision != _revision || _closed) {
      return;
    }
    _previewBusy = true;
    try {
      final result = (await translate(
        text,
        from,
        from == "fa" ? "en" : "fa",
      ).timeout(timeout)).trim();
      if (!_closed && revision == _revision && result.isNotEmpty) {
        display(result);
      }
    } catch (_) {
      // A speculative request must never stop final captions.
    } finally {
      _previewBusy = false;
    }
  }

  Future<void> _recognition = Future.value();
  Future<void> _tail = Future.value();

  Future<void> get drained => _tail;

  void close() => _closed = true;

  Future<void> enqueue({
    required Future<String> Function() recognize,
    required TranslateTurn translate,
    bool interim = false,
    void Function(String)? displayPreview,
    required void Function(ConversationLine) publish,
    required void Function() failed,
  }) {
    final revision = ++_revision;
    String original = "";
    void fail() {
      if (_closed) return;
      close();
      failed();
    }

    // A timeout releases the caller, but only completion releases the decoder.
    var expired = false;
    final operation = _recognition.then((_) async {
      if (_closed || expired) return "";
      return (await recognize()).trim();
    });
    _recognition = operation.then<void>((_) {}, onError: (Object _) {});
    final ready = operation
        .timeout(timeout)
        .then<void>(
          (text) {
            original = text;
          },
          onError: (Object _) {
            expired = true;
            if (!interim) fail();
          },
        );
    if (interim) {
      return ready.then((_) {
        if (displayPreview != null) {
          unawaited(_preview(revision, original, translate, displayPreview));
        }
      });
    }
    return _tail = _tail.then((_) async {
      if (_closed) return;
      try {
        await ready;
        if (_closed || original.isEmpty) return;
        final output = (await translate(
          original,
          from,
          from == "fa" ? "en" : "fa",
        ).timeout(timeout)).trim();
        if (_closed) return;
        if (output.isEmpty) throw StateError("Empty caption");
        publish((language: from, original: original, translation: output));
      } catch (_) {
        fail();
      }
    });
  }
}
