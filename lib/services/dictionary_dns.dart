import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:math";

enum DictionaryDnsMode {
  https,
  udp,
  off;

  static DictionaryDnsMode restore(String? saved, bool legacyPlain) {
    if (saved == null) return legacyPlain ? udp : https;
    return values.firstWhere((mode) => mode.name == saved, orElse: () => off);
  }
}

/// A per-page filter. Never sends URLs, cookies or search terms to the resolver.
class DictionaryDns {
  DictionaryDns({this.mode = DictionaryDnsMode.https, this.domains = const {}});
  final DictionaryDnsMode mode;
  bool _closed = false;
  final Set<String> domains;
  final _clients = <HttpClient>{};
  final _pending = <String, Future<bool>>{};
  final _cache = <String, (DateTime, bool)>{};
  DateTime? _retry;
  bool get unavailable => _retry != null;
  void close() {
    _closed = true;
    // Closing a client can complete a pending request and remove it here.
    for (final client in _clients.toList(growable: false)) {
      client.close(force: true);
    }
    _clients.clear();
  }

  static const _ads = {
    "doubleclick.net",
    "googlesyndication.com",
    "googleadservices.com",
    "googletagservices.com",
    "adsystem.com",
    "amazon-adsystem.com",
    "adnxs.com",
    "criteo.com",
    "pubmatic.com",
    "rubiconproject.com",
    "taboola.com",
    "outbrain.com",
    "adsrvr.org",
    "openx.net",
  };

  Future<bool> blocked(String hostname) async {
    final host = hostname.toLowerCase().replaceFirst(RegExp(r"\.$"), "");
    if (host.length > 253) return false;
    var suffix = host;
    while (true) {
      if (_ads.contains(suffix) || domains.contains(suffix)) return true;
      final dot = suffix.indexOf(".");
      if (dot < 0) break;
      suffix = suffix.substring(dot + 1);
    }
    if (_closed || mode == DictionaryDnsMode.off) return false;
    if (!host.contains(".") ||
        host.length > 253 ||
        InternetAddress.tryParse(host) != null ||
        host.endsWith(".local") ||
        host.split(".").any((s) => !RegExp(r"^[a-z0-9-]{1,63}$").hasMatch(s))) {
      return false;
    }
    final now = DateTime.now();
    final cached = _cache[host];
    if (cached != null && cached.$1.isAfter(now)) return cached.$2;
    final pending = _pending[host];
    if (pending != null) return pending;
    if ((_retry?.isAfter(now) ?? false) || _pending.length >= 24) return false;
    return _pending.putIfAbsent(
      host,
      () => _resolve(host).whenComplete(() {
        unawaited(_pending.remove(host));
      }),
    );
  }

  Future<bool> _resolve(String host) async {
    try {
      final result = await _query(host);
      if (_cache.length >= 256) _cache.remove(_cache.keys.first);
      _cache[host] = (DateTime.now().add(const Duration(minutes: 2)), result);
      _retry = null;
      return result;
    } catch (_) {
      _retry = DateTime.now().add(const Duration(seconds: 30));
      return false;
    }
  }

  Future<bool> _plainQuery(List<int> question) async {
    for (final address in ["94.140.14.14", "94.140.15.15"]) {
      if (_closed) return false;
      try {
        return await queryUdp(question, InternetAddress(address));
      } on TimeoutException {
        continue;
      } on SocketException {
        continue;
      }
    }
    throw TimeoutException("Plain DNS unavailable");
  }

  static Future<bool> queryUdp(
    List<int> question,
    InternetAddress server, {
    int port = 53,
  }) async {
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    try {
      socket.writeEventsEnabled = false;
      final id = Random.secure().nextInt(65536);
      final packet = [
        id >> 8,
        id & 255,
        1,
        0,
        0,
        1,
        0,
        0,
        0,
        0,
        0,
        0,
        ...question,
      ];
      if (socket.send(packet, server, port) != packet.length) {
        throw const SocketException("DNS send failed");
      }
      final result = Completer<bool>();
      socket.listen(
        (event) {
          if (event != RawSocketEvent.read || result.isCompleted) return;
          final reply = socket.receive();
          if (reply == null || reply.address != server || reply.port != port) {
            return;
          }
          final data = reply.data;
          if (data.length < 12 ||
              data[0] != packet[0] ||
              data[1] != packet[1]) {
            return;
          }
          try {
            result.complete(dnsBlocked(data, question, id: id));
          } on FormatException {
            /* Ignore unrelated or malformed datagrams. */
          }
        },
        onError: (Object error) {
          if (!result.isCompleted) result.completeError(error);
        },
      );
      return await result.future.timeout(const Duration(milliseconds: 1200));
    } finally {
      socket.close();
    }
  }

  Future<bool> _query(String host) async {
    final question = <int>[
      for (final label in host.split(".")) ...[
        label.length,
        ...ascii.encode(label),
      ],
      0,
      0,
      1,
      0,
      1,
    ];
    if (mode == DictionaryDnsMode.udp) return _plainQuery(question);
    // Future.timeout alone leaves a stalled response stream alive.
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    _clients.add(client);
    try {
      return await _doh(client, question).timeout(const Duration(seconds: 3));
    } finally {
      _clients.remove(client);
      client.close(force: true);
    }
  }

  Future<bool> _doh(HttpClient client, List<int> question) async {
    final request = await client.postUrl(
      Uri.https("dns.adguard-dns.com", "/dns-query"),
    );
    request.followRedirects = false;
    request.headers.set("Accept", "application/dns-message");
    request.headers.set("Content-Type", "application/dns-message");
    final body = [0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, ...question];
    request.contentLength = body.length;
    request.add(body);
    final response = await request.close();
    final data = <int>[];
    await for (final chunk in response) {
      if (response.statusCode != 200 || data.length + chunk.length > 65535) {
        throw const FormatException();
      }
      data.addAll(chunk);
    }
    return dnsBlocked(data, question);
  }
}

/// Read A answers, including those following CNAMEs. Skip compressed names
/// without dereferencing pointers. Malformed replies trigger local filtering.
bool dnsBlocked(List<int> data, List<int> question, {int id = 0}) {
  int u16(int i) => data[i] * 256 + data[i + 1];
  if (data.length < 12 + question.length ||
      u16(0) != id ||
      (data[2] & 0xfa) != 0x80 ||
      u16(4) != 1 ||
      !List.generate(
        question.length,
        (i) => data[12 + i] == question[i],
      ).every((b) => b)) {
    throw const FormatException();
  }
  final code = data[3] & 15;
  if (code == 3) return true;
  if (code != 0) throw const FormatException();
  int i = 12 + question.length;
  for (int n = 0; n < u16(6); n++) {
    while (true) {
      if (i >= data.length) throw const FormatException();
      final size = data[i++];
      if (size == 0) break;
      if ((size & 192) == 192) {
        if (i >= data.length) throw const FormatException();
        final target = (size & 63) * 256 + data[i];
        if (target < 12 || target >= i - 1) throw const FormatException();
        i++;
        break;
      }
      if (size > 63) throw const FormatException();
      i += size;
    }
    if (i + 10 > data.length) throw const FormatException();
    final type = u16(i), cls = u16(i + 2), size = u16(i + 8);
    i += 10;
    if (i + size > data.length) throw const FormatException();
    if (type == 1 && cls == 1 && size != 4) throw const FormatException();
    if (type == 1 &&
        cls == 1 &&
        (u16(i) == 0 && u16(i + 2) == 0 ||
            u16(i) == 32512 && u16(i + 2) == 1)) {
      return true;
    }
    i += size;
  }
  return false;
}
