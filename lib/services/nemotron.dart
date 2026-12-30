import "dart:typed_data";

import "package:sherpa_onnx/sherpa_onnx.dart" as sherpa;

/// Owned by one speech worker. Start a fresh stream for each independent window.
class NemotronPersian {
  NemotronPersian(String dir) {
    sherpa.initBindings();
    model = sherpa.OnlineRecognizer(
      sherpa.OnlineRecognizerConfig(
        enableEndpoint: false,
        model: sherpa.OnlineModelConfig(
          debug: false,
          tokens: "$dir/tokens.txt",
          transducer: sherpa.OnlineTransducerModelConfig(
            encoder: "$dir/encoder.int8.onnx",
            decoder: "$dir/decoder.int8.onnx",
            joiner: "$dir/joiner.int8.onnx",
          ),
        ),
      ),
    );
  }
  late final sherpa.OnlineRecognizer model;

  String decode(Int16List samples) {
    final input = nemotronInput(samples);
    if (input == null) return "";
    final stream = model.createStream();
    try {
      stream.setOption(key: "language", value: "fa-IR");
      stream.acceptWaveform(samples: input, sampleRate: 16000);
      stream.inputFinished();
      while (model.isReady(stream)) {
        model.decode(stream);
      }
      return model.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  }

  void free() => model.free();
}

/// Avoid feeding silence to the streaming decoder or dividing by zero.
Float32List? nemotronInput(Int16List samples) {
  var peak = 0;
  for (final sample in samples) {
    if (sample.abs() > peak) peak = sample.abs();
  }
  if (peak == 0) return null;
  // Half a second of lead-in and 1.5 s to flush streaming lookahead.
  final input = Float32List(samples.length + 32000);
  for (var i = 0; i < samples.length; i++) {
    input[8000 + i] = samples[i] * (0.9 / peak);
  }
  return input;
}
