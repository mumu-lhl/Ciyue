import "dart:io";

import "package:archive/archive.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/models/audio.dart";
import "package:ciyue/viewModels/audio.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("audio signatures override misleading extensions", () {
    expect(pronunciationMimeType("a.spx", "ID3".codeUnits), "audio/mpeg");
    expect(pronunciationMimeType("a.mp3", "OggS".codeUnits), "audio/ogg");
    expect(pronunciationMimeType("a", "RIFF0000WAVE".codeUnits), "audio/wav");
    expect(pronunciationMimeType("a.mp3", [1]), "audio/mpeg");
  });

  test(
    "ZIP pronunciation respects TTS only, empty files and pack order",
    () async {
      final dir = await Directory.systemTemp.createTemp("ciyue_audio");
      addTearDown(() => dir.delete(recursive: true));
      final packs = <MddAudioListData>[];
      for (final id in [1, 2]) {
        final archive = Archive()
          ..addFile(ArchiveFile("apple.spx", 0, <int>[]))
          ..addFile(ArchiveFile("apple.mp3", 1, [id]));
        final file = File("${dir.path}/$id.zip");
        await file.writeAsBytes(ZipEncoder().encode(archive));
        addTearDown(() => closeZipAudioReader(file.path));
        packs.add(
          MddAudioListData(id: id, path: file.path, title: "test", order: id),
        );
      }
      expect(
        await findPackAudio("apple", packs, PronunciationMode.ttsOnly),
        isNull,
      );
      final hit = await findPackAudio(
        "apple",
        packs,
        PronunciationMode.packOnly,
      );
      expect(hit?.data, [1]);
      final reverse = await findPackAudio(
        "apple",
        packs.reversed.toList(),
        PronunciationMode.packFirst,
      );
      expect(reverse?.data, [2]);
    },
  );

  test("pronunciation key candidates try .spx, then .mp3 and .wav", () {
    // MDict stores resource keys with a leading backslash; some packs written
    // by other tools omit it, so both spellings are tried, backslash first.
    expect(pronunciationKeyCandidates("apple"), [
      r"\apple.spx",
      r"\apple.mp3",
      r"\apple.wav",
      "apple.spx",
      "apple.mp3",
      "apple.wav",
    ]);
  });

  test("resourceKeyStem strips the leading separator and extension", () {
    expect(resourceKeyStem(r"\apple.mp3"), "apple");
    expect(resourceKeyStem("apple.mp3"), "apple");
    expect(resourceKeyStem(r"/Apple.SPX"), "apple");
    expect(resourceKeyStem(r"\ID4105989.spx"), "id4105989");
  });

  test("pronunciation modes and results are distinct", () {
    expect(PronunciationMode.values, hasLength(3));
    expect(PronunciationResult.values, [
      PronunciationResult.pack,
      PronunciationResult.tts,
      PronunciationResult.online,
      PronunciationResult.cancelled,
      PronunciationResult.unavailable,
    ]);
  });
}
