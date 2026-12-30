import "package:ciyue/repositories/settings.dart";
import "package:ciyue/ui/pages/main/reading/reading_page.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("bottom single uses one compact row", () {
    for (final largeScreen in [false, true]) {
      final layout = readingToolbarLayout(
        preset: MobileToolbarPreset.bottomSingle,
        largeScreen: largeScreen,
        eInkMode: false,
        screenPaging: false,
      );
      expect(layout.twoRows, isFalse);
      expect(layout.compact, isTrue);
      expect(layout.showPaging, isFalse);
      expect(layout.inlineSharedActions, largeScreen);
      expect(layout.chatCopyInBottomBar, isFalse);
      expect(layout.overflowSharedActions, !largeScreen);
    }
  });

  test("bottom double stacks actions above the jump controls", () {
    final layout = readingToolbarLayout(
      preset: MobileToolbarPreset.bottomDouble,
      largeScreen: false,
      eInkMode: false,
      screenPaging: false,
    );
    expect(layout.twoRows, isTrue);
    expect(layout.compact, isFalse);
    expect(layout.showPaging, isFalse);
    expect(layout.chatCopyInBottomBar, isTrue);
    expect(layout.overflowSharedActions, isFalse);

    final eInkLayout = readingToolbarLayout(
      preset: MobileToolbarPreset.bottomDouble,
      largeScreen: false,
      eInkMode: true,
      screenPaging: false,
    );
    expect(eInkLayout.twoRows, isTrue);
    expect(eInkLayout.compact, isTrue);
    expect(eInkLayout.showPaging, isFalse);
  });

  test("screen paging is independent of the e-ink mode and layout rows", () {
    for (final preset in MobileToolbarPreset.values) {
      final paging = readingToolbarLayout(
        preset: preset,
        largeScreen: false,
        eInkMode: false,
        screenPaging: true,
      );
      expect(paging.showPaging, isTrue);
      expect(paging.compact, isTrue);
      expect(paging.twoRows, preset == MobileToolbarPreset.bottomDouble);

      final eInkOnly = readingToolbarLayout(
        preset: preset,
        largeScreen: false,
        eInkMode: true,
        screenPaging: false,
      );
      expect(eInkOnly.showPaging, isFalse);
      expect(eInkOnly.compact, isTrue);
    }
  });
}
