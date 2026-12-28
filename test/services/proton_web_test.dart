import "dart:convert";
import "dart:io";

import "package:ciyue/services/proton_web.dart";
import "package:test/test.dart";

void main() {
  test("only the HTTPS translator form can receive text", () {
    expect(isProtonPage(Uri.parse("https://translate.proton.me/")), isTrue);
    for (final url in [
      "https://translate.proton.me.example.org/",
      "https://translate.proton.me:8080/",
      "https://translate.proton.me/account",
      "https://someone@translate.proton.me/",
      "http://translate.proton.me/",
    ]) {
      expect(isProtonPage(Uri.parse(url)), isFalse, reason: url);
    }
  });

  test("form waits for both pickers before sending an input event", () async {
    final node = await Process.start("node", [
      "test/services/proton_form_fixture.cjs",
    ]);
    final errors = node.stderr.transform(utf8.decoder).join();
    node.stdin.add(utf8.encode(protonFormScript("سلام", "fa", "en")));
    await node.stdin.close();
    expect(await node.exitCode, 0, reason: await errors);
  });

  test("form arguments stay JSON data in both directions", () {
    const text = "سلام 👋\n\"'); alert(1); //";
    for (final (a, b, from, to) in [
      ("fa", "en", "Persian", "English"),
      ("en", "fa", "English", "Persian"),
      ("auto", "fa", "Auto", "Persian"),
    ]) {
      final script = protonFormScript(text, a, b);
      expect(script, contains(jsonEncode([from, to, text])));
      expect(script, isNot(contains("clipboard")));
    }
  });
}
