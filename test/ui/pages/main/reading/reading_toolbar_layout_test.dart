import "package:ciyue/repositories/settings.dart";
import "package:ciyue/ui/pages/main/reading/reading_page.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "floating uses inline actions on wide screens and overflow on phones",
    () {
      final phone = readingToolbarLayout(
        preset: MobileToolbarPreset.floating,
        largeScreen: false,
        eInkMode: false,
      );
      final desktop = readingToolbarLayout(
        preset: MobileToolbarPreset.floating,
        largeScreen: true,
        eInkMode: false,
      );

      expect(phone.barEntryActions, isFalse);
      expect(phone.showPronunciation, isFalse);
      expect(phone.twoRows, isFalse);
      expect(phone.compact, isFalse);
      expect(phone.showPaging, isFalse);
      expect(phone.inlineSharedActions, isFalse);
      expect(phone.overflowSharedActions, isTrue);
      expect(desktop.inlineSharedActions, isTrue);
      expect(desktop.overflowSharedActions, isFalse);
      expect(desktop.barEntryActions, isFalse);
    },
  );

  test("bottom single uses one compact row", () {
    for (final largeScreen in [false, true]) {
      final layout = readingToolbarLayout(
        preset: MobileToolbarPreset.bottomSingle,
        largeScreen: largeScreen,
        eInkMode: false,
      );
      expect(layout.barEntryActions, isTrue);
      expect(layout.showPronunciation, isTrue);
      expect(layout.twoRows, isFalse);
      expect(layout.compact, isTrue);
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
    );
    expect(layout.barEntryActions, isTrue);
    expect(layout.showPronunciation, isTrue);
    expect(layout.twoRows, isTrue);
    expect(layout.compact, isFalse);
    expect(layout.showPaging, isFalse);
    expect(layout.chatCopyInBottomBar, isTrue);
    expect(layout.overflowSharedActions, isFalse);

    final eInkLayout = readingToolbarLayout(
      preset: MobileToolbarPreset.bottomDouble,
      largeScreen: false,
      eInkMode: true,
    );
    expect(eInkLayout.twoRows, isTrue);
    expect(eInkLayout.compact, isTrue);
    expect(eInkLayout.showPaging, isTrue);
  });

  test("eInk paging hides pronunciation but keeps a compact action row", () {
    final layout = readingToolbarLayout(
      preset: MobileToolbarPreset.eInkPaging,
      largeScreen: false,
      eInkMode: false,
    );
    expect(layout.barEntryActions, isTrue);
    expect(layout.showPronunciation, isFalse);
    expect(layout.twoRows, isFalse);
    expect(layout.compact, isTrue);
    expect(layout.showPaging, isTrue);
    expect(layout.overflowSharedActions, isTrue);
  });
}
