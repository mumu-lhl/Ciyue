import "dart:io";

import "package:path_provider/path_provider.dart";

/// The writing system the on-screen recognizer should expect.
///
/// Mirrors `ScreenOcrSettings.Script` in
/// `android/app/src/main/kotlin/org/eu/mumulhl/ciyue/screenocr/ScreenOcrSettings.kt`.
enum ScreenOcrScript {
  auto("auto"),
  latin("latin"),
  cyrillic("cyrillic"),
  chinese("chinese"),
  japanese("japanese"),
  korean("korean"),
  devanagari("devanagari");

  const ScreenOcrScript(this.value);

  final String value;

  static ScreenOcrScript parse(String? value) => values.firstWhere(
    (script) => script.value == value,
    orElse: () => ScreenOcrScript.auto,
  );
}

/// File names shared with the native settings reader.
const screenOcrEnabledFileName = "screen_ocr_enabled";
const screenOcrScriptFileName = "screen_ocr_script";

/// The Android screen-OCR settings, stored where the service can read them
/// before a Flutter engine exists (for example after a reboot).
class ScreenOcrPreferences {
  ScreenOcrPreferences({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directory;

  Future<File> _file(String name) async {
    final directory = await _directory();
    return File("${directory.path}/$name");
  }

  Future<bool> readEnabled() async {
    final file = await _file(screenOcrEnabledFileName);
    if (!await file.exists()) return false;
    return (await file.readAsString()).trim().toLowerCase() == "true";
  }

  Future<void> writeEnabled(bool enabled) async {
    await (await _file(screenOcrEnabledFileName))
        .writeAsString(enabled ? "true" : "false");
  }

  Future<ScreenOcrScript> readScript() async {
    final file = await _file(screenOcrScriptFileName);
    if (!await file.exists()) return ScreenOcrScript.auto;
    return ScreenOcrScript.parse((await file.readAsString()).trim());
  }

  Future<void> writeScript(ScreenOcrScript script) async {
    await (await _file(screenOcrScriptFileName)).writeAsString(script.value);
  }
}
