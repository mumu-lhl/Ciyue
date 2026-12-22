import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/services/linux_tts.dart";

// Only consider explicit local drive paths. Empty or relative PATH entries
// must never cause us to run an executable from a dictionary directory.
String? findWindowsEspeak(
  Map<String, String> env,
  bool Function(String) exists,
) {
  final dirs = [
    for (final name in ["ProgramFiles", "ProgramFiles(x86)", "ProgramW6432"])
      if (env[name]?.isNotEmpty == true) "${env[name]}\\eSpeak NG",
    ...(env["PATH"] ?? "").split(";"),
  ];
  for (var dir in dirs) {
    dir = dir.trim();
    if (dir.length >= 2 && dir.startsWith('"') && dir.endsWith('"')) {
      dir = dir.substring(1, dir.length - 1);
    }
    dir = dir.replaceAll("/", "\\");
    if (!RegExp(r"^[A-Za-z]:\\").hasMatch(dir) ||
        dir.split("\\").contains("..")) {
      continue;
    }
    final root = dir.replaceFirst(RegExp(r"\\+$"), "");
    final path = "$root\\espeak-ng.exe";
    if (exists(path)) return path;
  }
  return null;
}

String? windowsEspeakPath() => Platform.isWindows
    ? findWindowsEspeak(Platform.environment, (path) => File(path).existsSync())
    : null;

bool isPersianVoice(String? tag) =>
    tag?.split(RegExp(r"[-_]")).first.toLowerCase() == "fa";

/// WinRT can report success while retaining a different voice. Match the
/// installed language tags before handing it the word.
String? windowsVoiceTag(String requested, Iterable<dynamic> installed) {
  final tag = requested.replaceAll("_", "-").toLowerCase();
  for (final voice in installed.whereType<String>()) {
    if (voice.toLowerCase() == tag) return voice;
  }
  return null;
}

/// eSpeak's streaming WAV header uses placeholder sizes. Media Foundation
/// needs the actual sizes to detect the end of a finite recording.
Uint8List? finishEspeakWave(Uint8List data) {
  if (data.length <= 44) return null;
  final header = ByteData.sublistView(data);
  if (header.getUint32(0) != 0x52494646 ||
      header.getUint32(8) != 0x57415645 ||
      header.getUint32(36) != 0x64617461) {
    return null;
  }
  header.setUint32(4, data.length - 8, Endian.little);
  header.setUint32(40, data.length - 44, Endian.little);
  return data;
}

Future<Uint8List?> windowsPersianSpeech(
  String word, {
  required double rate,
  required double pitch,
}) async {
  final path = windowsEspeakPath();
  if (path == null) return null;
  final process = await Process.start(path, [
    "--stdout",
    "-b",
    "1",
    "-v",
    "fa",
    "-s",
    "${espeakWpmFromSpeechRate(rate)}",
    "-p",
    "${espeakPitchFromSpeechPitch(pitch)}",
    "--stdin",
  ]);
  final timeout = Timer(const Duration(seconds: 10), () => process.kill());
  try {
    final bytes = BytesBuilder(copy: false);
    final output = process.stdout.forEach(bytes.add);
    final errors = process.stderr.drain<void>();
    process.stdin.add(utf8.encode(word));
    await process.stdin.close();
    await Future.wait([output, errors]);
    if (await process.exitCode != 0) return null;
    return finishEspeakWave(bytes.takeBytes());
  } finally {
    timeout.cancel();
  }
}
