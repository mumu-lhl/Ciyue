import "dart:io";

import "package:archive/archive.dart";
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

  test("rejects a valid ZIP with the wrong digest before extraction", () async {
    final dir = await Directory.systemTemp.createTemp("lecture-");
    addTearDown(() => dir.delete(recursive: true));
    final download = File("${dir.path}/download");
    for (final model in LectureModel.values) {
      final archive = Archive()
        ..addFile(ArchiveFile.string("${model.folder}/am/final.mdl", "fake"));
      await download.writeAsBytes(ZipEncoder().encode(archive));
      await expectLater(model.unpack(dir.path), throwsFormatException);
      expect(dir.listSync().map((entry) => entry.path), [download.path]);
    }
  });
}
