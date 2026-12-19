import "dart:async";
import "dart:math" as math;

import "package:ciyue/services/floating_window.dart";
import "package:ciyue/services/floating_window_preferences.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

/// The visible part of the Android floating window.
///
/// The Activity window spans the whole display; only [child] is drawn and the
/// transparent area around it is the tap target that dismisses the window.
class FloatingWindowShell extends StatelessWidget {
  const FloatingWindowShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(dismissFloatingWindow()),
          child: const SizedBox.expand(),
        ),
        ValueListenableBuilder<FloatingWindowPosition>(
          valueListenable: floatingWindowPosition,
          builder: (context, position, _) => Align(
            alignment: position.alignment,
            child: ValueListenableBuilder<FloatingWindowPanelFraction>(
              valueListenable: floatingWindowPanelFraction,
              builder: (context, fraction, _) => LayoutBuilder(
                builder: (context, constraints) {
                  final size = floatingWindowPanelSize(
                    constraints,
                    fraction: fraction,
                  );
                  return SizedBox(
                    width: size.width,
                    height: size.height,
                    child: child,
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Without it a small percentage in a
/// narrow free-form window would make the dictionary text unreadable.
const minPanelWidth = 280.0;
const minPanelHeight = 240.0;

/// [fraction] is the user's card size: width and height as a fraction of the
/// window, so the window itself is the only upper bound - a full 100% simply
/// covers the whole screen and is still dismissible with back. The readable
/// minimum wins over a tiny fraction, but a window smaller than the minimum
/// wins over both, so the card never overflows the window.
Size floatingWindowPanelSize(
  BoxConstraints constraints, {
  FloatingWindowPanelFraction fraction =
      FloatingWindowPanelFraction.defaultFraction,
}) {
  final maxWidth = constraints.maxWidth;
  final maxHeight = constraints.maxHeight;

  return Size(
    (maxWidth * fraction.width)
        .clamp(math.min(minPanelWidth, maxWidth), maxWidth)
        .toDouble(),
    (maxHeight * fraction.height)
        .clamp(math.min(minPanelHeight, maxHeight), maxHeight)
        .toDouble(),
  );
}

/// Only the transparent mode needs the dismiss target around the card. The
/// half-screen mode fills its whole (opaque) window instead, so that no
/// transparent pixels are left for a multi-window compositor to paint black.
Widget floatingWindowView({required Widget child}) {
  return ValueListenableBuilder<FloatingWindowMode>(
    valueListenable: floatingWindowMode,
    builder: (context, mode, _) {
      if (mode != FloatingWindowMode.transparent) {
        return child;
      }
      return FloatingWindowShell(child: child);
    },
  );
}

/// The wrapper the OCR mode needs *inside* the MaterialApp.
///
/// The shell must live under the app's `Directionality`, `Theme` and
/// `MaterialLocalizations`, so it is applied in `MaterialApp.builder` rather
/// than around the whole app. Every other mode keeps the existing full-window
/// behaviour.
Widget floatingWindowContent(BuildContext context, Widget child) {
  // Captured before `floatingWindowSafeArea` drops the insets: the OCR card
  // can be placed against any edge, so it must keep its header clear of the
  // status bar and its bottom clear of the navigation bar.
  final safePadding = MediaQuery.paddingOf(context);
  // The outer SafeArea has already shifted the app origin by any left/top
  // insets it consumed. OCR anchors arrive in full-screen screenshot pixels,
  // so subtract that shift when the shell is not full-screen.
  final systemPadding = MediaQueryData.fromView(View.of(context)).padding;
  final anchorOffset = Offset(
    math.max(0, systemPadding.left - safePadding.left),
    math.max(0, systemPadding.top - safePadding.top),
  );
  return ValueListenableBuilder<FloatingWindowMode>(
    valueListenable: floatingWindowMode,
    builder: (context, mode, _) {
      if (mode != FloatingWindowMode.ocr) return child;
      return FloatingWindowOcrShell(
        safePadding: safePadding,
        anchorOffset: anchorOffset,
        child: child,
      );
    },
  );
}

/// A movable, resizable dictionary card over the app the user was reading.
///
/// The Activity window is full-screen and transparent. The shell adds:
///  - a tap-outside dismiss target,
///  - a header that drags the card,
///  - eight edge/corner handles that resize it,
///  - a close button, and
///  - a `MediaQuery` whose size is the card, so responsive layouts inside the
///    dictionary do not think they are still full-screen.
class FloatingWindowOcrShell extends StatefulWidget {
  const FloatingWindowOcrShell({
    super.key,
    required this.child,
    this.safePadding = EdgeInsets.zero,
    this.anchorOffset = Offset.zero,
  });

  final Widget child;

  /// System-bar insets of the full-screen Activity, captured before the
  /// dictionary content has its own insets removed.
  final EdgeInsets safePadding;

  /// Distance from the full-screen origin to this shell's local origin.
  final Offset anchorOffset;

  @override
  State<FloatingWindowOcrShell> createState() => _FloatingWindowOcrShellState();
}

class _FloatingWindowOcrShellState extends State<FloatingWindowOcrShell> {
  static const _margin = 12.0;
  static const _minWidth = 280.0;
  static const _minHeight = 240.0;

  Rect? _rect;

  // The rect and pointer position at the start of the current drag. Using the
  // start position instead of per-event deltas keeps the card under the finger
  // even when several pointer events arrive before the next frame rebuilds.
  Rect? _gestureStartRect;
  Offset? _gestureStartGlobal;
  _ResizeEdge? _gestureEdge;

  @override
  void initState() {
    super.initState();
    floatingWindowAnchor.addListener(_onAnchorChanged);
  }

  @override
  void dispose() {
    floatingWindowAnchor.removeListener(_onAnchorChanged);
    super.dispose();
  }

  void _onAnchorChanged() {
    // A new OCR lookup arrived; place the card next to its word again.
    if (mounted) setState(() => _rect = null);
  }

  Rect _safeBounds(Size size) {
    final padding = widget.safePadding;
    return Rect.fromLTRB(
      padding.left,
      padding.top,
      math.max(padding.left, size.width - padding.right),
      math.max(padding.top, size.height - padding.bottom),
    );
  }

  Rect _initialRect(Size size, Rect bounds, double pixelRatio) {
    final availableWidth = math.max(1.0, bounds.width);
    final availableHeight = math.max(1.0, bounds.height);
    final width = (size.width * 0.9)
        .clamp(math.min(_minWidth, availableWidth), availableWidth)
        .toDouble();
    final height = (size.height * 0.62)
        .clamp(math.min(_minHeight, availableHeight), availableHeight)
        .toDouble();

    final anchor = floatingWindowAnchor.value;
    if (anchor == null || pixelRatio <= 0) {
      return _clamp(
        Rect.fromLTWH(
          (size.width - width) / 2,
          (size.height - height) / 2,
          width,
          height,
        ),
        bounds,
      );
    }

    final logical = Rect.fromLTRB(
      anchor.left / pixelRatio - widget.anchorOffset.dx,
      anchor.top / pixelRatio - widget.anchorOffset.dy,
      anchor.right / pixelRatio - widget.anchorOffset.dx,
      anchor.bottom / pixelRatio - widget.anchorOffset.dy,
    );
    final left = logical.center.dx - width / 2;
    var top = logical.bottom + _margin;
    // Below the word if there is room, above it otherwise; the clamp then
    // keeps whatever is left inside the safe area.
    if (top + height > bounds.bottom - _margin) {
      top = logical.top - height - _margin;
    }
    return _clamp(Rect.fromLTWH(left, top, width, height), bounds);
  }

  Rect _clamp(Rect rect, Rect bounds) {
    final maxWidth = math.max(1.0, bounds.width);
    final maxHeight = math.max(1.0, bounds.height);
    final width = rect.width
        .clamp(math.min(_minWidth, maxWidth), maxWidth)
        .toDouble();
    final height = rect.height
        .clamp(math.min(_minHeight, maxHeight), maxHeight)
        .toDouble();
    final left = rect.left
        .clamp(bounds.left, math.max(bounds.left, bounds.right - width))
        .toDouble();
    final top = rect.top
        .clamp(bounds.top, math.max(bounds.top, bounds.bottom - height))
        .toDouble();
    return Rect.fromLTWH(left, top, width, height);
  }

  void _beginGesture(Offset global, [_ResizeEdge? edge]) {
    final rect = _rect;
    if (rect == null) return;
    _gestureStartRect = rect;
    _gestureStartGlobal = global;
    _gestureEdge = edge;
  }

  void _updateGesture(Offset global, Rect bounds) {
    final start = _gestureStartRect;
    final origin = _gestureStartGlobal;
    if (start == null || origin == null) return;
    final delta = global - origin;
    final edge = _gestureEdge;
    final next = edge == null
        ? start.shift(delta)
        : _resizeRect(start, edge, delta, bounds);
    setState(() => _rect = _clamp(next, bounds));
  }

  void _endGesture() {
    _gestureStartRect = null;
    _gestureStartGlobal = null;
    _gestureEdge = null;
  }

  Rect _resizeRect(Rect start, _ResizeEdge edge, Offset delta, Rect bounds) {
    final minWidth = math.min(_minWidth, bounds.width);
    final minHeight = math.min(_minHeight, bounds.height);
    var left = start.left;
    var top = start.top;
    var right = start.right;
    var bottom = start.bottom;

    if (edge.hasLeft) {
      left = (start.left + delta.dx)
          .clamp(bounds.left, math.max(bounds.left, start.right - minWidth))
          .toDouble();
    } else if (edge.hasRight) {
      right = (start.right + delta.dx)
          .clamp(math.min(bounds.right, start.left + minWidth), bounds.right)
          .toDouble();
    }
    if (edge.hasTop) {
      top = (start.top + delta.dy)
          .clamp(bounds.top, math.max(bounds.top, start.bottom - minHeight))
          .toDouble();
    } else if (edge.hasBottom) {
      bottom = (start.bottom + delta.dy)
          .clamp(math.min(bounds.bottom, start.top + minHeight), bounds.bottom)
          .toDouble();
    }

    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 0,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 0,
        );
        if (size.isEmpty) return const SizedBox.shrink();

        final bounds = _safeBounds(size);
        final rect = _clamp(
          _rect ?? _initialRect(size, bounds, pixelRatio),
          bounds,
        );
        // Keep the clamped value for the next drag without rebuilding.
        _rect = rect;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => unawaited(dismissFloatingWindow()),
                child: const SizedBox.expand(),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: _OcrPanel(
                onGestureStart: _beginGesture,
                onGestureUpdate: (global) => _updateGesture(global, bounds),
                onGestureEnd: _endGesture,
                onClose: () => unawaited(dismissFloatingWindow()),
                child: widget.child,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OcrPanel extends StatelessWidget {
  const _OcrPanel({
    required this.onGestureStart,
    required this.onGestureUpdate,
    required this.onGestureEnd,
    required this.onClose,
    required this.child,
  });

  static const _headerHeight = 40.0;
  // The handles sit on top of the content, so they stay narrow enough not to
  // cover the header's drag indicator (which is centred 20px from the top).
  static const _edge = 12.0;
  static const _corner = 18.0;
  // The bottom-right corner is the primary resize affordance; give it a much
  // larger touch target than the other corners. It stays clear of the reader's
  // bottom-bar menu button.
  static const _bottomRightCorner = 32.0;

  final void Function(Offset global, [_ResizeEdge? edge]) onGestureStart;
  final void Function(Offset global) onGestureUpdate;
  final VoidCallback onGestureEnd;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(16);
    final locale = AppLocalizations.of(context);

    return Material(
      key: const ValueKey("floating_window_ocr_panel"),
      elevation: 12,
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Stack(
        children: [
          Column(
            children: [
              _header(context, theme, locale),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: constraints.biggest,
                      padding: EdgeInsets.zero,
                      viewPadding: EdgeInsets.zero,
                    ),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
          _resizeHandles(),
          // A small visual affordance for the bottom-right resize corner.
          Positioned(
            right: 6,
            bottom: 6,
            child: IgnorePointer(
              child: Icon(
                Icons.open_in_full,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(
    BuildContext context,
    ThemeData theme,
    AppLocalizations? locale,
  ) {
    return SizedBox(
      height: _headerHeight,
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerHigh,
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanDown: (details) => onGestureStart(details.globalPosition),
                onPanUpdate: (details) =>
                    onGestureUpdate(details.globalPosition),
                onPanEnd: (_) => onGestureEnd(),
                onPanCancel: onGestureEnd,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.drag_indicator,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          locale?.screenOcrPopupTitle ?? "Look up",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: onClose,
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resizeHandles() {
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: _corner,
          bottom: _corner,
          width: _edge,
          child: _handle(_ResizeEdge.left),
        ),
        Positioned(
          right: 0,
          top: _corner,
          bottom: _bottomRightCorner,
          width: _edge,
          child: _handle(_ResizeEdge.right),
        ),
        Positioned(
          top: 0,
          left: _corner,
          right: _corner,
          height: _edge,
          child: _handle(_ResizeEdge.top),
        ),
        Positioned(
          bottom: 0,
          left: _corner,
          right: _bottomRightCorner,
          height: _edge,
          child: _handle(_ResizeEdge.bottom),
        ),
        Positioned(
          left: 0,
          top: 0,
          width: _corner,
          height: _corner,
          child: _handle(_ResizeEdge.topLeft),
        ),
        Positioned(
          right: 0,
          top: 0,
          width: _corner,
          height: _corner,
          child: _handle(_ResizeEdge.topRight),
        ),
        Positioned(
          left: 0,
          bottom: 0,
          width: _corner,
          height: _corner,
          child: _handle(_ResizeEdge.bottomLeft),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          width: _bottomRightCorner,
          height: _bottomRightCorner,
          child: _handle(
            _ResizeEdge.bottomRight,
            key: const ValueKey("ocr_resize_bottom_right"),
          ),
        ),
      ],
    );
  }

  Widget _handle(_ResizeEdge edge, {Key? key}) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.translucent,
      onPanDown: (details) => onGestureStart(details.globalPosition, edge),
      onPanUpdate: (details) => onGestureUpdate(details.globalPosition),
      onPanEnd: (_) => onGestureEnd(),
      onPanCancel: onGestureEnd,
      child: const SizedBox.expand(),
    );
  }
}

/// The edges a resize gesture moves, combined for the four corners.
enum _ResizeEdge {
  left,
  right,
  top,
  bottom,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight;

  bool get hasLeft => this == left || this == topLeft || this == bottomLeft;

  bool get hasRight => this == right || this == topRight || this == bottomRight;

  bool get hasTop => this == top || this == topLeft || this == topRight;

  bool get hasBottom =>
      this == bottom || this == bottomLeft || this == bottomRight;
}

/// Drops the insets of system bars the popup window does not really cover.
///
/// The Activity places the window and the card sits inside it, so neither the
/// status bar nor the navigation bar overlaps the visible surface; keeping
/// `MediaQuery.padding` only shrinks the content area (issue #905).
Widget floatingWindowSafeArea(BuildContext context, Widget child) {
  return MediaQuery.removePadding(
    context: context,
    removeTop: true,
    removeBottom: true,
    child: child,
  );
}
