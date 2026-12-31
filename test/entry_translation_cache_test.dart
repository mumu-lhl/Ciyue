import "package:ciyue/services/entry_translation_cache.dart";
import "package:ciyue/ui/core/word_display/native_entry_translation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("XDXF blocks stay separate while inline fragments join", () {
    expect(
      entryPlainText("x", "<def>r<b>e</b>d</def><sr>fox</sr><ex>example</ex>"),
      "red\nfox\nexample",
    );
  });
  test("exclude headword, IPA, protected names and audio from StarDict", () {
    expect(
      entryPlainText(
        "x",
        '<k>word</k><tr>w</tr><def>example</def><rref>sound.wav</rref><i translate="no">Name</i>',
      ),
      "example",
    );
    expect(entryPlainText("t", "phonetic"), isEmpty);
    expect(entryPlainText("g", "<bad>"), isEmpty);
  });
  test(
    "translation cache separates target languages and retries failures",
    () async {
      final cache = EntryTranslationCache();
      var calls = 0;
      Future<String> run(String text, String from, String to) async {
        if (++calls == 1) throw StateError("missing pack");
        return to;
      }

      await expectLater(
        cache.translate("word", "fa", run: run),
        throwsStateError,
      );
      expect(await cache.translate("word", "fa", run: run), "fa");
      expect(await cache.translate("word", "fa", run: run), "fa");
      expect(await cache.translate("word", "ja", run: run), "ja");
      expect(calls, 3);
    },
  );
  test("translation cache separates source languages", () async {
    final cache = EntryTranslationCache();
    var calls = 0;
    Future<String> run(String text, String from, String to) async {
      calls++;
      return "$from>$to";
    }

    expect(
      await cache.translate("word", "fa", source: "en", run: run),
      "en>fa",
    );
    expect(
      await cache.translate("word", "fa", source: "auto", run: run),
      "auto>fa",
    );
    expect(
      await cache.translate("word", "fa", source: "en", run: run),
      "en>fa",
    );
    expect(calls, 2);
  });
  test(
    "eviction accounts for the text length of the three-field key",
    () async {
      final cache = EntryTranslationCache();
      Future<String> run(String text, String from, String to) async => text;

      // Nine distinct 32,000-char inputs with equally sized outputs push _units
      // past the 256,000 limit repeatedly. If eviction subtracted the language
      // length instead of the text length, _units stayed inflated and a later
      // eviction hit _items.keys.first on an empty cache.
      for (var i = 0; i < 9; i++) {
        final text = "$i".padRight(32000, "x");
        expect(await cache.translate(text, "fa", source: "en", run: run), text);
      }
      expect(
        await cache.translate("fresh", "fa", source: "en", run: run),
        "fresh",
      );
    },
  );
}
