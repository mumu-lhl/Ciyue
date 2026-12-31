import "package:ciyue/services/lookup_keys.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("widthVariants", () {
    test("wildcard operators retain their meaning across widths", () {
      expect(widthVariants("Ｔ*?", wildcard: true), ["Ｔ*?", "T*?"]);
      expect(widthVariants("T＊？", wildcard: true), ["T＊？", "Ｔ＊？"]);
    });
    test("ASCII full-width <-> half-width, both directions", () {
      expect(widthVariants("NHK"), containsAll(["NHK", "ＮＨＫ"]));
      expect(widthVariants("ＮＨＫ"), containsAll(["ＮＨＫ", "NHK"]));
      expect(widthVariants("RPG"), containsAll(["RPG", "ＲＰＧ"]));
    });

    test("digits fold both ways", () {
      expect(widthVariants("007"), containsAll(["007", "００７"]));
    });

    test("corner brackets ｢｣ <-> 「」", () {
      expect(widthVariants("｢名前｣"), containsAll(["｢名前｣", "「名前」"]));
      expect(widthVariants("「名前」"), containsAll(["「名前」", "｢名前｣"]));
    });

    test("CJK marks ｡､･ <-> 。、・", () {
      expect(widthVariants("｡"), containsAll(["｡", "。"]));
      expect(widthVariants("､"), containsAll(["､", "、"]));
      expect(widthVariants("･"), containsAll(["･", "・"]));
    });

    test("half-width/ideographic space  \u0020 <-> \u3000", () {
      // Each rune maps independently, so the letters go full-width too.
      expect(widthVariants("a b"), containsAll(["a b", "ａ\u3000ｂ"]));
      expect(widthVariants("ａ\u3000ｂ"), containsAll(["ａ\u3000ｂ", "a b"]));
    });

    test("leaves half-width katakana (non-bijection) alone", () {
      // ﾊﾞ must not collapse to a single full-width codepoint here.
      expect(widthVariants("ﾊﾞ"), ["ﾊﾞ"]);
    });

    test("ordinary full-width kana is unchanged", () {
      expect(widthVariants("カタカナ"), ["カタカナ"]);
    });
  });

  group("normalizePersonalHeadword folds full-width spellings", () {
    test("full-width ASCII folds to half-width", () {
      expect(normalizePersonalHeadword("Ａpple"), "apple");
      expect(normalizePersonalHeadword("ＮＨＫ"), "nhk");
      expect(normalizePersonalHeadword("００７"), "007");
    });

    test("ideographic space folds to a space", () {
      expect(normalizePersonalHeadword("ａ　ｂ"), "a b");
    });

    test("half-width CJK marks fold to their full-width forms", () {
      expect(normalizePersonalHeadword("｢名前｣"), "「名前」");
      expect(normalizePersonalHeadword("｡"), "。");
      expect(normalizePersonalHeadword("､"), "、");
      expect(normalizePersonalHeadword("･"), "・");
    });

    test("half-width ASCII and kana are unchanged", () {
      expect(normalizePersonalHeadword("Apple"), "apple");
      expect(normalizePersonalHeadword("パソコン"), "パソコン");
    });
  });

  group("lookupVariants crosses case with width", () {
    test("typed full-width lowercase reaches half-width upper", () {
      final variants = lookupVariants("ｎｈｋ");
      expect(variants, containsAll(["ｎｈｋ", "ＮＨＫ", "nhk", "NHK", "Nhk"]));
      expect(variants.first, "ｎｈｋ");
    });

    test("typed half-width upper reaches full-width lower", () {
      final variants = lookupVariants("NHK");
      expect(variants, containsAll(["NHK", "nhk", "Nhk", "ＮＨＫ", "ｎｈｋ"]));
      expect(variants.first, "NHK");
    });

    test("no width change keeps the plain case variants", () {
      expect(
        lookupVariants("Nahida"),
        containsAll(["Nahida", "nahida", "NAHIDA"]),
      );
    });
  });

  group("sqlLikeVariants", () {
    test("non-ASCII cased letters get case spellings", () {
      expect(sqlLikeVariants("тест"), containsAll(["тест", "Тест", "ТЕСТ"]));
      expect(
        sqlLikeVariants("école"),
        containsAll(["école", "École", "ÉCOLE"]),
      );
      expect(sqlLikeVariants("т*"), containsAll(["т*", "Т*"]));
    });

    test("ASCII and caseless queries keep only width variants", () {
      expect(sqlLikeVariants("test"), ["test", "ｔｅｓｔ"]);
      expect(sqlLikeVariants("t*"), ["t*", "ｔ*"]);
      expect(sqlLikeVariants("کتاب"), ["کتاب"]);
    });
  });

  group("lookupVariants cache (P0-4)", () {
    test("returns the same list for the same word", () {
      // The cache hands back the built list itself, so a repeat call does
      // no regex title-casing at all.
      final first = lookupVariants("Nahida");
      final second = lookupVariants("Nahida");
      expect(identical(first, second), isTrue);
      expect(first, containsAll(["Nahida", "nahida", "NAHIDA"]));
    });

    test("the cache is bounded and evicts the oldest entry", () {
      const probe = "evictProbeWord";
      final first = lookupVariants(probe);
      for (var i = 0; i < 512; i++) {
        lookupVariants("$probe-$i");
      }
      final second = lookupVariants(probe);
      expect(identical(first, second), isFalse);
      expect(second, first);
    });
  });

  group("trimLookupWord", () {
    test("drops edge punctuation and whitespace", () {
      expect(trimLookupWord("(word)"), "word");
      expect(trimLookupWord("word,"), "word");
      expect(trimLookupWord("「词」"), "词");
      expect(trimLookupWord("  ((word...))  "), "word");
      expect(trimLookupWord("“word”"), "word");
    });

    test("keeps apostrophes at either edge and inside a word", () {
      expect(trimLookupWord("'tis"), "'tis");
      expect(trimLookupWord("'em"), "'em");
      expect(trimLookupWord("’cause"), "’cause");
      expect(trimLookupWord("'word'"), "'word'");
      expect(trimLookupWord("word's,"), "word's");
      expect(trimLookupWord("can't"), "can't");
      expect(trimLookupWord("we're"), "we're");
    });

    test("keeps combining marks attached to the last letter", () {
      expect(trimLookupWord("a\u0301"), "a\u0301");
      expect(trimLookupWord("(a\u0301),"), "a\u0301");
    });

    test("collapses internal whitespace to one space", () {
      expect(trimLookupWord("take  off"), "take off");
      expect(trimLookupWord("take\t\toff"), "take off");
      expect(trimLookupWord("take\u3000off"), "take off");
      expect(trimLookupWord("  take  off  "), "take off");
    });

    test("keeps internal punctuation other than whitespace untouched", () {
      expect(trimLookupWord("e.g."), "e.g");
      expect(trimLookupWord("a,b"), "a,b");
      expect(trimLookupWord("state-of-the-art"), "state-of-the-art");
    });

    test("returns an empty string when there is no word", () {
      expect(trimLookupWord("..."), "");
      expect(trimLookupWord("   "), "");
      expect(trimLookupWord(""), "");
    });
  });

  group("separatorVariants", () {
    test("enumerates space, hyphen and joined spellings", () {
      expect(separatorVariants("take-off"), [
        "take-off",
        "take off",
        "takeoff",
      ]);
      expect(separatorVariants("take off"), [
        "take off",
        "take-off",
        "takeoff",
      ]);
      expect(separatorVariants("take_off"), [
        "take_off",
        "take off",
        "take-off",
        "takeoff",
      ]);
      expect(
        separatorVariants("take–off"),
        containsAll(["take–off", "take off", "take-off", "takeoff"]),
      );
    });

    test("collapses whitespace and cleans edges before splitting", () {
      expect(separatorVariants("  (take  off)  "), [
        "take off",
        "take-off",
        "takeoff",
      ]);
    });

    test("bounds the number of parts", () {
      expect(separatorVariants("a-b-c-d"), hasLength(27));
      expect(separatorVariants("a-b-c-d"), contains("abcd"));
      expect(separatorVariants("a-b-c-d"), contains("a b c d"));
      expect(separatorVariants("a-b-c-d-e"), ["a-b-c-d-e"]);
    });

    test("never folds apostrophes into other spellings", () {
      expect(separatorVariants("we're"), ["we're"]);
      expect(separatorVariants("can't"), ["can't"]);
      expect(separatorVariants("don't-stop"), [
        "don't-stop",
        "don't stop",
        "don'tstop",
      ]);
    });

    test("keeps other internal punctuation as is", () {
      expect(separatorVariants("e.g."), ["e.g"]);
      expect(separatorVariants("a,b"), ["a,b"]);
      expect(separatorVariants("..."), isEmpty);
      expect(separatorVariants(""), isEmpty);
    });
  });
}
