import "dart:math";

import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/dictionary.dart";

/// The dictionaries reading mode can walk: the current group's, filtered to
/// the formats that can enumerate their own index.
///
/// Only the current group's dictionaries are loaded, so a dictionary from
/// another group would have to be loaded here — duplicating the manager's
/// lifecycle, content server and `.cidx` cache. Switching the group is the
/// app's existing way to read another one.
List<LoadedDictionary> browsableDictionaries() {
  final result = <LoadedDictionary>[];
  for (final id in dictManager.dictIds) {
    final dict = dictManager.dicts[id];
    if (dict is LoadedDictionary && dict is BrowsableDictionary) {
      result.add(dict);
    }
  }
  return result;
}

/// A random headword, for the "random word" buttons.
///
/// [avoid] and [avoidDictId] are skipped when the group offers something
/// else: tapping twice and landing on the same entry reads as a broken
/// button.
Future<({LoadedDictionary dictionary, String word})?> randomHeadword({
  String? avoid,
  int? avoidDictId,
}) async {
  final candidates = browsableDictionaries();
  if (candidates.isEmpty) return null;

  final dictionaries = candidates.length > 1 && avoidDictId != null
      ? candidates.where((dict) => dict.id != avoidDictId).toList()
      : candidates;

  // A few tries across the whole set, then give up and take what came out.
  for (var attempt = 0; attempt < 8; attempt++) {
    final dictionary = dictionaries[Random().nextInt(dictionaries.length)];
    final browsable = dictionary as BrowsableDictionary;
    final count = await browsable.headwordCount();
    if (count <= 0) continue;
    final word = await browsable.headwordAt(Random().nextInt(count));
    if (word == null || word.isEmpty) continue;
    if (word == avoid && count > 1) continue;
    return (dictionary: dictionary, word: word);
  }
  return null;
}
