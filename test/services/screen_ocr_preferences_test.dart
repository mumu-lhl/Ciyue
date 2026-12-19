import "dart:io";

import "package:ciyue/services/screen_ocr_preferences.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory directory;

  ScreenOcrPreferences store() =>
      ScreenOcrPreferences(directory: () async => directory);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp("ciyue-screen-ocr-");
    addTearDown(() => directory.delete(recursive: true));
  });

  test("is disabled by default", () async {
    expect(await store().readEnabled(), isFalse);
  });

  test("remembers whether the feature is enabled", () async {
    await store().writeEnabled(true);
    expect(await store().readEnabled(), isTrue);

    await store().writeEnabled(false);
    expect(await store().readEnabled(), isFalse);
  });

  test("defaults to automatic script selection", () async {
    expect(await store().readScript(), ScreenOcrScript.auto);
  });

  test("remembers the selected script", () async {
    await store().writeScript(ScreenOcrScript.japanese);
    expect(await store().readScript(), ScreenOcrScript.japanese);
  });

  test("falls back to automatic for an unknown script", () async {
    await File("${directory.path}/$screenOcrScriptFileName")
        .writeAsString("klingon");

    expect(await store().readScript(), ScreenOcrScript.auto);
  });

  test("parses every value the settings page can write", () {
    for (final script in ScreenOcrScript.values) {
      expect(ScreenOcrScript.parse(script.value), script);
    }
    expect(ScreenOcrScript.parse(null), ScreenOcrScript.auto);
    expect(ScreenOcrScript.parse(""), ScreenOcrScript.auto);
  });

  test("remembers and clears the active OCR model", () async {
    const model = ScreenOcrModelSelection(
      id: "ppocr-v6-small",
      name: "PP-OCRv6 Small",
      directory: "/data/model",
      scripts: ["latin", "chinese"],
    );
    await store().writeActiveModel(model);

    final loaded = await store().readActiveModel();
    expect(loaded?.id, model.id);
    expect(loaded?.name, model.name);
    expect(loaded?.directory, model.directory);
    expect(loaded?.scripts, model.scripts);

    await store().clearActiveModelIfDirectory("/data/other");
    expect(await store().readActiveModel(), isNotNull);

    await store().clearActiveModelIfDirectory("/data/model");
    expect(await store().readActiveModel(), isNull);
  });

  test("keeps several active OCR models at once", () async {
    const latin = ScreenOcrModelSelection(
      id: "ppocr-v6-small",
      name: "PP-OCRv6 Small",
      directory: "/data/latin",
      scripts: ["latin", "chinese", "japanese"],
    );
    const cyrillic = ScreenOcrModelSelection(
      id: "ppocr-v5-cyrillic",
      name: "PP-OCRv5 Cyrillic",
      directory: "/data/cyrillic",
      scripts: ["cyrillic"],
    );

    await store().writeActiveModel(latin);
    await store().writeActiveModel(cyrillic);

    final models = await store().readActiveModels();
    expect(models.map((model) => model.id), [latin.id, cyrillic.id]);
    expect(models.map((model) => model.scripts), [
      latin.scripts,
      cyrillic.scripts,
    ]);
    expect((await store().readActiveModel())?.id, cyrillic.id);

    await store().deactivateModel(latin.directory);
    expect((await store().readActiveModels()).map((model) => model.id), [
      cyrillic.id,
    ]);

    await store().clearActiveModelIfDirectory(cyrillic.directory);
    expect(await store().readActiveModels(), isEmpty);
  });

  test("reactivating a model replaces only that entry", () async {
    const latin = ScreenOcrModelSelection(
      id: "ppocr-v6-small",
      name: "PP-OCRv6 Small",
      directory: "/data/latin",
      scripts: ["latin"],
    );
    const cyrillic = ScreenOcrModelSelection(
      id: "ppocr-v5-cyrillic",
      name: "PP-OCRv5 Cyrillic",
      directory: "/data/cyrillic",
      scripts: ["cyrillic"],
    );
    final updated = ScreenOcrModelSelection(
      id: latin.id,
      name: "PP-OCRv6 Small (updated)",
      directory: "/data/latin-v2",
      scripts: const ["latin", "chinese"],
    );

    await store().writeActiveModel(latin);
    await store().writeActiveModel(cyrillic);
    await store().writeActiveModel(updated);

    final models = await store().readActiveModels();
    expect(models.map((model) => model.id), [cyrillic.id, updated.id]);
    expect(models.last.scripts, updated.scripts);
  });

  test("reads the legacy single-model setting", () async {
    const legacy = ScreenOcrModelSelection(
      id: "ppocr-v6-small",
      name: "PP-OCRv6 Small",
      directory: "/data/model",
      scripts: ["latin", "chinese"],
    );
    await File("${directory.path}/$screenOcrModelFileName")
        .writeAsString(legacy.directory);
    await File("${directory.path}/$screenOcrModelScriptsFileName")
        .writeAsString(legacy.scripts.join(","));
    await File("${directory.path}/$screenOcrModelNameFileName")
        .writeAsString(legacy.name);
    await File("${directory.path}/$screenOcrModelIdFileName")
        .writeAsString(legacy.id);

    final models = await store().readActiveModels();
    expect(models, hasLength(1));
    expect(models.single.directory, legacy.directory);
    expect(models.single.scripts, legacy.scripts);
  });

  test("serializes concurrent active model changes", () async {
    const latin = ScreenOcrModelSelection(
      id: "ppocr-v6-small",
      name: "PP-OCRv6 Small",
      directory: "/data/latin",
      scripts: ["latin"],
    );
    const cyrillic = ScreenOcrModelSelection(
      id: "ppocr-v5-cyrillic",
      name: "PP-OCRv5 Cyrillic",
      directory: "/data/cyrillic",
      scripts: ["cyrillic"],
    );

    await Future.wait([
      store().writeActiveModel(latin),
      store().writeActiveModel(cyrillic),
    ]);

    final models = await store().readActiveModels();
    expect(
      models.map((model) => model.id),
      containsAll([latin.id, cyrillic.id]),
    );
  });

  test("consumes the open-store request only once", () async {
    expect(await store().takeOpenStoreRequest(), isFalse);
    await File("${directory.path}/$screenOcrOpenStoreFileName")
        .writeAsString("true");

    expect(await store().takeOpenStoreRequest(), isTrue);
    expect(await store().takeOpenStoreRequest(), isFalse);
  });

  test("overlapping open-store consumers do not throw", () async {
    await File("${directory.path}/$screenOcrOpenStoreFileName")
        .writeAsString("true");

    final results = await Future.wait([
      store().takeOpenStoreRequest(),
      store().takeOpenStoreRequest(),
    ]);

    expect(results.where((consumed) => consumed), hasLength(1));
  });
}
