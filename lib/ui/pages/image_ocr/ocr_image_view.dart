import "dart:io";
import "dart:math" as math;

import "package:ciyue/models/ocr_image.dart";
import "package:flutter/gestures.dart"
    show PointerPanZoomEndEvent, PointerPanZoomStartEvent;
import "package:material_ui/material_ui.dart";

/// Shows the recognized picture with every word as a tap target.
///
/// A tap looks the word up; dragging from one word to another selects the
/// reading-order range between them, which is how a phrase is formed. The
/// word boxes are painted in image coordinates scaled to the displayed image,
/// so they stay aligned with the picture under any aspect ratio.
///
/// Gestures are split by kind rather than by zoom level: one finger always
/// looks up or selects words, while a pinch zooms and pans the picture. This
/// keeps small text selectable after zooming in.
class OcrImageView extends StatefulWidget {
  const OcrImageView({super.key, required this.result, this.onLookup});

  final ImageOcrResult result;

  /// Null disables word lookup/selection; the picture still supports zooming.
  final void Function(String text)? onLookup;

  @override
  State<OcrImageView> createState() => _OcrImageViewState();
}

class _OcrImageViewState extends State<OcrImageView> {
  final TransformationController _controller = TransformationController();
  final Set<int> _activePointers = <int>{};
  final Set<int> _panZoomPointers = <int>{};
  Offset? _pointerDownScene;
  Set<int> _selected = const {};
  int? _anchor;

  /// Whether the viewer is allowed to translate the picture. One-finger drags
  /// must stay on the selection path, so pan is only enabled while two or more
  /// pointers are down; that also lets a level two-finger drag pan without a
  /// scale change.
  bool _panEnabled = false;

  /// Set when a touch sequence has had more than one pointer at any point.
  /// The scale recognizer restarts when one of two fingers lifts; without this
  /// the remaining finger could begin a selection and look up a word on lift.
  bool _multiPointerSequence = false;

  /// Set when any pointer of the current touch sequence was cancelled, so the
  /// interaction end does not commit a lookup as if the drag succeeded.
  bool _sequenceCancelled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant OcrImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.result != widget.result) {
      _selected = const {};
      _anchor = null;
      _pointerDownScene = null;
      _activePointers.clear();
      _panZoomPointers.clear();
      _multiPointerSequence = false;
      _sequenceCancelled = false;
      _panEnabled = false;
      _controller.value = Matrix4.identity();
    }
  }

  void _clearSelection() {
    if (_selected.isEmpty && _anchor == null) return;
    setState(() {
      _selected = const {};
      _anchor = null;
    });
  }

  void _syncPanEnabled() {
    final panEnabled =
        _activePointers.length > 1 || _panZoomPointers.isNotEmpty;
    if (panEnabled != _panEnabled) {
      setState(() => _panEnabled = panEnabled);
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointers.isEmpty) {
      _multiPointerSequence = false;
      _sequenceCancelled = false;
    }
    // Capture the scene point now: inertia or another transform could move
    // the view between pointer-down and the interaction start callback.
    _pointerDownScene = _controller.toScene(event.localPosition);
    _activePointers.add(event.pointer);
    if (_activePointers.length > 1) {
      _multiPointerSequence = true;
      _clearSelection();
    }
    _syncPanEnabled();
  }

  void _handlePointerUp(PointerUpEvent event) {
    _activePointers.remove(event.pointer);
    _syncPanEnabled();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _sequenceCancelled = true;
    _activePointers.remove(event.pointer);
    _syncPanEnabled();
  }

  void _handlePanZoomStart(PointerPanZoomStartEvent event) {
    _panZoomPointers.add(event.pointer);
    _syncPanEnabled();
  }

  void _handlePanZoomEnd(PointerPanZoomEndEvent event) {
    _panZoomPointers.remove(event.pointer);
    _syncPanEnabled();
  }

  bool get _selectionAllowed =>
      widget.onLookup != null &&
      _panZoomPointers.isEmpty &&
      !_multiPointerSequence &&
      !_sequenceCancelled;

  void _lookupSelection(List<ImageOcrToken> tokens) {
    final onLookup = widget.onLookup;
    if (onLookup == null) return;
    final ordered = _selected.toList()..sort();
    final query = joinImageOcrTokens(
      ordered.map((index) => tokens[index]).toList(growable: false),
    );
    onLookup(query);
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

        // GestureDetector reports positions in the child's unscaled layout
        // space, where the image and word boxes are positioned.
        int tokenAtScene(Offset scene) {
          final x = (scene.dx - imageRect.left) * scaleX;
          final y = (scene.dy - imageRect.top) * scaleY;
          if (x < 0 || y < 0 || x > result.width || y > result.height) {
            return -1;
          }
          return findImageOcrTokenAt(tokens, x, y, padding: hitPadding);
        }

        // InteractiveViewer reports focal points in viewport coordinates;
        // toScene walks the current transform back to the child's layout space.
        int tokenAtViewport(Offset viewportPoint) =>
            tokenAtScene(_controller.toScene(viewportPoint));

        return Listener(
          onPointerDown: _handlePointerDown,
          onPointerUp: _handlePointerUp,
          onPointerCancel: _handlePointerCancel,
          onPointerPanZoomStart: _handlePanZoomStart,
          onPointerPanZoomEnd: _handlePanZoomEnd,
          child: InteractiveViewer(
            transformationController: _controller,
            minScale: 1,
            maxScale: 6,
            panEnabled: _panEnabled,
            scaleEnabled: true,
            // The child GestureDetector must not register drag handlers: its
            // pan recognizer would beat the viewer's scale recognizer in the
            // gesture arena and break pinch zoom. Driving selection from the
            // viewer's own interaction callbacks avoids that contest.
            onInteractionStart: (details) {
              if (details.pointerCount != 1) {
                if (details.pointerCount > 1) _clearSelection();
                return;
              }
              if (!_selectionAllowed) return;
              final down =
                  _pointerDownScene ??
                  _controller.toScene(details.localFocalPoint);
              final index = tokenAtScene(down);
              setState(() {
                _anchor = index >= 0 ? index : null;
                _selected = index >= 0 ? {index} : const {};
              });
            },
            onInteractionUpdate: (details) {
              if (details.pointerCount != 1) {
                if (details.pointerCount > 1) _clearSelection();
                return;
              }
              if (!_selectionAllowed) return;
              final anchor = _anchor;
              if (anchor == null) return;
              final current = tokenAtViewport(details.localFocalPoint);
              if (current < 0) return;
              final low = math.min(anchor, current);
              final high = math.max(anchor, current);
              setState(() {
                _selected = {for (var i = low; i <= high; i++) i};
              });
            },
            onInteractionEnd: (details) {
              // A pointer-signal zoom (for example the mouse wheel) also ends
              // with zero pointers. While a drag pointer is still down, that
              // end must not commit or clear the active selection.
              if (details.pointerCount != 0 || _activePointers.isNotEmpty) {
                return;
              }
              final anchor = _anchor;
              _anchor = null;
              if (anchor == null || _selected.isEmpty || !_selectionAllowed) {
                return;
              }
              _lookupSelection(tokens);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final onLookup = widget.onLookup;
                if (!_selectionAllowed || onLookup == null) return;
                final index = tokenAtScene(details.localPosition);
                if (index < 0) {
                  _clearSelection();
                  return;
                }
                setState(() {
                  _selected = {index};
                  _anchor = null;
                });
                onLookup(tokens[index].text);
              },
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
                              strokeColor: colors.primary.withValues(
                                alpha: 0.38,
                              ),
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
