import "dart:io";

import "package:ciyue/services/voice_engine.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("select the script without requiring a system Persian voice", () {
    expect(speechLanguage("سلام", "en-US"), "fa");
    expect(speechLanguage("word", null), "en");
    expect(speechLanguage("واژه word", "fa-IR"), "fa");
    expect(speechLanguage("exemple", "fr-FR"), "fr");
  });
  test("select the same profile across locale spellings", () {
    expect(voiceKey("fa-IR"), voiceKey("fa_IR-amir-medium"));
    expect(voiceKey("en-GB"), isNot(voiceKey("fa-IR")));
  });
  test("refuse altered voice archives before extraction", () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File("${dir.path}/broken")..writeAsStringSync("bad");
    expect(
      () => extractVoice(voices.keys.first, file.path, dir.path),
      throwsFormatException,
    );
    expect(dir.listSync(), hasLength(1));
  });
}
