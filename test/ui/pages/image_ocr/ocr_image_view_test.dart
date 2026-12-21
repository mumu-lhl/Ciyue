import "dart:convert";
import "dart:io";

import "package:ciyue/models/ocr_image.dart";
import "package:ciyue/ui/pages/image_ocr/ocr_image_view.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

ImageOcrToken _token(
  String text, {
  required int left,
  required int right,
  int order = 0,
  bool hasWhitespaceBefore = false,
}) => ImageOcrToken(
  text: text,
  left: left,
  top: 0,
  right: right,
  bottom: 40,
  lineIndex: 0,
  order: order,
  hasWhitespaceBefore: hasWhitespaceBefore,
);

void main() {
  late Directory tempDir;
  late String previewPath;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync("ciyue_ocr_image_test");
    previewPath = "${tempDir.path}/preview.png";
    // 1x1 transparent PNG, enough for Image.file to decode in a widget test.
    File(previewPath).writeAsBytesSync(
      base64Decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==",
      ),
    );
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets("tapping a word looks it up and dragging selects a phrase", (
    tester,
  ) async {
    final lookups = <String>[];
    final result = ImageOcrResult(
      previewPath: previewPath,
      width: 100,
      height: 100,
      tokens: [
        _token("hello", left: 0, right: 40),
        _token(
          "world",
          left: 50,
          right: 90,
          order: 1,
          hasWhitespaceBefore: true,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: OcrImageView(result: result, onLookup: lookups.add),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final topLeft = tester.getTopLeft(find.byType(OcrImageView));
    // The 100x100 image is letterboxed to the centre of the 200x100 box.
    final helloCenter = topLeft + const Offset(50 + 20, 20);
    await tester.tapAt(helloCenter);
    await tester.pump();
    expect(lookups, ["hello"]);

    final worldCenter = topLeft + const Offset(50 + 70, 20);
    await tester.dragFrom(
      helloCenter,
      Offset(worldCenter.dx - helloCenter.dx, 0),
    );
    await tester.pump();
    expect(lookups, ["hello", "hello world"]);
  });

  testWidgets("dragging from a narrow word anchors at pointer-down", (
    tester,
  ) async {
    final lookups = <String>[];
    final result = ImageOcrResult(
      previewPath: previewPath,
      width: 100,
      height: 100,
      tokens: [
        _token("a", left: 0, right: 8),
        _token("b", left: 20, right: 90, order: 1, hasWhitespaceBefore: true),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: OcrImageView(result: result, onLookup: lookups.add),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final topLeft = tester.getTopLeft(find.byType(OcrImageView));
    // Land inside the narrow first word, then cross into the second word
    // before the pan wins the gesture arena.
    final gesture = await tester.startGesture(
      topLeft + const Offset(50 + 3, 20),
    );
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(lookups, ["a b"]);
  });
}
