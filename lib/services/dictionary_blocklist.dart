import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";
import "dart:isolate";

const _maxBytes = 8 * 1024 * 1024;
const _source =
    "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/wildcard/light.txt";

Set<String> parseDomains(String content) {
  final count = int.tryParse(
    RegExp(
          r"^# Number of entries: (\d+)",
          multiLine: true,
        ).firstMatch(content)?.group(1) ??
        "",
  );
  if (count == null ||
      count < 1000 ||
      count > 400000 ||
      !content.endsWith("\n")) {
    throw const FormatException();
  }
  final valid = RegExp(r"^\*\.[a-z0-9.-]+\.[a-z0-9-]+$");
  final result = <String>{};
  for (final line in const LineSplitter().convert(content)) {
    if (line.startsWith("#") || line.isEmpty) continue;
    if (line.length > 255 || !valid.hasMatch(line) || line.contains("..")) {
      throw const FormatException();
    }
    result.add(line.substring(2));
  }
  if (result.length != count) throw const FormatException();
  return result;
}

class DictionaryBlocklist {
  DictionaryBlocklist(this.directory);
  final String directory;
  Set<String> domains = const {};
  bool _busy = false;
  String get _path => "$directory/ciyue-light.txt";

  Future<void> load() async {
    final path = _path;
    try {
      domains = await Isolate.run(() {
        final file = File(path);
        if (file.lengthSync() > _maxBytes) throw const FormatException();
        return parseDomains(file.readAsStringSync());
      });
    } catch (_) {
      /* Keep the built-in rules if the cache is absent or damaged. */
    }
  }

  Future<void> update() async {
    if (_busy) throw StateError("Update in progress");
    _busy = true;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final bytes = await _download(client)
          .timeout(const Duration(seconds: 45));
      await install(bytes);
    } finally {
      client.close(force: true);
      _busy = false;
    }
  }

  Future<void> install(List<int> bytes) async {
    if (bytes.length > _maxBytes) throw const FormatException();
    final parsed = await Isolate.run(() => parseDomains(utf8.decode(bytes)));
    final temp = File("$_path.tmp");
    try {
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(_path);
      domains = parsed;
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  static Future<List<int>> _download(HttpClient client) async {
    final request = await client.getUrl(Uri.parse(_source));
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException("HTTP ${response.statusCode}");
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > _maxBytes) {
        throw const FormatException();
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }
}
