import "package:ciyue/ui/pages/main/home/shortcuts.dart";
import "package:ciyue/ui/pages/main/reading/reading_page.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("combination shortcuts jump and focus the search box", () {
    var jump = 0;
    var focusSearch = 0;
    final bindings = readingShortcuts(
      jump: () => jump++,
      focusSearch: () => focusSearch++,
    );

    expect(bindings.length, 2);
    expect(
      bindings[const SingleActivator(LogicalKeyboardKey.keyG, control: true)],
      isNotNull,
    );
    expect(
      bindings[const SingleActivator(LogicalKeyboardKey.keyF, control: true)],
      isNotNull,
    );

    for (final action in bindings.values) {
      action();
    }
    expect([jump, focusSearch], [1, 1]);
  });

  test("the bridge can find a reading binding by its activator", () {
    // The WebView key bridge rebuilds an activator from the key event and
    // matches it by keys, so this path — not a map lookup — decides whether a
    // swallowed key reaches reading mode.
    final bindings = readingShortcuts(jump: () {}, focusSearch: () {});
    expect(
      shortcutActionFor(
        bindings,
        const SingleActivator(LogicalKeyboardKey.keyG, control: true),
      ),
      isNotNull,
    );
  });

  test("bare arrows are not bound here: the raw key stream owns them", () {
    // They are watched with `HardwareKeyboard`, the way the wordbook does it,
    // so a WebView can keep the arrows for its own sideways scrolling.
    final bindings = readingShortcuts(jump: () {}, focusSearch: () {});
    expect(
      bindings[const SingleActivator(LogicalKeyboardKey.arrowLeft)],
      isNull,
    );
    expect(
      bindings[const SingleActivator(LogicalKeyboardKey.arrowRight)],
      isNull,
    );
    expect(bindings[const SingleActivator(LogicalKeyboardKey.keyF)], isNull);
    expect(bindings[const SingleActivator(LogicalKeyboardKey.keyG)], isNull);
  });
}
