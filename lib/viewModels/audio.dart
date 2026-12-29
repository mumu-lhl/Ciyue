import "package:ciyue/services/vox_speech.dart";

import "dart:async";
import "dart:io";
import "dart:isolate";
import "dart:typed_data";

import "package:audioplayers/audioplayers.dart";
import "package:ciyue/core/app_globals.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/models/audio.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/linux_tts_driver.dart";
import "package:ciyue/services/mdd_reader_pool.dart";
import "package:ciyue/services/online_pronunciation.dart";
import "package:ciyue/services/tts.dart" show playbackText;
import "package:ciyue/services/windows_pronunciation.dart";
import "package:ciyue/services/zip_archive_reader.dart";
import "package:lingvo_audio/lingvo_audio.dart";
import "package:material_ui/material_ui.dart";
import "package:path/path.dart";
import "package:path_provider/path_provider.dart";

/// Resource keys tried for a word's pronunciation, in order: the
/// long-standing .spx convention first, then the common audio formats,
/// so packs whose entries are keyed as .mp3/.wav also match.
///
/// MDict stores resource keys with a leading backslash (`\apple.mp3`), while
/// some packs written by other tools omit it, so both spellings are tried.
List<String> pronunciationKeyCandidates(String word) => [
  "\\$word.spx",
  "\\$word.mp3",
  "\\$word.wav",
  "$word.spx",
  "$word.mp3",
  "$word.wav",
];

/// The headword an mdd resource key stands for: `\Apple.mp3` -> `apple`.
/// Resource keys carry a leading separator and their own capitalisation, so
/// neither can be compared to a query directly.
///
/// Unicode normalisation is deliberately not applied here. A pack built on
/// macOS may store `café.mp3` in NFD (the `e` plus a combining accent) while
/// the query arrives in NFC, and those never compare equal. Storing a
/// normalised key is not an option either: [locate] needs the original bytes
/// to find the record. Matching both forms means asking for NFD keys as well,
/// which needs a direct `unorm_dart` dependency and a wider candidate list;
/// no pack in circulation has needed it yet, so it stays out until one does.
String resourceKeyStem(String key) {
  var stem = key;
  while (stem.startsWith("\\") || stem.startsWith("/")) {
    stem = stem.substring(1);
  }
  return setExtension(stem, "").toLowerCase();
}

/// Whether [path] is a zip-based pronunciation pack.
///
/// `.zips` is the extension GoldenDict gives its pronunciation archives; the
/// file itself is a plain zip, so both spellings are read the same way.
bool isZipAudioPack(String path) {
  final lower = path.toLowerCase();
  return lower.endsWith(".zip") || lower.endsWith(".zips");
}

final Map<String, ZipArchiveReader> _zipAudioReaders = {};

/// The reader for a zip pronunciation pack, or null when the file is gone.
///
/// Unlike `.mdd`, an archive needs no index table: the reader parses the
/// central directory on first lookup and keeps a name map in memory, which is
/// why these packs write nothing to the database at import time.
ZipArchiveReader? zipAudioReaderFor(String path) {
  final cached = _zipAudioReaders[path];
  if (cached != null) return cached;
  final file = File(path);
  if (!file.existsSync()) return null;
  final reader = ZipArchiveReader(file);
  _zipAudioReaders[path] = reader;
  return reader;
}

/// One audio entry found in a zip pack.
typedef ZipAudioHit = ({Uint8List data, String key});

/// Reads the first candidate spelling of [word] that [path] contains.
Future<ZipAudioHit?> readZipAudioEntry(String path, String word) async {
  final reader = zipAudioReaderFor(path);
  if (reader == null) return null;
  for (final key in pronunciationKeyCandidates(word)) {
    final data = await reader.readEntry(key);
    if (data != null && data.isNotEmpty) return (data: data, key: key);
  }
  return null;
}

final _lingvoReaders = <String, (DateTime, int, LingvoPack)>{};

Future<LingvoPack> lingvoReaderFor(String path) async {
  final stat = await File(path).stat();
  final cached = _lingvoReaders[path];
  if (cached != null && cached.$1 == stat.modified && cached.$2 == stat.size) {
    return cached.$3;
  }
  final pack = await Isolate.run(() => LingvoPack.open(path));
  _lingvoReaders[path] = (stat.modified, stat.size, pack);
  return pack;
}

void closeZipAudioReader(String path) {
  _zipAudioReaders.remove(path)?.close();
}

/// Keep the user-selected order across ZIP and MDD packs, including when
/// the context menu is used before an AudioModel has been created.
Future<({Uint8List data, String key})?> findPackAudio(
  String word,
  List<MddAudioListData> packs,
  PronunciationMode mode,
) async {
  if (mode == PronunciationMode.ttsOnly) return null;
  for (final pack in packs) {
    try {
      if (isLingvoPack(pack.path)) {
        final packReader = await lingvoReaderFor(pack.path);
        final data = await packReader.read(word);
        if (data != null) return (data: data, key: "$word.wav");
        continue;
      }
      if (isZipAudioPack(pack.path)) {
        final hit = await readZipAudioEntry(pack.path, word);
        if (hit != null) return hit;
        continue;
      }
      for (final key in pronunciationKeyCandidates(word)) {
        final audios = await mddAudioResourceDao.getByKeyAndMddAudioID(
          key,
          pack.id,
        );
        for (final audio in audios ?? <MddAudioResourceData>[]) {
          if (resourceKeyStem(audio.key) != word.toLowerCase()) continue;
          final reader = await mddReaderFor(pack.path);
          final info = await reader.locate(audio.key);
          if (info == null) continue;
          final data = await reader.readOneMdd(info) as Uint8List;
          if (data.isNotEmpty) return (data: data, key: audio.key);
        }
      }
    } catch (error, stack) {
      talker.error(
        "Could not read pronunciation pack ${pack.id}",
        error,
        stack,
      );
    }
  }
  return null;
}

class AudioModel extends ChangeNotifier {
  static AudioModel? _instance;
  static AudioModel? get instance => _instance;

  AudioModel() {
    _instance = this;
  }

  List<MddAudioListData> mddAudioList = [];

  /// Number of indexed resources per pronunciation pack, for display in
  /// the audio settings (lets users see a pack was indexed correctly).
  Map<int, int> mddAudioCounts = {};
  int mddAudioListState = 0;

  int _speechGeneration = 0;
  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  String? _playingWord;
  String? get playingWord => _playingWord;

  AudioPlayer? _activePlayer;
  Timer? _safetyTimer;
  StreamSubscription? _playerCompleteSub;
  StreamSubscription? _playerStateSub;

  bool isWordPlaying(String word) {
    if (!_isPlaying || _playingWord == null) return false;
    return _playingWord!.toLowerCase() == word.toLowerCase();
  }

  @visibleForTesting
  void setPlaybackStateForTesting({required bool isPlaying, String? word}) {
    _isPlaying = isPlaying;
    _playingWord = word;
    notifyListeners();
  }

  Future<void> init() async {
    mddAudioList = await mddAudioListDao.allOrdered();
    mddAudioCounts = {
      // Zip packs keep no resource rows: their entries live in the archive's
      // own index, and the settings card shows nothing rather than a
      // misleading "0 pronunciations".
      for (final pack in mddAudioList)
        if (!isZipAudioPack(pack.path) && !isLingvoPack(pack.path))
          pack.id: await mddAudioResourceDao.countByMddAudioID(pack.id),
    };
    mddAudioListState++;

    _setupTtsHandlers();

    notifyListeners();
  }

  int? _nativeTtsGeneration;

  void _finishNativeTts() {
    if (_nativeTtsGeneration != _speechGeneration || _activePlayer != null) {
      return;
    }
    _nativeTtsGeneration = null;
    _safetyTimer?.cancel();
    _safetyTimer = null;
    _clearPlayingState();
  }

  void _setupTtsHandlers() {
    if (Platform.isLinux) return;
    try {
      flutterTts.setStartHandler(() {
        if (_nativeTtsGeneration == _speechGeneration && !_isPlaying) {
          _isPlaying = true;
          notifyListeners();
        }
      });
      flutterTts.setCompletionHandler(() {
        _finishNativeTts();
      });
      flutterTts.setCancelHandler(() {
        _finishNativeTts();
      });
      flutterTts.setErrorHandler((dynamic msg) {
        _finishNativeTts();
      });
    } catch (e) {
      talker.error("Failed to setup TTS handlers", e);
    }
  }

  Future<PronunciationResult> playWord(
    String word, {
    List<MddAudioListData>? mddList,
  }) async {
    final generation = ++_speechGeneration;
    await _stopPlayback(generation);
    if (generation != _speechGeneration) return PronunciationResult.cancelled;

    final mode = settings.pronunciationMode;
    final targetList = mddList ?? mddAudioList;
    final hit = await findPackAudio(word, targetList, mode);
    if (generation != _speechGeneration) return PronunciationResult.cancelled;
    if (hit != null) {
      final played = await playAudioBytes(
        hit.data,
        pronunciationMimeType(hit.key, hit.data),
        label: word,
        requestGeneration: generation,
      );
      if (generation != _speechGeneration) {
        return PronunciationResult.cancelled;
      }
      return played
          ? PronunciationResult.pack
          : PronunciationResult.unavailable;
    }

    // Online sources run before the Linux/TTS gate: online audio is
    // plain bytes played via audioplayers, only TTS is Linux-gated.
    // packOnly and ttsOnly never reach here (packOnly is caught by the
    // gate below; ttsOnly skips the pack block and this check).
    if (mode == PronunciationMode.packFirst) {
      try {
        final onlineBytes = await resolveOnlinePronunciation(word);
        if (generation != _speechGeneration) {
          return PronunciationResult.cancelled;
        }
        if (onlineBytes != null && onlineBytes.isNotEmpty) {
          final played = await playAudioBytes(
            onlineBytes,
            onlineAudioMimeType(onlineBytes),
            label: word,
            requestGeneration: generation,
          );
          if (generation != _speechGeneration) {
            return PronunciationResult.cancelled;
          }
          if (played) return PronunciationResult.online;
        }
      } catch (e) {
        talker.error("Failed to resolve online pronunciation", e);
      }
    }

    if (generation != _speechGeneration) return PronunciationResult.cancelled;
    if (mode == PronunciationMode.packOnly || ttsDisabledByCommandLine) {
      _onPlaybackComplete();
      return PronunciationResult.unavailable;
    }

    if (Platform.isLinux) {
      return _playWordViaLinuxTts(word);
    }

    final language = settings.ttsLanguage;
    if (Platform.isWindows || Platform.isAndroid) {
      final neural = await VoxSpeech.synthesize(
        playbackText(word),
        language,
        conversation: false,
        current: () => generation == _speechGeneration,
      );
      if (generation != _speechGeneration) return PronunciationResult.cancelled;
      if (neural != null) {
        final played = await playAudioBytes(
          neural,
          "audio/wav",
          playbackLimit:
              VoxSpeech.duration(neural)! + const Duration(seconds: 15),
          label: word,
          requestGeneration: generation,
        );
        if (generation != _speechGeneration) {
          return PronunciationResult.cancelled;
        }
        if (played) return PronunciationResult.tts;
      }
    }
    if (Platform.isWindows && language != null && language.isNotEmpty) {
      try {
        final voices = await flutterTts.getLanguages as List;
        if (generation != _speechGeneration) {
          return PronunciationResult.cancelled;
        }
        final native = windowsVoiceTag(language, voices);
        if (native == null) {
          if (!isPersianVoice(language)) {
            return PronunciationResult.unavailable;
          }
          final wav = await windowsPersianSpeech(
            word,
            rate: settings.ttsSpeechRate,
            pitch: settings.ttsPitch,
          );
          if (generation != _speechGeneration) {
            return PronunciationResult.cancelled;
          }
          if (wav == null) return PronunciationResult.unavailable;
          final played = await playAudioBytes(
            wav,
            "audio/wav",
            label: word,
            requestGeneration: generation,
          );
          if (generation != _speechGeneration) {
            return PronunciationResult.cancelled;
          }
          return played
              ? PronunciationResult.tts
              : PronunciationResult.unavailable;
        }
        final selected = await flutterTts.setLanguage(native);
        if (generation != _speechGeneration) {
          return PronunciationResult.cancelled;
        }
        if (selected == 0) return PronunciationResult.unavailable;
      } catch (e) {
        talker.error("Failed to select Windows speech voice", e);
        return PronunciationResult.unavailable;
      }
    }

    _nativeTtsGeneration = generation;
    _isPlaying = true;
    _playingWord = word;
    notifyListeners();

    _safetyTimer?.cancel();
    final seconds = (word.length ~/ 2).clamp(3, 10);
    _safetyTimer = Timer(Duration(seconds: seconds), _finishNativeTts);

    try {
      _setupTtsHandlers();
      final result = await flutterTts.speak(playbackText(word));
      if (generation != _speechGeneration) return PronunciationResult.cancelled;
      if (Platform.isAndroid && result == 0) {
        _finishNativeTts();
        return PronunciationResult.unavailable;
      }
      return PronunciationResult.tts;
    } catch (e) {
      if (generation != _speechGeneration) return PronunciationResult.cancelled;
      talker.error("Failed to speak via TTS", e);
      _finishNativeTts();
      return PronunciationResult.unavailable;
    }
  }

  /// Linux word pronunciation through the native backends:
  /// speech-dispatcher (SSIP) first, then an espeak-ng WAV rendered
  /// by [LinuxTtsDriver.synthesizeWav] and played via
  /// [playAudioBytes].
  ///
  /// Completion is governed by the safety timer only: SSIP END
  /// events are never awaited (on hardware without audio output no
  /// END event is ever delivered), and the timer only ever clears
  /// the playing state — it never stops speech. [stopAudio] is the
  /// only path that stops the Linux backend.
  Future<PronunciationResult> _playWordViaLinuxTts(String word) async {
    _isPlaying = true;
    _playingWord = word;
    notifyListeners();

    _safetyTimer?.cancel();
    final seconds = (word.length ~/ 2).clamp(3, 10);
    _safetyTimer = Timer(Duration(seconds: seconds), _onPlaybackComplete);

    final options = linuxTtsSpeakOptions();
    try {
      final spoken = await linuxTtsDriver.speak(
        word,
        language: options.language,
        rate: options.rate,
        pitch: options.pitch,
        voice: options.voice,
      );
      if (spoken.success) {
        return PronunciationResult.tts;
      }
    } catch (e) {
      talker.error("Failed to speak via Linux TTS", e);
    }

    // SSIP failed or is absent. Try a synthesized WAV.
    try {
      final wav = await linuxTtsDriver.synthesizeWav(
        word,
        language: options.language,
        voice: options.voice,
        rate: options.rate,
        pitch: options.pitch,
      );
      if (wav != null && wav.isNotEmpty) {
        await playAudioBytes(wav, "audio/wav", label: word);
        return PronunciationResult.tts;
      }
    } catch (e) {
      talker.error("Failed to synthesize Linux TTS audio", e);
    }

    _onPlaybackComplete();
    return PronunciationResult.unavailable;
  }

  Future<bool> playAudioBytes(
    Uint8List audio,
    String mimeType, {
    Duration playbackLimit = const Duration(seconds: 15),
    String? label,
    int? requestGeneration,
  }) async {
    // A word lookup already stopped the previous player. Keep the same
    // request through preparation so an explicit stop also cancels fallback.
    final generation = requestGeneration ?? ++_speechGeneration;
    if (requestGeneration == null) await _stopPlayback(generation);
    if (generation != _speechGeneration) return false;

    _isPlaying = true;
    _playingWord = label;
    notifyListeners();

    final player = AudioPlayer();
    _activePlayer = player;
    try {
      // Every completion path names the player it came from: the shared field
      // may already point at a newer one, and releasing that from a stale
      // callback frees a native player mid-play (SIGSEGV on Linux).
      _playerCompleteSub = player.onPlayerComplete.listen((_) {
        unawaited(_finishAudioPlayback(player));
      });

      _playerStateSub = player.onPlayerStateChanged.listen((state) {
        if (state == PlayerState.completed || state == PlayerState.stopped) {
          unawaited(_finishAudioPlayback(player));
        }
      });

      await player.setSourceBytes(audio, mimeType: mimeType);
      if (!identical(player, _activePlayer) ||
          generation != _speechGeneration) {
        return false;
      }
      await player.resume();
      if (generation != _speechGeneration) return false;
      if (identical(player, _activePlayer)) {
        _safetyTimer?.cancel();
        _safetyTimer = Timer(
          playbackLimit,
          () => unawaited(_finishAudioPlayback(player)),
        );
      }
      return true;
    } catch (e) {
      talker.error("Failed to play audio bytes", e);
      // The failed player is usually still mid-prepare on the native side (an
      // undecodable format never reaches prepared and times out after 30s).
      // Releasing it without waiting for that to unwind was the old
      // fire-and-forget `release()`; this waits, and only for this player.
      await _finishAudioPlayback(player);
      return false;
    }
  }

  /// Stops and disposes [player], swallowing the plugin's errors.
  ///
  /// `stop()` first, matching [stopAudio]: releasing a player that is still
  /// preparing or playing leaves the plugin's native side touching freed
  /// memory.
  Future<void> _releasePlayer(AudioPlayer player) async {
    try {
      await player.stop();
      await player.dispose();
    } catch (e) {
      talker.error("Error releasing audio player", e);
    }
  }

  /// Ends playback owned by [player].
  ///
  /// Does nothing when [player] has already been superseded: the newer play
  /// ran [stopAudio], which released it, and the completion state now belongs
  /// to the new one.
  Future<void> _finishAudioPlayback(AudioPlayer player) async {
    if (!identical(player, _activePlayer)) return;
    _activePlayer = null;

    _safetyTimer?.cancel();
    _safetyTimer = null;
    final completeSub = _playerCompleteSub;
    final stateSub = _playerStateSub;
    _playerCompleteSub = null;
    _playerStateSub = null;
    _clearPlayingState();
    await completeSub?.cancel();
    await stateSub?.cancel();
    await _releasePlayer(player);
  }

  void _clearPlayingState() {
    if (_isPlaying || _playingWord != null) {
      _isPlaying = false;
      _playingWord = null;
      notifyListeners();
    }
  }

  Future<void> stopAudio() {
    _speechGeneration++;
    return _stopPlayback(_speechGeneration);
  }

  Future<void> _stopPlayback(int generation) async {
    _nativeTtsGeneration = null;
    _safetyTimer?.cancel();
    _safetyTimer = null;

    final complete = _playerCompleteSub;
    final state = _playerStateSub;
    final active = _activePlayer;
    _playerCompleteSub = null;
    _playerStateSub = null;
    _activePlayer = null;
    await complete?.cancel();
    await state?.cancel();
    if (active != null) await _releasePlayer(active);
    if (generation != _speechGeneration) return;

    if (Platform.isLinux) {
      // Stop the Linux backend too, so tapping the speaker button
      // again stops SSIP speech (not just the audio player, which
      // is idle during SSIP speech).
      try {
        await linuxTtsDriver.stop();
      } catch (_) {}
    } else {
      try {
        await flutterTts.stop();
      } catch (_) {}
    }

    if (generation == _speechGeneration) _clearPlayingState();
  }

  void _onPlaybackComplete() {
    _safetyTimer?.cancel();
    _safetyTimer = null;
    unawaited(_playerCompleteSub?.cancel());
    _playerCompleteSub = null;
    unawaited(_playerStateSub?.cancel());
    _playerStateSub = null;

    final active = _activePlayer;
    _activePlayer = null;
    if (active != null) unawaited(_releasePlayer(active));

    _clearPlayingState();
  }

  Future<int> addMddAudio(String path, String title) async {
    final id = await mddAudioListDao.add(path, title);
    await init();

    return id;
  }

  Future<void> removeMddAudio(int id) async {
    final mddAudio = mddAudioList.firstWhere((element) => element.id == id);
    _lingvoReaders.remove(mddAudio.path);
    closeZipAudioReader(mddAudio.path);
    await closeMddReader(mddAudio.path);

    if (Platform.isAndroid) {
      // Only files inside the app's own storage are app-owned copies
      // (imported by the common flavor) and are deleted with the entry.
      // Full-flavor packs point at the user's own files in the folder
      // they picked; removing the entry must not delete those.
      final supportDir = (await getApplicationSupportDirectory()).path;
      if (isWithin(supportDir, mddAudio.path)) {
        try {
          await File(mddAudio.path).delete();
        } catch (_) {}
      }
    }

    await mddAudioListDao.remove(id);
    mddAudioList.removeWhere((element) => element.id == id);
    mddAudioCounts.remove(id);

    await mddAudioResourceDao.remove(id);

    mddAudioListState++;
    notifyListeners();
  }

  Future<void> updateMddAudioOrder() async {
    for (int i = 0; i < mddAudioList.length; i++) {
      if (mddAudioList[i].order != i) {
        await mddAudioListDao.updateOrder(mddAudioList[i].id, i);
      }
    }
  }

  void reorderMddAudio(int oldIndex, int newIndex) {
    final MddAudioListData item = mddAudioList.removeAt(oldIndex);
    mddAudioList.insert(newIndex, item);
    mddAudioListState++;
    notifyListeners();
    unawaited(updateMddAudioOrder());
  }

  @override
  void dispose() {
    _speechGeneration++;
    _safetyTimer?.cancel();
    unawaited(_playerCompleteSub?.cancel());
    unawaited(_playerStateSub?.cancel());
    unawaited(_activePlayer?.dispose());
    if (_instance == this) {
      _instance = null;
    }
    super.dispose();
  }
}
