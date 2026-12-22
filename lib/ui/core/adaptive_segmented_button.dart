import "dart:math" as math;

import "package:material_ui/material_ui.dart";

/// A segmented button that adapts to the space its parent gives it.
///
/// Long translations and narrow screens can leave too little room for both a
/// setting title and a segmented control. Use this widget under the title
/// (for example in a [ListTile.subtitle]) so the title always gets full
/// width, and let the control choose a form that fits:
///
/// 1. labels next to their icons;
/// 2. labels alone;
/// 3. icons alone with tooltips when every segment has an icon;
/// 4. otherwise labels stacked vertically, each using the full width.
///
/// Segment labels must be [Text] or [RichText] widgets so their rendered
/// width can be measured. Other label widgets still render, but are treated
/// as unmeasurable: they take the icon-only/vertical fallbacks and get an
/// empty tooltip in icon-only mode.
class AdaptiveSegmentedButton<T> extends StatelessWidget {
  const AdaptiveSegmentedButton({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
    this.showSelectedIcon = false,
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>> onSelectionChanged;
  final bool showSelectedIcon;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (_neededWidth(context, withIcons: true) <= available) {
          return _button(context, withIcons: true);
        }
        if (_neededWidth(context, withIcons: false) <= available) {
          return _button(context, withIcons: false);
        }
        if (segments.every((segment) => segment.icon != null)) {
          return _button(context, withIcons: false, iconsOnly: true);
        }
        return _verticalButton(context, available);
      },
    );
  }

  ButtonSegment<T> _copySegment(
    ButtonSegment<T> segment, {
    Widget? icon,
    Widget? label,
  }) {
    return ButtonSegment<T>(
      value: segment.value,
      icon: icon,
      label: label,
      tooltip: segment.tooltip,
      enabled: segment.enabled,
    );
  }

  Widget _button(
    BuildContext context, {
    required bool withIcons,
    bool iconsOnly = false,
  }) {
    return SegmentedButton<T>(
      segments: [
        for (final segment in segments)
          _copySegment(
            segment,
            icon: withIcons && !iconsOnly ? segment.icon : null,
            // The icon goes into the label, because a segment that has no
            // label of its own does not draw one.
            label: iconsOnly ? _iconWithTooltip(segment) : _onOneLine(segment),
          ),
      ],
      selected: selected,
      onSelectionChanged: onSelectionChanged,
      showSelectedIcon: showSelectedIcon,
    );
  }

  Widget _verticalButton(BuildContext context, double available) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<T>(
        direction: Axis.vertical,
        segments: [
          for (final segment in segments)
            _copySegment(
              segment,
              icon: segment.icon,
              label: _verticalLabel(context, segment, available),
            ),
        ],
        selected: selected,
        onSelectionChanged: onSelectionChanged,
        showSelectedIcon: showSelectedIcon,
      ),
    );
  }

  /// Vertical SegmentedButton sizes its segments from their intrinsic width
  /// and then clips the overflow. Bound each label to the width left after
  /// the segment padding (and icon), so long labels ellipsize instead.
  Widget? _verticalLabel(
    BuildContext context,
    ButtonSegment<T> segment,
    double available,
  ) {
    final label = _onOneLine(segment);
    if (label == null) return null;
    final horizontalPadding = _labelAllowance(
      context,
      withIcon: segment.icon != null,
    );
    return SizedBox(
      width: math.max(0, available - horizontalPadding),
      child: label,
    );
  }

  /// Horizontal space SegmentedButton reserves around a label at the current
  /// text scale, matching its scaled segment padding and icon gap.
  double _labelAllowance(BuildContext context, {required bool withIcon}) {
    final theme = Theme.of(context);
    final defaultFontSize = theme.textTheme.labelLarge?.fontSize ?? 14.0;
    final effectiveTextScale =
        MediaQuery.textScalerOf(context).scale(defaultFontSize) / 14.0;
    final textDirection = Directionality.of(context);
    if (withIcon) {
      final padding = ButtonStyleButton.scaledPadding(
        theme.useMaterial3
            ? const EdgeInsetsDirectional.fromSTEB(12, 8, 16, 8)
            : const EdgeInsets.all(8),
        const EdgeInsets.symmetric(horizontal: 4),
        const EdgeInsets.symmetric(horizontal: 4),
        effectiveTextScale,
      ).resolve(textDirection).horizontal;
      final scale = effectiveTextScale.clamp(1.0, 2.0).toDouble() - 1.0;
      return padding + 18 + (8 + (4 - 8) * scale);
    }
    return ButtonStyleButton.scaledPadding(
      theme.useMaterial3
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
          : const EdgeInsets.all(8),
      const EdgeInsets.symmetric(horizontal: 8),
      const EdgeInsets.symmetric(horizontal: 4),
      effectiveTextScale,
    ).resolve(textDirection).horizontal;
  }

  /// The width the segments ask for, with the size the button gives its
  /// labels. SegmentedButton gives every segment the width of the widest one,
  /// so the answer is the widest segment multiplied by the segment count.
  double _neededWidth(BuildContext context, {required bool withIcons}) {
    final baseStyle =
        Theme.of(context).textTheme.labelLarge ?? const TextStyle();
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    var widest = 0.0;
    for (final segment in segments) {
      final label = segment.label;
      final span = _labelSpan(label, baseStyle);
      if (span == null) return double.infinity;
      final painter = TextPainter(
        text: span,
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final horizontalPadding = _labelAllowance(
        context,
        withIcon: withIcons && segment.icon != null,
      );
      final contentWidth = painter.width + horizontalPadding;
      // TextButton's minimum width is 64 on Material 3.
      widest = math.max(widest, math.max(64, contentWidth));
    }
    return widest * segments.length;
  }

  /// Extracts plain text from the label widgets whose width this widget can
  /// estimate. Returns null for custom widgets.
  String? _labelText(Widget? label) {
    if (label is Text) {
      return label.data ?? label.textSpan?.toPlainText();
    }
    if (label is RichText) {
      return label.text.toPlainText();
    }
    return null;
  }

  /// Builds the span used for width estimation, preserving child span styles
  /// for `Text.rich` and `RichText` labels. Returns null for custom widgets.
  TextSpan? _labelSpan(Widget? label, TextStyle baseStyle) {
    if (label is Text) {
      final style = baseStyle.merge(label.style);
      final span = label.textSpan;
      if (span != null) {
        return TextSpan(style: style, children: [span]);
      }
      return TextSpan(text: label.data ?? "", style: style);
    }
    if (label is RichText) {
      final root = label.text;
      if (root is TextSpan) {
        return TextSpan(
          style: baseStyle.merge(root.style),
          text: root.text,
          children: root.children,
        );
      }
      return TextSpan(style: baseStyle, children: [root]);
    }
    return null;
  }

  /// Keeps a label on one line, so that a long translation cannot widen the
  /// button it sits in.
  Widget? _onOneLine(ButtonSegment<T> segment) {
    final label = segment.label;
    if (label is Text) {
      final span = label.textSpan;
      if (span != null) {
        return Text.rich(
          span,
          style: label.style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      }
      return Text(
        label.data ?? "",
        style: label.style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    if (label is RichText) {
      return RichText(
        text: label.text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: label.textAlign,
        textDirection: label.textDirection,
        textScaler: label.textScaler,
        softWrap: label.softWrap,
      );
    }
    return label;
  }

  Widget? _iconWithTooltip(ButtonSegment<T> segment) {
    final icon = segment.icon;
    if (icon == null) return const Text("");
    return Tooltip(message: _labelText(segment.label) ?? "", child: icon);
  }
}
