import "dart:io";

import "package:crypto/crypto.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/services/bergamot/local_engine.dart";
import "package:ciyue/services/bergamot/language_packs.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("preserve event order and leave ambiguous clauses alone", () {
    const book = "It was not until she finished that book that she understood.";
    expect(prepareBergamotInput(book, "en-fa"), book);
    const event = "It was not until the train arrived that we left.";
    expect(
      prepareBergamotInput(event, "en-fa"),
      "Only after the train arrived, we left.",
    );
    expect(prepareBergamotInput(event, "en-fr"), event);
    const date = "It was not until May that we met.";
    expect(prepareBergamotInput(date, "en-fa"), date);
  });

  test("distinguish postponing an event from moving an object", () {
    expect(
      prepareBergamotInput("جلسه را عقب نمی‌اندازیم.", "fa-en"),
      "جلسه را به تعویق نمی‌اندازیم.",
    );
    const physical = "صندلی را عقب می‌اندازم.";
    expect(prepareBergamotInput(physical, "fa-en"), physical);
  });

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
