import "dart:math" as math;

/// A point in the coordinate space of the recognized image.
class ImageOcrPoint {
  const ImageOcrPoint(this.x, this.y);

  final double x;
  final double y;
}

/// One word the user can tap in a recognized image.
class ImageOcrToken {
  const ImageOcrToken({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.lineIndex,
    required this.order,
    required this.hasWhitespaceBefore,
    this.polygon = const [],
  });

  factory ImageOcrToken.fromMap(Map<Object?, Object?> map) {
    final polygon = <ImageOcrPoint>[];
    final rawPolygon = map["polygon"];
    if (rawPolygon is List) {
      for (final point in rawPolygon) {
        if (point is List &&
            point.length >= 2 &&
            point[0] is num &&
            point[1] is num) {
          polygon.add(
            ImageOcrPoint(
              (point[0] as num).toDouble(),
              (point[1] as num).toDouble(),
            ),
          );
        }
      }
    }
    return ImageOcrToken(
      text: map["text"] as String? ?? "",
      left: (map["left"] as num?)?.toInt() ?? 0,
      top: (map["top"] as num?)?.toInt() ?? 0,
      right: (map["right"] as num?)?.toInt() ?? 0,
      bottom: (map["bottom"] as num?)?.toInt() ?? 0,
      lineIndex: (map["lineIndex"] as num?)?.toInt() ?? 0,
      order: (map["order"] as num?)?.toInt() ?? 0,
      hasWhitespaceBefore: map["hasWhitespaceBefore"] == true,
      polygon: polygon,
    );
  }

  final String text;
  final int left;
  final int top;
  final int right;
  final int bottom;
  final int lineIndex;
  final int order;

  /// True when whitespace separated this token from the previous one.
  final bool hasWhitespaceBefore;

  /// Oriented outline in image pixels, or empty when only the box is known.
  final List<ImageOcrPoint> polygon;
}

/// The words recognized in a picture, in reading order.
class ImageOcrResult {
  const ImageOcrResult({
    required this.previewPath,
    required this.width,
    required this.height,
    required this.tokens,
    this.text = "",
  });

  factory ImageOcrResult.fromMap(Map<Object?, Object?> map) {
    final previewPath = map["previewPath"];
    final width = map["width"];
    final height = map["height"];
    final rawTokens = map["tokens"];
    final rawText = map["text"];
    if (previewPath is! String ||
        width is! int ||
        height is! int ||
        rawTokens is! List ||
        (rawText != null && rawText is! String)) {
      throw const FormatException("Invalid OCR image result");
    }
    final tokens = rawTokens
        .whereType<Map>()
        .map((token) => ImageOcrToken.fromMap(token.cast<Object?, Object?>()))
        .toList(growable: false);
    return ImageOcrResult(
      previewPath: previewPath,
      width: width,
      height: height,
      tokens: tokens,
      // Older payloads only carried tokens; their text is lossy (no
      // punctuation), so native always sends `text` now.
      text: rawText is String ? rawText : joinImageOcrTokens(tokens),
    );
  }

  /// JPEG copy of the exact bitmap that was recognized.
  final String previewPath;
  final int width;
  final int height;
  final List<ImageOcrToken> tokens;

  /// Recognized text in reading order, preserving punctuation and line breaks.
  final String text;
}

/// Joins the selected words into the query sent to the dictionary.
///
/// Mirrors the native tokenizer: Latin words keep the spaces between them,
/// CJK words do not because the segmentation already produced
/// dictionary-sized units.
String joinImageOcrTokens(List<ImageOcrToken> tokens) {
  if (tokens.isEmpty) return "";
  final ordered = [...tokens]..sort((a, b) => a.order.compareTo(b.order));
  final buffer = StringBuffer();
  ImageOcrToken? previous;
  for (final token in ordered) {
    if (previous != null && _needsSpace(previous, token)) {
      buffer.write(" ");
    }
    buffer.write(token.text);
    previous = token;
  }
  return buffer.toString();
}

bool _needsSpace(ImageOcrToken left, ImageOcrToken right) {
  if (left.text.isEmpty || right.text.isEmpty) return false;
  final last = left.text.runes.last;
  final first = right.text.runes.first;
  if (!_isCjk(last) && !_isCjk(first)) return true;
  // Mixed-script selections can have a real space between a CJK and a
  // non-CJK word ("猫 cat"); preserve it from the recognized line.
  return left.lineIndex == right.lineIndex && right.hasWhitespaceBefore;
}

bool _isCjk(int codePoint) =>
    (codePoint >= 0x1100 && codePoint <= 0x11FF) || // Hangul Jamo
    (codePoint >= 0x3040 && codePoint <= 0x30FF) || // Hiragana and Katakana
    (codePoint >= 0x31F0 && codePoint <= 0x31FF) || // Katakana Phonetic Ext.
    (codePoint >= 0x3400 && codePoint <= 0x4DBF) || // CJK Extension A
    (codePoint >= 0x4E00 && codePoint <= 0x9FFF) || // CJK Unified Ideographs
    (codePoint >= 0xA960 && codePoint <= 0xA97F) || // Hangul Jamo Ext. A
    (codePoint >= 0xAC00 && codePoint <= 0xD7AF) || // Hangul Syllables
    (codePoint >= 0xD7B0 && codePoint <= 0xD7FF) || // Hangul Jamo Ext. B
    (codePoint >= 0xF900 && codePoint <= 0xFAFF) || // CJK Compat. Ideographs
    (codePoint >= 0xFF66 && codePoint <= 0xFF9F) || // Halfwidth Katakana
    (codePoint >= 0x20000 && codePoint <= 0x2CEAF) || // CJK Extensions B-F
    (codePoint >= 0x2CEB0 && codePoint <= 0x2EBEF) || // CJK Extension F
    (codePoint >= 0x30000 && codePoint <= 0x3134F); // CJK Extension G

/// Finds the token under a point in image pixels, or -1 when none is close
/// enough. Later tokens win so the drawing order matches hit testing.
int findImageOcrTokenAt(
  List<ImageOcrToken> tokens,
  double x,
  double y, {
  double padding = 0,
}) {
  for (var index = tokens.length - 1; index >= 0; index--) {
    final token = tokens[index];
    if (token.polygon.length >= 3) {
      if (_pointInPolygon(token.polygon, x, y) ||
          _distanceToPolygon(token.polygon, x, y) <= padding) {
        return index;
      }
    } else if (x >= token.left - padding &&
        x <= token.right + padding &&
        y >= token.top - padding &&
        y <= token.bottom + padding) {
      return index;
    }
  }
  return -1;
}

bool _pointInPolygon(List<ImageOcrPoint> polygon, double x, double y) {
  var inside = false;
  var previous = polygon.length - 1;
  for (var index = 0; index < polygon.length; index++) {
    final current = polygon[index];
    final other = polygon[previous];
    if ((current.y > y) != (other.y > y) &&
        x <
            (other.x - current.x) * (y - current.y) / (other.y - current.y) +
                current.x) {
      inside = !inside;
    }
    previous = index;
  }
  return inside;
}

double _distanceToPolygon(List<ImageOcrPoint> polygon, double x, double y) {
  var bestSquared = double.infinity;
  var previous = polygon.length - 1;
  for (var index = 0; index < polygon.length; index++) {
    final current = polygon[index];
    final other = polygon[previous];
    final squared = _distanceSquaredToSegment(
      x,
      y,
      current.x,
      current.y,
      other.x,
      other.y,
    );
    if (squared < bestSquared) bestSquared = squared;
    previous = index;
  }
  return math.sqrt(bestSquared);
}

double _distanceSquaredToSegment(
  double px,
  double py,
  double ax,
  double ay,
  double bx,
  double by,
) {
  final dx = bx - ax;
  final dy = by - ay;
  final lengthSquared = dx * dx + dy * dy;
  final t = lengthSquared == 0
      ? 0.0
      : (((px - ax) * dx + (py - ay) * dy) / lengthSquared).clamp(0.0, 1.0);
  final nearestX = ax + dx * t;
  final nearestY = ay + dy * t;
  final offsetX = px - nearestX;
  final offsetY = py - nearestY;
  return offsetX * offsetX + offsetY * offsetY;
}
