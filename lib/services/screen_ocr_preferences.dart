import "dart:async";
import "dart:convert";
import "dart:io";

import "package:path_provider/path_provider.dart";

/// Preferred writing system for splitting recognized screen text into words.
///
/// Mirrors `ScreenOcrSettings.Script` in
/// `android/app/src/main/kotlin/org/eu/mumulhl/ciyue/screenocr/ScreenOcrSettings.kt`.
/// `auto` uses the script detected in each recognized line.
enum ScreenOcrScript {
  auto("auto"),
  latin("latin"),
  cyrillic("cyrillic"),
  chinese("chinese"),
  japanese("japanese"),
  korean("korean"),
  persian("persian"),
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
const screenOcrModelFileName = "screen_ocr_model";
const screenOcrModelScriptsFileName = "screen_ocr_model_scripts";
const screenOcrModelNameFileName = "screen_ocr_model_name";
const screenOcrModelIdFileName = "screen_ocr_model_id";
const screenOcrModelsFileName = "screen_ocr_models";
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

  // Callers create separate instances (settings, store, uninstall), so the
  // read-modify-write of the active-model list must be serialized across
  // instances rather than per object.
  static Future<void> _mutationQueue = Future.value();

  static Future<T> _serialized<T>(Future<T> Function() action) async {
    final previous = _mutationQueue;
    final gate = Completer<void>();
    _mutationQueue = gate.future;
    await previous;
    try {
      return await action();
    } finally {
      gate.complete();
    }
  }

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

  /// All OCR models currently enabled for screen scanning.
  ///
  /// The native service reads the same JSON list from
  /// [screenOcrModelsFileName], so recognition can use models for different
  /// writing systems together instead of depending on the device language.
  Future<List<ScreenOcrModelSelection>> readActiveModels() async {
    final raw = await _read(screenOcrModelsFileName);
    if (raw != null) {
      final parsed = _parseModels(raw);
      if (parsed != null) return parsed;
    }
    final legacy = await _readLegacyActiveModel();
    return legacy == null ? const [] : [legacy];
  }

  List<ScreenOcrModelSelection>? _parseModels(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      final models = <ScreenOcrModelSelection>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final directory = item["directory"]?.toString().trim() ?? "";
        if (directory.isEmpty) continue;
        final scripts = item["scripts"] is List
            ? (item["scripts"] as List)
                  .map((value) => value.toString().trim())
                  .where((value) => value.isNotEmpty)
                  .toList(growable: false)
            : const <String>[];
        models.add(
          ScreenOcrModelSelection(
            id: item["id"]?.toString() ?? "",
            name: item["name"]?.toString() ?? "",
            directory: directory,
            scripts: scripts,
          ),
        );
      }
      return models;
    } catch (_) {
      return null;
    }
  }

  Future<ScreenOcrModelSelection?> _readLegacyActiveModel() async {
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

  Future<void> _writeActiveModels(List<ScreenOcrModelSelection> models) async {
    final payload = jsonEncode([
      for (final model in models)
        {
          "id": model.id,
          "name": model.name,
          "directory": model.directory,
          "scripts": model.scripts,
        },
    ]);
    await (await _file(screenOcrModelsFileName)).writeAsString(payload);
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

  /// Returns the last activated model, if any. Multi-model callers should use
  /// [readActiveModels] instead.
  Future<ScreenOcrModelSelection?> readActiveModel() async {
    final models = await readActiveModels();
    return models.isEmpty ? null : models.last;
  }

  /// Adds [model] to the enabled models, replacing an earlier entry for the
  /// same model without disabling the other writing systems.
  Future<void> writeActiveModel(ScreenOcrModelSelection model) {
    return _serialized(() async {
      final models = await readActiveModels();
      final next = [
        for (final existing in models)
          if (existing.directory != model.directory &&
              (model.id.isEmpty || existing.id != model.id))
            existing,
        model,
      ];
      await _writeActiveModels(next);
    });
  }

  Future<void> deactivateModel(String directory) =>
      clearActiveModelIfDirectory(directory);

  /// Removes the model when its files are deleted, so the scanner asks for
  /// another one instead of failing against a missing directory.
  Future<void> clearActiveModelIfDirectory(String directory) {
    return _serialized(() async {
      final models = await readActiveModels();
      final next = models
          .where((model) => model.directory != directory)
          .toList(growable: false);
      if (next.length == models.length) {
        // The legacy files may still be around when nothing matched the new
        // list; make sure a stale legacy entry cannot come back.
        final legacy = await _readLegacyActiveModel();
        if (legacy != null && legacy.directory != directory) return;
      }
      await _writeActiveModels(next);
    });
  }

  /// True when the native scanner asked for the OCR model store because no
  /// model was available. The flag is consumed so it only opens it once.
  Future<bool> takeOpenStoreRequest() async {
    final file = await _file(screenOcrOpenStoreFileName);
    try {
      await file.delete();
      return true;
    } on PathNotFoundException {
      return false;
    }
  }

  Future<String?> _read(String name) async {
    final file = await _file(name);
    if (!await file.exists()) return null;
    return (await file.readAsString()).trim();
  }
}
