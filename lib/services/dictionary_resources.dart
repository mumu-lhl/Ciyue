import "dart:io";
import "dart:typed_data";

typedef DictionaryResource = ({
  Uint8List data,
  String mime,
  String? encoding,
  Map<String, String> headers,
});

/// WebView only intercepts the first URL of a subresource. Never hand a
/// failed load back to WebView, which would retry with redirects enabled.
class DictionaryResources {
  DictionaryResources(this.origin, this.blocked);

  final Uri origin;
  final Future<bool> Function(String) blocked;
  final _clients = <HttpClient>{};
  bool _closed = false;

  void close() {
    _closed = true;
    // Closing a client can complete a pending request and remove it here.
    for (final client in _clients.toList(growable: false)) {
      client.close(force: true);
    }
    _clients.clear();
  }

  static bool permitted(Uri url, Uri initial) =>
      url.scheme == "https" &&
      url.host.isNotEmpty &&
      url.userInfo.isEmpty &&
      url.origin == initial.origin;

  Future<DictionaryResource?> load(
    Uri initial,
    String method,
    Map<String, String> headers,
  ) async {
    if (_closed || method != "GET" || _clients.length >= 32) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    _clients.add(client);
    try {
      return await _fetch(
        client,
        initial,
        headers,
      ).timeout(const Duration(seconds: 15));
    } on Exception {
      return null;
    } finally {
      _clients.remove(client);
      client.close(force: true);
    }
  }

  Future<DictionaryResource?> _fetch(
    HttpClient client,
    Uri initial,
    Map<String, String> headers,
  ) async {
    final seen = <String>{};
    // WebUri from the plugin and Uri from resolve can hash differently.
    var url = Uri.parse(initial.toString()).removeFragment();
    for (var hop = 0; hop <= 5; hop++) {
      // Returning a different origin's bytes under the initial URL would
      // alias two security origins. Even an allowed host cannot do that.
      if (_closed || !permitted(url, initial) || !seen.add(url.toString())) {
        return null;
      }
      if (url.origin != origin.origin && await blocked(url.host)) return null;
      if (_closed) return null;
      final request = await client.getUrl(url);
      request.followRedirects = false;
      for (final header in headers.entries) {
        if (const {
          "accept",
          "accept-language",
          "user-agent",
          "origin",
        }.contains(header.key.toLowerCase())) {
          request.headers.set(header.key, header.value);
        }
      }
      final response = await request.close();
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null) return null;
        url = url.resolve(location).removeFragment();
        await response.listen(null).cancel();
        continue;
      }
      const maxBytes = 8 * 1024 * 1024;
      if (response.statusCode != 200 || response.contentLength > maxBytes) {
        return null;
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (_closed || bytes.length + chunk.length > maxBytes) return null;
        bytes.add(chunk);
      }
      final type = response.headers.contentType;
      final safeHeaders = <String, String>{"Cache-Control": "no-store"};
      response.headers.forEach((name, values) {
        if (const {
          "access-control-allow-origin",
          "cross-origin-resource-policy",
          "content-security-policy",
          "x-content-type-options",
          "x-frame-options",
          "content-disposition",
        }.contains(name.toLowerCase())) {
          safeHeaders[name] = values.join(", ");
        }
      });
      return (
        data: bytes.takeBytes(),
        mime: type?.mimeType ?? "application/octet-stream",
        encoding: type?.charset,
        headers: safeHeaders,
      );
    }
    return null;
  }
}
