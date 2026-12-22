import "dart:convert";
import "dart:io";

import "package:ciyue/models/ocr_image.dart";
import "package:ciyue/ui/pages/image_ocr/ocr_image_view.dart";
import "package:flutter/gestures.dart" show PointerDeviceKind;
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

ImageOcrResult _twoWordResult(String previewPath) => ImageOcrResult(
  previewPath: previewPath,
  width: 100,
  height: 100,
  tokens: [
    _token("hello", left: 0, right: 40),
    _token("world", left: 50, right: 90, order: 1, hasWhitespaceBefore: true),
  ],
);

Future<void> _pumpView(
  WidgetTester tester,
  ImageOcrResult result,
  List<String> lookups,
) async {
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
}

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

  testWidgets("pinch zoom maps taps to the zoomed word", (tester) async {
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
    final focal = topLeft + const Offset(50 + 20, 20);
    final first = await tester.startGesture(
      focal - const Offset(15, 0),
      pointer: 1,
    );
    final second = await tester.startGesture(
      focal + const Offset(15, 0),
      pointer: 2,
    );
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await first.moveBy(const Offset(-4, 0));
      await second.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await first.up();
    await second.up();
    await tester.pump();

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final matrix = viewer.transformationController!.value;
    expect(matrix.getMaxScaleOnAxis(), greaterThan(1));

    // "world" is at display x 100..140, y 0..40 in the unscaled layout.
    final viewportPoint = MatrixUtils.transformPoint(
      matrix,
      const Offset(120, 20),
    );
    await tester.tapAt(topLeft + viewportPoint);
    await tester.pump();
    expect(lookups, ["world"]);
  });

  testWidgets("one-finger drag still selects a phrase after zooming", (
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
    final focal = topLeft + const Offset(50 + 20, 20);
    final first = await tester.startGesture(
      focal - const Offset(15, 0),
      pointer: 1,
    );
    final second = await tester.startGesture(
      focal + const Offset(15, 0),
      pointer: 2,
    );
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await first.moveBy(const Offset(-4, 0));
      await second.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await first.up();
    await second.up();
    await tester.pump();

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final matrix = viewer.transformationController!.value;
    final scale = matrix.getMaxScaleOnAxis();
    final helloPoint = MatrixUtils.transformPoint(matrix, const Offset(70, 20));
    final worldPoint = MatrixUtils.transformPoint(
      matrix,
      const Offset(120, 20),
    );

    await tester.dragFrom(topLeft + helloPoint, worldPoint - helloPoint);
    await tester.pump();

    expect(lookups, ["hello world"]);
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(), scale);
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

  testWidgets("two-finger drag enables pan and moves the picture", (
    tester,
  ) async {
    final lookups = <String>[];
    await _pumpView(tester, _twoWordResult(previewPath), lookups);
    final topLeft = tester.getTopLeft(find.byType(OcrImageView));
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final controller = viewer.transformationController!;

    // Zoom in first.
    final zoomFocal = topLeft + const Offset(70, 20);
    final pinchFirst = await tester.startGesture(
      zoomFocal - const Offset(15, 0),
      pointer: 1,
    );
    final pinchSecond = await tester.startGesture(
      zoomFocal + const Offset(15, 0),
      pointer: 2,
    );
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await pinchFirst.moveBy(const Offset(-4, 0));
      await pinchSecond.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pinchFirst.up();
    await pinchSecond.up();
    await tester.pump();
    expect(
      tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .panEnabled,
      isFalse,
    );

    final translationBefore = controller.value.getTranslation();

    // A fresh two-finger gesture re-enables pan while both pointers are down.
    final first = await tester.startGesture(
      topLeft + const Offset(40, 60),
      pointer: 1,
    );
    final second = await tester.startGesture(
      topLeft + const Offset(70, 60),
      pointer: 2,
    );
    await tester.pump();
    expect(
      tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .panEnabled,
      isTrue,
    );
    await first.moveBy(const Offset(40, 0));
    await tester.pump();
    await second.moveBy(const Offset(40, 0));
    await tester.pump();
    await first.moveBy(const Offset(10, 0));
    await second.moveBy(const Offset(10, 0));
    await tester.pump();

    // Lifting one finger leaves one pointer, so pan is off again.
    await first.up();
    await tester.pump();
    expect(
      tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .panEnabled,
      isFalse,
    );
    await second.up();
    await tester.pump();

    final translationAfter = controller.value.getTranslation();
    expect(translationAfter.x, isNot(closeTo(translationBefore.x, 0.01)));
    expect(lookups, isEmpty);
  });

  testWidgets("mouse wheel zoom does not select or look up a word", (
    tester,
  ) async {
    final lookups = <String>[];
    await _pumpView(tester, _twoWordResult(previewPath), lookups);
    final topLeft = tester.getTopLeft(find.byType(OcrImageView));
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final pointer = TestPointer(1, PointerDeviceKind.mouse);

    await tester.sendEventToBinding(
      pointer.hover(topLeft + const Offset(120, 20)),
    );
    await tester.pump();
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -100)));
    await tester.pumpAndSettle();

    expect(
      viewer.transformationController!.value.getMaxScaleOnAxis(),
      greaterThan(1),
    );
    expect(lookups, isEmpty);
  });

  testWidgets("a cancelled drag does not look up the selection", (
    tester,
  ) async {
    final lookups = <String>[];
    await _pumpView(tester, _twoWordResult(previewPath), lookups);
    final topLeft = tester.getTopLeft(find.byType(OcrImageView));

    final gesture = await tester.startGesture(topLeft + const Offset(70, 20));
    await gesture.moveBy(const Offset(50, 0));
    await tester.pump();
    await gesture.cancel();
    await tester.pumpAndSettle();

    expect(lookups, isEmpty);
  });

  testWidgets("a second finger landing during a selection cancels it", (
    tester,
  ) async {
    final lookups = <String>[];
    await _pumpView(tester, _twoWordResult(previewPath), lookups);
    final topLeft = tester.getTopLeft(find.byType(OcrImageView));

    final first = await tester.startGesture(
      topLeft + const Offset(70, 20),
      pointer: 1,
    );
    await first.moveBy(const Offset(50, 0));
    await tester.pump();
    final second = await tester.startGesture(
      topLeft + const Offset(120, 60),
      pointer: 2,
    );
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pumpAndSettle();

    expect(lookups, isEmpty);
  });

  testWidgets("lifting one pinch finger does not restart a selection", (
    tester,
  ) async {
    final lookups = <String>[];
    await _pumpView(tester, _twoWordResult(previewPath), lookups);
    final topLeft = tester.getTopLeft(find.byType(OcrImageView));

    final first = await tester.startGesture(
      topLeft + const Offset(55, 20),
      pointer: 1,
    );
    final second = await tester.startGesture(
      topLeft + const Offset(85, 20),
      pointer: 2,
    );
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await first.moveBy(const Offset(-4, 0));
      await second.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await first.up();
    await tester.pump();
    await second.moveBy(const Offset(-30, 0));
    await tester.pump();
    await second.up();
    await tester.pumpAndSettle();

    expect(lookups, isEmpty);
  });

  testWidgets("trackpad pan-zoom enables pan and moves the picture", (
    tester,
  ) async {
    final lookups = <String>[];
    await _pumpView(tester, _twoWordResult(previewPath), lookups);
    final topLeft = tester.getTopLeft(find.byType(OcrImageView));
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final controller = viewer.transformationController!;

    // Zoom in first so translation is not clamped to the viewport at scale 1.
    final zoomFocal = topLeft + const Offset(70, 20);
    final pinchFirst = await tester.startGesture(
      zoomFocal - const Offset(15, 0),
      pointer: 1,
    );
    final pinchSecond = await tester.startGesture(
      zoomFocal + const Offset(15, 0),
      pointer: 2,
    );
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await pinchFirst.moveBy(const Offset(-4, 0));
      await pinchSecond.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pinchFirst.up();
    await pinchSecond.up();
    await tester.pump();
    final translationBefore = controller.value.getTranslation();

    final pointer = TestPointer(1, PointerDeviceKind.trackpad);
    final location = topLeft + const Offset(100, 50);
    await tester.sendEventToBinding(pointer.panZoomStart(location));
    await tester.pump();
    expect(
      tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .panEnabled,
      isTrue,
    );
    await tester.sendEventToBinding(
      pointer.panZoomUpdate(location, pan: const Offset(10, 0)),
    );
    await tester.pump();
    await tester.sendEventToBinding(
      pointer.panZoomUpdate(location, pan: const Offset(40, 0)),
    );
    await tester.pump();
    await tester.sendEventToBinding(pointer.panZoomEnd());
    await tester.pump();

    expect(
      tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .panEnabled,
      isFalse,
    );
    expect(
      controller.value.getTranslation().x,
      isNot(closeTo(translationBefore.x, 0.01)),
    );
    expect(lookups, isEmpty);
  });

  testWidgets(
    "wheel zoom during an active drag does not commit the selection",
    (tester) async {
      final lookups = <String>[];
      await _pumpView(tester, _twoWordResult(previewPath), lookups);
      final topLeft = tester.getTopLeft(find.byType(OcrImageView));

      final gesture = await tester.startGesture(
        topLeft + const Offset(70, 20),
        pointer: 1,
      );
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();

      final pointer = TestPointer(9, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(topLeft + const Offset(120, 20)),
      );
      await tester.pump();
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -100)));
      await tester.pump();
      expect(lookups, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(lookups, ["hello world"]);
    },
  );

  testWidgets("two-finger tap on a word does not look it up", (tester) async {
    final lookups = <String>[];
    await _pumpView(tester, _twoWordResult(previewPath), lookups);
    final topLeft = tester.getTopLeft(find.byType(OcrImageView));

    final first = await tester.startGesture(
      topLeft + const Offset(70, 20),
      pointer: 1,
    );
    final second = await tester.startGesture(
      topLeft + const Offset(75, 20),
      pointer: 2,
    );
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pumpAndSettle();

    expect(lookups, isEmpty);
  });
}
