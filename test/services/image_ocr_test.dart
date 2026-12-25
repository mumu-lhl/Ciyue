import "package:ciyue/models/ocr_image.dart";
import "package:ciyue/services/image_ocr.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel("org.eu.mumulhl.ciyue");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test("returns recognized tokens from the platform channel", () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, "ocrRecognizeImage");
      expect(call.arguments, {"path": "/tmp/photo.jpg", "rotation": 0});
      return {
        "previewPath": "/tmp/preview.jpg",
        "width": 100,
        "height": 50,
        "text": "word!",
        "tokens": [
          {
            "text": "word",
            "left": 1,
            "top": 2,
            "right": 30,
            "bottom": 12,
            "polygon": [
              [1.0, 2.0],
              [30.0, 2.0],
              [30.0, 12.0],
              [1.0, 12.0],
            ],
            "lineIndex": 0,
            "order": 0,
            "hasWhitespaceBefore": false,
          },
        ],
      };
    });

    final result = await ImageOcr.recognize("/tmp/photo.jpg");

    expect(result, isA<ImageOcrResult>());
    expect(result.previewPath, "/tmp/preview.jpg");
    expect(result.text, "word!");
    expect(result.tokens.single.text, "word");
  });

  test("sends the normalized rotation to the platform channel", () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.arguments, {"path": "/tmp/photo.jpg", "rotation": 270});
      return {
        "previewPath": "/tmp/preview.jpg",
        "width": 50,
        "height": 100,
        "tokens": [],
      };
    });

    await ImageOcr.recognize("/tmp/photo.jpg", rotation: -90);
  });

  test("maps platform errors to typed exceptions", () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: "no_model"),
    );

    await expectLater(
      ImageOcr.recognize("/tmp/photo.jpg"),
      throwsA(
        isA<ImageOcrException>().having(
          (error) => error.isModelMissing,
          "isModelMissing",
          isTrue,
        ),
      ),
    );
  });

  test("reports unsupported when no native handler is installed", () async {
    await expectLater(
      ImageOcr.recognize("/tmp/photo.jpg"),
      throwsA(
        isA<ImageOcrException>().having(
          (error) => error.code,
          "code",
          "unsupported",
        ),
      ),
    );
  });
}
