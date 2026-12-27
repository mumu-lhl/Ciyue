import "dart:async";
import "dart:io";
import "dart:isolate";
import "dart:typed_data";

import "package:archive/archive_io.dart";
import "package:crypto/crypto.dart";
import "package:sherpa_onnx/sherpa_onnx.dart" as sherpa;

enum SpeechModel {
  shenava("45847bbd09aa895770e94a1eedb0866e357b60679155ffd05dc21e480d5c4d3b"),
  tiny("c46116994e539aa165266d96b325252728429c12535eb9d8b6a2b10f129e66b1"),
  small("486a46afbb7ba798507190ffe02fea2dd726049af212e774537efac6afb210a6");

  const SpeechModel(this.digest);
  final String digest;
  String get model => this == shenava
      ? "sherpa-onnx-nemo-ctc-fa-shenava-koochik-v1.0-non-streaming-int8-2026-06-26"
      : "sherpa-onnx-whisper-$name";
  List<String> get files =>
      this == shenava ? const ["model.int8.onnx", "tokens.txt"] : _files;
  String archivePath(String file) =>
      "$model/${this == shenava ? "" : "$name-"}$file";
}

const _files = ["encoder.int8.onnx", "decoder.int8.onnx", "tokens.txt"];

Future<void> unpackSpeechModel(String path, SpeechModel size) async {
  final file = File("$path/download");
  if ((await sha256.bind(file.openRead()).first).toString() != size.digest) {
    throw const FormatException("Invalid speech archive");
  }
  final input = InputFileStream(file.path);
  try {
    final stream = BZip2Decoder().decodeLazy(input);
    TarDecoder().decodeStream(
      stream,
      keepEntries: false,
      throwOnError: true,
      callback: (entry) {
        if (!entry.isFile || entry.isSymbolicLink) return;
        for (final name in size.files) {
          if (entry.name != size.archivePath(name)) continue;
          final out = OutputFileStream("$path/$name");
          try {
            entry.writeContent(out);
          } finally {
            out.closeSync();
          }
        }
      },
    );
  } finally {
    input.closeSync();
  }
  if (!hasSpeechModel(path, size)) {
    throw const FormatException("Missing model files");
  }
  await file.delete();
}

// Only use models the user has already installed. An explicit switch to
// system recognition must survive reopening the conversation.
({SpeechModel? whisper, bool persian}) installedSpeechDefaults(
  String root, {
  String? whisperChoice,
  bool? useShenava,
}) {
  bool ready(SpeechModel size) => hasSpeechModel("$root/${size.model}", size);
  final selected = switch (whisperChoice) {
    null || "small" => SpeechModel.small,
    "tiny" => SpeechModel.tiny,
    _ => null,
  };
  return (
    whisper: selected != null && ready(selected) ? selected : null,
    persian: (useShenava ?? true) && ready(SpeechModel.shenava),
  );
}

bool hasSpeechModel(String path, SpeechModel size) =>
    size.files.every((name) => File("$path/$name").existsSync());

Future<void> _extract(String path, SpeechModel size) =>
    Isolate.run(() => unpackSpeechModel(path, size));

Future<void> installSpeechModel(
  String path,
  HttpClient client,
  SpeechModel size,
  bool Function() cancelled,
) async {
  final dir = Directory(path);
  final tmp = await dir.parent.createTemp("whisper-");
  try {
    final response = await (await client.getUrl(
      Uri.https(
        "github.com",
        "/k2-fsa/sherpa-onnx/releases/download/asr-models/${size.model}.tar.bz2",
      ),
    )).close();
    if (response.statusCode != 200) {
      throw const HttpException("Speech model download failed");
    }
    var bytes = 0;
    await response
        .timeout(const Duration(seconds: 45))
        .map((chunk) {
          bytes += chunk.length;
          if (bytes > (size == SpeechModel.small ? 620 : 120) * 1024 * 1024) {
            throw const FormatException("Oversized download");
          }
          return chunk;
        })
        .pipe(File("${tmp.path}/download").openWrite());
    if (cancelled()) return;
    await _extract(tmp.path, size);
    if (cancelled() || hasSpeechModel(path, size)) return;
    await tmp.rename(path);
  } finally {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  }
}

({String text, String language}) recognizeSpeech(
  String dir,
  Int16List pcm,
  String language, {
  bool persian = false,
}) {
  final model = _openModel(dir, language, persian);
  try {
    return _recognize(model, pcm, persian);
  } finally {
    model.free();
  }
}

sherpa.OfflineRecognizer _openModel(String dir, String language, bool persian) {
  sherpa.initBindings();
  return sherpa.OfflineRecognizer(
    sherpa.OfflineRecognizerConfig(
      model: persian
          ? sherpa.OfflineModelConfig(
              debug: false,
              numThreads: 2,
              tokens: "$dir/tokens.txt",
              nemoCtc: sherpa.OfflineNemoEncDecCtcModelConfig(
                model: "$dir/model.int8.onnx",
              ),
            )
          : sherpa.OfflineModelConfig(
              debug: false,
              modelType: "whisper",
              numThreads: 2,
              tokens: "$dir/tokens.txt",
              whisper: sherpa.OfflineWhisperModelConfig(
                encoder: "$dir/encoder.int8.onnx",
                decoder: "$dir/decoder.int8.onnx",
                task: "transcribe",
                language: language,
              ),
            ),
    ),
  );
}

({String text, String language}) _recognize(
  sherpa.OfflineRecognizer model,
  Int16List pcm,
  bool persian,
) {
  final st = model.createStream();
  try {
    final samples = Float32List(pcm.length);
    for (var i = 0; i < pcm.length; i++) {
      samples[i] = pcm[i] / 32768;
    }
    st.acceptWaveform(samples: samples, sampleRate: 16000);
    model.decode(st);
    final r = model.getResult(st);
    return (text: r.text.trim(), language: persian ? "fa" : r.lang);
  } finally {
    st.free();
  }
}

class LectureDecoder {
  LectureDecoder(this.dir, this.language, this.persian);
  final String dir, language;
  final bool persian;
  late final _responses = ReceivePort();
  late final _messages = StreamIterator<dynamic>(_responses);
  SendPort? _input;
  bool _closed = false;

  // LectureQueue serializes calls. Only PCM and text cross the isolate boundary.
  Future<String> decode(Int16List samples) async {
    if (_closed) return "";
    if (_input == null) {
      final reply = _responses.sendPort;
      try {
        await Isolate.spawn(
          _serve,
          (reply, dir, language, persian),
          onExit: reply,
          onError: reply,
        );
      } catch (_) {
        _responses.close();
        rethrow;
      }
      if (!await _messages.moveNext() || _messages.current is! SendPort) {
        _responses.close();
        throw StateError("Speech worker unavailable");
      }
      _input = _messages.current as SendPort;
      if (_closed) {
        _input!.send(null);
        _responses.close();
        return "";
      }
    }
    _input!.send(samples);
    if (!await _messages.moveNext() || _messages.current is! String) {
      throw StateError("Speech decoding failed");
    }
    return _messages.current as String;
  }

  void close() {
    _closed = true;
    _input?.send(null);
    if (_input != null) _responses.close();
  }

  static Future<void> _serve((SendPort, String, String, bool) args) async {
    final (reply, dir, language, persian) = args;
    final model = _openModel(dir, language, persian);
    final input = ReceivePort();
    try {
      reply.send(input.sendPort);
      await for (final samples in input) {
        if (samples == null) break;
        reply.send(_recognize(model, samples as Int16List, persian).text);
      }
    } finally {
      input.close();
      model.free();
    }
  }
}

Future<({String text, String language})> decodeSpeech(
  String dir,
  Int16List pcm,
  String language, {
  String? persianDir,
}) => Isolate.run(() {
  if (language == "fa" && persianDir != null) {
    return recognizeSpeech(persianDir, pcm, "fa", persian: true);
  }
  final draft = recognizeSpeech(dir, pcm, language);
  if (language.isEmpty && draft.language == "fa" && persianDir != null) {
    return recognizeSpeech(persianDir, pcm, "fa", persian: true);
  }
  return draft;
});
