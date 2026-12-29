import "dart:io";

import "package:ciyue/services/bergamot/local_engine.dart";
import "package:ciyue/services/tinytranslate/packs.dart";
import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    "TinyTranslate on a clean Android emulator",
    (tester) async {
      await tester.runAsync(() async {
        final root = await tinyRoot();
        expect(await root.exists(), isFalse);
        final store = TinyStore(root);
        try {
          for (final code in ["en", "fa"]) {
            await store.install(code, CancelToken(), (_) {});
          }
          await store.activate(true);
          final result = await translateLocally(
            ["Hello", "", "Hello\n\nGoodbye"],
            "en",
            "fa",
          );
          expect(result, hasLength(3));
          expect(result.first, matches(RegExp("[آ-ی]")));
          expect(result[1], isEmpty);
          expect(result.last, startsWith("${result.first}\n\n"));
          expect(result.last.split("\n").last, isNotEmpty);
          final reverse = await translateLocally(["سلام"], "fa", "en");
          expect(reverse.single, matches(RegExp("[A-Za-z]")));
        } finally {
          if (await root.exists()) await root.delete(recursive: true);
        }
      });
    },
    skip: !Platform.isAndroid,
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
