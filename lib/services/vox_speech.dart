import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/services/vox_word_cache.dart";
import "package:crypto/crypto.dart";
import "package:path_provider/path_provider.dart";
import "package:shared_preferences/shared_preferences.dart";

class VoxSpeech {
  static const key = "voxSpeechV1";
  static const limit = 4 * 1024 * 1024;
  static int _epoch = 0;
  static final _clients = <HttpClient>{};

  static Uri? endpoint(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !["", "/"].contains(uri.path)) {
      return null;
    }
    if (uri.scheme != "https" &&
        !(uri.scheme == "http" && ["127.0.0.1", "::1"].contains(uri.host))) {
      return null;
    }
    return uri.replace(path: "/v1/speech");
  }

  static bool english(String text, String? language) =>
      (language == null ||
          language.isEmpty ||
          language.toLowerCase().split(RegExp("[-_]")).first == "en") &&
      RegExp("[a-zA-Z]").hasMatch(text) &&
      !RegExp(r"[^\x20-\x7e\s‘’“”–—…]").hasMatch(text);

  static bool wav(Uint8List data) => duration(data) != null;

  // The companion emits uncompressed PCM16. Skip padded metadata chunks.
  static Duration? duration(Uint8List data) {
    if (data.length < 44 || data.length > limit) return null;
    final view = ByteData.sublistView(data);
    int u32(int i) => view.getUint32(i, Endian.little);
    int u16(int i) => view.getUint16(i, Endian.little);
    if (view.getUint32(0) != 0x52494646 ||
        u32(4) != data.length - 8 ||
        view.getUint32(8) != 0x57415645) {
      return null;
    }
    int rate = 0, frame = 0, size = 0;
    for (int offset = 12; offset < data.length;) {
      if (offset + 8 > data.length) return null;
      final tag = view.getUint32(offset);
      final length = u32(offset + 4);
      final start = offset + 8;
      offset = start + length + (length & 1);
      if (offset > data.length) return null;
      if (tag == 0x666d7420) {
        // fmt
        if (length < 16 ||
            rate != 0 ||
            u16(start) != 1 ||
            u16(start + 14) != 16) {
          return null;
        }
        frame = u16(start + 2) * 2;
        rate = u32(start + 4);
        if ((frame != 2 && frame != 4) ||
            rate < 8000 ||
            rate > 192000 ||
            u16(start + 12) != frame ||
            u32(start + 8) != rate * frame) {
          return null;
        }
      } else if (tag == 0x64617461) {
        // data
        if (frame == 0 || size != 0 || length == 0 || length % frame != 0) {
          return null;
        }
        size = length;
      }
    }
    if (size == 0) return null;
    return Duration(
      microseconds: (size * Duration.microsecondsPerSecond / (rate * frame))
          .ceil(),
    );
  }

  static final _cache = VoxWordCache(
    () async =>
        Directory("${(await getTemporaryDirectory()).path}/ciyue-vox-v1"),
    limit: limit,
    valid: wav,
  );

  static void invalidate() {
    _epoch++;
    for (final client in _clients) {
      client.close(force: true);
    }
  }

  // False means preferences were saved but old audio could not be removed.
  static Future<bool> saveSettings(List<String> values) async {
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getStringList(key);
    final changed =
        old == null ||
        old.length != 5 ||
        old.first != values.first ||
        old.last != values.last;
    final disabled = values.last == "0";
    if (changed && !disabled) await clear();
    invalidate();
    if (!await prefs.setStringList(key, values)) {
      throw StateError("preferences");
    }
    if (changed && disabled && old != null) {
      try {
        await clear();
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  static Future<void> clear() async {
    invalidate();
    await _cache.clear();
  }

  /// Acknowledging resume does not guarantee that the audio clock advanced.
  static Future<bool> playConversation({
    required Future<void> completed,
    required Stream<Duration> positions,
    required Future<void> Function() resume,
    required bool Function() current,
    required Duration timeout,
  }) async {
    final result = Completer<bool>();
    var started = false;
    void finish(bool handled) {
      if (!result.isCompleted) result.complete(handled || !current());
    }

    void failed(Object _) => finish(started);
    var deadline = Timer(const Duration(seconds: 4), () => finish(false));
    final subscription = positions.listen((position) {
      if (result.isCompleted || started || position <= Duration.zero) return;
      started = true;
      deadline.cancel();
      deadline = Timer(timeout, () => finish(true));
    }, onError: failed);
    try {
      // Short clips may finish before the first position update.
      unawaited(completed.then((_) => finish(true), onError: failed));
      unawaited(Future<void>.sync(resume).catchError(failed));
      return await result.future;
    } finally {
      deadline.cancel();
      await subscription.cancel();
    }
  }

  static Future<Uint8List?> synthesize(
    String input,
    String? language, {
    required bool conversation,
    required bool Function() current,
  }) async {
    final text = input.trim();
    if (text.length > 400 || !english(text, language)) return null;
    final epoch = _epoch;
    bool active() => current() && epoch == _epoch;
    HttpClient? client;
    Timer? cancellation;
    try {
      final prefs = await SharedPreferences.getInstance();
      final options = prefs.getStringList(key);
      if (options == null ||
          options.length != 5 ||
          options[conversation ? 2 : 1] != "true") {
        return null;
      }
      final uri = endpoint(options.first);
      if (uri == null || !active()) return null;
      final voice = options[3];
      if (!["neutral", "female", "male"].contains(voice)) return null;
      final payload = jsonEncode({"text": text, "voice": voice});
      final mb = int.tryParse(options[4]) ?? 0;
      String? cacheKey;
      if (!conversation && [16, 64, 128].contains(mb)) {
        cacheKey = sha256.convert(utf8.encode("$uri\n$payload")).toString();
        final cached = await _cache.read(cacheKey, active);
        if (cached != null && active()) return cached;
      }
      if (!active()) return null;
      final http = HttpClient();
      client = http;
      _clients.add(http);
      cancellation = Timer.periodic(const Duration(milliseconds: 200), (timer) {
        if (active()) return;
        timer.cancel();
        http.close(force: true);
      });
      Future<Uint8List> fetch() async {
        final request = await http.postUrl(uri);
        request.followRedirects = false;
        request.headers.contentType = ContentType.json;
        if (!active()) throw const FormatException();
        final body = utf8.encode(payload);
        request.contentLength = body.length;
        request.add(body);
        final response = await request.close();
        if (response.statusCode != 200 ||
            response.headers.contentType?.mimeType != "audio/wav" ||
            response.contentLength > limit) {
          throw const FormatException();
        }
        final bytes = BytesBuilder();
        await for (final part in response) {
          if (!active() || bytes.length + part.length > limit) {
            throw const FormatException();
          }
          bytes.add(part);
        }
        return bytes.takeBytes();
      }

      final data = await fetch().timeout(const Duration(seconds: 15));
      if (!active() || !wav(data)) return null;
      if (cacheKey != null) {
        await _cache.save(cacheKey, data, mb * 1024 * 1024, active);
      }
      return active() ? data : null;
    } catch (_) {
      return null;
    } finally {
      cancellation?.cancel();
      _clients.remove(client);
      client?.close(force: true);
    }
  }
}
