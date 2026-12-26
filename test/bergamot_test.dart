import "package:ciyue/services/bergamot/local_engine.dart";
import "package:ciyue/services/bergamot/language_packs.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("route via English only when necessary", () {
    expect(translationRoute("fa-IR", "fa"), isEmpty);
    expect(translationRoute("en", "fa"), ["en-fa"]);
    expect(translationRoute("fa", "zh_TW"), ["fa-en", "en-zh_hant"]);
  });
  test("catalogue has a reverse route and pinned model assets", () {
    final names = <String>{};
    for (final entry in modelCatalogue.entries) {
      expect(modelCatalogue, contains(entry.key.split("-").reversed.join("-")));
      for (final f in entry.value) {
        expect(names.add(f.name), isTrue);
        expect(f.digest, matches(RegExp(r"^[a-f0-9]{64}$")));
        expect(f.url, startsWith("https://"));
        expect(f.bytes, greaterThan(0));
      }
    }
  });
}
