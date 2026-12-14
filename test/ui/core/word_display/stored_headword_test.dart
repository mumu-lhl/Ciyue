import "package:ciyue/core/providers.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/services/dictionary_lookup.dart";
import "package:ciyue/ui/core/word_display/utils.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  /// Runs the helper against a lookup that already answered, which is how an
  /// entry page calls it: the page is showing the word, so the lookup has been
  /// watched and awaited by the time the button runs.
  Future<String?> storedHeadword(
    WidgetTester tester, {
    required Map<int, List<DictionaryEntryData>> entries,
    required String word,
    required int dictId,
  }) async {
    final container = ProviderContainer(
      overrides: [
        dictionaryLookupProvider(word).overrideWith(
          (ref) async => DictionaryLookupResult(entriesByDictionary: entries),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(dictionaryLookupProvider(word).future);

    String? captured;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Consumer(
            builder: (context, ref, _) {
              captured = storedHeadwordFor(ref, word, dictId);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    return captured;
  }

  testWidgets("returns the spelling the dictionary stores for the query", (
    tester,
  ) async {
    final result = await storedHeadword(
      tester,
      entries: {
        32: [
          const DictionaryEntryData(headword: "Arbeit", content: ""),
          const DictionaryEntryData(headword: "arbeiten", content: ""),
        ],
      },
      word: "arbeit",
      dictId: 32,
    );
    expect(result, "Arbeit");
  });

  testWidgets("takes the first entry, the one drawn at the top", (
    tester,
  ) async {
    final result = await storedHeadword(
      tester,
      entries: {
        7: [
          const DictionaryEntryData(headword: "unlockable", content: ""),
          const DictionaryEntryData(headword: "unlock", content: ""),
        ],
      },
      word: "unlockable",
      dictId: 7,
    );
    expect(result, "unlockable");
  });

  testWidgets("falls back to the query when this dictionary has no entry", (
    tester,
  ) async {
    final result = await storedHeadword(
      tester,
      entries: {
        32: [const DictionaryEntryData(headword: "Arbeit", content: "")],
      },
      word: "arbeit",
      dictId: 99,
    );
    expect(result, "arbeit");
  });
}
