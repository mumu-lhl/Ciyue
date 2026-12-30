import "dart:isolate";
import "dart:typed_data";

import "package:ciyue/services/whisper.dart";
import "package:flutter_test/flutter_test.dart";

Future<void> _worker(LectureWorkerArgs args) async {
  final reply = args.$1;
  if (args.$2 == "startup") throw StateError("no model");
  final input = ReceivePort();
  reply.send(input.sendPort);
  await for (final samples in input) {
    if (samples == null) {
      input.close();
    } else if ((samples as Int16List).first == 0) {
      throw StateError("bad frame");
    } else {
      reply.send("caption");
    }
  }
}

void main() {
  for (final mode in ["startup", "decode"]) {
    test("a failed $mode does not strand later captions", () async {
      final decoder = LectureDecoder(mode, "fa", true, worker: _worker);
      addTearDown(decoder.close);
      Future<String> frame(int n) => decoder
          .decode(Int16List.fromList([n]))
          .timeout(const Duration(seconds: 5));
      await expectLater(frame(0), throwsStateError);
      for (var i = 0; i < 3; i++) {
        if (mode == "startup") {
          await expectLater(frame(1), throwsStateError);
        } else {
          expect(await frame(1), "caption");
        }
      }
      decoder.close();
      expect(await frame(1), isEmpty);
    });
  }
}
