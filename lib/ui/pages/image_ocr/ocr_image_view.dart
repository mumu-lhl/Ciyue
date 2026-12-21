import "dart:io";
import "dart:math" as math;

import "package:ciyue/models/ocr_image.dart";
import "package:flutter/gestures.dart" show DragStartBehavior;
import "package:material_ui/material_ui.dart";

/// Shows the recognized picture with every word as a tap target.
///
/// A tap looks the word up; dragging from one word to another selects the
/// reading-order range between them, which is how a phrase is formed. The
/// word boxes are painted in image coordinates scaled to the displayed image,
/// so they stay aligned with the picture under any aspect ratio.
class OcrImageView extends StatefulWidget {
  const OcrImageView({super.key, required this.result, required this.onLookup});

  final ImageOcrResult result;
  final void Function(String text) onLookup;

  @override
  State<OcrImageView> createState() => _OcrImageViewState();
}

class _OcrImageViewState extends State<OcrImageView> {
  Set<int> _selected = const {};
  int? _anchor;

  @override
  void didUpdateWidget(covariant OcrImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.result != widget.result) {
      _selected = const {};
      _anchor = null;
    }
  }

  void _lookupSelection(List<ImageOcrToken> tokens) {
    final ordered = _selected.toList()..sort();
    final query = joinImageOcrTokens(
      ordered.map((index) => tokens[index]).toList(growable: false),
    );
    widget.onLookup(query);
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final tokens = result.tokens;
    if (result.width <= 0 || result.height <= 0) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fitted = applyBoxFit(
          BoxFit.contain,
          Size(result.width.toDouble(), result.height.toDouble()),
          constraints.biggest,
        );
        final destination = fitted.destination;
        final left = (constraints.maxWidth - destination.width) / 2;
        final top = (constraints.maxHeight - destination.height) / 2;
        final imageRect = Rect.fromLTWH(
          left,
          top,
          destination.width,
          destination.height,
        );
        final scaleX = result.width / destination.width;
        final scaleY = result.height / destination.height;
        final double hitPadding = 2 * math.max(scaleX, scaleY);

        int tokenAt(Offset local) {
          final x = (local.dx - imageRect.left) * scaleX;
          final y = (local.dy - imageRect.top) * scaleY;
          if (x < 0 || y < 0 || x > result.width || y > result.height) {
            return -1;
          }
          return findImageOcrTokenAt(tokens, x, y, padding: hitPadding);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (details) {
            final index = tokenAt(details.localPosition);
            if (index < 0) {
              if (_selected.isNotEmpty) {
                setState(() => _selected = const {});
              }
              return;
            }
            setState(() {
              _selected = {index};
              _anchor = null;
            });
            widget.onLookup(tokens[index].text);
          },
          onPanStart: (details) {
            final index = tokenAt(details.localPosition);
            setState(() {
              _anchor = index >= 0 ? index : null;
              _selected = index >= 0 ? {index} : const {};
            });
          },
          onPanUpdate: (details) {
            final anchor = _anchor;
            if (anchor == null) return;
            final current = tokenAt(details.localPosition);
            if (current < 0) return;
            final low = math.min(anchor, current);
            final high = math.max(anchor, current);
            setState(() {
              _selected = {for (var i = low; i <= high; i++) i};
            });
          },
          onPanEnd: (_) {
            if (_anchor != null && _selected.isNotEmpty) {
              _lookupSelection(tokens);
            }
            _anchor = null;
          },
          onPanCancel: () => _anchor = null,
          child: SizedBox.expand(
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: imageRect,
                  child: Image.file(
                    File(result.previewPath),
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                if (tokens.isNotEmpty)
                  Positioned.fromRect(
                    rect: imageRect,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _TokenOverlayPainter(
                          tokens: tokens,
                          imageWidth: result.width,
                          imageHeight: result.height,
                          selected: _selected,
                          fillColor: colors.primary.withValues(alpha: 0.12),
                          strokeColor: colors.primary.withValues(alpha: 0.38),
                          selectedFillColor: colors.primary.withValues(
                            alpha: 0.32,
                          ),
                          selectedStrokeColor: colors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TokenOverlayPainter extends CustomPainter {
  const _TokenOverlayPainter({
    required this.tokens,
    required this.imageWidth,
    required this.imageHeight,
    required this.selected,
    required this.fillColor,
    required this.strokeColor,
    required this.selectedFillColor,
    required this.selectedStrokeColor,
  });

  final List<ImageOcrToken> tokens;
  final int imageWidth;
  final int imageHeight;
  final Set<int> selected;
  final Color fillColor;
  final Color strokeColor;
  final Color selectedFillColor;
  final Color selectedStrokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageWidth <= 0 || imageHeight <= 0) return;
    final scaleX = size.width / imageWidth;
    final scaleY = size.height / imageHeight;
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    void drawToken(int index, {required bool isSelected}) {
      final token = tokens[index];
      fill.color = isSelected ? selectedFillColor : fillColor;
      stroke
        ..color = isSelected ? selectedStrokeColor : strokeColor
        ..strokeWidth = isSelected ? 2 : 1.2;
      if (token.polygon.length >= 3) {
        final path = Path();
        for (var i = 0; i < token.polygon.length; i++) {
          final point = token.polygon[i];
          final x = point.x * scaleX;
          final y = point.y * scaleY;
          if (i == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        path.close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
      } else {
        final rect = Rect.fromLTRB(
          token.left * scaleX - 1.5,
          token.top * scaleY - 1.5,
          token.right * scaleX + 1.5,
          token.bottom * scaleY + 1.5,
        );
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));
        canvas.drawRRect(rrect, fill);
        canvas.drawRRect(rrect, stroke);
      }
    }

    // Draw selected words last so their stronger outline stays visible.
    for (var index = 0; index < tokens.length; index++) {
      if (!selected.contains(index)) drawToken(index, isSelected: false);
    }
    for (final index in selected) {
      if (index >= 0 && index < tokens.length) {
        drawToken(index, isSelected: true);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TokenOverlayPainter oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.imageWidth != imageWidth ||
      oldDelegate.imageHeight != imageHeight ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.strokeColor != strokeColor ||
      oldDelegate.selectedFillColor != selectedFillColor ||
      oldDelegate.selectedStrokeColor != selectedStrokeColor ||
      !_sameSelection(oldDelegate.selected, selected);

  static bool _sameSelection(Set<int> a, Set<int> b) =>
      a.length == b.length && a.every(b.contains);
}
