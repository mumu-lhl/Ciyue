import "package:ciyue/ui/core/adaptive_segmented_button.dart";
import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const withIcons = [
    ButtonSegment(value: 1, label: Text("Light"), icon: Icon(Icons.light_mode)),
    ButtonSegment(value: 2, label: Text("Dark"), icon: Icon(Icons.dark_mode)),
  ];
  const labelsOnly = [
    ButtonSegment(value: 1, label: Text("First")),
    ButtonSegment(value: 2, label: Text("Second")),
  ];

  Future<void> pumpButton(
    WidgetTester tester, {
    required double availableWidth,
    List<ButtonSegment<int>> segments = withIcons,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: availableWidth,
              child: AdaptiveSegmentedButton<int>(
                segments: segments,
                selected: const {1},
                onSelectionChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets("shows the labels next to their icons when they fit", (
    tester,
  ) async {
    await pumpButton(tester, availableWidth: 600);

    expect(find.text("Light"), findsOneWidget);
    expect(find.byIcon(Icons.light_mode), findsOneWidget);
  });

  testWidgets("drops the icons when only the labels fit", (tester) async {
    await pumpButton(tester, availableWidth: 200);

    expect(find.text("Light"), findsOneWidget);
    expect(find.byIcon(Icons.light_mode), findsNothing);
  });

  testWidgets("keeps only the icons when nothing else fits", (tester) async {
    await pumpButton(tester, availableWidth: 150);

    expect(find.text("Light"), findsNothing);
    expect(find.byIcon(Icons.light_mode), findsOneWidget);
  });

  testWidgets("keeps the labels on one line", (tester) async {
    await pumpButton(tester, availableWidth: 600);

    // A label that does not fit is cut off with an ellipsis instead of
    // breaking into one character per line.
    final label = tester.widget<Text>(find.text("Light"));
    expect(label.maxLines, 1);
    expect(label.overflow, TextOverflow.ellipsis);
  });

  testWidgets("stacks labels vertically when icons cannot replace them", (
    tester,
  ) async {
    await pumpButton(tester, availableWidth: 100, segments: labelsOnly);

    expect(find.text("First"), findsOneWidget);
    expect(find.text("Second"), findsOneWidget);
    final button = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(button.direction, Axis.vertical);
  });

  testWidgets("measures RichText labels when choosing a form", (tester) async {
    final richSegments = [
      ButtonSegment(
        value: 1,
        label: RichText(
          text: const TextSpan(text: "Light"),
          textDirection: TextDirection.ltr,
        ),
        icon: const Icon(Icons.light_mode),
      ),
      ButtonSegment(
        value: 2,
        label: RichText(
          text: const TextSpan(text: "Dark"),
          textDirection: TextDirection.ltr,
        ),
        icon: const Icon(Icons.dark_mode),
      ),
    ];
    await pumpButton(tester, availableWidth: 600, segments: richSegments);

    expect(find.text("Light", findRichText: true), findsOneWidget);
    expect(find.byIcon(Icons.light_mode), findsOneWidget);

    await pumpButton(tester, availableWidth: 150, segments: richSegments);
    final messages = tester
        .widgetList<Tooltip>(find.byType(Tooltip))
        .map((tooltip) => tooltip.message)
        .toList();
    expect(messages, contains("Light"));
  });

  testWidgets("preserves RichText child span styles", (tester) async {
    final richLabel = RichText(
      textDirection: TextDirection.ltr,
      text: const TextSpan(
        children: [
          TextSpan(
            text: "Bold",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: " regular"),
        ],
      ),
    );
    final segments = [
      ButtonSegment(value: 1, label: richLabel, icon: const Icon(Icons.star)),
      ButtonSegment(value: 2, label: const Text("Other")),
    ];
    await pumpButton(tester, availableWidth: 600, segments: segments);

    final rendered = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText() == "Bold regular" &&
            widget.maxLines == 1,
      ),
    );
    expect(rendered.overflow, TextOverflow.ellipsis);
    final text = rendered.text as TextSpan;
    final children = text.children!;
    expect(children, hasLength(2));
    expect((children.first as TextSpan).style?.fontWeight, FontWeight.bold);
  });

  testWidgets("preserves segment enabled state and tooltip", (tester) async {
    const segments = [
      ButtonSegment(
        value: 1,
        label: Text("Disabled"),
        tooltip: "Disabled tooltip",
        enabled: false,
      ),
      ButtonSegment(value: 2, label: Text("Active")),
    ];
    await pumpButton(tester, availableWidth: 600, segments: segments);
    var button = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(button.segments.first.enabled, isFalse);
    expect(button.segments.first.tooltip, "Disabled tooltip");

    await pumpButton(tester, availableWidth: 100, segments: segments);
    button = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(button.segments.first.enabled, isFalse);
    expect(button.segments.first.tooltip, "Disabled tooltip");
  });

  testWidgets("ellipsizes a long vertical label instead of clipping it", (
    tester,
  ) async {
    const longLabel = "A label wider than the vertical control";
    const segments = [
      ButtonSegment(value: 1, label: Text(longLabel)),
      ButtonSegment(value: 2, label: Text("Short")),
    ];
    await pumpButton(tester, availableWidth: 100, segments: segments);

    final button = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(button.direction, Axis.vertical);

    final label = tester.widget<Text>(find.text(longLabel));
    expect(label.maxLines, 1);
    expect(label.overflow, TextOverflow.ellipsis);

    final paragraph = tester.renderObject<RenderParagraph>(
      find.text(longLabel),
    );
    expect(paragraph.didExceedMaxLines, isTrue);
    expect(tester.takeException(), isNull);
  });
}
