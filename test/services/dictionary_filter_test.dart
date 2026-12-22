import "dart:convert";
import "dart:io";

import "package:ciyue/services/dictionary_blocklist.dart";
import "package:ciyue/services/dictionary_dns.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("offline rules survive a truncated update and restart", () async {
    final dir = await Directory.systemTemp.createTemp();
    try {
      final list = DictionaryBlocklist(dir.path);
      final rows = List.generate(1000, (i) => "*.ad$i.example\n").join();
      final text = "# Number of entries: 1000\n$rows";
      await list.install(utf8.encode(text));
      await expectLater(
        list.install(utf8.encode(text.substring(0, text.length - 20))),
        throwsFormatException,
      );
      final restored = DictionaryBlocklist(dir.path);
      await restored.load();
      expect(restored.domains.length, 1000);
      final dns = DictionaryDns(domains: restored.domains);
      expect(await dns.blocked("cdn.ad8.example"), isTrue);
      dns.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });
  test("UDP ignores mismatched transaction IDs", () async {
    final server = await RawDatagramSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    try {
      server.writeEventsEnabled = false;
      server.listen((event) {
        if (event != RawSocketEvent.read) return;
        final d = server.receive()!;
        final reply = [...d.data]
          ..[2] = 129
          ..[3] = 128;
        reply[0] ^= 1;
        server.send(reply, d.address, d.port);
        reply[0] ^= 1;
        reply[3] = 131;
        server.send(reply, d.address, d.port);
      });
      expect(
        await DictionaryDns.queryUdp(
          [1, 97, 0, 0, 1, 0, 1],
          server.address,
          port: server.port,
        ),
        isTrue,
      );
    } finally {
      server.close();
    }
  });
}
