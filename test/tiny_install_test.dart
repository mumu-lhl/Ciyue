import "dart:async";
import "dart:io";

import "package:ciyue/services/tinytranslate/packs.dart";
import "package:crypto/crypto.dart";
import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";

class _Reader extends TinyStore {
  _Reader(super.root);
  @override
  Future<Map<String, File>?> assets(String from, String to) async => {};
}

void main() {
  test("a writer routes readers to Bergamot only until it finishes", () async {
    final root = await Directory.systemTemp.createTemp();
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final reader = _Reader(root);
    Future<String> read() => reader.withAssets(
      "en",
      "fa",
      (_) async => "tiny",
      () async => "bergamot",
    );
    final writing = TinyStore(root).remove("fa");
    expect(await read(), "bergamot");
    await writing;
    expect(await read(), "tiny");
  });

  test("shared readers prevent removal and stale verification", () async {
    final root = await Directory.systemTemp.createTemp();
    addTearDown(() => root.delete(recursive: true));
    final manifest = <String, (int, String)>{};
    final store = TinyStore(root, manifest: manifest);
    final other = TinyStore(root, manifest: manifest);
    for (final name in {...tinyPack("en"), ...tinyPack("fa")}) {
      final size = name.length;
      final digest = name == tinyRuntime
          ? sha256.convert(name.codeUnits)
          : sha1.convert("blob $size\x00$name".codeUnits);
      manifest[name] = (size, digest.toString());
      await store.file(name).writeAsString(name);
    }
    await store.activate(true);
    await store.withAssets<void>("en", "fa", (_) async {
      await expectLater(other.remove("fa"), throwsStateError);
      expect(await other.assets("en", "fa"), isNotNull);
    }, () async => fail("unexpected fallback"));
    final core = store.file(tinyCore);
    await core.writeAsString("x" * tinyCore.length);
    await core.setLastModified(DateTime.utc(2020));
    await expectLater(
      other.assets("en", "fa"),
      throwsA(isA<DamagedTinyPack>()),
    );
    await other.remove("fa");
    expect(await store.assets("en", "fa"), isNull);
  });

  for (final mode in ["cancel", "corrupt", "oversize", "success"]) {
    test("install with $mode on the second file", () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final token = CancelToken();
      final client = Dio();
      addTearDown(() => client.close(force: true));
      client.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final name = options.uri.pathSegments.last;
            options.path = "http://127.0.0.1:${server.port}/$name";
            handler.next(options);
          },
        ),
      );
      final manifest = <String, (int, String)>{};
      for (final name in tinyPack("fa")) {
        final size = name.length;
        final hash = name == tinyRuntime
            ? sha256.convert(name.codeUnits)
            : sha1.convert("blob $size\x00$name".codeUnits);
        manifest[name] = (size, hash.toString());
      }
      final store = TinyStore(root, client: client, manifest: manifest);
      await store.file(tinyRuntime).writeAsString("old");
      await store.file(tinyCore).writeAsString("bad");
      expect(await store.reusableShared(), isEmpty);
      final requests = <String>[];
      server.listen((request) async {
        final name = request.uri.pathSegments.last;
        requests.add(name);
        var body = name;
        if (name == tinyCore) {
          if (mode == "cancel") token.cancel();
          if (mode == "corrupt") body = "x" * name.length;
          if (mode == "oversize") body += "!";
        }
        request.response.write(body);
        await request.response.close();
      });
      await root.createTemp(".install-");
      final ready = Completer<void>();
      final release = Completer<void>();
      final downloaded = Completer<void>();
      final reader = _Reader(root).withAssets<void>("en", "fa", (_) async {
        ready.complete();
        await release.future;
      }, () async => fail("unexpected fallback"));
      await ready.future;
      final install = store.install("fa", token, (progress) {
        if (progress == 1 && !downloaded.isCompleted) downloaded.complete();
      });
      if (mode == "success") {
        await downloaded.future;
        expect(await store.file(tinyCore).readAsString(), "bad");
        await expectLater(
          store.install("fa", CancelToken(), (_) {}),
          throwsStateError,
        );
        release.complete();
        await reader;
        await install;
        expect(requests, tinyPack("fa").toList());
        expect(await store.reusableShared(), {tinyRuntime, tinyCore});
        for (final name in tinyPack("fa")) {
          expect(await store.file(name).readAsString(), name);
        }
        await store.file(tinyCore).writeAsString("short");
        expect(await store.reusableShared(), {tinyRuntime});
      } else {
        release.complete();
        await reader;
        await expectLater(
          install,
          mode == "corrupt"
              ? throwsFormatException
              : throwsA(isA<DioException>()),
        );
        expect(requests, [tinyRuntime, tinyCore]);
        expect(token.isCancelled, mode != "corrupt");
        expect(
          token.cancelError?.error,
          mode == "oversize" ? TinyFailure.oversized : null,
        );
        expect(await store.file(tinyRuntime).readAsString(), "old");
        expect(await store.file(tinyCore).readAsString(), "bad");
        expect(await root.list().length, 2);
      }
      expect(await root.list().where((e) => e is Directory).isEmpty, isTrue);
    });
  }
}
