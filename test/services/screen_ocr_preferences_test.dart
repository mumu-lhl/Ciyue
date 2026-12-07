import "dart:io";

import "package:ciyue/services/screen_ocr_preferences.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory directory;

  ScreenOcrPreferences store() =>
      ScreenOcrPreferences(directory: () async => directory);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp("ciyue-screen-ocr-");
    addTearDown(() => directory.delete(recursive: true));
  });

  test("is disabled by default", () async {
    expect(await store().readEnabled(), isFalse);
  });

  test("remembers whether the feature is enabled", () async {
    await store().writeEnabled(true);
    expect(await store().readEnabled(), isTrue);

    await store().writeEnabled(false);
    expect(await store().readEnabled(), isFalse);
  });

  test("defaults to automatic script selection", () async {
    expect(await store().readScript(), ScreenOcrScript.auto);
  });

  test("remembers the selected script", () async {
    await store().writeScript(ScreenOcrScript.japanese);
    expect(await store().readScript(), ScreenOcrScript.japanese);
  });

  test("falls back to automatic for an unknown script", () async {
    await File("${directory.path}/$screenOcrScriptFileName")
        .writeAsString("klingon");

    expect(await store().readScript(), ScreenOcrScript.auto);
  });

  test("parses every value the settings page can write", () {
    for (final script in ScreenOcrScript.values) {
      expect(ScreenOcrScript.parse(script.value), script);
    }
    expect(ScreenOcrScript.parse(null), ScreenOcrScript.auto);
    expect(ScreenOcrScript.parse(""), ScreenOcrScript.auto);
  });
}
