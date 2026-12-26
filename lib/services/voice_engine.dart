import "dart:io";
import "dart:typed_data";

import "package:archive/archive.dart";
import "package:crypto/crypto.dart";
import "package:path/path.dart" as p;
import "package:sherpa_onnx/sherpa_onnx.dart" as sherpa;

const voices = {
  "fa_IR-amir-medium":
      "b79dbf0b6b9629a36fd541bfda83817ec12e2697557d87b918638445971eac46",
  "fa_IR-ganji-medium":
      "2ae4658c3a69ef4f92e09d0014f4af31ca6c95e9ae417de3c34544b5e3a98120",
  "en_US-amy-low":
      "93070ac9fadf512e56c46bdd0c5d2ce96b424fdc4e683d560167410bd2c4df7d",
  "en_GB-alan-low":
      "6a3d39a4e9698184a90e16f251d01b79236a302d50d0955bcf461705a836f1d2",
};

String voiceLanguage(String? tag) =>
    (tag ?? "").split(RegExp("[-_]")).first.toLowerCase();
String speechLanguage(String text, String? tag) {
  final selected = voiceLanguage(tag);
  if (selected.isNotEmpty && selected != "fa" && selected != "en") {
    return selected;
  }
  final persian = RegExp(r"[\u0621-\u064a\u067e\u0686\u0698\u06a9\u06af\u06cc]")
      .hasMatch(text);
  final latin = RegExp("[a-zA-Z]").hasMatch(text);
  if (persian && !latin) return "fa";
  if (latin && !persian) return "en";
  return selected;
}

String voiceKey(String? tag) => "neuralVoice_${voiceLanguage(tag)}";
String speedKey(String? tag) => "neuralSpeed_${voiceLanguage(tag)}";

void extractVoice(String name, String file, String target) {
  final bytes = File(file).readAsBytesSync();
  if (sha256.convert(bytes).toString() != voices[name]) {
    throw const FormatException("Checksum");
  }
  final tar = BZip2Decoder().decodeBytes(
    bytes,
    maxOutputSize: 150 * 1024 * 1024,
  );
  final root = "vits-piper-$name-int8/";
  for (final entry in TarDecoder().decodeBytes(tar)) {
    if (!entry.isFile || entry.isSymbolicLink || !entry.name.startsWith(root)) {
      continue;
    }
    final relative = entry.name.substring(root.length);
    final dest = p.normalize(p.join(target, relative));
    if (!p.isWithin(target, dest)) throw const FormatException("Invalid path");
    File(dest)
      ..createSync(recursive: true)
      ..writeAsBytesSync(entry.content);
  }
  final models = Directory(target)
      .listSync()
      .whereType<File>()
      .where((e) => e.path.endsWith(".onnx"));
  if (models.length != 1 ||
      !File(p.join(target, "tokens.txt")).existsSync() ||
      !Directory(p.join(target, "espeak-ng-data")).existsSync()) {
    throw const FormatException("Invalid voice");
  }
  models.single.renameSync(p.join(target, "voice.onnx"));
}

Uint8List synthesize(String path, String text, double speed) {
  sherpa.initBindings();
  final engine = sherpa.OfflineTts(
    sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        debug: false,
        vits: sherpa.OfflineTtsVitsModelConfig(
          model: p.join(path, "voice.onnx"),
          tokens: p.join(path, "tokens.txt"),
          dataDir: p.join(path, "espeak-ng-data"),
        ),
      ),
    ),
  );
  try {
    final audio = engine.generate(text: text, speed: speed);
    final tmp = Directory(path).createTempSync("speech-");
    try {
      final file = File(p.join(tmp.path, "output.wav"));
      if (audio.samples.isEmpty ||
          !sherpa.writeWave(
            filename: file.path,
            samples: audio.samples,
            sampleRate: audio.sampleRate,
          )) {
        throw StateError("Audio");
      }
      return file.readAsBytesSync();
    } finally {
      tmp.deleteSync(recursive: true);
    }
  } finally {
    engine.free();
  }
}
