import "dart:io";

import "package:ciyue/services/lecture_model.dart";
import "package:test/test.dart";

void main() {
  test("rejects a corrupt model before unpacking it", () async {
    final dir = await Directory.systemTemp.createTemp("lecture-");
    addTearDown(() => dir.delete(recursive: true));
    await File("${dir.path}/download").writeAsString("bad download");
    for (final model in LectureModel.values) {
      await expectLater(model.unpack(dir.path), throwsFormatException);
      expect(model.installed(dir.path), isFalse);
    }
  });
}
