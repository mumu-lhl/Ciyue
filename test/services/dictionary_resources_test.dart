import "package:ciyue/services/dictionary_resources.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final base = Uri.parse("https://dictionary.example/entry");
  test("resource redirects must preserve the full HTTPS origin", () {
    expect(
      DictionaryResources.permitted(base.resolve("../asset"), base),
      isTrue,
    );
    for (final url in [
      "http://dictionary.example/asset",
      "https://dictionary.example:444/asset",
      "https://dictionary.example.evil.example/asset",
      "https://user@dictionary.example/asset",
      "file:///asset",
      "data:text/plain,abc",
    ]) {
      expect(DictionaryResources.permitted(Uri.parse(url), base), isFalse);
    }
  });

  test(
    "blocked hosts and closed pages cannot start resource requests",
    () async {
      final hosts = <String>[];
      final loader = DictionaryResources(base, (host) async {
        hosts.add(host);
        return true;
      });
      final asset = Uri.parse("https://ads.example/asset");
      expect(await loader.load(asset, "POST", {}), isNull);
      expect(await loader.load(asset, "GET", {}), isNull);
      loader.close();
      expect(await loader.load(asset, "GET", {}), isNull);
      expect(hosts, ["ads.example"]);
    },
  );
}
