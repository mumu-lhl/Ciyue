import "dart:async";
import "dart:io";
import "dart:math" as math;
import "dart:typed_data";

import "package:audioplayers/audioplayers.dart";
import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/android_speech.dart";
import "package:ciyue/services/linux_tts_driver.dart";
import "package:ciyue/services/windows_pronunciation.dart";
import "package:flutter/foundation.dart" show visibleForTesting;
import "package:flutter/services.dart" show MethodChannel;
import "package:flutter_tts/flutter_tts.dart";

bool useSherpaPlayback(bool isAndroid, String? engine) =>
    isAndroid && (engine == sherpaPackage || isCompanion(engine));

/// Sherpa resamples pitch after synthesis. Its generation speed is nonlinear,
/// so the built-in compensation leaves a residual tempo change on Piper.
/// Limit the correction outside the calibrated range to avoid extreme rates.
double sherpaRate(double rate, double pitch) {
  final factor = math.pow(pitch.clamp(0.75, 1.3), -0.52);
  return (rate * factor).clamp(0.1, 1.0).toDouble();
}

double playbackSpeechRateFor({
  required bool isAndroid,
  required String? engine,
  required double rate,
  required double pitch,
}) => useSherpaPlayback(isAndroid, engine) ? sherpaRate(rate, pitch) : rate;

double get playbackSpeechRate => playbackSpeechRateFor(
  isAndroid: Platform.isAndroid,
  engine: settings.ttsEngine,
  rate: settings.ttsSpeechRate,
  pitch: settings.ttsPitch,
);

String persianSpeechText(String text) {
  final normalized = text.replaceAll("ي", "ی").replaceAll("ك", "ک");
  return normalized.replaceAllMapped(
    RegExp(r"(^|[\s\p{P}])(یک|است)(?=$|[\s\p{P}])", unicode: true),
    (m) => "${m[1]}${m[2] == "یک" ? "یِکْ" : "اَست"}",
  );
}

String playbackTextFor({
  required bool isAndroid,
  required String? engine,
  required String? language,
  required String text,
}) {
  if (!useSherpaPlayback(isAndroid, engine)) return text;
  final lang = language?.toLowerCase().split(RegExp("[-_]")).first;
  return lang == "fa" || lang == "fas" ? persianSpeechText(text) : text;
}

String playbackText(String text) => playbackTextFor(
  isAndroid: Platform.isAndroid,
  engine: settings.ttsEngine,
  language: settings.ttsLanguage,
  text: text,
);

/// Prefer the on-device classifier. Short dictionary entries often have
/// low confidence, so use lexical evidence before falling back to script.
String? companionLanguage(String text, {String? detected}) {
  if (detected != null) {
    return switch (detected) {
      "fa" || "en" => detected,
      _ => null,
    };
  }
  final clean = text
      .replaceAll(
        RegExp(r"https?://\S+|www\.\S+|\S+@\S+", caseSensitive: false),
        " ",
      )
      .toLowerCase();
  final words = RegExp(r"\p{L}+", unicode: true).allMatches(clean);
  var fa = 0, en = 0;
  for (final match in words) {
    final word = match[0]!;
    if (RegExp(r"[پچژگکی]").hasMatch(word)) {
      fa += 4;
      continue;
    }
    if (RegExp(r"[ةىأإؤ]|^(هذا|هذه|ذلك|الذي|التي|في|على|كيف|مرحبا|العربية)$")
        .hasMatch(word)) {
      return null;
    }
    if (RegExp(r"^(سلام|است|امروز|من|ما|از|را|در|به|با|خوب)$").hasMatch(word)) {
      fa += 4;
    } else if (RegExp(r"^[ء-غف-يآ]+$").hasMatch(word)) {
      fa++;
    } else if (RegExp(r"^[a-z]+$").hasMatch(word)) {
      en +=
          const {
            "the",
            "is",
            "are",
            "this",
            "that",
            "hello",
            "and",
            "you",
          }.contains(word)
          ? 3
          : 1;
    }
  }
  if (fa == en) return null;
  return fa > en ? "fa" : "en";
}

Future<String?> _voiceLanguage(String text) async {
  const channel = MethodChannel("ciyue/voiceInstall");
  String? detected;
  try {
    detected = await channel
        .invokeMethod<String>("language", text)
        .timeout(const Duration(milliseconds: 600));
  } on Exception {
    // Pre-Android 10 and devices without a language model use local rules.
  }
  return companionLanguage(text, detected: detected);
}

String companionPlaybackLanguage(String? detected, String? baseline) {
  if (detected != null) return detected;
  return baseline == null || baseline.isEmpty ? "en" : baseline;
}

enum VoicePlayback { started, cancelled, unavailable }

Future<VoicePlayback> speakWithVoice(
  String text, {
  bool Function()? isCancelled,
}) async {
  if (isCancelled?.call() == true) return VoicePlayback.cancelled;
  final engine = settings.ttsEngine;
  final companion = Platform.isAndroid && isCompanion(engine);
  return runVoicePlayback(
    isCancelled: isCancelled,
    prepare: companion
        ? () async => companionPlaybackLanguage(
            await _voiceLanguage(text),
            settings.ttsLanguage,
          )
        : null,
    select: (language) async => await flutterTts.setLanguage(language) == 1,
    speak: (language) => flutterTts.speak(
      language == null
          ? playbackText(text)
          : playbackTextFor(
              isAndroid: true,
              engine: engine,
              language: language,
              text: text,
            ),
    ),
  );
}

@visibleForTesting
Future<VoicePlayback> runVoicePlayback({
  bool Function()? isCancelled,
  Future<String> Function()? prepare,
  required Future<bool> Function(String) select,
  required Future<dynamic> Function(String?) speak,
}) async {
  final generation = TtsHelper._generation;
  bool cancelled() =>
      generation != TtsHelper._generation || isCancelled?.call() == true;
  if (cancelled()) return VoicePlayback.cancelled;
  try {
    String? language;
    if (prepare != null) {
      language = await prepare();
      if (cancelled()) return VoicePlayback.cancelled;
      final selected = await select(language);
      if (cancelled()) return VoicePlayback.cancelled;
      if (!selected) return VoicePlayback.unavailable;
    }
    final result = await speak(language);
    if (cancelled()) return VoicePlayback.cancelled;
    return result == 0 ? VoicePlayback.unavailable : VoicePlayback.started;
  } catch (_) {
    if (cancelled()) return VoicePlayback.cancelled;
    rethrow;
  }
}

/// Applies the user's TTS settings (engine, language, speech rate, pitch)
/// to a flutter_tts instance. Used at startup for the shared instance and
/// by [TtsHelper] so learning features speak with the same voice settings
/// as word pronunciation instead of their own hardcoded ones.
Future<void> applyTtsSettings(FlutterTts tts) async {
  if (Platform.isLinux) return;
  if (Platform.isAndroid && settings.ttsEngine != null) {
    await tts.setEngine(settings.ttsEngine!);
  }
  if (settings.ttsLanguage != null) {
    await tts.setLanguage(settings.ttsLanguage!);
  }
  await tts.setSpeechRate(playbackSpeechRate);
  await tts.setPitch(settings.ttsPitch);
}

/// Refreshes the Linux TTS language list from the active native backend
/// (SSIP voice list, falling back to `espeak-ng --voices`), updates
/// [ttsLanguages], and picks a default language when none is saved.
/// Failures leave the previous language list untouched.
Future<void> refreshLinuxTtsLanguages({bool refresh = false}) async {
  final languages = await linuxTtsDriver.languages(refresh: refresh);
  if (languages.isNotEmpty) {
    ttsLanguages
      ..clear()
      ..addAll(languages)
      ..sort((a, b) => a.toString().compareTo(b.toString()));
    if (settings.ttsLanguage == null || settings.ttsLanguage!.isEmpty) {
      final defaultLanguage = ttsLanguages.contains("en-US")
          ? "en-US"
          : ttsLanguages.first.toString();
      await settings.setTTSLanguage(defaultLanguage);
    }
  }
  // The settings page may be built before the background language load
  // completes; notify it so the list appears.
  settings.refresh();
}

/// Small wrapper around the shared flutter_tts instance for reading text
/// aloud in learning features (chat messages, quiz words). Strips markdown
/// formatting so the spoken text sounds natural.
class TtsHelper {
  TtsHelper._();

  static String? _speaking;
  static int _generation = 0;

  static Future<void> preview(String text, bool Function() mounted) async {
    final engine = settings.ttsEngine;
    final generation = ++_generation;
    bool cancelled() =>
        !mounted() || generation != _generation || engine != settings.ttsEngine;
    if (_speaking != null) {
      await _stopPlayback();
      if (cancelled()) return;
    }
    await applyTtsSettings(flutterTts);
    if (!cancelled()) await speakWithVoice(text, isCancelled: cancelled);
  }

  /// Player shared by the Linux and Windows eSpeak fallbacks.
  static AudioPlayer? _wavPlayer;

  @visibleForTesting
  static AudioPlayer Function()? wavPlayerFactory;

  static StreamSubscription<void>? _wavPlayerSub;

  /// Linux-only estimate timer that clears [_speaking] after the
  /// speech has plausibly finished. SSIP END events are never
  /// awaited (they may never arrive without audio hardware), and
  /// this timer never stops speech — only [stop] and a second tap
  /// do that.
  static Timer? _linuxSpeechTimer;

  /// Prepares the shared TTS instance for a learning-feature utterance:
  /// applies the current settings and (re)registers this helper's
  /// completion handlers — the word-pronunciation path registers its own
  /// handlers on the same instance, so each speaker asserts its handlers
  /// right before speaking.
  static Future<void> _prepare() async {
    await applyTtsSettings(flutterTts);
    await flutterTts.setVolume(1.0);
    flutterTts.setCompletionHandler(() {
      _speaking = null;
    });
    flutterTts.setCancelHandler(() {
      _speaking = null;
    });
    flutterTts.setErrorHandler((dynamic _) {
      _speaking = null;
    });
  }

  /// Remove markdown syntax that would sound bad when spoken.
  static String stripMarkdown(String text) {
    var result = text;
    result = result.replaceAll(RegExp(r"```[\s\S]*?```"), " ");
    result = result.replaceAllMapped(
      RegExp(r"`([^`]*)`"),
      (m) => m.group(1) ?? "",
    );
    result = result.replaceAllMapped(
      RegExp(r"!\[([^\]]*)\]\([^)]*\)"),
      (m) => m.group(1) ?? "",
    );
    result = result.replaceAllMapped(
      RegExp(r"\[([^\]]*)\]\([^)]*\)"),
      (m) => m.group(1) ?? "",
    );
    result = result.replaceAll(RegExp(r"^#{1,6}\s*", multiLine: true), "");
    for (final pattern in [
      RegExp(r"\*\*([^*]*)\*\*"),
      RegExp(r"__([^_]*)__"),
      RegExp(r"\*([^*]*)\*"),
      RegExp(r"_([^_]*)_"),
      RegExp(r"~~([^~]*)~~"),
    ]) {
      result = result.replaceAllMapped(pattern, (m) => m.group(1) ?? "");
    }
    result = result.replaceAll(RegExp(r"^[\s]*[-*+]\s+", multiLine: true), "");
    result = result.replaceAll(RegExp(r"^[\s]*\d+\.\s+", multiLine: true), "");
    result = result.replaceAll(RegExp(r"^>\s*", multiLine: true), "");
    result = result.replaceAll(RegExp(r"^[-*_]{3,}\s*$", multiLine: true), "");
    result = result.replaceAll(RegExp(r"[ \t]+"), " ");
    result = result.replaceAll(RegExp(r" ?\n ?"), "\n");
    result = result.replaceAll(RegExp(r"\n{3,}"), "\n\n");
    return result.trim();
  }

  /// Speak [text]. Tapping again while the same text is speaking stops it.
  /// All platform errors are swallowed: on platforms without a working
  /// TTS engine flutter_tts throws, which must not surface as an
  /// unhandled async error from a button tap. On Linux the native
  /// backends are used instead (see [_speakViaLinuxTts]); flutter_tts
  /// is never touched there.
  static Future<void> toggleSpeak(
    String text, {
    bool stripMarkdown = true,
    void Function()? onUnavailable,
    void Function()? onMissingVoice,
  }) async {
    if (ttsDisabledByCommandLine) return;
    final clean = stripMarkdown ? TtsHelper.stripMarkdown(text) : text.trim();
    if (clean.isEmpty) return;
    if (_speaking == clean) {
      await stop();
      return;
    }
    final generation = ++_generation;
    try {
      if (Platform.isLinux || Platform.isWindows) {
        await _stopPlayback();
        if (_generation != generation) return;
      }
      if (Platform.isLinux) {
        await _speakViaLinuxTts(clean, generation, onUnavailable);
        return;
      }
      if (Platform.isWindows) {
        final language = settings.ttsLanguage;
        if (language != null && language.isNotEmpty) {
          _speaking = clean;
          final voices = await flutterTts.getLanguages as List;
          if (_generation != generation) return;
          if (windowsVoiceTag(language, voices) == null) {
            if (windowsEspeakPath() == null) {
              _speaking = null;
              (onMissingVoice ?? onUnavailable)?.call();
              return;
            }
            final wav = await windowsEspeakSpeech(
              clean,
              language: language,
              rate: settings.ttsSpeechRate,
              pitch: settings.ttsPitch,
            );
            if (_generation != generation) return;
            if (wav == null) {
              _speaking = null;
              onUnavailable?.call();
              return;
            }
            await _playWav(generation, wav);
            return;
          }
        }
      }
      await _prepare();
      if (_generation != generation) return;
      _speaking = clean;
      final result = await speakWithVoice(
        clean,
        isCancelled: () => _generation != generation,
      );
      if (result == VoicePlayback.unavailable && _generation == generation) {
        _speaking = null;
        onUnavailable?.call();
      }
    } catch (_) {
      if (_generation != generation) return;
      _speaking = null;
      onUnavailable?.call();
    }
  }

  /// Linux speech: SSIP first, then an espeak-ng WAV played through
  /// a throwaway player. Mirrors the word-pronunciation chain's
  /// backend order; the markdown-stripped text is spoken with the
  /// same rate/pitch/language/voice settings as word pronunciation.
  static Future<void> _speakViaLinuxTts(
    String clean,
    int generation,
    void Function()? onUnavailable,
  ) async {
    _speaking = clean;
    _linuxSpeechTimer?.cancel();

    final options = linuxTtsSpeakOptions();
    try {
      final spoken = await linuxTtsDriver.speak(
        clean,
        language: options.language,
        rate: options.rate,
        pitch: options.pitch,
        voice: options.voice,
      );
      if (_generation != generation) return;
      if (spoken.success) {
        final seconds = (clean.length ~/ 8).clamp(3, 30);
        _linuxSpeechTimer = Timer(Duration(seconds: seconds), () {
          if (_generation == generation) _speaking = null;
        });
        return;
      }
    } catch (_) {
      // Fall through to the WAV fallback below.
    }

    if (_generation != generation) return;
    Uint8List? wav;
    try {
      wav = await linuxTtsDriver.synthesizeWav(
        clean,
        language: options.language,
        voice: options.voice,
        rate: options.rate,
        pitch: options.pitch,
      );
    } catch (_) {
      wav = null;
    }
    if (_generation != generation) return;
    if (wav == null || wav.isEmpty) {
      _linuxSpeechTimer?.cancel();
      _linuxSpeechTimer = null;
      _speaking = null;
      onUnavailable?.call();
      return;
    }
    await _playWav(generation, wav);
  }

  static Future<void> _playWav(int generation, Uint8List wav) async {
    if (_generation != generation) return;
    await _stopWavPlayer();
    if (_generation != generation) return;
    final player = wavPlayerFactory?.call() ?? AudioPlayer();
    try {
      _wavPlayer = player;
      void finish() {
        if (!identical(_wavPlayer, player)) return;
        if (_generation == generation) _speaking = null;
        unawaited(_stopWavPlayer());
      }

      _wavPlayerSub = player.onPlayerComplete.listen(
        (_) => finish(),
        onError: (Object error, StackTrace stack) => finish(),
      );
      await player.setSourceBytes(wav, mimeType: "audio/wav");
      if (identical(_wavPlayer, player)) await player.resume();
    } catch (_) {
      if (!identical(_wavPlayer, player)) return;
      _speaking = null;
      await _stopWavPlayer();
      rethrow;
    }
  }

  static Future<void> _stopWavPlayer() async {
    final cancellation = _wavPlayerSub?.cancel();
    _wavPlayerSub = null;
    final player = _wavPlayer;
    _wavPlayer = null;
    try {
      await cancellation;
    } catch (_) {
      // A stream error must not prevent disposal of the underlying player.
    }
    if (player != null) {
      try {
        await player.stop();
      } catch (_) {}
      try {
        await player.dispose();
      } catch (_) {}
    }
  }

  static void invalidatePendingSpeech() {
    _generation++;
    _speaking = null;
  }

  static Future<void> stop() {
    invalidatePendingSpeech();
    return _stopPlayback();
  }

  static Future<void> _stopPlayback() async {
    _speaking = null;
    _linuxSpeechTimer?.cancel();
    _linuxSpeechTimer = null;
    if (Platform.isLinux) {
      // Stop both: the WAV player (if the espeak fallback is
      // playing) and the SSIP speech (if speech-dispatcher is
      // speaking), so tap-again-to-stop works on either backend.
      await stopNativePlayback(linuxTtsDriver.stop);
      return;
    }
    if (Platform.isWindows) {
      await stopNativePlayback(flutterTts.stop);
      return;
    }
    try {
      await flutterTts.stop();
    } catch (_) {}
  }

  /// Issue native stop before awaiting WAV disposal. Otherwise a slow
  /// disposal can stop the next utterance after it has started.
  @visibleForTesting
  static Future<void> stopNativePlayback(
    Future<dynamic> Function() stopNative,
  ) async {
    final disposing = _stopWavPlayer();
    try {
      await stopNative();
    } catch (_) {}
    await disposing;
  }

  static bool get isSpeaking => _speaking != null;
}
