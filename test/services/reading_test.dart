import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/services/reading.dart";
import "package:flutter_test/flutter_test.dart";

class _FakeReadingDictionary implements LoadedDictionary, BrowsableDictionary {
  _FakeReadingDictionary({required this.headwords, this.resolved = const {}});

  final List<String> headwords;
  final Map<String, String> resolved;

  @override
  int get id => 1;

  @override
  Future<int?> indexOf(String word) async {
    final index = headwords.indexOf(word);
    return index == -1 ? null : index;
  }

  @override
  Future<String?> resolveExactKey(String word) async => resolved[word];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test("locateHeadword finds a stored spelling directly", () async {
    final dictionary = _FakeReadingDictionary(
      headwords: const ["apple", "Arbeit"],
    );
    expect(await locateHeadword(dictionary, "Arbeit"), 1);
  });

  test("locateHeadword resolves a typed spelling first", () async {
    final dictionary = _FakeReadingDictionary(
      headwords: const ["apple", "Arbeit"],
      resolved: const {"arbeit": "Arbeit"},
    );
    expect(await locateHeadword(dictionary, "arbeit"), 1);
  });

  test("locateHeadword reports a word the dictionary cannot resolve", () async {
    final dictionary = _FakeReadingDictionary(
      headwords: const ["apple"],
      resolved: const {"missing": "still missing"},
    );
    expect(await locateHeadword(dictionary, "missing"), isNull);
  });
}
