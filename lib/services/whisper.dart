import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:isolate";
import "dart:typed_data";

import "package:archive/archive_io.dart";
import "package:ciyue/services/nemotron.dart";
import "package:ciyue/services/persian_recognition.dart";
import "package:crypto/crypto.dart";
import "package:sherpa_onnx/sherpa_onnx.dart" as sherpa;

enum SpeechModel {
  shenavaFull(
    "Shenava Koochik FP32 · 438 MiB",
    "34a045797b95371b791ca86e336198d27ae7fe6320b37f2615889bb97d134439",
  ),
  shenava(
    "Shenava Koochik · 95 MiB",
    "45847bbd09aa895770e94a1eedb0866e357b60679155ffd05dc21e480d5c4d3b",
  ),
  tiny(
    "Tiny · 111 MiB",
    "c46116994e539aa165266d96b325252728429c12535eb9d8b6a2b10f129e66b1",
  ),
  small(
    "Small · 610 MiB",
    "486a46afbb7ba798507190ffe02fea2dd726049af212e774537efac6afb210a6",
  );

  const SpeechModel(this.label, this.digest);
  final String label, digest;
  bool get isPersian => this == shenava || this == shenavaFull;
  String get model => switch (this) {
    SpeechModel.shenavaFull =>
      "sherpa-onnx-nemo-ctc-fa-shenava-koochik-v1.0-non-streaming-2026-06-26",
    SpeechModel.shenava => "sherpa-onnx-nemo-ctc-fa-shenava-koochik-v1.0-non-streaming-int8-2026-06-26",
    _ => "sherpa-onnx-whisper-$name",
  };
  List<String> get files => switch (this) {
    SpeechModel.shenavaFull => const ["model.onnx", "tokens.txt"],
    SpeechModel.shenava => const ["model.int8.onnx", "tokens.txt"],
    _ => _files,
  };
  String archivePath(String file) => "$model/${isPersian ? "" : "$name-"}$file";
}

SpeechModel installedPersianModel(String root, {bool preferFull = false}) {
  final light = SpeechModel.shenava;
  final full = SpeechModel.shenavaFull;
  if ((preferFull || !hasSpeechModel("$root/${light.model}", light)) &&
      hasSpeechModel("$root/${full.model}", full)) {
    return full;
  }
  return light;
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
    persian:
        (useShenava ?? true) &&
        (ready(SpeechModel.shenava) || ready(SpeechModel.shenavaFull)),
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
          if (bytes >
              (size == SpeechModel.small
                      ? 620
                      : size == SpeechModel.shenavaFull
                      ? 480
                      : 120) *
                  1024 *
                  1024) {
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

typedef SpeechResult = ({String text, String language});

sherpa.OfflineRecognizer _openModel(
  String dir,
  String language, {
  bool persian = false,
}) {
  sherpa.initBindings();
  return sherpa.OfflineRecognizer(
    sherpa.OfflineRecognizerConfig(
      model: persian
          ? sherpa.OfflineModelConfig(
              debug: false,
              numThreads: 2,
              tokens: "$dir/tokens.txt",
              nemoCtc: sherpa.OfflineNemoEncDecCtcModelConfig(
                model: File("$dir/model.int8.onnx").existsSync()
                    ? "$dir/model.int8.onnx"
                    : "$dir/model.onnx",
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

SpeechResult _decode(
  sherpa.OfflineRecognizer model,
  Int16List pcm, {
  bool persian = false,
  PersianLexicon? lexicon,
}) {
  final samples = Float32List(pcm.length);
  for (var i = 0; i < pcm.length; i++) {
    samples[i] = pcm[i] / 32768;
  }
  SpeechResult read(int rate) {
    final st = model.createStream();
    try {
      st.acceptWaveform(samples: samples, sampleRate: rate);
      model.decode(st);
      final r = model.getResult(st);
      return (text: r.text.trim(), language: persian ? "fa" : r.lang);
    } finally {
      st.free();
    }
  }

  final primary = read(16000);
  if (!persian) return primary;
  // Retry at a slightly slower playback speed only for short, uncertain
  // turns. Never replace the first transcript solely on a lexicon miss.
  final text = lexicon != null && pcm.length <= 16000 * 18
      ? lexicon.refine(primary.text, () => read(15000).text)
      : primary.text;
  return (text: formatPersianRecognition(text), language: "fa");
}

Future<SpeechResult> _whisper(String dir, Int16List pcm, String language) =>
    Isolate.run(() {
      final model = _openModel(dir, language);
      try {
        return _decode(model, pcm);
      } finally {
        model.free();
      }
    });

// Keep native handles on their owning isolate. Each utterance still gets
// its own stream, so no audio or recognition state crosses turn boundaries.
Future<void> _shenava((SendPort, String, Uint8List?) args) async {
  final (reply, dir, data) = args;
  final requests = ReceivePort();
  sherpa.OfflineRecognizer? model;
  try {
    final lexicon = data == null
        ? null
        : PersianLexicon(utf8.decode(gzip.decode(data)).split("\n").toSet());
    model = _openModel(dir, "fa", persian: true);
    reply.send(requests.sendPort);
    await for (final pcm in requests) {
      if (pcm == null) break;
      reply.send(
        _decode(model, pcm as Int16List, persian: true, lexicon: lexicon),
      );
    }
  } catch (error, stack) {
    reply.send((error.toString(), stack.toString()));
  } finally {
    requests.close();
    model?.free();
  }
}

typedef LexiconLoader = Future<Uint8List?> Function();

class _Worker {
  _Worker(this.loadLexicon);
  final LexiconLoader? loadLexicon;
  final _port = ReceivePort();
  late final _events = StreamIterator<dynamic>(_port);
  SendPort? _requests;

  Future<Object> _next() async {
    if (!await _events.moveNext() || _events.current == null) {
      throw StateError("Shenava worker exited");
    }
    final Object value = _events.current;
    if (value case (final String message, final String stack)) {
      Error.throwWithStackTrace(
        StateError(message),
        StackTrace.fromString(stack),
      );
    }
    return value;
  }

  Future<void> prepare(String dir) async {
    if (_requests == null) {
      await Isolate.spawn(_shenava, (
        _port.sendPort,
        dir,
        await loadLexicon?.call(),
      ), onExit: _port.sendPort);
      _requests = await _next() as SendPort;
    }
  }

  Future<SpeechResult> decode(String dir, Int16List pcm) async {
    await prepare(dir);
    _requests!.send(pcm);
    return await _next() as SpeechResult;
  }

  void close() {
    _requests?.send(null);
    _port.close();
    unawaited(_events.cancel());
  }
}

class SpeechSession {
  SpeechSession({this.loadLexicon});
  final LexiconLoader? loadLexicon;

  // Bound native memory even if the conversation page stays open.
  Timer? _idle;
  _Worker? _worker;
  String? _path;
  Future<void> _tail = Future.value();
  bool _closed = false;

  _Worker _acquire(String path) {
    _idle?.cancel();
    if (_path != path) _release();
    _path = path;
    return _worker ??= _Worker(loadLexicon);
  }

  // Overlap cold startup with microphone capture. A failed preload is
  // retried by decodeSpeech, where the UI can report a persistent error.
  Future<void> preparePersian(String path) {
    return _tail = _tail.then((_) async {
      if (_closed) return;
      try {
        await _acquire(path).prepare(path);
        _idle = Timer(const Duration(minutes: 2), _release);
      } catch (_) {
        _release();
      }
    });
  }

  Future<SpeechResult> decodeSpeech(
    String dir,
    Int16List pcm,
    String language, {
    String? persianDir,
    bool Function()? isCancelled,
  }) {
    if (_closed) return Future.error(StateError("Speech session closed"));
    final turn = _tail.then((_) async {
      if (_closed) throw StateError("Speech session closed");
      if (isCancelled?.call() == true) throw StateError("Turn cancelled");
      if (language != "fa" || persianDir == null) {
        final draft = await _whisper(dir, pcm, language);
        if (language.isNotEmpty ||
            draft.language != "fa" ||
            persianDir == null) {
          return draft;
        }
      }
      if (_closed) throw StateError("Speech session closed");
      if (isCancelled?.call() == true) throw StateError("Turn cancelled");
      final worker = _acquire(persianDir);
      try {
        final result = await worker.decode(persianDir, pcm);
        _idle = Timer(const Duration(minutes: 2), _release);
        return result;
      } catch (_) {
        _release();
        rethrow;
      }
    });
    _tail = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  void _release() {
    _idle?.cancel();
    _worker?.close();
    _worker = null;
  }

  Future<void> close() async {
    _closed = true;
    await _tail;
    _release();
  }
}

typedef LectureWorkerArgs = (SendPort, String, String, bool, bool);

class LectureDecoder {
  LectureDecoder(
    this.dir,
    this.language,
    this.persian, {
    this.nemotron = false,
    this.worker = _serve,
  });

  final void Function(LectureWorkerArgs) worker;
  final bool nemotron;
  final String dir, language;
  final bool persian;
  ReceivePort? _responses;
  StreamIterator<dynamic>? _messages;
  SendPort? _input;
  bool _closed = false;

  // LectureQueue serializes calls. Keep each worker's error and exit messages
  // on its own port so an interim failure cannot poison the next caption.
  Future<String> decode(Int16List samples) async {
    if (_closed) return "";
    final responses = _responses ??= ReceivePort();
    final messages = _messages ??= StreamIterator<dynamic>(responses);
    try {
      if (_input == null) {
        final reply = responses.sendPort;
        await Isolate.spawn<LectureWorkerArgs>(
          worker,
          (reply, dir, language, persian, nemotron),
          onExit: reply,
          onError: reply,
        );
        if (!await messages.moveNext() || messages.current is! SendPort) {
          throw StateError("Speech worker unavailable");
        }
        _input = messages.current as SendPort;
        if (_closed) {
          _reset();
          return "";
        }
      }
      _input!.send(samples);
      if (!await messages.moveNext() || messages.current is! String) {
        throw StateError("Speech decoding failed");
      }
      return messages.current as String;
    } catch (_) {
      _reset();
      if (_closed) return "";
      rethrow;
    }
  }

  void _reset() {
    _input?.send(null);
    _input = null;
    _responses?.close();
    _responses = null;
    _messages = null;
  }

  void close() {
    _closed = true;
    // During startup wait for the handshake so we can shut the worker down.
    if (_input != null) _reset();
  }

  static Future<void> _serve(LectureWorkerArgs args) async {
    final (reply, dir, language, persian, nemotron) = args;
    final nemo = nemotron ? NemotronPersian(dir) : null;
    final model = nemotron ? null : _openModel(dir, language, persian: persian);
    final input = ReceivePort();
    try {
      reply.send(input.sendPort);
      await for (final samples in input) {
        if (samples == null) break;
        reply.send(
          nemo?.decode(samples as Int16List) ??
              _decode(model!, samples as Int16List, persian: persian).text,
        );
      }
    } finally {
      input.close();
      nemo?.free();
      model?.free();
    }
  }
}
