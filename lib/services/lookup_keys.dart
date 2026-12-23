/// Spellings worth trying when the exact one resolves to nothing.
///
/// Dictionaries keep words the way their author wrote them, so the same word
/// can arrive with different capitalisation (`Nahida` typed as `nahida`) or in
/// a different kana script (`パソコン` typed as `ぱそこん`). Normalising the
/// index would need a new `.cidx` format, so the lookup enumerates the few
/// spellings a dictionary might actually use and reads whichever of them
/// exists — the exact spelling first, so the closest match is also the first
/// one shown.
///
/// Deliberately **not** handled here:
///
/// - **Width folding (the 1:1 subset)**: full-width ASCII (`ＮＨＫ`), the
///   full-width/ideographic space (`　` <-> ` `), corner brackets (`｢｣` <->
///   `「」`) and the half-width CJK marks (`｡､･` <-> `。、・`) are now
///   enumerated in [widthVariants] — each is a bijection, so
///   safe to list like the kana swap. Half-width katakana *proper* (`ﾊﾟｿｺﾝ`) is
///   not a clean 1:1 (a voiced mark is a second codepoint: `ﾊﾞ` is two chars),
///   so it still belongs in a query-time normalisation step (see the `ICONV`
///   table of `hunspell_ja_JP`), not here.
/// - **Long vowel expansion** (`ふーぞく` -> `ふうぞく`): not a bijection, the
///   vowel depends on the preceding kana and both `こう`/こお exist. It lives in
///   `long_vowel_lookup.dart` instead, among the "not found" suggestions, where
///   the user picks a reading rather than the lookup reading one for them.
/// - **`ß` -> `ss`, Greek final sigma, diacritics**: those are one-to-many
///   folds (Unicode full case folding), and enumerate badly — a query-side
///   fold would have to guess where in the word the fold happened. They belong
///   to the index side, next to the existing NFC lookup key.
///
/// Punctuation and whitespace are handled separately by [trimLookupWord] and
/// [separatorVariants], which the lookup applies as low-priority fallbacks
/// after the case/width/kana spellings miss.
library;

import "package:dict_reader/dict_reader.dart" show normalizeKey;

/// The stored key for a personal-dictionary headword, used for both exact
/// and prefix lookup.
///
/// `normalizeKey` alone is NFC (see `dict_reader/src/normalize.dart`): it
/// folds `e` + U+0301 to `é`, but `Apple` and `apple` would still be two
/// different headwords. Personal dictionaries are user-authored, so the
/// lookup must also be case-insensitive — append `toLowerCase()` — and
/// fold full-width spellings to half-width ([_foldWidth]), so a CJK
/// keyboard typing `Ａpple` or `ＮＨＫ` still finds `Apple` / `ＮＨＫ`.
///
/// The same function runs at write time (when headwords are stored) and at
/// query time (exact, prefix and batch resolution), so a headword is always
/// found regardless of the casing, width or composition form it was typed
/// in. The original spelling is kept in `headword` for display; only the
/// `normalizedHeadword` column is folded.
String normalizePersonalHeadword(String headword) =>
    _foldWidth(normalizeKey(headword)).toLowerCase();

/// Folds the full-width spellings of [value] to one canonical form, one way
/// only — the counterpart of the bidirectional enumeration in
/// [widthVariants], which cannot be reused here: [_mapWidth] swaps both
/// directions, so it would turn half-width ASCII into full-width instead of
/// folding it away.
///
/// - ASCII full-width `FF01..FF5E` -> ASCII `0021..007E`;
/// - the ideographic space `3000` -> `0020`;
/// - half-width CJK marks `｡､･` (`FF61/FF64/FF65`) and corner brackets
///   `｢｣` (`FF62/FF63`) -> their full-width forms (`。、・` / `「」`),
///   the canonical side for Japanese punctuation.
///
/// Half-width katakana with a voiced mark (`ﾊﾞ`) is left alone, as in
/// [widthVariants]: it is not a 1:1 fold.
String _foldWidth(String value) {
  return String.fromCharCodes(
    value.runes.map((rune) {
      if (rune >= 0xFF01 && rune <= 0xFF5E) return rune - 0xFEE0;
      switch (rune) {
        case 0x3000:
          return 0x20; // '　' -> ' '
        case 0xFF61:
          return 0x3002; // ｡ -> 。
        case 0xFF62:
          return 0x300C; // ｢ -> 「
        case 0xFF63:
          return 0x300D; // ｣ -> 」
        case 0xFF64:
          return 0x3001; // ､ -> 、
        case 0xFF65:
          return 0x30FB; // ･ -> ・
      }
      return rune;
    }),
  );
}

/// Case spellings of [word], most faithful first: as typed, lower case,
/// title case (word by word) and upper case.
///
/// Title casing splits on whitespace and `-`, so `der große bär` also yields
/// `Der Große Bär` and `four-wheel drive` yields `Four-Wheel Drive`.
List<String> caseVariants(String word) {
  final variants = <String>[];
  void add(String value) {
    if (value.isNotEmpty && !variants.contains(value)) {
      variants.add(value);
    }
  }

  add(word);
  final lower = word.toLowerCase();
  add(lower);
  add(_capitaliseWords(lower));
  add(word.toUpperCase());
  return variants;
}

/// [word] written in the other kana script, on top of the word as typed.
///
/// Hiragana and katakana are the same characters in two scripts, so this is a
/// bijection: `ぱそこん` gives `パソコン` and back. `ー`, `・` and the katakana
/// letters that have no hiragana counterpart (`ヷヸヹヺ`) are left alone, which
/// is why `フーゾク` becomes `ふーぞく` and not `ふうぞく`.
List<String> kanaVariants(String word) {
  final variants = <String>[];
  void add(String value) {
    if (value.isNotEmpty && !variants.contains(value)) {
      variants.add(value);
    }
  }

  add(word);
  add(_convertKana(word, toKatakana: true));
  add(_convertKana(word, toKatakana: false));
  return variants;
}

/// [word] with its full-width and half-width spellings swapped, on top of the
/// word as typed.
///
/// Only the **1:1** width pairs are enumerated here — a bijection, like the
/// kana script swap above, so it is safe to list every spelling:
///
/// - ASCII full-width `FF01..FF5E` <-> ASCII `0021..007E` (letters, digits,
///   punctuation);
/// - the half-width/ideographic space `0020` <-> `3000`;
/// - half-width corner brackets `｢｣` (`FF62/FF63`) <-> `「」` (`300C/300D`);
/// - half-width CJK marks `｡､･` (`FF61/FF64/FF65`) <-> `。、・`
///   (`3002/3001/30FB`).
///
/// Half-width katakana with a voiced/semi-voiced mark (`ﾊﾞ`) is a *2-codepoint
/// to 1-codepoint* fold — not a bijection — so it stays out of this list and is
/// left to the `ICONV` table of `hunspell_ja_JP` instead.
List<String> widthVariants(String word, {bool wildcard = false}) {
  final mapped = _mapWidth(word, wildcard: wildcard);
  if (mapped == word) return [word];
  return [word, mapped];
}

/// Swaps each rune of [value] between its full-width and half-width form for
/// the 1:1 ranges handled by [widthVariants], leaving everything else
/// untouched.
String _mapWidth(String value, {bool wildcard = false}) {
  return String.fromCharCodes(
    value.runes.map((rune) {
      // Keep ASCII operators active and full-width punctuation literal.
      if (wildcard && const {0x2a, 0x3f, 0xff0a, 0xff1f}.contains(rune)) {
        return rune;
      }
      if (rune >= 0xFF01 && rune <= 0xFF5E) return rune - 0xFEE0;
      if (rune >= 0x21 && rune <= 0x7E) return rune + 0xFEE0;
      // Space and half-width CJK marks / corner brackets <-> their
      // full-width forms. The space (U+0020 <-> U+3000) is a 1:1 fold too,
      // but it sits outside the ASCII range and must not take the `+0xFEE0`
      // offset (that would land on the non-character U+FF00).
      switch (rune) {
        case 0x20:
          return 0x3000; // ' ' -> '　'
        case 0x3000:
          return 0x20; // '　' -> ' '
        case 0xFF61:
          return 0x3002; // ｡ -> 。
        case 0xFF62:
          return 0x300C; // ｢ -> 「
        case 0xFF63:
          return 0x300D; // ｣ -> 」
        case 0xFF64:
          return 0x3001; // ､ -> 、
        case 0xFF65:
          return 0x30FB; // ･ -> ・
        case 0x3002:
          return 0xFF61; // 。 -> ｡
        case 0x300C:
          return 0xFF62; // 「 -> ｢
        case 0x300D:
          return 0xFF63; // 」 -> ｣
        case 0x3001:
          return 0xFF64; // 、 -> ､
        case 0x30FB:
          return 0xFF65; // ・ -> ･
      }
      return rune;
    }),
  );
}

/// Spellings to try for the SQL LIKE-backed modes (fuzzy and wildcard).
///
/// SQLite's LIKE and NOCASE collation fold ASCII case only, so a query like
/// `тест` or `école` never reaches `Тест` / `École` on its own. A query with a
/// non-ASCII cased letter therefore crosses [widthVariants] with
/// [caseVariants]; ASCII-only queries keep the width variants, where LIKE
/// already folds case, and caseless scripts add no work.
List<String> sqlLikeVariants(String word, {bool wildcard = false}) {
  final widths = widthVariants(word, wildcard: wildcard);
  final hasNonAsciiCase = word.runes.any((rune) {
    if (rune <= 0x7F) return false;
    final char = String.fromCharCode(rune);
    return char.toLowerCase() != char || char.toUpperCase() != char;
  });
  if (!hasNonAsciiCase) return widths;
  final variants = <String>[];
  void add(String value) {
    if (value.isNotEmpty && !variants.contains(value)) variants.add(value);
  }

  for (final width in widths) {
    for (final cased in caseVariants(width)) {
      add(cased);
    }
  }
  return variants;
}

/// Apostrophes that may sit at the edge of a word and must not be trimmed.
/// `'tis` and `'em` are words of their own, and `em` is a different entry.
const _edgeApostrophePattern = r"'\u2019\u02BC`\u00B4";

/// Strips edge punctuation/whitespace and collapses internal whitespace.
///
/// A word copied from a sentence, PDF or web page often arrives as `word,`,
/// `(word)` or `「词」`; none of those is a headword spelling. Leading and
/// trailing characters are dropped until a letter, digit or combining mark is
/// reached, except apostrophes, which stay so `'tis` is not cut down to
/// `tis`. Combining marks stay so a decomposed accented word (`a` + U+0301)
/// is not cut into a different word. Internal whitespace runs become one space
/// (`take\t off` -> `take off`); internal punctuation (`.` `,` `;` `:`,
/// apostrophes) is left untouched so `can't` never collapses into `cant`.
///
/// Returns an empty string when the input holds no word characters at all.
String trimLookupWord(String word) {
  final trimmed = word.replaceAll(_edgePunctuationPattern, "");
  if (trimmed.isEmpty) return "";
  return trimmed.replaceAll(_internalWhitespacePattern, " ");
}

final _edgePunctuationPattern = RegExp(
  "^[^\\p{L}\\p{N}\\p{M}$_edgeApostrophePattern]+|"
  "[^\\p{L}\\p{N}\\p{M}$_edgeApostrophePattern]+\$",
  unicode: true,
);

final _internalWhitespacePattern = RegExp(r"\s+", unicode: true);

/// `-`, `_`, whitespace and dash punctuation all separate the parts of a
/// compound or phrase; runs of them count as one separator.
final _wordSeparatorPattern = RegExp(r"[\s\-_\u2010-\u2015]+", unicode: true);

/// Segments beyond this are a sentence, not a compound worth enumerating:
/// `3^(n-1)` reaches 27 spellings at four parts, and 81 already at five.
const _maxSeparatorParts = 4;

/// Generated separators, most common first: space, hyphen, then joined.
const _separatorForms = [" ", "-", ""];

/// Spellings of [word] with its internal separators normalised, the cleaned
/// spelling first.
///
/// `take-off`, `take off`, `take_off` and `take–off` are the same word split
/// differently by the dictionary author, so all combinations of space,
/// hyphen and no separator over at most four parts are produced. The cleaned
/// spelling stays first; callers use the rest as low-priority fallbacks, so a
/// user who typed `take-off` still sees `take-off` first when both entries
/// exist.
///
/// Apostrophes are *not* separators and are never folded: `we're` yields only
/// `we're`, so it cannot reach `were`. Internal other punctuation (`. , ; :`)
/// is kept as is (`e.g.` is trimmed by [trimLookupWord] to `e.g`). Input with
/// no internal separator or with more than four parts returns just the
/// cleaned spelling.
List<String> separatorVariants(String word) {
  final text = trimLookupWord(word);
  if (text.isEmpty) return const [];

  final parts = text.split(_wordSeparatorPattern);
  if (parts.length < 2 || parts.length > _maxSeparatorParts) {
    return [text];
  }

  final variants = <String>[];
  void add(String value) {
    if (value.isNotEmpty && !variants.contains(value)) {
      variants.add(value);
    }
  }

  add(text);
  void generate(int index, String prefix) {
    if (index == parts.length) {
      add(prefix);
      return;
    }
    for (final separator in _separatorForms) {
      generate(index + 1, "$prefix$separator${parts[index]}");
    }
  }

  generate(1, parts[0]);
  return variants;
}

/// Every spelling worth reading for [word]: the case and full/half-width
/// spellings are crossed (every case of every width), then the kana script
/// spellings are added on top.
///
/// Crossing the two keeps the original as typed first — [widthVariants] always
/// leads with [word], and [caseVariants] re-adds it unchanged — while still
/// reaching the cross cells (e.g. typed `ｎｈｋ` also tries `NHK`, typed `NHK`
/// also tries `ｎｈｋ`).
///
/// The result is cached per word: [resolveKeys] rebuilds it for every
/// candidate of every dictionary (word-split alone hands over thousands of
/// slices, most of them repeated substrings), and the title-case step runs a
/// regex per word. The cache is a pure function of [word], so it never goes
/// stale; it is bounded ([_lookupVariantsCacheMaxEntries]) and evicts the
/// oldest entry first. Callers must not mutate the returned list — it is the
/// cached instance.
const _lookupVariantsCacheMaxEntries = 512;
final _lookupVariantsCache = <String, List<String>>{};

List<String> lookupVariants(String word) {
  final cached = _lookupVariantsCache[word];
  if (cached != null) return cached;

  final variants = _lookupVariantsUncached(word);
  if (_lookupVariantsCache.length >= _lookupVariantsCacheMaxEntries) {
    _lookupVariantsCache.remove(_lookupVariantsCache.keys.first);
  }
  _lookupVariantsCache[word] = variants;
  return variants;
}

List<String> _lookupVariantsUncached(String word) {
  final variants = <String>[];
  void add(String value) {
    if (value.isNotEmpty && !variants.contains(value)) {
      variants.add(value);
    }
  }

  for (final width in widthVariants(word)) {
    for (final cased in caseVariants(width)) {
      add(cased);
    }
  }
  for (final variant in kanaVariants(word)) {
    add(variant);
  }
  return variants;
}

/// [word] written in hiragana, leaving everything that is not katakana alone.
///
/// `フーゾク` gives `ふーぞく`; the long vowel mark is shared between the two
/// scripts and stays, because writing it out is a choice the suggestions offer
/// (see `long_vowel_lookup.dart`) rather than a script conversion.
String toHiragana(String word) => _convertKana(word, toKatakana: false);

/// Capitals after whitespace or `-`, leaving everything else untouched.
String _capitaliseWords(String value) {
  return value.replaceAllMapped(RegExp(r"[^\s\-]+"), (match) {
    final word = match[0]!;
    final first = String.fromCharCode(word.runes.first);
    return first.toUpperCase() + word.substring(first.length);
  });
}

/// Hiragana and katakana occupy parallel blocks, `U+3041..U+3096` and
/// `U+30A1..U+30F6`, so the conversion is a constant offset. The iteration
/// marks `ゝゞ`/`ヽヾ` sit outside those blocks but follow the same offset.
String _convertKana(String value, {required bool toKatakana}) {
  const offset = 0x60;
  return String.fromCharCodes(
    value.runes.map((rune) {
      if (toKatakana) {
        if (rune >= 0x3041 && rune <= 0x3096) return rune + offset;
        if (rune == 0x309D || rune == 0x309E) return rune + offset;
      } else {
        if (rune >= 0x30A1 && rune <= 0x30F6) return rune - offset;
        if (rune == 0x30FD || rune == 0x30FE) return rune - offset;
      }
      // `ヷヸヹヺ` (U+30F7..U+30FA) have no hiragana form, and `ー`/`・` are
      // shared between the two scripts.
      return rune;
    }),
  );
}
