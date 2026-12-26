import "package:ciyue/repositories/settings.dart";
import "package:ciyue/ui/core/word_display/stardict_native_view.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("automatic entry direction uses the first letter, not digits", () {
    for (final text in [
      "۱۲. فارسی",
      "(العربية)",
      "שלום",
      "اردو",
      "\u{1E900}",
      "\u{10D00}",
      "1. سلام hello",
    ]) {
      expect(entryTextDirection(text, EntryDirection.auto), TextDirection.rtl);
    }
    for (final text in ["English فارسی", "…word", "123", ""]) {
      expect(entryTextDirection(text, EntryDirection.auto), TextDirection.ltr);
    }
  });

  test("manual direction overrides the entry language", () {
    expect(entryTextDirection("word", EntryDirection.rtl), TextDirection.rtl);
    expect(entryTextDirection("سلام", EntryDirection.ltr), TextDirection.ltr);
  });
}
