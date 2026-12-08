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

  /// Mirrors the native automatic choice: the device language decides which
  /// writing system the scanner expects until the user picks one.
  static ScreenOcrScript resolveAuto(String language) {
    return switch (language) {
      "zh" => ScreenOcrScript.chinese,
      "ja" => ScreenOcrScript.japanese,
      "ko" => ScreenOcrScript.korean,
      "hi" || "mr" || "ne" => ScreenOcrScript.devanagari,
      _ when _cyrillicLanguages.contains(language) => ScreenOcrScript.cyrillic,
      _ => ScreenOcrScript.latin,
    };
  }

  static const _cyrillicLanguages = {
    "ru",
    "uk",
    "be",
    "bg",
    "sr",
    "mk",
    "kk",
    "ky",
    "tg",
    "mn",
    "ba",
    "ce",
    "cv",
    "os",
    "tt",
    "udm",
    "sah",
  };
}

/// File names shared with the native settings reader.
const screenOcrEnabledFileName = "screen_ocr_enabled";
const screenOcrScriptFileName = "screen_ocr_script";
const screenOcrModelFileName = "screen_ocr_model";
const screenOcrModelScriptsFileName = "screen_ocr_model_scripts";
const screenOcrModelNameFileName = "screen_ocr_model_name";
const screenOcrModelIdFileName = "screen_ocr_model_id";
const screenOcrOpenStoreFileName = "screen_ocr_open_store";

/// An OCR model the user installed from the Resource Store.
class ScreenOcrModelSelection {
  const ScreenOcrModelSelection({
    required this.id,
    required this.name,
    required this.directory,
    required this.scripts,
  });

  /// Resource Store storage key, used to mark the active card.
  final String id;
  final String name;

  /// Absolute directory holding `det.onnx`, `rec.onnx`, and `keys.txt`.
  final String directory;

  /// Values of [ScreenOcrScript] this model can recognize.
  final List<String> scripts;
}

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

  Future<ScreenOcrModelSelection?> readActiveModel() async {
    final directory = await _read(screenOcrModelFileName);
    if (directory == null || directory.isEmpty) return null;
    final scripts = (await _read(screenOcrModelScriptsFileName) ?? "")
        .split(",")
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    return ScreenOcrModelSelection(
      id: await _read(screenOcrModelIdFileName) ?? "",
      name: await _read(screenOcrModelNameFileName) ?? "",
      directory: directory,
      scripts: scripts,
    );
  }

  Future<void> writeActiveModel(ScreenOcrModelSelection model) async {
    await (await _file(screenOcrModelFileName)).writeAsString(model.directory);
    await (await _file(screenOcrModelScriptsFileName))
        .writeAsString(model.scripts.join(","));
    await (await _file(screenOcrModelNameFileName)).writeAsString(model.name);
    await (await _file(screenOcrModelIdFileName)).writeAsString(model.id);
  }

  /// Clears the selection when its files are removed, so the scanner asks for
  /// another model instead of failing against a missing directory.
  Future<void> clearActiveModelIfDirectory(String directory) async {
    final active = await readActiveModel();
    if (active == null || active.directory != directory) return;
    for (final name in [
      screenOcrModelFileName,
      screenOcrModelScriptsFileName,
      screenOcrModelNameFileName,
      screenOcrModelIdFileName,
    ]) {
      final file = await _file(name);
      if (await file.exists()) await file.delete();
    }
  }

  /// True when the native scanner asked for the OCR model store because no
  /// model was available. The flag is consumed so it only opens it once.
  Future<bool> takeOpenStoreRequest() async {
    final file = await _file(screenOcrOpenStoreFileName);
    if (!await file.exists()) return false;
    await file.delete();
    return true;
  }

  Future<String?> _read(String name) async {
    final file = await _file(name);
    if (!await file.exists()) return null;
    return (await file.readAsString()).trim();
  }
}
