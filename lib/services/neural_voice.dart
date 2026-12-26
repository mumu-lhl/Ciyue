import "dart:collection";
import "dart:io";
import "dart:isolate";
import "dart:typed_data";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/http_client.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

import "package:ciyue/services/voice_engine.dart";
export "package:ciyue/services/voice_engine.dart";

Future<Directory> voiceDirectory(String name) async {
  if (!voices.containsKey(name)) throw ArgumentError.value(name);
  return Directory(
    p.join((await getApplicationSupportDirectory()).path, "voices", name),
  );
}

Future<void> installVoice(String name) async {
  final dir = await voiceDirectory(name);
  if (!await dir.exists()) {
    await dir.parent.create(recursive: true);
    final staging = await dir.parent.createTemp("install-");
    try {
      final archive = p.join(staging.path, "download.tar.bz2");
      await AppHttp.dio.download(
        "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-$name-int8.tar.bz2",
        archive,
      );
      await Isolate.run(() => extractVoice(name, archive, staging.path));
      await File(archive).delete();
      await staging.rename(dir.path);
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }
  await prefs.setString(voiceKey(name), name);
}

// Keep spoken text and samples in memory only. Bound both short lookups
// and long utterances and never mix different voices or speeds.
final _samples = LinkedHashMap<(String, double, String), Uint8List>();
int _bytes = 0;
Future<void> _pending = Future<void>.value();

Future<void> forgetVoice(String name, {bool delete = false}) async {
  final directory = await voiceDirectory(name);
  if (prefs.getString(voiceKey(name)) == name) {
    await prefs.remove(voiceKey(name));
  }
  await _pending;
  _samples.removeWhere((key, value) {
    if (key.$1 != name) return false;
    _bytes -= value.length;
    return true;
  });
  if (delete && await directory.exists()) {
    await directory.delete(recursive: true);
  }
}

Future<Uint8List?> neuralAudio(String text, String? tag) async {
  if (text.trim().isEmpty || text.length > 1000) return null;
  try {
    final language = speechLanguage(text, tag);
    if (language != "fa" && language != "en") return null;
    final name = prefs.getString(voiceKey(language));
    if (name == null || !voices.containsKey(name)) return null;
    final speed = prefs.getDouble(speedKey(language)) ?? 1.0;
    final key = (name, speed, text);
    final task = _pending.then<Uint8List?>((_) async {
      if (prefs.getString(voiceKey(language)) != name) return null;
      final hit = _samples.remove(key);
      if (hit != null) {
        _samples[key] = hit;
        return hit;
      }
      final dir = await voiceDirectory(name);
      if (!await File(p.join(dir.path, "voice.onnx")).exists()) return null;
      final data = await Isolate.run(() => synthesize(dir.path, text, speed));
      if (prefs.getString(voiceKey(language)) != name) return null;
      _samples[key] = data;
      _bytes += data.length;
      while (_samples.length > 32 || _bytes > 8 * 1024 * 1024) {
        _bytes -= _samples.remove(_samples.keys.first)!.length;
      }
      return data;
    });
    _pending = task.then<void>((_) {}, onError: (Object _) {});
    return await task;
  } catch (_) {
    return null;
  }
}
