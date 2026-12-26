import "package:ciyue/ui/pages/translate/offline_page.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("equivalent Traditional Chinese languages never pivot", () async {
    expect(await translateOffline("  香港\n", "zh_HK", "zh_TW", true), "  香港\n");
  });
  test("translate paragraphs through English preserving whitespace", () async {
    final calls = <String>[];
    final result = await translateOffline(
      "  سلام\n\nدنیا ",
      "fa",
      "ja",
      true,
      run: (text, a, b) async {
        calls.add("$a-$b");
        return "<$text>";
      },
    );
    expect(result, "  <<سلام>>\n\n<<دنیا>> ");
    expect(calls, ["fa-en", "en-ja", "fa-en", "en-ja"]);
  });
  test("same language never leaves Ciyue", () async {
    expect(await translateOffline("hello", "en", "en", true), "hello");
  });
}
