import "package:ciyue/models/ocr_image.dart";
import "package:flutter_test/flutter_test.dart";

ImageOcrToken _token(
  String text, {
  int order = 0,
  int lineIndex = 0,
  bool hasWhitespaceBefore = false,
  List<ImageOcrPoint> polygon = const [],
}) => ImageOcrToken(
  text: text,
  left: order * 100,
  top: lineIndex * 100,
  right: order * 100 + 80,
  bottom: lineIndex * 100 + 40,
  lineIndex: lineIndex,
  order: order,
  hasWhitespaceBefore: hasWhitespaceBefore,
  polygon: polygon,
);

void main() {
  group("ImageOcrResult.fromMap", () {
    test("parses the channel result", () {
      final result = ImageOcrResult.fromMap({
        "previewPath": "/tmp/preview.jpg",
        "width": 640,
        "height": 480,
        "text": "Hello, world!",
        "tokens": [
          {
            "text": "hello",
            "left": 10,
            "top": 20,
            "right": 80,
            "bottom": 50,
            "polygon": [
              [10.0, 20.0],
              [80.0, 20.0],
              [80.0, 50.0],
              [10.0, 50.0],
            ],
            "lineIndex": 0,
            "order": 0,
            "hasWhitespaceBefore": false,
          },
          {
            "text": "world",
            "left": 90,
            "top": 20,
            "right": 160,
            "bottom": 50,
            "polygon": [],
            "lineIndex": 0,
            "order": 1,
            "hasWhitespaceBefore": true,
          },
        ],
      });

      expect(result.previewPath, "/tmp/preview.jpg");
      expect(result.width, 640);
      expect(result.height, 480);
      expect(result.text, "Hello, world!");
      expect(result.tokens, hasLength(2));
      final first = result.tokens.first;
      expect(first.text, "hello");
      expect(first.right, 80);
      expect(first.hasWhitespaceBefore, isFalse);
      expect(first.polygon, hasLength(4));
      expect(first.polygon[2].x, 80.0);
      expect(first.polygon[2].y, 50.0);
      expect(result.tokens[1].hasWhitespaceBefore, isTrue);
      expect(result.tokens[1].polygon, isEmpty);
    });

    test("falls back to token text when the payload has no text", () {
      final result = ImageOcrResult.fromMap({
        "previewPath": "/tmp/preview.jpg",
        "width": 100,
        "height": 50,
        "tokens": [
          {
            "text": "hello",
            "left": 0,
            "top": 0,
            "right": 40,
            "bottom": 20,
            "lineIndex": 0,
            "order": 0,
            "hasWhitespaceBefore": false,
          },
          {
            "text": "world",
            "left": 50,
            "top": 0,
            "right": 90,
            "bottom": 20,
            "lineIndex": 0,
            "order": 1,
            "hasWhitespaceBefore": true,
          },
        ],
      });

      expect(result.text, "hello world");
    });

    test("rejects a malformed result", () {
      expect(
        () => ImageOcrResult.fromMap({"width": 640}),
        throwsFormatException,
      );
    });

    test("rejects a non-string text field", () {
      expect(
        () => ImageOcrResult.fromMap({
          "previewPath": "/tmp/preview.jpg",
          "width": 640,
          "height": 480,
          "tokens": const [],
          "text": 42,
        }),
        throwsFormatException,
      );
    });
  });

  group("joinImageOcrTokens", () {
    test("keeps spaces between Latin words in any order", () {
      final tokens = [
        _token("hello", order: 0),
        _token("world", order: 1, hasWhitespaceBefore: true),
      ];
      expect(joinImageOcrTokens(tokens.reversed.toList()), "hello world");
    });

    test("does not add spaces between CJK words", () {
      final tokens = [_token("你", order: 0), _token("好", order: 1)];
      expect(joinImageOcrTokens(tokens), "你好");
    });

    test("preserves a space between CJK and Latin on the same line", () {
      final tokens = [
        _token("猫", order: 0),
        _token("cat", order: 1, hasWhitespaceBefore: true),
      ];
      expect(joinImageOcrTokens(tokens), "猫 cat");
    });

    test("does not add a space across lines for mixed scripts", () {
      final tokens = [
        _token("猫", order: 0),
        _token("cat", order: 1, lineIndex: 1, hasWhitespaceBefore: true),
      ];
      expect(joinImageOcrTokens(tokens), "猫cat");
    });
  });

  group("findImageOcrTokenAt", () {
    test("finds a token by its box", () {
      final tokens = [_token("hello", order: 0), _token("world", order: 1)];
      expect(findImageOcrTokenAt(tokens, 10, 10), 0);
      expect(findImageOcrTokenAt(tokens, 120, 10), 1);
      expect(findImageOcrTokenAt(tokens, 300, 300), -1);
    });

    test("uses the polygon when present and honours padding", () {
      final polygon = [
        const ImageOcrPoint(0, 0),
        const ImageOcrPoint(40, 0),
        const ImageOcrPoint(40, 40),
        const ImageOcrPoint(0, 40),
      ];
      final tokens = [_token("word", polygon: polygon)];
      expect(findImageOcrTokenAt(tokens, 20, 20), 0);
      expect(findImageOcrTokenAt(tokens, 43, 20), -1);
      expect(findImageOcrTokenAt(tokens, 43, 20, padding: 5), 0);
    });

    test("prefers later tokens when boxes overlap", () {
      final tokens = [_token("first", order: 0), _token("second", order: 0)];
      expect(findImageOcrTokenAt(tokens, 20, 20), 1);
    });
  });
}
