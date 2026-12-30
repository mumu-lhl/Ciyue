import "dart:io";

import "package:flutter/services.dart";

import "package:ciyue/services/bergamot/local_engine.dart";
import "package:ciyue/services/tinytranslate/catalogue.dart";
import "package:ciyue/services/tinytranslate/packs.dart";
import "package:flutter_test/flutter_test.dart";

// Use the real loopback server without changing the widget binding’s global mock.
class _LoopbackHttp extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test("Filipino identification selects the Tagalog pack", () async {
    const channel = MethodChannel("ciyue/local-language");
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => "fil");
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    expect(tinyCode(await identifyLanguage("Kumusta")), "tl");
    expect(tinyLanguages, contains("tl"));
  });
  test("an incomplete active pair can still be disabled", () async {
    final root = await Directory.systemTemp.createTemp();
    addTearDown(() => root.delete(recursive: true));
    final store = TinyStore(root);
    for (final name in {...tinyPack("en"), ...tinyPack("fa")}) {
      await store.file(name).create();
    }
    await store.activate(true);
    await store.file("fa_in.ttpack.gz").delete();
    final codes = await store.installed();
    expect(codes, {"en"});
    expect(await store.removable(), {"en", "fa"});
    expect(TinyStore.canToggle(await store.enabled.exists(), codes), isTrue);
    await store.activate(false);
    expect(TinyStore.canToggle(await store.enabled.exists(), codes), isFalse);
    await expectLater(store.activate(true), throwsStateError);
  });

  test("a removed model returns 404 without gzip encoding", () async {
    final root = await Directory.systemTemp.createTemp();
    addTearDown(() => root.delete(recursive: true));
    final file = await TinyStore(root).file(tinyCore).create();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      await file.delete();
      await serveLocalAsset(request.response, file, gzip: true);
      await request.response.close();
    });
    final client = _LoopbackHttp().createHttpClient(null)
      ..autoUncompress = false
      ..findProxy = (_) => "DIRECT";
    addTearDown(() => client.close(force: true));
    final request = await client.get("127.0.0.1", server.port, "/$tinyCore");
    final response = await request.close();
    expect(response.statusCode, HttpStatus.notFound);
    expect(response.headers.value(HttpHeaders.contentEncodingHeader), isNull);
    await response.drain<void>();
  });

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
