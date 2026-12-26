import "package:ciyue/services/android_speech.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("discover SherpaTTS once without accepting lookalike package names", () {
    final engines = engineNames([
      null,
      "",
      sherpaPackage,
      sherpaPackage,
      "com.example.tts",
    ]);
    expect(engines, [sherpaPackage, "com.example.tts"]);
    expect(engineLabel(sherpaPackage), "SherpaTTS");
    expect(engineLabel("com.example.tts"), "Example Tts");
    expect(selectedEngine(engines, sherpaPackage), sherpaPackage);
    expect(selectedEngine(engines, "missing"), isNull);
    expect(selectedEngine([], sherpaPackage), isNull);
  });
}
