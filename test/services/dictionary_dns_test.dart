import "package:ciyue/services/dictionary_dns.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("off survives restart and keeps only local rules", () async {
    final mode = DictionaryDnsMode.restore(DictionaryDnsMode.off.name, true);
    expect(mode, DictionaryDnsMode.off);
    expect(DictionaryDnsMode.restore(null, true), DictionaryDnsMode.udp);
    expect(DictionaryDnsMode.restore(null, false), DictionaryDnsMode.https);
    final dns = DictionaryDns(mode: mode, domains: const {"ads.example"});
    addTearDown(dns.close);
    expect(await dns.blocked("cdn.ads.example"), isTrue);
    expect(await dns.blocked("doubleclick.net"), isTrue);
    expect(await dns.blocked("example.com"), isFalse);
    expect(dns.unavailable, isFalse);
  });
  test("DNS answers, negative answers and truncation", () {
    const q = [1, 97, 0, 0, 1, 0, 1];
    List<int> answer(List<int> ip) => [
      0,
      0,
      129,
      128,
      0,
      1,
      0,
      1,
      0,
      0,
      0,
      0,
      ...q,
      192,
      12,
      0,
      1,
      0,
      1,
      0,
      0,
      0,
      60,
      0,
      4,
      ...ip,
    ];
    expect(dnsBlocked(answer([0, 0, 0, 0]), q), isTrue);
    expect(dnsBlocked(answer([127, 0, 0, 1]), q), isTrue);
    expect(dnsBlocked(answer([93, 184, 216, 34]), q), isFalse);
    expect(
      dnsBlocked([0, 0, 129, 131, 0, 1, 0, 0, 0, 0, 0, 0, ...q], q),
      isTrue,
    );
    expect(() => dnsBlocked(answer([1]), q), throwsFormatException);
    for (final reply in [
      answer([0, 0, 0, 0])..[2] = 137, // Non-query opcode.
      answer([0, 0, 0, 0])..[20] = 19, // Self-referencing name.
      answer([0, 0, 0, 0])..[30] = 3, // Invalid A record length.
    ]) {
      expect(() => dnsBlocked(reply, q), throwsFormatException);
    }
    expect(() => dnsBlocked([], q), throwsFormatException);
  });
  test("local block list uses domain boundaries", () async {
    final dns = DictionaryDns();
    addTearDown(dns.close);
    expect(await dns.blocked("Ads.DoubleClick.net."), isTrue);
    expect(await dns.blocked("127.0.0.1"), isFalse);
  });
}
