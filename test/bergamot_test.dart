import "dart:io";

import "package:crypto/crypto.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/services/bergamot/local_engine.dart";
import "package:ciyue/services/bergamot/language_packs.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("damaged runtime and models remain repairable", () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = File("${dir.path}/pack");
    final expected = {
      "pack": sha256.convert([1]).toString(),
    };
    expect(await validPackFiles(dir, expected), isFalse);
    await file.writeAsBytes([2]);
    expect(await validPackFiles(dir, expected), isFalse);
    await file.writeAsBytes([1]);
    expect(await validPackFiles(dir, expected), isTrue);
  });
  test(
    "offline source preserves equivalent languages without invoking Android",
    () async {
      expect(await offlineSource.batch(["a", "b"], "zh_HK", "zh_TW"), [
        "a",
        "b",
      ]);
    },
  );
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
