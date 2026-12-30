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

/// Maps a BCP-47 language tag to the primary eSpeak NG voice name.
/// eSpeak keys its voices by primary language subtag (e.g. `fa`, `ja`, `ru`),
/// while Windows SAPI reports full tags such as `fa-IR` or `ja-JP`.
String espeakVoiceFromLanguage(String language) =>
    language.split(RegExp(r"[-_]")).first.toLowerCase();

/// Language tags offered as setup-only choices in Audio settings on Windows
/// when no native SAPI voice is installed. Aligned with the languages exposed
/// by online pronunciation; each primary subtag is an eSpeak NG voice.
const windowsEspeakSetupLanguages = <String>[
  "en-US",
  "de-DE",
  "fr-FR",
  "es-ES",
  "it-IT",
  "pt-BR",
  "ru-RU",
  "ja-JP",
  "ko-KR",
  "zh-CN",
  "nl-NL",
  "sv-SE",
  "da-DK",
  "nb-NO",
  "fi-FI",
  "pl-PL",
  "cs-CZ",
  "hu-HU",
  "tr-TR",
  "ar-SA",
  "fa-IR",
  "he-IL",
  "hi-IN",
  "th-TH",
  "vi-VN",
  "id-ID",
  "uk-UA",
  "el-GR",
];

/// Whether eSpeak NG has a voice for [language]'s primary subtag. Used by the
/// Audio settings UI to avoid offering eSpeak setup for unsupported languages.
bool espeakSupportsLanguage(String language) {
  final voice = espeakVoiceFromLanguage(language);
  return voice.isNotEmpty &&
      windowsEspeakSetupLanguages.any(
        (tag) => espeakVoiceFromLanguage(tag) == voice,
      );
}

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
///
/// The `data` chunk is located by walking the chunk list rather than assuming
/// the canonical 44-byte header eSpeak currently emits: another chunk (such as
/// `fact` or `LIST`) inserted before the payload would otherwise turn every
/// synthesis into a silent failure.
Uint8List? finishEspeakWave(Uint8List data) {
  if (data.length < 12) return null;
  final header = ByteData.sublistView(data);
  if (header.getUint32(0) != 0x52494646 || header.getUint32(8) != 0x57415645) {
    return null;
  }
  for (var offset = 12; offset + 8 <= data.length;) {
    final size = header.getUint32(offset + 4, Endian.little);
    if (header.getUint32(offset) == 0x64617461) {
      final payload = data.length - offset - 8;
      if (payload <= 0) return null;
      header.setUint32(4, data.length - 8, Endian.little);
      header.setUint32(offset + 4, payload, Endian.little);
      return data;
    }
    // A placeholder size on a non-`data` chunk leaves the layout unknowable.
    if (size > data.length) return null;
    // Chunks are word-aligned, so an odd payload is followed by a pad byte.
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  return null;
}

/// Synthesizes [word] with eSpeak NG using the voice derived from [language].
/// Returns null when eSpeak NG is unavailable or synthesis fails.
Future<Uint8List?> windowsEspeakSpeech(
  String word, {
  required String language,
  required double rate,
  required double pitch,
}) async {
  final path = windowsEspeakPath();
  if (path == null) return null;
  final voice = espeakVoiceFromLanguage(language);
  if (voice.isEmpty) return null;
  final process = await Process.start(path, [
    "--stdout",
    "-b",
    "1",
    "-v",
    voice,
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
