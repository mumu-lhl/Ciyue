import "dart:async";
import "dart:convert";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/http_client.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/database/app/daos.dart";
import "package:ciyue/models/store.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/store.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/store/store_page.dart";
import "package:dio/dio.dart";
import "package:drift/drift.dart" hide isNotNull, isNull;
import "package:drift/native.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

/// Serves a catalog with one updatable OCR model and a GitHub release whose
/// body can vary per request, so tests can control both the version and the
/// completion timing of each update check.
class _StoreUpdateAdapter implements HttpClientAdapter {
  _StoreUpdateAdapter({required this.repo, this.releaseResponse});

  final String repo;

  /// Returns the JSON body for the zero-based [index]-th release request.
  /// Awaiting a Completer here lets a test hold one check until after a reload.
  final Future<String> Function(int index)? releaseResponse;
  var _releaseRequestCount = 0;

  int get releaseRequestCount => _releaseRequestCount;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final url = options.uri.toString();
    if (url == defaultStoreCatalogUrl) {
      return ResponseBody.fromString(
        """
schemaVersion: 1
items:
  - id: ppocr-updatable
    type: ocr_model
    name: Updatable OCR Model
    author: Catalog
    license: MIT
    sourceUrl: https://example.com/model
    format: ppocr
    scripts: [latin]
    source:
      type: github_release
      repo: $repo
      assetPattern: "model-*.zip"
""",
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (url.contains("api.github.com/repos/$repo/releases/latest")) {
      final index = _releaseRequestCount++;
      final body = releaseResponse == null
          ? jsonEncode({
              "tag_name": "v2",
              "published_at": "2026-12-01T00:00:00Z",
              "assets": [],
            })
          : await releaseResponse!(index);
      return ResponseBody.fromString(
        body,
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString("", 404);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory testSupportDir;
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
    testSupportDir = await Directory.systemTemp.createTemp("ciyue-store-test-");
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("plugins.flutter.io/path_provider"),
          (call) async => testSupportDir.path,
        );
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("plugins.flutter.io/path_provider"),
          null,
        );
    if (await testSupportDir.exists()) {
      await testSupportDir.delete(recursive: true);
    }
  });

  final cleanupInstalledKeys = <String>[];
  tearDown(() async {
    for (final key in cleanupInstalledKeys) {
      await storeInstalledItemDao.remove(key);
    }
    cleanupInstalledKeys.clear();
  });

  Future<StoreInstalledItem> seedInstalledOcrModel({
    required String storageKey,
    required String manifestId,
    required String name,
    bool local = false,
    List<String> scripts = const ["latin"],
    String? remoteVersion,
  }) async {
    final dir = Directory(
      p.join(
        testSupportDir.path,
        "store",
        "ocr_models",
        "${storageKey.replaceAll(RegExp(r"[^a-zA-Z0-9._-]"), "_")}_"
            "${DateTime.now().microsecondsSinceEpoch}",
      ),
    );
    await dir.create(recursive: true);
    await File(p.join(dir.path, ocrModelManifestFileName)).writeAsString(
      jsonEncode({
        "local": local,
        "id": manifestId,
        "name": name,
        "description": "",
        "author": local ? "Local" : "Catalog",
        "license": local ? "Unknown" : "MIT",
        "sourceUrl": "",
        "languages": const <String>[],
        "scripts": scripts,
      }),
    );
    await storeInstalledItemDao.upsert(
      StoreInstalledItemsCompanion(
        itemId: Value(storageKey),
        type: Value(StoreItemType.ocrModel.name),
        format: Value(StoreItemFormat.ppocr.name),
        installDir: Value(dir.path),
        remoteVersion: Value(remoteVersion),
        installedAt: Value(DateTime.now()),
        targetIds: const Value(""),
      ),
    );
    cleanupInstalledKeys.add(storageKey);
    return (await storeInstalledItemDao.getById(storageKey))!;
  }

  group("StoreCatalogParser", () {
    test("parses dictionary, hunspell, and audio items from YAML", () {
      const yaml = """
schemaVersion: 1
items:
  - id: ecdict-mini
    type: dictionary
    name: ECDICT Mini
    description: |
      Open-source English-Chinese dictionary.
    author: skywind3000
    license: MIT
    sourceUrl: https://github.com/skywind3000/ECDICT
    languages:
      - en
      - zh
    format: mdx
    extract: true
    source:
      type: github_release
      repo: mumu-lhl/Ciyue-Store
      assetPattern: "ecdict-mini-*.zip"

  - id: hunspell-zh-cn
    type: hunspell
    name: Chinese Hunspell
    description: Chinese morphological data
    author: yx-wh
    license: GPL-3.0
    sourceUrl: https://github.com/yx-wh/hunspell_zh_CN
    languages:
      - zh
    format: hunspell
    extract: false
    source:
      type: github_raw
      repo: yx-wh/hunspell_zh_CN
      branch: main
      files:
        - zh_CN.aff
        - zh_CN.dic

  - id: en-us-audio
    type: audio
    name: US English Pronunciation
    description: Direct audio pack
    author: Community
    license: CC-BY-SA-4.0
    sourceUrl: https://example.com/audio
    languages:
      - en
    format: audio_zips
    source:
      type: direct
      url: https://example.com/en_us.zips
""";

      final warnings = <String>[];
      final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);

      expect(warnings, isEmpty);
      expect(catalog.schemaVersion, 1);
      expect(catalog.items, hasLength(3));

      final dict = catalog.items[0];
      expect(dict.id, "ecdict-mini");
      expect(dict.type, StoreItemType.dictionary);
      expect(dict.author, "skywind3000");
      expect(dict.license, "MIT");
      expect(dict.extract, isTrue);
      expect(dict.source.type, StoreSourceType.githubRelease);
      expect(dict.source.repo, "mumu-lhl/Ciyue-Store");
      expect(dict.source.assetPatterns, ["ecdict-mini-*.zip"]);

      final hunspell = catalog.items[1];
      expect(hunspell.type, StoreItemType.hunspell);
      expect(hunspell.extract, isFalse);
      expect(hunspell.source.type, StoreSourceType.githubRaw);
      expect(hunspell.source.branch, "main");
      expect(hunspell.source.rawFiles, ["zh_CN.aff", "zh_CN.dic"]);

      final audio = catalog.items[2];
      expect(audio.type, StoreItemType.audio);
      expect(audio.format, StoreItemFormat.audioZips);
      expect(audio.extract, isFalse);
      expect(audio.source.type, StoreSourceType.direct);
      expect(audio.source.directFiles.single.filename, "en_us.zips");
    });

    test("parses persisted item type names", () {
      for (final type in StoreItemType.values) {
        expect(StoreItemType.tryParse(type.name), type);
      }
    });

    test("parses OCR model metadata", () {
      const yaml = """
schemaVersion: 1
items:
  - id: ppocr-v6-small
    type: ocr_model
    name: PP-OCRv6 Small
    author: PaddleOCR
    license: Apache-2.0
    sourceUrl: https://huggingface.co/PaddlePaddle/PP-OCRv6_small_rec_onnx
    format: ppocr
    recommended: true
    scripts:
      - latin
      - chinese
    source:
      type: direct
      url: https://example.com/model.onnx
""";

      final warnings = <String>[];
      final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);

      expect(warnings, isEmpty);
      final model = catalog.items.single;
      expect(model.type, StoreItemType.ocrModel);
      expect(model.format, StoreItemFormat.ppocr);
      expect(model.recommended, isTrue);
      expect(model.scripts, ["latin", "chinese"]);
      expect(model.extract, isFalse);
    });

    test("parses Bergamot translation model metadata and digests", () {
      const yaml = """
schemaVersion: 1
items:
  - id: bergamot-en-fa
    type: translation_model
    name: Bergamot English → Persian
    author: BrowserMT / davidv
    license: Apache-2.0
    sourceUrl: https://offline-translator.davidv.dev/
    languages:
      - en
      - fa
    format: bergamot
    source:
      type: direct
      files:
        - url: https://offline-translator.davidv.dev/model.bin.gz
          filename: model.enfa.intgemm.alphas.bin.gz
          sha256: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
          bytes: 17141051
""";

      final warnings = <String>[];
      final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);

      expect(warnings, isEmpty);
      final model = catalog.items.single;
      expect(model.type, StoreItemType.translationModel);
      expect(model.format, StoreItemFormat.bergamot);
      expect(model.extract, isFalse);
      expect(model.languages, ["en", "fa"]);
      final file = model.source.directFiles.single;
      expect(file.filename, "model.enfa.intgemm.alphas.bin.gz");
      expect(file.sha256, "a" * 64);
      expect(file.bytes, 17141051);
    });

    test("skips OCR model items without writing systems", () {
      const yaml = """
schemaVersion: 1
items:
  - id: ppocr-no-scripts
    type: ocr_model
    name: PP-OCR without scripts
    author: PaddleOCR
    license: Apache-2.0
    sourceUrl: https://example.com/model
    format: ppocr
    source:
      type: direct
      url: https://example.com/model.onnx
""";

      final warnings = <String>[];
      final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);

      expect(catalog.items, isEmpty);
      expect(warnings, hasLength(1));
      expect(warnings.single, contains("writing system"));
    });

    test(
      "skips invalid items missing license/sourceUrl/author and duplicates",
      () {
        const yaml = """
schemaVersion: 1
items:
  - id: missing-license
    type: dictionary
    name: Bad Dict
    author: Someone
    sourceUrl: https://example.com
    format: mdx
    source:
      type: direct
      url: https://example.com/a.mdx
  - id: dup-item
    type: hunspell
    name: Good Hunspell
    author: Author
    license: MIT
    sourceUrl: https://example.com
    format: hunspell
    source:
      type: github_raw
      repo: a/b
      files: [a.aff, a.dic]
  - id: dup-item
    type: hunspell
    name: Duplicate Hunspell
    author: Author
    license: MIT
    sourceUrl: https://example.com
    format: hunspell
    source:
      type: github_raw
      repo: a/b
      files: [a.aff, a.dic]
""";

        final warnings = <String>[];
        final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);

        expect(catalog.items, hasLength(1));
        expect(catalog.items.single.id, "dup-item");
        expect(catalog.items.single.name, "Good Hunspell");
        expect(warnings, hasLength(2));
      },
    );

    test(
      "parses translations and falls back from region to language to default",
      () {
        const yaml = """
schemaVersion: 1
items:
  - id: hunspell-zh-cn
    type: hunspell
    name: 中文默认名
    description: 中文默认描述
    author: yx-wh
    license: GPL-3.0
    sourceUrl: https://example.com/zh
    languages:
      - zh
    format: hunspell
    translations:
      en:
        name: English name
        description: English description
      zh:
        name: 中文翻译名
        description: 中文翻译描述
      zh_TW:
        name: 繁體名稱
        description: 繁體描述
      ja:
        description: 日本語の説明
    source:
      type: github_raw
      repo: a/b
      files: [a.aff, a.dic]
""";

        final warnings = <String>[];
        final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);
        final item = catalog.items.single;

        expect(warnings, isEmpty);
        expect(item.translations, hasLength(4));
        expect(item.translations.containsKey("zh_tw"), isTrue);

        expect(item.localizedName("zh-TW"), "繁體名稱");
        expect(item.localizedDescription("zh-TW"), "繁體描述");
        expect(item.localizedName("zh-HK"), "中文翻译名");
        expect(item.localizedName("ja"), "中文默认名");
        expect(item.localizedDescription("ja"), "日本語の説明");
        expect(item.localizedName("fr"), "中文默认名");
        expect(item.localizedDescription("fr"), "中文默认描述");
        expect(item.localizedName("en-US"), "English name");

        final localized = item.localized("zh-TW");
        expect(localized.name, "繁體名稱");
        expect(localized.description, "繁體描述");
        expect(localized.id, item.id);
        expect(localized.source.type, StoreSourceType.githubRaw);
        expect(localized.translations, same(item.translations));
      },
    );

    test("keeps an item when translations are malformed", () {
      const yaml = """
schemaVersion: 1
items:
  - id: bad-translations
    type: hunspell
    name: 默认名
    description: 默认描述
    author: Tester
    license: MIT
    sourceUrl: https://example.com
    format: hunspell
    translations: not-a-map
    source:
      type: github_raw
      repo: a/b
      files: [a.aff, a.dic]
""";

      final warnings = <String>[];
      final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);
      final item = catalog.items.single;

      expect(item.translations, isEmpty);
      expect(item.localizedName("en"), "默认名");
      expect(item.localizedDescription("en"), "默认描述");
      expect(warnings, hasLength(1));
      expect(warnings.single, contains("translations"));
    });

    test("skips invalid translation entries and keeps valid ones", () {
      const yaml = """
schemaVersion: 1
items:
  - id: partial-translations
    type: hunspell
    name: 默认名
    description: 默认描述
    author: Tester
    license: MIT
    sourceUrl: https://example.com
    format: hunspell
    translations:
      en: not-a-map
      "":
        name: Empty key
      ja:
        name: ""
        description: ""
      zh:
        name: 有效翻译
    source:
      type: github_raw
      repo: a/b
      files: [a.aff, a.dic]
""";

      final warnings = <String>[];
      final catalog = StoreCatalogParser.parse(yaml, onWarning: warnings.add);
      final item = catalog.items.single;

      expect(item.translations, hasLength(1));
      expect(item.localizedName("zh"), "有效翻译");
      expect(item.localizedName("en"), "默认名");
      expect(warnings, hasLength(3));
      expect(warnings.any((w) => w.contains("must be a mapping")), isTrue);
      expect(warnings.any((w) => w.contains("empty locale key")), isTrue);
      expect(warnings.any((w) => w.contains("no name or description")), isTrue);
    });
  });

  group("storeDownloadExpectedLength", () {
    test("uses Content-Length when the response is not encoded", () {
      expect(storeDownloadExpectedLength(contentLength: "315"), 315);
      expect(
        storeDownloadExpectedLength(contentLength: "315", contentEncoding: ""),
        315,
      );
    });

    test("skips Content-Length when the response is encoded", () {
      expect(
        storeDownloadExpectedLength(
          contentLength: "307",
          contentEncoding: "gzip",
        ),
        isNull,
      );
    });

    test("returns null for missing or invalid Content-Length", () {
      expect(storeDownloadExpectedLength(), isNull);
      expect(
        storeDownloadExpectedLength(contentLength: "not-a-number"),
        isNull,
      );
    });
  });

  group("applyStoreMirror", () {
    test("leaves URLs unchanged when mirror mode is none", () {
      const url =
          "https://raw.githubusercontent.com/mumu-lhl/Ciyue-Store/main/catalog.yaml";
      expect(applyStoreMirror(url, mode: StoreMirrorMode.none), url);
    });

    test("rewrites raw.githubusercontent.com to jsDelivr and leaves api.github.com untouched", () {
      const rawUrl =
          "https://raw.githubusercontent.com/yx-wh/hunspell_zh_CN/main/zh_CN.aff";
      expect(
        applyStoreMirror(rawUrl, mode: StoreMirrorMode.jsdelivr),
        "https://cdn.jsdelivr.net/gh/yx-wh/hunspell_zh_CN@main/zh_CN.aff",
      );

      const apiUrl =
          "https://api.github.com/repos/yx-wh/hunspell_zh_CN/commits";
      expect(applyStoreMirror(apiUrl, mode: StoreMirrorMode.jsdelivr), apiUrl);
    });

    test("applies custom proxy prefix to github.com and raw.githubusercontent.com only", () {
      const releaseUrl =
          "https://github.com/mumu-lhl/Ciyue-Store/releases/download/v1/a.zip";
      expect(
        applyStoreMirror(
          releaseUrl,
          mode: StoreMirrorMode.custom,
          customPrefix: "https://gh-proxy.com",
        ),
        "https://gh-proxy.com/$releaseUrl",
      );

      const apiUrl =
          "https://api.github.com/repos/mumu-lhl/Ciyue-Store/releases/latest";
      expect(
        applyStoreMirror(
          apiUrl,
          mode: StoreMirrorMode.custom,
          customPrefix: "https://gh-proxy.com/",
        ),
        apiUrl,
      );
    });

    test("rewrites huggingface.co to hf-mirror.com in CN mirror mode only", () {
      const url =
          "https://huggingface.co/PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/main/inference.onnx";
      expect(
        applyStoreMirror(url, mode: StoreMirrorMode.jsdelivr),
        "https://hf-mirror.com/PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/main/inference.onnx",
      );
      expect(applyStoreMirror(url, mode: StoreMirrorMode.none), url);
      expect(
        applyStoreMirror(
          url,
          mode: StoreMirrorMode.custom,
          customPrefix: "https://gh-proxy.com",
        ),
        url,
      );
    });

    test("covers the www.huggingface.co host and upgrades HTTP to HTTPS", () {
      const wwwUrl =
          "https://www.huggingface.co/PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/main/inference.onnx";
      expect(
        applyStoreMirror(wwwUrl, mode: StoreMirrorMode.jsdelivr),
        "https://hf-mirror.com/PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/main/inference.onnx",
      );

      const httpUrl =
          "http://huggingface.co/PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/main/inference.onnx";
      expect(
        applyStoreMirror(httpUrl, mode: StoreMirrorMode.jsdelivr),
        "https://hf-mirror.com/PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/main/inference.onnx",
      );
    });
  });

  group("matchStoreAssetPattern", () {
    test("matches exact and wildcard asset names case-insensitively", () {
      expect(matchStoreAssetPattern("ecdict-v1.0.zip", "ecdict-*.zip"), isTrue);
      expect(matchStoreAssetPattern("ECDICT.ZIP", "*.zip"), isTrue);
      expect(matchStoreAssetPattern("ecdict.tar.gz", "*.zip"), isFalse);
    });
  });

  group("StoreInstalledItemDao", () {
    late AppDatabase db;
    late StoreInstalledItemDao dao;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      dao = StoreInstalledItemDao(db);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      "upserts, queries, updates, and removes installed store items",
      () async {
        final now = DateTime.utc(2026, 11, 27);
        await dao.upsert(
          StoreInstalledItemsCompanion(
            itemId: const Value("hunspell-zh-cn"),
            type: const Value("hunspell"),
            format: const Value("hunspell"),
            installDir: const Value("/tmp/store/hunspell/hunspell-zh-cn"),
            remoteVersion: const Value("abc123@2026-11-01T00:00:00Z"),
            installedAt: Value(now),
            targetIds: const Value("1"),
          ),
        );

        final fetched = await dao.getById("hunspell-zh-cn");
        expect(fetched, isNotNull);
        expect(fetched!.targetIds, "1");
        expect(fetched.remoteVersion, "abc123@2026-11-01T00:00:00Z");

        await dao.upsert(
          StoreInstalledItemsCompanion(
            itemId: const Value("hunspell-zh-cn"),
            type: const Value("hunspell"),
            format: const Value("hunspell"),
            installDir: const Value("/tmp/store/hunspell/hunspell-zh-cn"),
            remoteVersion: const Value("def456@2026-11-20T00:00:00Z"),
            installedAt: Value(now),
            targetIds: const Value("1"),
          ),
        );

        final all = await dao.all();
        expect(all, hasLength(1));
        expect(all.single.remoteVersion, "def456@2026-11-20T00:00:00Z");

        await dao.remove("hunspell-zh-cn");
        expect(await dao.getById("hunspell-zh-cn"), isNull);
      },
    );
  });

  group("StoreCatalogSource", () {
    test(
      "encodes and decodes custom sources while filtering invalid entries",
      () {
        const s1 = StoreCatalogSource(
          id: "custom_1",
          name: "Community",
          url: "https://example.com/a.yaml",
          enabled: true,
        );
        const s2 = StoreCatalogSource(
          id: "custom_2",
          name: "",
          url: "https://mirror.example.org/b.yaml",
          enabled: false,
        );

        final encoded = StoreCatalogSource.encodeList([s1, s2]);
        final decoded = StoreCatalogSource.decodeList(encoded);

        expect(decoded, hasLength(2));
        expect(decoded[0].id, "custom_1");
        expect(decoded[0].displayName("Official"), "Community");
        expect(decoded[1].id, "custom_2");
        expect(decoded[1].enabled, isFalse);
        expect(decoded[1].displayName("Official"), "mirror.example.org");

        final official = StoreCatalogSource.official();
        expect(official.isOfficial, isTrue);
        expect(official.displayName("Official"), "Official");
      },
    );

    test("decodeList ignores official id, empty urls, and duplicates", () {
      const raw = '''
      [
        {"id": "official", "name": "Spoof", "url": "https://a.com/1.yaml"},
        {"id": "c1", "name": "Valid", "url": "https://a.com/1.yaml"},
        {"id": "c1", "name": "Dup ID", "url": "https://a.com/2.yaml"},
        {"id": "c2", "name": "Dup URL", "url": "https://a.com/1.yaml"},
        {"id": "c3", "name": "Empty URL", "url": ""}
      ]
      ''';
      final decoded = StoreCatalogSource.decodeList(raw);
      expect(decoded, hasLength(1));
      expect(decoded.single.id, "c1");
    });
  });

  group("StoreItemEntry.storageKey", () {
    const custom = StoreCatalogSource(
      id: "custom_1",
      name: "Community",
      url: "https://example.com/a.yaml",
      enabled: true,
    );
    final official = StoreCatalogSource.official();

    final yaml = """
items:
  - id: bergamot-runtime
    type: translation_model
    name: Bergamot Runtime
    description: Shared Bergamot WASM runtime.
    author: BrowserMT
    license: MPL-2.0
    sourceUrl: https://github.com/browsermt/bergamot-translator
    format: bergamot
    extract: false
    source:
      type: direct
      files:
        - url: https://example.com/runtime.tgz
          filename: runtime.tgz
          sha256: 9011be93222d839d7448ffdf00549d53ce8f541fd782ffc79779d1756397c41f
  - id: some-dict
    type: dictionary
    name: Some Dictionary
    description: A dictionary.
    author: Someone
    license: MIT
    sourceUrl: https://example.com/
    format: stardict
    extract: true
    source:
      type: direct
      url: https://example.com/dict.zip
""";
    final items = StoreCatalogParser.parse(yaml).items;
    final runtime = items[0];
    final dict = items[1];

    test("bergamot items keep bare ids across catalog sources", () {
      // language_packs.dart looks Bergamot models up by bare id regardless of
      // the catalog source, so custom sources must not namespace them.
      expect(
        StoreItemEntry(source: custom, item: runtime).storageKey,
        "bergamot-runtime",
      );
      expect(
        StoreItemEntry(source: official, item: runtime).storageKey,
        "bergamot-runtime",
      );
    });

    test("non-bergamot items stay namespaced for custom sources", () {
      expect(
        StoreItemEntry(source: custom, item: dict).storageKey,
        "custom_1::some-dict",
      );
      expect(
        StoreItemEntry(source: official, item: dict).storageKey,
        "some-dict",
      );
    });
  });

  group("StoreService.fetchCatalogs", () {
    setUpAll(() async {
      await settings.setStoreMirrorMode(StoreMirrorMode.none);
    });

    const yamlA = """
schemaVersion: 1
items:
  - id: shared-item
    type: dictionary
    name: Dict From Official
    description: Official description
    author: Author A
    license: MIT
    sourceUrl: https://example.com/a
    languages: [en]
    format: mdx
    extract: false
    source:
      type: direct
      files:
        - url: https://example.com/a.mdx
          filename: a.mdx
""";

    const yamlB = """
schemaVersion: 1
name: Community Repo
items:
  - id: shared-item
    type: dictionary
    name: Dict From Custom
    description: Custom description
    author: Author B
    license: Apache-2.0
    sourceUrl: https://example.com/b
    languages: [zh]
    format: mdx
    extract: false
    source:
      type: direct
      files:
        - url: https://example.com/b.mdx
          filename: b.mdx
""";

    test(
      "fetches multiple enabled sources and namespaces custom storageKeys",
      () async {
        final service = StoreService();
        final sources = [
          StoreCatalogSource.official(enabled: true),
          const StoreCatalogSource(
            id: "custom_1",
            name: "Custom",
            url: "https://custom.example.com/catalog.yaml",
            enabled: true,
          ),
          const StoreCatalogSource(
            id: "custom_disabled",
            name: "Disabled",
            url: "https://disabled.example.com/catalog.yaml",
            enabled: false,
          ),
        ];

        final result = await service.fetchCatalogs(
          sources: sources,
          forceRefresh: true,
          fetcher: (url) async {
            if (url == defaultStoreCatalogUrl) return yamlA;
            if (url == "https://custom.example.com/catalog.yaml") return yamlB;
            throw StateError("Disabled source should not be fetched: $url");
          },
        );

        expect(result.enabledSourceCount, 2);
        expect(result.failures, isEmpty);
        expect(result.allFailed, isFalse);
        final remoteEntries = result.entries;
        expect(remoteEntries, hasLength(2));
        expect(remoteEntries[0].item.name, "Dict From Official");
        expect(remoteEntries[0].storageKey, "shared-item");
        expect(remoteEntries[0].displaySourceName("Official"), "Official");
        expect(remoteEntries[1].item.name, "Dict From Custom");
        expect(remoteEntries[1].storageKey, "custom_1::shared-item");
        expect(remoteEntries[1].catalogName, "Community Repo");
        expect(remoteEntries[1].displaySourceName("Official"), "Custom");

        const unnamedCustom = StoreCatalogSource(
          id: "custom_2",
          name: "",
          url: "https://custom.example.com/catalog.yaml",
          enabled: true,
        );
        final unnamedResult = await service.fetchCatalogs(
          sources: [unnamedCustom],
          forceRefresh: true,
          fetcher: (_) async => yamlB,
        );
        expect(
          unnamedResult.entries.single.displaySourceName("Official"),
          "Community Repo",
        );
      },
    );

    test("tolerates partial source failure and flags when all fail", () async {
      final service = StoreService();
      final sources = [
        StoreCatalogSource.official(enabled: true),
        const StoreCatalogSource(
          id: "custom_bad",
          name: "Broken",
          url: "https://broken.example.com/catalog.yaml",
          enabled: true,
        ),
      ];

      final partial = await service.fetchCatalogs(
        sources: sources,
        forceRefresh: true,
        fetcher: (url) async {
          if (url == defaultStoreCatalogUrl) return yamlA;
          throw Exception("Network error");
        },
      );

      expect(partial.enabledSourceCount, 2);
      expect(partial.entries, hasLength(1));
      expect(partial.failures, hasLength(1));
      expect(partial.failures.single.source.id, "custom_bad");
      expect(partial.allFailed, isFalse);

      final allFailed = await service.fetchCatalogs(
        sources: sources,
        forceRefresh: true,
        fetcher: (url) async => throw Exception("Offline"),
      );

      expect(allFailed.remoteEntryCount, 0);
      expect(allFailed.failures, hasLength(2));
      expect(allFailed.allFailed, isTrue);

      final noneEnabled = await service.fetchCatalogs(
        sources: [StoreCatalogSource.official(enabled: false)],
        forceRefresh: true,
      );
      expect(noneEnabled.enabledSourceCount, 0);
      expect(noneEnabled.remoteEntryCount, 0);
      expect(noneEnabled.entries, isEmpty);
      expect(noneEnabled.allFailed, isFalse);
    });
  });

  group("StoreSettingsDialog", () {
    setUp(() async {
      await settings.setStoreOfficialCatalogEnabled(true);
      await settings.setStoreCustomCatalogSources(const []);
    });

    testWidgets(
      "toggles official source without delete, adds and deletes custom sources, and saves",
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(splashFactory: InkRipple.splashFactory),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: StoreSettingsDialog()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text("Official"), findsOneWidget);
        expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);

        // Toggle official source off
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();

        // Add a custom source
        await tester.tap(find.text("Add Source"));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, "Name (optional)"),
          "My Repo",
        );
        await tester.enterText(
          find.widgetWithText(TextField, "Catalog URL (YAML)"),
          "https://example.com/custom.yaml",
        );
        await tester.tap(find.text("Add"));
        await tester.pumpAndSettle();

        expect(find.text("My Repo"), findsOneWidget);
        expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);

        // Save
        await tester.tap(find.text("Save"));
        await tester.pumpAndSettle();

        expect(settings.storeOfficialCatalogEnabled, isFalse);
        expect(settings.storeCustomCatalogSources, hasLength(1));
        expect(settings.storeCustomCatalogSources.single.name, "My Repo");
        expect(
          settings.storeCustomCatalogSources.single.url,
          "https://example.com/custom.yaml",
        );
        expect(settings.storeCustomCatalogSources.single.enabled, isTrue);
      },
    );
  });

  group("StoreService installed OCR model entries", () {
    tearDown(() async {
      await settings.setStoreCustomCatalogSources(const []);
    });

    test(
      "reconstructs local, official, and configured-source installed models",
      () async {
        await seedInstalledOcrModel(
          storageKey: "local::ocr_local_1",
          manifestId: "ocr_local_1",
          name: "Local Model",
          local: true,
        );
        await seedInstalledOcrModel(
          storageKey: "ppocr-v6-small",
          manifestId: "ppocr-v6-small",
          name: "Official Model",
          scripts: const ["latin", "chinese"],
        );
        const customSource = StoreCatalogSource(
          id: "custom_1",
          name: "Community",
          url: "https://example.com/catalog.yaml",
        );
        await settings.setStoreCustomCatalogSources(const [customSource]);
        await seedInstalledOcrModel(
          storageKey: "custom_1::custom-model",
          manifestId: "custom-model",
          name: "Custom Model",
          scripts: const ["cyrillic"],
        );

        final entries = await StoreService.instance.installedOcrModelEntries();
        final byKey = {for (final entry in entries) entry.storageKey: entry};

        expect(
          byKey.keys,
          containsAll([
            "local::ocr_local_1",
            "ppocr-v6-small",
            "custom_1::custom-model",
          ]),
        );
        for (final entry in entries) {
          expect(entry.isInstalledOnly, isTrue);
          expect(entry.item.type, StoreItemType.ocrModel);
          expect(entry.item.source.type, StoreSourceType.direct);
        }
        expect(byKey["local::ocr_local_1"]!.isLocal, isTrue);
        expect(byKey["ppocr-v6-small"]!.source.isOfficial, isTrue);
        expect(byKey["ppocr-v6-small"]!.item.scripts, ["latin", "chinese"]);
        final custom = byKey["custom_1::custom-model"]!;
        expect(custom.source.id, "custom_1");
        expect(custom.displaySourceName("Official"), "Community");
        expect(custom.item.name, "Custom Model");
        expect(custom.item.scripts, ["cyrillic"]);
      },
    );
  });

  group("StorePage installed OCR models", () {
    setUp(() async {
      await settings.setStoreMirrorMode(StoreMirrorMode.none);
      await settings.setStoreOfficialCatalogEnabled(false);
      await settings.setStoreCustomCatalogSources(const []);
    });

    Future<void> pumpStorePage(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(splashFactory: InkRipple.splashFactory),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale("en"),
            home: const StorePage(),
          ),
        ),
      );
      for (var i = 0; i < 50; i++) {
        // _loadStore reads the database and model manifests with real IO that
        // cannot progress inside the widget test's fake async zone.
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          return;
        }
      }
      fail("StorePage did not finish loading within the poll budget.");
    }

    testWidgets(
      "shows a locally imported OCR model when all sources are disabled",
      (tester) async {
        final source = Directory(p.join(testSupportDir.path, "local-source"));
        source.createSync(recursive: true);
        File(p.join(source.path, "det.onnx")).writeAsBytesSync([1]);
        File(p.join(source.path, "inference.onnx")).writeAsBytesSync([2]);
        File(p.join(source.path, "inference.yml")).writeAsStringSync("""
PostProcess:
  character_dict:
    - a
""");
        final installed = (await tester.runAsync(() async {
          return StoreService.instance.importLocalOcrModelDirectory(
            source,
            name: "Local Test Model",
            scripts: const ["latin"],
          );
        }))!;
        cleanupInstalledKeys.add(installed.itemId);

        await pumpStorePage(tester);

        expect(find.text("Local Test Model"), findsOneWidget);
        expect(find.text("Uninstall"), findsOneWidget);
        expect(find.text("Download"), findsNothing);
        expect(
          find.text(
            "No catalog sources are enabled. Enable at least one source in "
            "Store Settings.",
          ),
          findsNothing,
        );
      },
    );

    testWidgets("keeps the no-sources empty state when nothing is installed", (
      tester,
    ) async {
      await pumpStorePage(tester);

      expect(
        find.text(
          "No catalog sources are enabled. Enable at least one source in "
          "Store Settings.",
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      "keeps an installed catalog OCR model manageable without a catalog",
      (tester) async {
        final installed = (await tester.runAsync(() {
          return seedInstalledOcrModel(
            storageKey: "ppocr-v6-small",
            manifestId: "ppocr-v6-small",
            name: "Catalog OCR Model",
          );
        }))!;
        expect(installed.itemId, "ppocr-v6-small");

        await pumpStorePage(tester);

        expect(find.text("Catalog OCR Model"), findsOneWidget);
        expect(find.text("Use"), findsOneWidget);
        expect(find.text("Uninstall"), findsOneWidget);
        expect(find.text("Download"), findsNothing);
      },
    );

    Future<void> pumpStore(WidgetTester tester, {int rounds = 20}) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
        await tester.pump();
      }
    }

    testWidgets(
      "hides update actions after a catalog OCR model loses its catalog source",
      (tester) async {
        await settings.setStoreOfficialCatalogEnabled(true);
        final installed = (await tester.runAsync(() {
          return seedInstalledOcrModel(
            storageKey: "ppocr-updatable",
            manifestId: "ppocr-updatable",
            name: "Updatable OCR Model",
            remoteVersion: "v1@2026-01-01T00:00:00Z",
          );
        }))!;
        cleanupInstalledKeys.add(installed.itemId);

        final originalAdapter = AppHttp.dio.httpClientAdapter;
        final adapter = _StoreUpdateAdapter(repo: "example/ocr");
        AppHttp.dio.httpClientAdapter = adapter;
        addTearDown(() => AppHttp.dio.httpClientAdapter = originalAdapter);

        // Warm StoreService's caches in the real async zone so _loadStore and
        // its update check do not await Dio inside the widget test's fake zone.
        final catalog = (await tester.runAsync(() {
          return StoreService.instance.fetchCatalogs(forceRefresh: true);
        }))!;
        await tester.runAsync(() {
          return StoreService.instance.hasUpdate(
            catalog.entries.single.item,
            installed,
          );
        });

        await pumpStorePage(tester);
        await pumpStore(tester);
        // Catalog-backed updates still work.
        expect(find.text("Update"), findsOneWidget);

        await tester.runAsync(
          () => settings.setStoreOfficialCatalogEnabled(false),
        );
        await tester.tap(find.byTooltip("Refresh"));
        await pumpStore(tester);

        expect(find.text("Updatable OCR Model"), findsOneWidget);
        expect(find.text("Update"), findsNothing);
        expect(find.text("Re-download"), findsNothing);
        expect(find.text("Use"), findsOneWidget);
        expect(find.text("Uninstall"), findsOneWidget);
      },
    );

    testWidgets("discards an update check from a superseded load", (
      tester,
    ) async {
      await settings.setStoreOfficialCatalogEnabled(true);
      final installed = (await tester.runAsync(() {
        return seedInstalledOcrModel(
          storageKey: "ppocr-updatable",
          manifestId: "ppocr-updatable",
          name: "Updatable OCR Model",
          remoteVersion: "v1@2026-01-01T00:00:00Z",
        );
      }))!;
      cleanupInstalledKeys.add(installed.itemId);

      // Two release checks from successive loads: the older one reports v2
      // (an update) and the newer one reports v1 (no update). They finish in
      // reverse order, so only the generation guard can discard the stale
      // v2 result; without it the Update button would appear.
      final gateOld = Completer<void>();
      final gateNew = Completer<void>();
      final originalAdapter = AppHttp.dio.httpClientAdapter;
      final adapter = _StoreUpdateAdapter(
        repo: "example/delayed",
        releaseResponse: (index) async {
          if (index == 0) {
            await gateOld.future;
            return jsonEncode({
              "tag_name": "v2",
              "published_at": "2026-12-01T00:00:00Z",
              "assets": [],
            });
          }
          await gateNew.future;
          return jsonEncode({
            "tag_name": "v1",
            "published_at": "2026-01-01T00:00:00Z",
            "assets": [],
          });
        },
      );
      AppHttp.dio.httpClientAdapter = adapter;
      addTearDown(() => AppHttp.dio.httpClientAdapter = originalAdapter);

      // Warm only the catalog cache so both loads render the catalog-backed
      // card while their release checks stay gated.
      await tester.runAsync(() {
        return StoreService.instance.fetchCatalogs(forceRefresh: true);
      });

      await pumpStorePage(tester);
      for (var i = 0; i < 30 && adapter.releaseRequestCount < 1; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(adapter.releaseRequestCount, 1);

      await tester.tap(find.byTooltip("Refresh"));
      for (var i = 0; i < 30 && adapter.releaseRequestCount < 2; i++) {
        // The reload awaits real DB/file IO before its update check, then Dio
        // needs the fake clock to advance through its interceptor chain.
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(adapter.releaseRequestCount, 2);

      // Newer check finishes first with "no update".
      gateNew.complete();
      await tester.pumpAndSettle();
      expect(find.text("Update"), findsNothing);
      expect(find.text("Re-download"), findsOneWidget);

      // Older check now finishes with "update available" but must be ignored.
      gateOld.complete();
      await tester.pumpAndSettle();

      expect(find.text("Updatable OCR Model"), findsOneWidget);
      expect(find.text("Update"), findsNothing);
      expect(find.text("Re-download"), findsOneWidget);
      expect(find.text("Use"), findsOneWidget);
      expect(find.text("Uninstall"), findsOneWidget);
    });
  });

  group("StoreService local OCR import", () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test("skips a malformed YAML and installs a valid package", () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        "ciyue-store-ocr-",
      );
      addTearDown(() async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel("plugins.flutter.io/path_provider"),
              null,
            );
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel("plugins.flutter.io/path_provider"),
            (call) async => tempRoot.path,
          );

      final source = Directory(p.join(tempRoot.path, "source"));
      await source.create(recursive: true);
      await File(p.join(source.path, "det.onnx")).writeAsBytes([1, 2, 3]);
      await File(p.join(source.path, "inference.onnx")).writeAsBytes([4, 5]);
      await File(p.join(source.path, "a_bad.yml"))
          .writeAsString("PostProcess: [unclosed");
      await File(p.join(source.path, "z_good.yml")).writeAsString("""
PostProcess:
  character_dict:
    - a
    - b
""");

      final installed = await StoreService.instance
          .importLocalOcrModelDirectory(
            source,
            name: "Test OCR",
            scripts: const ["latin"],
          );

      final installDir = Directory(installed.installDir);
      expect(await File(p.join(installDir.path, "det.onnx")).exists(), isTrue);
      expect(await File(p.join(installDir.path, "rec.onnx")).exists(), isTrue);
      expect(await File(p.join(installDir.path, "keys.txt")).exists(), isTrue);
      final manifest = await File(
        p.join(installDir.path, ocrModelManifestFileName),
      ).readAsString();
      expect(manifest, contains('"scripts":["latin"]'));
    });
  });
}
