import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:audioplayers/audioplayers.dart";
import "package:ciyue/core/app_globals.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/models/audio.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/tts.dart";
import "package:ciyue/viewModels/audio.dart";
import "package:path/path.dart";
import "package:path_provider/path_provider.dart";

/// Extensions recognised as pronunciation packs.
///
/// `.mdd` is the MDict resource container. `.zip` and `.zips` are plain
/// archives — the latter being GoldenDict's pronunciation pack extension —
/// read through the archive's own index instead of a database table.
const audioPackExtensions = ["mdd", "zip", "zips"];

Future<List<String>> findAudioPackFilesOnAndroid(String? directory) async {
  final documentsDir = Directory(
    directory ?? join((await getApplicationSupportDirectory()).path, "audios"),
  );
  final files = <String>[];
  for (final extension in const [...audioPackExtensions, "lsa", "dat"]) {
    await findAllFileByExtension(documentsDir, files, extension);
  }
  return files;
}

/// Plays raw audio bytes and reports whether the platform accepted them.
///
/// A `false` return means the device has no decoder for this stream, which is
/// how pack audio in an unsupported format (Ogg Speex, for instance) behaves:
/// the bytes are there, the tap lands, and nothing is ever heard.
Future<bool> playSound(
  Uint8List audio,
  String mimeType, {
  String? label,
}) async {
  if (AudioModel.instance != null) {
    return AudioModel.instance!.playAudioBytes(audio, mimeType, label: label);
  }

  final player = AudioPlayer();
  try {
    await player.setSourceBytes(audio, mimeType: mimeType);
    await player.resume();
    player.onPlayerComplete.listen((event) {
      unawaited(_stopAndRelease(player));
    });
    return true;
  } catch (e) {
    talker.error("Failed to play audio bytes ($mimeType)", e);
    // The player is still mid-prepare on the native side when a format the
    // device cannot decode times out; stop it before releasing so the plugin
    // is not left touching a freed player.
    await _stopAndRelease(player);
    return false;
  }
}

Future<void> _stopAndRelease(AudioPlayer player) async {
  try {
    await player.stop();
    await player.release();
  } catch (_) {}
}

Future<void> playSoundOfWord(
  String word,
  List<MddAudioListData> mddAudioList,
) async {
  if (AudioModel.instance != null) {
    await AudioModel.instance!.playWord(word, mddList: mddAudioList);
    return;
  }

  final hit = await findPackAudio(
    word,
    mddAudioList,
    settings.pronunciationMode,
  );
  if (hit != null) {
    await playSound(
      hit.data,
      pronunciationMimeType(hit.key, hit.data),
      label: word,
    );
    return;
  }

  if (settings.pronunciationMode == PronunciationMode.packOnly ||
      Platform.isLinux ||
      ttsDisabledByCommandLine) {
    return;
  }

  if (Platform.isWindows) {
    await TtsHelper.toggleSpeak(word);
    return;
  }
  await flutterTts.speak(playbackText(word));
}
