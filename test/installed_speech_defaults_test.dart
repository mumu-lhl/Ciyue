import "dart:io";

import "package:ciyue/services/whisper.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("prefer installed Small and Shenava, respect manual choices", () {
    final root = Directory.systemTemp.createTempSync("speech-defaults");
    addTearDown(() => root.deleteSync(recursive: true));
    expect(installedSpeechDefaults(root.path), (whisper: null, persian: false));
    for (final model in SpeechModel.values) {
      for (final file in model.files) {
        File("${root.path}/${model.model}/$file").createSync(recursive: true);
      }
    }
    expect(installedSpeechDefaults(root.path), (
      whisper: SpeechModel.small,
      persian: true,
    ));
    expect(
      installedSpeechDefaults(root.path, whisperChoice: "tiny").whisper,
      SpeechModel.tiny,
    );
    expect(
      installedSpeechDefaults(
        root.path,
        whisperChoice: "system",
        useShenava: false,
      ),
      (whisper: null, persian: false),
    );
    File("${root.path}/${SpeechModel.small.model}/tokens.txt").deleteSync();
    expect(installedSpeechDefaults(root.path), (whisper: null, persian: true));
  });
}
