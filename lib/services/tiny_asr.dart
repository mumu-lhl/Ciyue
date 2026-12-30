import "dart:async";

import "package:flutter/foundation.dart"
    show defaultTargetPlatform, TargetPlatform;

import "dart:typed_data";

import "package:flutter/services.dart" show MethodChannel;
import "package:ciyue/services/tiny_transcript.dart";

const _channel = MethodChannel("ciyue/conversation");

Future<bool> tinyAvailable() async {
  if (defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _channel.invokeMethod<bool>("tinyAvailable") ?? false;
  } catch (_) {
    return false;
  }
}

Future<TinyTranscript> tinyDecode(
  Uint8List pcm,
  String language, {
  bool search = false,
}) async {
  final wire = await _channel
      .invokeMethod<String>("tinyDecode", {
        "pcm": pcm,
        "language": language,
        if (search) "search": true,
      })
      .timeout(const Duration(seconds: 30));
  return TinyTranscript.parse(wire!, language, pcm.length ~/ 32);
}

Future<void> cancelTinySearch() => _channel.invokeMethod<void>("cancelSearch");

Future<String> tinySearchWord({bool Function()? cancelled}) async {
  final pcm = await _channel
      .invokeMethod<Uint8List>("searchCapture")
      .timeout(
        const Duration(seconds: 30),
        onTimeout: () async {
          if (cancelled?.call() != true) await cancelTinySearch();
          return null;
        },
      );
  if (pcm == null || cancelled?.call() == true) return "";
  final TinyTranscript result;
  try {
    result = await tinyDecode(pcm, "auto", search: true);
  } on TimeoutException {
    if (cancelled?.call() != true) await cancelTinySearch();
    rethrow;
  }
  return result.text.replaceFirst(RegExp(r"[.,!?،؟؛۔]+$"), "").trim();
}
