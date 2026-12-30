import "package:ciyue/services/proton_translate.dart";
import "package:test/test.dart";

void main() {
  test("Proton web handoff has no text or credentials in the URI", () {
    expect(protonWeb.toString(), "https://translate.proton.me/");
  });
  test("Persian and English requests preserve Unicode and direction", () {
    expect(protonRequest("سلام 👋", "fa", "en"), {
      "texts": ["سلام 👋"],
      "source": "fa",
      "target": "en",
    });
    expect(protonRequest("Hello", "en", "fa")["target"], "fa");
  });
  test("Norwegian uses the Proton code for both fields", () {
    final request = protonRequest("Hei", "nb", "nb");
    expect(request["source"], "no");
    expect(request["target"], "no");
  });
  test("Auto omits source and maps Chinese scripts", () {
    expect(protonRequest("Hi", "auto", "zh"), {
      "texts": ["Hi"],
      "target": "zh-Hans",
    });
    expect(protonRequest("Hi", "zh_HK", "zh_TW")["source"], "zh-Hant");
  });
  test("Reject invalid and oversized inputs before sending", () {
    expect(() => protonRequest(" ", "auto", "fa"), throwsFormatException);
    expect(() => protonRequest("Hi", "fa", "auto"), throwsFormatException);
    expect(() => protonRequest("س" * 65537, "fa", "en"), throwsFormatException);
  });
  test("Accept one text and optional detection, reject malformed results", () {
    expect(
      parseProtonResponse({
        "translations": [
          {"text": "سلام", "source": "en"},
        ],
      }),
      (text: "سلام", source: "en"),
    );
    expect(
      parseProtonResponse({
        "translations": [
          {"text": "Hi", "source": null},
        ],
      }).source,
      isNull,
    );
    for (final data in [
      null,
      {"translations": []},
      {
        "translations": [
          {"text": ""},
        ],
      },
      {
        "error": {"code": "invalid_key"},
      },
    ]) {
      expect(() => parseProtonResponse(data), throwsFormatException);
    }
  });
  test("Missing Lumo key does not start a request", () async {
    await expectLater(
      protonTranslate(" ", "hello", "en", "fa"),
      throwsStateError,
    );
  });
}
