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
