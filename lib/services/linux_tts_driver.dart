import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/linux_tts.dart";
import "package:flutter/foundation.dart";

/// The utterance parameters for one Linux TTS call, resolved from
/// [settings] in Ciyue's own units (the same units `flutter_tts`
/// uses on other platforms).
///
/// Voice selection: when [settings.linuxTtsVoice] is set, its id is
/// passed as the voice; otherwise `null` is passed and the backend
/// picks its default for [language]. On the SSIP path the language
/// selects the daemon's default voice for that language, and clearing
/// an explicit voice reconnects so the default applies. On the espeak
/// WAV path `espeak-ng` receives the selected voice, or the language
/// as its `-v` fallback when no voice is set.
({String? language, double rate, double pitch, String? voice})
linuxTtsSpeakOptions() => (
  language: settings.ttsLanguage,
  rate: settings.ttsSpeechRate,
  pitch: settings.ttsPitch,
  voice: settings.linuxTtsVoice,
);

/// The Linux TTS backend surface the playback chain and [TtsHelper]
/// speak through. This mirrors [LinuxTtsService] one-to-one so the
/// real implementation is a trivial delegation (see
/// [_RealLinuxTtsDriver]); the indirection exists only so tests can
/// substitute a fake with zero processes, network, or audio (the
/// shared [LinuxTtsService.instance] has no replaceable instance).
abstract class LinuxTtsDriver {
  Future<LinuxTtsAvailability> detect({bool refresh = false});

  Future<List<String>> languages({bool refresh = false});

  Future<List<LinuxVoice>> voices({String? language});

  Future<SsipSpeakResult> speak(
    String text, {
    String? language,
    double? rate,
    double? pitch,
    String? voice,
  });

  Future<void> stop();

  Future<Uint8List?> synthesizeWav(
    String text, {
    String? language,
    String? voice,
    double? rate,
    double? pitch,
  });
}

class _RealLinuxTtsDriver implements LinuxTtsDriver {
  const _RealLinuxTtsDriver();

  LinuxTtsService get _service => LinuxTtsService.instance;

  @override
  Future<LinuxTtsAvailability> detect({bool refresh = false}) =>
      _service.detect(refresh: refresh);

  @override
  Future<List<String>> languages({bool refresh = false}) =>
      _service.languages(refresh: refresh);

  @override
  Future<List<LinuxVoice>> voices({String? language}) =>
      _service.voices(language: language);

  @override
  Future<SsipSpeakResult> speak(
    String text, {
    String? language,
    double? rate,
    double? pitch,
    String? voice,
  }) => _service.speak(
    text,
    language: language,
    rate: rate,
    pitch: pitch,
    voice: voice,
  );

  @override
  Future<void> stop() => _service.stop();

  @override
  Future<Uint8List?> synthesizeWav(
    String text, {
    String? language,
    String? voice,
    double? rate,
    double? pitch,
  }) => _service.synthesizeWav(
    text,
    language: language,
    voice: voice,
    rate: rate,
    pitch: pitch,
  );
}

const _realLinuxTtsDriver = _RealLinuxTtsDriver();

/// Test override for the Linux TTS driver used by the playback chain
/// and [TtsHelper]. Production code leaves this null so the real
/// [LinuxTtsService] is used; tests set a fake and clear it in
/// tearDown. Only ever consulted on Linux.
@visibleForTesting
LinuxTtsDriver? linuxTtsDriverOverride;

/// The driver the Linux playback paths speak through: the test
/// override when set, otherwise the real [LinuxTtsService].
LinuxTtsDriver get linuxTtsDriver =>
    linuxTtsDriverOverride ?? _realLinuxTtsDriver;
