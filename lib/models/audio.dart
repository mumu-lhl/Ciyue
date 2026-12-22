import "package:mime/mime.dart";

/// Dictionary resources sometimes have a stale extension or no extension.
/// Prefer a known container signature without assuming unknown bytes are MP3.
String pronunciationMimeType(String name, List<int> data) {
  bool matches(String tag, [int offset = 0]) {
    if (data.length < offset + tag.length) return false;
    for (var i = 0; i < tag.length; i++) {
      if (data[offset + i] != tag.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (matches("OggS")) return "audio/ogg";
  if (matches("RIFF") && matches("WAVE", 8)) return "audio/wav";
  if (matches("ID3")) return "audio/mpeg";
  if (matches("fLaC")) return "audio/flac";
  return lookupMimeType(name) ??
      (name.toLowerCase().endsWith(".spx")
          ? "audio/spx"
          : "application/octet-stream");
}

/// How word pronunciation is produced when the speaker button is used.
enum PronunciationMode {
  /// Pronunciation packs first; TTS speaks when no pack has the word.
  packFirst,

  /// Only pronunciation packs; nothing is spoken when no pack matches.
  packOnly,

  /// Only TTS; pronunciation packs are not consulted.
  ttsOnly,
}

/// What actually produced (or failed to produce) a pronunciation.
enum PronunciationResult {
  /// A pronunciation pack entry was played.
  pack,

  /// TTS spoke the word.
  tts,

  /// An online pronunciation source (Wiktionary or Forvo) supplied
  /// the audio bytes, which were played as plain audio.
  online,

  /// The user stopped playback or requested another word.
  cancelled,

  /// Nothing could be played (no pack match, and TTS unavailable or
  /// disabled by the pronunciation mode).
  unavailable,
}
