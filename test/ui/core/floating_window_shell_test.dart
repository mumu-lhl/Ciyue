import "package:ciyue/core/app_globals.dart";
import "package:ciyue/services/floating_window_preferences.dart";
import "package:ciyue/ui/core/floating_window_shell.dart";
import "package:ciyue/utils.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const panelChildKey = ValueKey("floating_panel_child");

  Future<Size> measurePanel(WidgetTester tester, Size window) async {
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingWindowShell(
          child: const SizedBox.expand(key: panelChildKey),
        ),
      ),
    );
    return tester.getSize(find.byKey(panelChildKey));
  }

  testWidgets("landscape windows get a wider, lower panel", (tester) async {
    final size = await measurePanel(tester, const Size(1280, 800));

    expect(size.width, closeTo(1088.0, 0.001));
    expect(size.height, closeTo(440.0, 0.001));
    expect(size.height, lessThan(size.width));
  });

  testWidgets("landscape phone does not overflow the window", (tester) async {
    const window = Size(844, 390);
    final size = await measurePanel(tester, window);

    expect(size.width, closeTo(717.4, 0.001));
    // 0.55 of the height would be 214.5, below the readable minimum.
    expect(size.height, minPanelHeight);
    expect(size.width, lessThanOrEqualTo(window.width));
    expect(size.height, lessThanOrEqualTo(window.height));
  });

  testWidgets("very short landscape window keeps the panel inside", (
    tester,
  ) async {
    const window = Size(800, 360);
    final size = await measurePanel(tester, window);

    expect(size.height, minPanelHeight);
    expect(size.height, lessThanOrEqualTo(window.height));
  });

  testWidgets("portrait tablet uses the same fraction", (tester) async {
    final size = await measurePanel(tester, const Size(800, 1280));

    expect(size.width, closeTo(680.0, 0.001));
    expect(size.height, closeTo(704.0, 0.001));
  });

  testWidgets("portrait phone keeps the original card", (tester) async {
    final size = await measurePanel(tester, const Size(400, 800));

    expect(size.width, closeTo(340.0, 0.001));
    expect(size.height, closeTo(440.0, 0.001));
  });

  testWidgets("a tiny free-form window still gets a readable card", (
    tester,
  ) async {
    final size = await measurePanel(tester, const Size(286, 575));

    // 0.85 of the width would be 243.1, below the readable minimum.
    expect(size.width, minPanelWidth);
    expect(size.height, closeTo(316.25, 0.001));
  });

  test("a tiny fraction is raised to the readable minimum", () {
    const constraints = BoxConstraints(maxWidth: 400, maxHeight: 400);

    final size = floatingWindowPanelSize(
      constraints,
      fraction: const FloatingWindowPanelFraction(width: 0.5, height: 0.4),
    );

    expect(size.width, minPanelWidth);
    expect(size.height, minPanelHeight);
  });

  test("a window smaller than the minimum is never overflowed", () {
    const constraints = BoxConstraints(maxWidth: 200, maxHeight: 180);

    final size = floatingWindowPanelSize(
      constraints,
      fraction: const FloatingWindowPanelFraction(width: 0.5, height: 0.5),
    );

    expect(size.width, 200.0);
    expect(size.height, 180.0);
  });

  test("panel size follows the configured fraction", () {
    const constraints = BoxConstraints(maxWidth: 800, maxHeight: 600);

    final size = floatingWindowPanelSize(
      constraints,
      fraction: const FloatingWindowPanelFraction(width: 0.5, height: 0.5),
    );

    expect(size.width, 400.0);
    expect(size.height, 300.0);
  });

  test("a full fraction covers the whole window", () {
    const constraints = BoxConstraints(maxWidth: 2000, maxHeight: 2000);

    final size = floatingWindowPanelSize(
      constraints,
      fraction: const FloatingWindowPanelFraction(width: 1.0, height: 1.0),
    );

    expect(size.width, 2000.0);
    expect(size.height, 2000.0);
  });

  Future<void> pumpModeView(WidgetTester tester, Size window) async {
    const childKey = ValueKey("mode_view_child");
    floatingWindowMode.value = FloatingWindowMode.halfScreen;
    addTearDown(() {
      floatingWindowMode.value = FloatingWindowMode.transparent;
    });

    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: floatingWindowView(child: const SizedBox.expand(key: childKey)),
      ),
    );
  }

  testWidgets("half-screen mode fills the whole window", (tester) async {
    const window = Size(1024, 600);
    await pumpModeView(tester, window);

    expect(
      tester.getSize(find.byKey(const ValueKey("mode_view_child"))),
      window,
    );
  });

  testWidgets("switching back to transparent restores the centred card", (
    tester,
  ) async {
    await pumpModeView(tester, const Size(1024, 600));

    floatingWindowMode.value = FloatingWindowMode.transparent;
    await tester.pump();

    final size = tester.getSize(find.byKey(const ValueKey("mode_view_child")));
    expect(size.width, closeTo(870.4, 0.001));
    expect(size.height, closeTo(330.0, 0.001));
  });

  Future<Rect> measureCardAt(
    WidgetTester tester,
    Size window,
    FloatingWindowPosition position,
  ) async {
    floatingWindowPosition.value = position;
    addTearDown(() {
      floatingWindowPosition.value = FloatingWindowPosition.center;
    });

    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingWindowShell(
          child: const SizedBox.expand(key: panelChildKey),
        ),
      ),
    );
    return tester.getRect(find.byKey(panelChildKey));
  }

  /// Sub-pixel slack: the alignment multiplies fractions of the slot.
  Matcher matchesRect(Rect expected) => predicate<Rect>(
    (actual) =>
        (actual.left - expected.left).abs() < 0.001 &&
        (actual.top - expected.top).abs() < 0.001 &&
        (actual.width - expected.width).abs() < 0.001 &&
        (actual.height - expected.height).abs() < 0.001,
    "a card at $expected",
  );

  testWidgets("the card is centred by default", (tester) async {
    final rect = await measureCardAt(
      tester,
      const Size(400, 800),
      FloatingWindowPosition.center,
    );

    expect(rect, matchesRect(const Rect.fromLTWH(30, 180, 340, 440)));
  });

  testWidgets("a corner position pins the card to that corner", (tester) async {
    const window = Size(400, 800);

    expect(
      await measureCardAt(tester, window, FloatingWindowPosition.topLeft),
      matchesRect(const Rect.fromLTWH(0, 0, 340, 440)),
    );
    expect(
      await measureCardAt(tester, window, FloatingWindowPosition.topRight),
      matchesRect(const Rect.fromLTWH(60, 0, 340, 440)),
    );
    expect(
      await measureCardAt(tester, window, FloatingWindowPosition.bottomRight),
      matchesRect(const Rect.fromLTWH(60, 360, 340, 440)),
    );
    expect(
      await measureCardAt(tester, window, FloatingWindowPosition.bottomLeft),
      matchesRect(const Rect.fromLTWH(0, 360, 340, 440)),
    );
  });

  testWidgets("an edge position centres the card on the other axis", (
    tester,
  ) async {
    const window = Size(400, 800);

    expect(
      await measureCardAt(tester, window, FloatingWindowPosition.topCenter),
      matchesRect(const Rect.fromLTWH(30, 0, 340, 440)),
    );
    expect(
      await measureCardAt(tester, window, FloatingWindowPosition.centerLeft),
      matchesRect(const Rect.fromLTWH(0, 180, 340, 440)),
    );
    expect(
      await measureCardAt(tester, window, FloatingWindowPosition.centerRight),
      matchesRect(const Rect.fromLTWH(60, 180, 340, 440)),
    );
  });

  Future<Rect> measureOcrCard(
    WidgetTester tester,
    Size window, {
    Rect? anchor,
    EdgeInsets safePadding = EdgeInsets.zero,
  }) async {
    floatingWindowAnchor.value = anchor;
    addTearDown(() => floatingWindowAnchor.value = null);

    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingWindowOcrShell(
          safePadding: safePadding,
          child: const SizedBox.expand(key: panelChildKey),
        ),
      ),
    );
    return tester.getRect(
      find.byKey(const ValueKey("floating_window_ocr_panel")),
    );
  }

  testWidgets("the OCR card starts centred without a word anchor", (
    tester,
  ) async {
    final rect = await measureOcrCard(tester, const Size(400, 800));

    expect(rect, matchesRect(const Rect.fromLTWH(20, 152, 360, 496)));
  });

  testWidgets("the OCR card sits below the selected word", (tester) async {
    final rect = await measureOcrCard(
      tester,
      const Size(400, 800),
      anchor: const Rect.fromLTRB(100, 100, 200, 120),
    );

    // The card is centred on the word but cannot leave the left edge.
    expect(rect, matchesRect(const Rect.fromLTWH(0, 132, 360, 496)));
  });

  testWidgets("the OCR card moves above a word near the bottom", (
    tester,
  ) async {
    final rect = await measureOcrCard(
      tester,
      const Size(400, 800),
      anchor: const Rect.fromLTRB(100, 700, 200, 720),
    );

    expect(rect, matchesRect(const Rect.fromLTWH(0, 192, 360, 496)));
  });

  testWidgets("a wide OCR floating card keeps the compact word layout", (
    tester,
  ) async {
    runningInFloatingWindow = true;
    floatingWindowMode.value = FloatingWindowMode.ocr;
    addTearDown(() {
      runningInFloatingWindow = false;
      floatingWindowMode.value = FloatingWindowMode.transparent;
    });
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingWindowOcrShell(
          child: Builder(
            builder: (context) =>
                Text(isLargeScreen(context) ? "desktop" : "compact"),
          ),
        ),
      ),
    );

    expect(find.text("compact"), findsOneWidget);
  });

  testWidgets("the OCR anchor is shifted by the shell origin", (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    floatingWindowAnchor.value = const Rect.fromLTRB(200, 100, 240, 120);
    addTearDown(() => floatingWindowAnchor.value = null);

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingWindowOcrShell(
          anchorOffset: const Offset(40, 0),
          child: const SizedBox.expand(key: panelChildKey),
        ),
      ),
    );

    final rect = tester.getRect(
      find.byKey(const ValueKey("floating_window_ocr_panel")),
    );
    // The anchor becomes (160, 100)-(200, 120) in shell coordinates, so the
    // card is centred on x=180 instead of x=220.
    expect(rect.left, 0.0);
    expect(rect.top, 132.0);
  });

  testWidgets("the OCR anchor is read in physical pixels", (tester) async {
    floatingWindowAnchor.value = const Rect.fromLTRB(200, 200, 400, 240);
    addTearDown(() => floatingWindowAnchor.value = null);

    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingWindowOcrShell(
          child: const SizedBox.expand(key: panelChildKey),
        ),
      ),
    );

    final rect = tester.getRect(
      find.byKey(const ValueKey("floating_window_ocr_panel")),
    );
    // The anchor maps to (100, 100)-(200, 120) in logical pixels, so the card
    // starts one margin below the word.
    expect(rect.top, 132.0);
  });

  testWidgets("the OCR card keeps its header below the status bar", (
    tester,
  ) async {
    final rect = await measureOcrCard(
      tester,
      const Size(400, 400),
      anchor: const Rect.fromLTRB(100, 100, 200, 120),
      safePadding: const EdgeInsets.only(top: 24, bottom: 100),
    );

    expect(rect.top, 24.0);
  });

  testWidgets("the OCR card keeps its bottom above the navigation bar", (
    tester,
  ) async {
    final rect = await measureOcrCard(
      tester,
      const Size(400, 500),
      safePadding: const EdgeInsets.only(bottom: 100),
    );

    expect(rect.bottom, 400.0);
  });

  testWidgets("dragging up cannot hide the header under the status bar", (
    tester,
  ) async {
    await measureOcrCard(
      tester,
      const Size(400, 800),
      safePadding: const EdgeInsets.only(top: 24),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.drag_indicator)),
    );
    await gesture.moveBy(const Offset(0, -1000));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final rect = tester.getRect(
      find.byKey(const ValueKey("floating_window_ocr_panel")),
    );
    expect(rect.top, 24.0);
  });

  testWidgets("resizing does not rebuild brightness-only content", (
    tester,
  ) async {
    var builds = 0;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingWindowOcrShell(
          child: Builder(
            builder: (context) {
              builds++;
              MediaQuery.platformBrightnessOf(context);
              return const SizedBox.expand(key: panelChildKey);
            },
          ),
        ),
      ),
    );
    expect(builds, 1);

    final panel = find.byKey(const ValueKey("floating_window_ocr_panel"));
    final before = tester.getRect(panel);
    final gesture = await tester.startGesture(
      before.bottomRight - const Offset(6, 6),
    );
    await gesture.moveBy(const Offset(-40, -30));
    await tester.pump();
    expect(builds, 1);

    await gesture.up();
    await tester.pump();
    expect(builds, 1);
  });

  testWidgets("resizing follows the pointer across coalesced events", (
    tester,
  ) async {
    await measureOcrCard(tester, const Size(400, 800));
    final panel = find.byKey(const ValueKey("floating_window_ocr_panel"));
    final before = tester.getRect(panel);

    final gesture = await tester.startGesture(
      before.bottomRight - const Offset(6, 6),
    );
    // Both moves arrive before a rebuild; the second must not be applied to
    // the rect from before the first one.
    await gesture.moveBy(const Offset(-30, -20));
    await gesture.moveBy(const Offset(-30, -20));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final after = tester.getRect(panel);
    expect(after.left, closeTo(before.left, 0.001));
    expect(after.top, closeTo(before.top, 0.001));
    expect(after.right, closeTo(before.right - 60, 0.001));
    expect(after.bottom, closeTo(before.bottom - 40, 0.001));
  });

  testWidgets("the bottom-right resize handle has a large touch target", (
    tester,
  ) async {
    final panel = await measureOcrCard(tester, const Size(400, 800));
    final handle = find.byKey(const ValueKey("ocr_resize_bottom_right"));

    expect(tester.getSize(handle), const Size(32, 32));
    expect(tester.getRect(handle).bottomRight, panel.bottomRight);
  });

  testWidgets("dragging the header moves the OCR card", (tester) async {
    await measureOcrCard(tester, const Size(400, 800));
    final before = tester.getRect(
      find.byKey(const ValueKey("floating_window_ocr_panel")),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.drag_indicator)),
    );
    await gesture.moveBy(const Offset(10, 20));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final after = tester.getRect(
      find.byKey(const ValueKey("floating_window_ocr_panel")),
    );
    expect(after.left, closeTo(before.left + 10, 0.001));
    expect(after.top, closeTo(before.top + 20, 0.001));
  });

  testWidgets("the popup drops the status and navigation bar insets", (
    tester,
  ) async {
    late MediaQueryData seen;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          padding: EdgeInsets.only(top: 24, bottom: 48, left: 6),
        ),
        child: Builder(
          builder: (context) => floatingWindowSafeArea(
            context,
            Builder(
              builder: (inner) {
                seen = MediaQuery.of(inner);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );

    expect(seen.padding.top, 0);
    expect(seen.padding.bottom, 0);
    expect(seen.padding.left, 6);
  });
}
