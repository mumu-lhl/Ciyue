import "package:ciyue/ui/pages/main/reading/reading_page.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("accepts a 1-based entry within the dictionary", () {
    expect(parseEntryNumber("1", 314414), 1);
    expect(parseEntryNumber("2000", 314414), 2000);
    expect(parseEntryNumber("314414", 314414), 314414);
  });

  test("empty, malformed and out-of-range input is a no-op", () {
    for (final raw in ["", "   ", "abc", "3.5", "0", "-1", "314415"]) {
      expect(parseEntryNumber(raw, 314414), isNull, reason: raw);
    }
  });
}
