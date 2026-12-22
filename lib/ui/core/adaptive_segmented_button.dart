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
        return _verticalButton(available);
      },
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
          ButtonSegment(
            value: segment.value,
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

  Widget _verticalButton(double available) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<T>(
        direction: Axis.vertical,
        segments: [
          for (final segment in segments)
            ButtonSegment(
              value: segment.value,
              icon: segment.icon,
              label: _verticalLabel(segment, available),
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
  Widget? _verticalLabel(ButtonSegment<T> segment, double available) {
    final label = _onOneLine(segment);
    if (label == null) return null;
    final horizontalPadding = segment.icon != null ? 54.0 : 24.0;
    return SizedBox(
      width: math.max(0, available - horizontalPadding),
      child: label,
    );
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
      final text = _labelText(label);
      if (text == null) return double.infinity;
      final style = label is Text
          ? label.style
          : label is RichText
          ? label.text.style
          : null;
      final painter = TextPainter(
        text: TextSpan(text: text, style: baseStyle.merge(style)),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      // The label-only padding, or the icon, the gap next to it and the
      // padding of a button with an icon.
      final horizontalPadding = withIcons && segment.icon != null ? 54 : 24;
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

  /// Keeps a label on one line, so that a long translation cannot widen the
  /// button it sits in.
  Widget? _onOneLine(ButtonSegment<T> segment) {
    final label = segment.label;
    final text = _labelText(label);
    if (text == null) return label;
    final style = label is Text
        ? label.style
        : label is RichText
        ? label.text.style
        : null;
    return Text(
      text,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget? _iconWithTooltip(ButtonSegment<T> segment) {
    final icon = segment.icon;
    if (icon == null) return const Text("");
    return Tooltip(message: _labelText(segment.label) ?? "", child: icon);
  }
}
