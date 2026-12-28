import "dart:convert";
import "dart:io";
import "dart:typed_data";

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

  static Future<void> _pending = Future<void>.value();

  static Future<void> _serialize(Future<void> Function() action) {
    final next = _pending.then((_) => action());
    // Keep the queue usable even if this caller receives a filesystem error.
    _pending = next.catchError((Object _) {});
    return next;
  }

  static Future<Directory> _folder() async =>
      Directory("${(await getTemporaryDirectory()).path}/ciyue-vox-v1");

  static void invalidate() {
    _epoch++;
    for (final client in _clients) {
      client.close(force: true);
    }
  }

  static Future<void> clear() async {
    invalidate();
    await _serialize(() async {
      final dir = await _folder();
      if (await dir.exists()) await dir.delete(recursive: true);
    });
  }

  static Future<void> _save(
    File file,
    Uint8List data,
    int mb,
    bool Function() active,
  ) async {
    if (!active()) return;
    final dir = file.parent;
    await dir.create(recursive: true);
    final files = <({File file, FileStat stat})>[];
    await for (final f in dir.list(followLinks: false)) {
      if (f is File && f.path != file.path) {
        files.add((file: f, stat: await f.stat()));
      }
    }
    files.sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
    var total = files.fold(data.length, (sum, f) => sum + f.stat.size);
    for (final item in files) {
      if (total <= mb * 1024 * 1024 || !active()) break;
      await item.file.delete();
      total -= item.stat.size;
    }
    if (!active()) return;
    final temp = File("${file.path}.part");
    try {
      await temp.writeAsBytes(data);
      if (active()) await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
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
    try {
      final prefs = await SharedPreferences.getInstance();
      final options = prefs.getStringList(key);
      if (options == null || options[conversation ? 2 : 1] != "true") {
        return null;
      }
      final uri = endpoint(options.first);
      if (uri == null || !active()) return null;
      final payload = jsonEncode({"text": text, "voice": options[3]});
      final mb = int.parse(options[4]);
      File? file;
      if (!conversation && [16, 64, 128].contains(mb)) {
        final hash = sha256.convert(utf8.encode("$uri\n$payload"));
        file = File("${(await _folder()).path}/$hash.wav");
        if (await file.exists() && await file.length() <= limit) {
          final data = await file.readAsBytes();
          if (wav(data) && active()) return data;
        }
      }
      if (!active()) return null;
      final http = HttpClient();
      client = http;
      _clients.add(http);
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
      final destination = file;
      if (destination != null) {
        try {
          await _serialize(() => _save(destination, data, mb, active));
        } on FileSystemException {
          /* Playback can continue. */
        }
      }
      return active() ? data : null;
    } catch (_) {
      return null;
    } finally {
      _clients.remove(client);
      client?.close(force: true);
    }
  }
}
