import "dart:io";

import "package:ciyue/services/bergamot/language_packs.dart";
import "package:ciyue/services/bergamot/local_engine.dart";
import "package:ciyue/services/translation_sources.dart";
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

  group("pair file layout", () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp();
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    test("pairFilesComplete requires model, lex and vocab", () async {
      expect(await pairFilesComplete(root.path), isFalse);
      await File("${root.path}/model.enfa.intgemm.alphas.bin")
          .writeAsBytes([1]);
      await File("${root.path}/lex.50.50.enfa.s2t.bin").writeAsBytes([2]);
      expect(await pairFilesComplete(root.path), isFalse);
      await File("${root.path}/vocab.enfa.spm").writeAsBytes([3]);
      expect(await pairFilesComplete(root.path), isTrue);
    });

    test("pairFileNames maps stem to filename", () async {
      await File("${root.path}/model.enfa.intgemm.alphas.bin")
          .writeAsBytes([1]);
      await File("${root.path}/lex.50.50.enfa.s2t.bin").writeAsBytes([2]);
      await File("${root.path}/vocab.enfa.spm").writeAsBytes([3]);
      final names = await pairFileNames(root.path);
      expect(names["model"], "model.enfa.intgemm.alphas.bin");
      expect(names["lex"], "lex.50.50.enfa.s2t.bin");
      expect(names["vocab"], "vocab.enfa.spm");
    });
  });
}
