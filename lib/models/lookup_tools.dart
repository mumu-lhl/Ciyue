/// Treat SQL metacharacters as literals. Only * and ? are user wildcards.
String wildcardPattern(String query) => query
    .trim()
    .replaceAll("!", "!!")
    .replaceAll("%", "!%")
    .replaceAll("_", "!_")
    .replaceAll(RegExp(r"\*+"), "%")
    .replaceAll("?", "_");

Map<String, Uri> onlineDictionaries(String input) {
  final word = input.trim();
  return {
    "واژه‌یاب": Uri.https("vajehyab.com", "/", {"q": word}),
    for (final (name, host, path) in const [
      ("Wiktionary", "en.wiktionary.org", ["wiki"]),
      ("WordReference", "www.wordreference.com", ["definition"]),
      ("Merriam-Webster", "www.merriam-webster.com", ["dictionary"]),
      ("Cambridge", "dictionary.cambridge.org", ["dictionary", "english"]),
      (
        "Oxford Learner’s",
        "www.oxfordlearnersdictionaries.com",
        ["definition", "english"],
      ),
      ("Collins", "www.collinsdictionary.com", ["dictionary", "english"]),
      ("Longman", "www.ldoceonline.com", ["dictionary"]),
      ("Dictionary.com", "www.dictionary.com", ["browse"]),
      ("Thesaurus.com", "www.thesaurus.com", ["browse"]),
      ("Britannica", "www.britannica.com", ["dictionary"]),
      ("ویکی‌واژه", "fa.wiktionary.org", ["wiki"]),
    ])
      name: Uri(
        scheme: "https",
        host: host,
        pathSegments: [
          ...path,
          host.contains("wiktionary") || host.contains("wordreference")
              ? word
              : word.replaceAll(RegExp(r"\s+"), "-"),
        ],
      ),
  };
}

/// Longest fuzzy query, in Unicode code points, that [typoPatterns] accepts.
const int maxFuzzyQueryLength = 48;

/// SQL LIKE alternatives for exactly one insertion, deletion, substitution
/// or adjacent swap. Escape each Unicode scalar before joining alternatives.
List<String> typoPatterns(String input) {
  final runes = input.runes.take(maxFuzzyQueryLength + 1).toList();
  if (runes.length < 2 || runes.length > maxFuzzyQueryLength) {
    return const [];
  }
  final chars = runes
      .map((r) => String.fromCharCode(r))
      .map((c) => const {"!", "%", "_"}.contains(c) ? "!$c" : c)
      .toList();
  final patterns = <String>{};
  for (var i = 0; i <= chars.length; i++) {
    final left = chars.take(i).join();
    final right = chars.skip(i + 1).join();
    patterns.add("${left}_${chars.skip(i).join()}");
    if (i == chars.length) break;
    patterns.add("$left$right");
    patterns.add("${left}_$right");
    if (i + 1 < chars.length) {
      patterns.add(
        "$left${chars[i + 1]}${chars[i]}${chars.skip(i + 2).join()}",
      );
    }
  }
  return patterns.toList();
}
