import "dart:typed_data";

import "package:ciyue/services/whisper.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("closing before a queued Persian turn cancels model startup", () async {
    var attempts = 0;
    final session = SpeechSession(
      loadLexicon: () async {
        attempts++;
        throw StateError("Unexpected preload");
      },
    );
    final preparation = session.preparePersian("uninstalled");
    final pending = session.decodeSpeech(
      "uninstalled",
      Int16List(320),
      "fa",
      persianDir: "uninstalled",
    );
    final stopped = session.close();
    await expectLater(pending, throwsStateError);
    await preparation;
    await stopped;
    expect(attempts, 0);

    // A late microphone callback after disposal must not reopen either model.
    await session.preparePersian("uninstalled");
    expect(attempts, 0);
    await expectLater(
      session.decodeSpeech("uninstalled", Int16List(320), "en"),
      throwsStateError,
    );
    await session.close();
  });

  test("late lecture audio after shutdown cannot start an isolate", () async {
    final lecture = LectureDecoder("uninstalled", "fa", true);
    lecture.close();
    expect(await lecture.decode(Int16List(320)), isEmpty);
    lecture.close();
  });
}
