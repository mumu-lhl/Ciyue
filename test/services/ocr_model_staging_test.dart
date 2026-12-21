import "dart:convert";
import "dart:io";

import "package:ciyue/services/ocr_model_staging.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path/path.dart" as p;

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp("ocr_staging_test");
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test("keeps colliding staging names distinct", () async {
    final paths = <String>[];
    for (final name in ["foo.onnx", "2_foo.onnx", "foo.onnx"]) {
      final file = await uniqueStagingFile(directory, name);
      await file.writeAsString(name);
      paths.add(file.path);
    }

    expect(paths.toSet(), hasLength(3));
    expect(await File(paths[0]).readAsString(), "foo.onnx");
    expect(await File(paths[1]).readAsString(), "2_foo.onnx");
    expect(await File(paths[2]).readAsString(), "foo.onnx");
  });

  test("skips an occupied suffixed candidate", () async {
    await File(p.join(directory.path, "foo.onnx")).writeAsString("original");
    await File(p.join(directory.path, "1_foo.onnx")).writeAsString("occupied");

    final file = await uniqueStagingFile(directory, "foo.onnx");

    expect(p.basename(file.path), "2_foo.onnx");
  });

  test("reserves room for a multi-digit prefix within 255 bytes", () {
    final filename = "${"a" * 250}.onnx";
    final candidate = stagedFilename(filename, 10);

    expect(utf8.encode(candidate).length, lessThanOrEqualTo(255));
    expect(candidate, startsWith("10_"));
    expect(candidate, endsWith(".onnx"));
  });

  test("truncates long names on UTF-8 boundaries", () {
    final filename = "${"篆" * 100}.onnx";
    final candidate = stagedFilename(filename, 1);

    expect(utf8.encode(candidate).length, lessThanOrEqualTo(255));
    expect(candidate, endsWith(".onnx"));
    expect(utf8.decode(utf8.encode(candidate)), candidate);
  });

  test("caps names when the extension exhausts the byte budget", () {
    final filename = "a.${"x" * 300}";
    final candidate = stagedFilename(filename, 10);

    expect(utf8.encode(candidate).length, lessThanOrEqualTo(255));
    expect(candidate, startsWith("10_"));
  });

  test("preserves detector and recognizer role hints when shortening", () {
    final detector = stagedFilename("${"篆" * 84}det.onnx", 0);
    final recognizer = stagedFilename("${"篆" * 84}rec.onnx", 10);

    expect(utf8.encode(detector).length, lessThanOrEqualTo(255));
    expect(detector.endsWith(".onnx"), isTrue);
    expect(detector.toLowerCase(), contains("det"));
    expect(utf8.encode(recognizer).length, lessThanOrEqualTo(255));
    expect(recognizer.endsWith(".onnx"), isTrue);
    expect(recognizer.toLowerCase(), contains("rec"));
  });
}
