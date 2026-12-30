import "dart:typed_data";

import "package:ciyue/services/nemotron.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("skip empty and silent windows", () {
    expect(nemotronInput(Int16List(0)), isNull);
    expect(nemotronInput(Int16List(16000)), isNull);
  });

  test("normalize signed PCM, preserve input, and flush streaming context", () {
    final pcm = Int16List.fromList([-32768, 0, 16384]);
    final input = nemotronInput(pcm)!;
    expect(input.length, 32003);
    expect(input.take(8000), everyElement(0));
    expect(input[8000], closeTo(-0.9, 0.00001));
    expect(input[8001], 0);
    expect(input[8002], closeTo(0.45, 0.00001));
    expect(input.skip(8003), everyElement(0));
    expect(pcm, [-32768, 0, 16384]);
  });
}
