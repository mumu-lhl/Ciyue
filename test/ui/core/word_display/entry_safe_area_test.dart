import "package:ciyue/ui/core/word_display/entry_safe_area.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const entry = Key("entry");
  const button = Key("pronunciation");

  for (final direction in TextDirection.values) {
    testWidgets("entry clears floating actions in $direction", (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Widget page(bool floating) => MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 480),
              padding: EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Scaffold(
              floatingActionButton: floating
                  ? FloatingActionButton.small(
                      key: button,
                      onPressed: () {},
                      child: const Icon(Icons.volume_up),
                    )
                  : null,
              body: EntrySafeArea(
                hasFloatingActions: floating,
                child: const SizedBox.expand(key: entry),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(page(true));
      final content = tester.getRect(find.byKey(entry));
      final action = tester.getRect(find.byKey(button));
      expect(content.overlaps(action), isFalse);
      expect(content.width, greaterThan(200));

      await tester.pumpWidget(page(false));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(entry)).width, 320 - 2 * 12);
    });
  }
}
