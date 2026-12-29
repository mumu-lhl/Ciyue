import "dart:io";

import "package:ciyue/services/tinytranslate/catalogue.dart";
import "package:ciyue/services/tinytranslate/packs.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("all languages share the core and provide both directions", () {
    expect(tinyLanguages, hasLength(82));
    final files = tinyLanguages.keys.expand(tinyPack).toSet();
    expect(files, unorderedEquals(tinyFiles.keys));
    expect(tinyPack("en").intersection(tinyPack("fa")), {
      tinyCore,
      tinyRuntime,
    });
    expect(tinyCode("nb"), "no");
    expect(() => tinyPack("../fa"), throwsArgumentError);
  });

  test(
    "activation is optional and removal preserves shared components",
    () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() async {
        if (await root.exists()) await root.delete(recursive: true);
      });
      final store = TinyStore(root);
      for (final name in tinyPack("en")) {
        await store.file(name).create();
      }
      await expectLater(store.activate(true), throwsStateError);
      for (final name in tinyPack("fa")) {
        await store.file(name).create();
      }
      expect(await store.assets("fa", "en"), isNull);
      await store.activate(true);
      expect(await store.assets("fa", "de"), isNull);
      await expectLater(store.assets("fa", "en"), throwsStateError);
      await store.remove("fa");
      expect(await store.installed(), {"en"});
      expect(await store.enabled.exists(), isFalse);
      await store.remove("en");
      expect(await root.exists(), isFalse);
    },
  );
}
