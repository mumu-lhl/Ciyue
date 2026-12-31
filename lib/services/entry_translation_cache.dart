import "package:ciyue/services/offline_translator.dart";

/// Memoize repeated snippets across entries without writing lookup history.
class EntryTranslationCache {
  final _items = <(String, String, String), String>{};
  int _units = 0;

  Future<String> translate(
    String text,
    String language, {
    String source = "auto",
    Future<String> Function(String, String, String) run = offlineText,
  }) async {
    final key = (source, language, text);
    final hit = _items.remove(key);
    if (hit != null) {
      _items[key] = hit;
      return hit;
    }
    final value = await run(text, source, language);
    final previous = _items.remove(key);
    if (previous != null) _units -= text.length + previous.length;
    _items[key] = value;
    _units += text.length + value.length;
    while (_items.isNotEmpty && (_items.length > 512 || _units > 256000)) {
      final oldest = _items.keys.first;
      _units -= oldest.$3.length + _items.remove(oldest)!.length;
    }
    return value;
  }
}

final entryTranslations = EntryTranslationCache();
