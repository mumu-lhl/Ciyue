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

  static bool wav(Uint8List data) =>
      data.length > 44 &&
      data.length <= limit &&
      ascii.decode(data.sublist(0, 4), allowInvalid: true) == "RIFF" &&
      ascii.decode(data.sublist(8, 12), allowInvalid: true) == "WAVE";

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
    final dir = await _folder();
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  static Future<void> _save(
    File file,
    Uint8List data,
    int mb,
    int epoch,
  ) async {
    final dir = file.parent;
    await dir.create(recursive: true);
    final files = <({File file, FileStat stat})>[];
    await for (final f in dir.list(followLinks: false)) {
      if (f is File) files.add((file: f, stat: await f.stat()));
    }
    files.sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
    var total = files.fold(data.length, (sum, f) => sum + f.stat.size);
    for (final item in files) {
      if (total <= mb * 1024 * 1024 || epoch != _epoch) break;
      await item.file.delete();
      total -= item.stat.size;
    }
    if (epoch == _epoch) await file.writeAsBytes(data);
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
        request.add(utf8.encode(payload));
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
      if (file != null) {
        try {
          await _save(file, data, mb, epoch);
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
