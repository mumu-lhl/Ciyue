import "dart:async";
import "dart:typed_data";

import "package:ciyue/services/speech_policy.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("automatic respects available memory and CPU", () {
    const low = SpeechBudget(8, 900);
    const mid = SpeechBudget(4, 2400);
    const high = SpeechBudget(8, 4000);
    expect(low.resolve(SpeechProfile.automatic), SpeechProfile.fast);
    expect(mid.resolve(SpeechProfile.automatic), SpeechProfile.balanced);
    expect(high.resolve(SpeechProfile.automatic), SpeechProfile.accurate);
    expect(high.parallel(SpeechProfile.manual, large: false), false);
    expect(high.parallel(SpeechProfile.fast, large: true), false);
    expect(high.parallel(SpeechProfile.fast, large: false), true);
  });
  test("silence gate handles unaligned PCM and abrupt clicks", () {
    final pcm = Uint8List.sublistView(Uint8List(641), 1);
    expect(hasSpeechSignal(pcm), false);
    pcm[1] = 100;
    expect(hasSpeechSignal(pcm), false);
    for (var i = 0; i < 320; i++) {
      ByteData.sublistView(pcm).setInt16(i * 2, -48, Endian.little);
    }
    expect(hasSpeechSignal(pcm), true);
  });
  test("workers overlap but retain order and an odd final window", () async {
    final ready = Completer<void>();
    final values = <String>[];
    await decodeInOrder<int>(
      [1, 2, 3],
      (i) async {
        await ready.future;
        return "$i";
      },
      (i) async {
        ready.complete();
        return "$i";
      },
      () => true,
      (i, s) async {
        values.add(s);
      },
    );
    expect(values.join(), "123");
  });
  test(
    "failed second lane retries once on primary, then stays serial",
    () async {
      var failures = 0;
      final values = <String>[];
      await decodeInOrder<int>(
        [1, 2, 3, 4],
        (i) async => "$i",
        (i) async {
          failures++;
          throw StateError("unavailable");
        },
        () => true,
        (i, s) async {
          values.add(s);
        },
      );
      expect(failures, 1);
      expect(values.join(), "1234");
    },
  );
  test("cancel between results discards stale work", () async {
    final values = <String>[];
    await decodeInOrder<int>(
      [1, 2, 3],
      (i) async => "$i",
      (i) async => "$i",
      () => values.isEmpty,
      (i, s) async {
        values.add(s);
      },
    );
    expect(values.join(), "1");
  });
}
