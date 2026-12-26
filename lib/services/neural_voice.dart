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

Future<Uint8List?> neuralAudio(String text, String? tag) async {
  if (text.trim().isEmpty || text.length > 1000) return null;
  try {
    final name = prefs.getString(voiceKey(tag));
    if (name == null) return null;
    final dir = await voiceDirectory(name);
    if (!await File(p.join(dir.path, "voice.onnx")).exists()) return null;
    final speed = prefs.getDouble(speedKey(tag)) ?? 1.0;
    return await Isolate.run(() => synthesize(dir.path, text, speed));
  } catch (_) {
    return null;
  }
}
