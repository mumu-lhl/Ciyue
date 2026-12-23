part of "dictionary_import.dart";

String _gloss(Object? item) {
  if (item is String) return _html(item);
  if (item is List) return item.map(_gloss).join();
  if (item is! Map) return "";
  final tag = item["tag"];
  if (tag == "br") return "<br>";
  if (tag == "img" || item["type"] == "image") {
    return _html(
      item["description"]?.toString() ?? item["title"]?.toString() ?? "",
    );
  }
  final body = _gloss(item["content"] ?? item["text"]);
  if (const {
    "b",
    "i",
    "u",
    "em",
    "strong",
    "ruby",
    "rt",
    "div",
    "span",
    "ul",
    "ol",
    "li",
    "table",
    "tr",
    "td",
    "th",
    "sup",
    "sub",
  }.contains(tag)) {
    return "<$tag>$body</$tag>";
  }
  return body;
}

void _yomitan(Uint8List data, _Book book) {
  final zip = ZipDecoder().decodeBytes(data, throwOnError: true);
  var remaining = _limit;
  Object? read(ArchiveFile file) {
    remaining -= file.size;
    if (remaining < 0) throw const FormatException("Yomitan archive too large");
    final bytes = file.content;
    if (bytes.length != file.size || getCrc32(bytes) != file.crc32) {
      throw const FormatException("Corrupt bank");
    }
    return jsonDecode(utf8.decode(bytes));
  }

  final index = zip.findFile("index.json");
  if (index == null) throw const FormatException("Missing Yomitan index.json");
  final meta = read(index) as Map;
  book.title = meta["title"] as String;
  for (final file in zip) {
    final match = RegExp(r"^(term|term_meta|kanji|kanji_meta)_bank_\d+\.json$")
        .firstMatch(file.name);
    if (match == null) continue;
    final type = match[1]!;
    for (final row in read(file) as List) {
      final key = row[0] as String;
      if (type == "term") {
        final reading = row[1] as String;
        final labels = [
          reading,
          row[2] ?? "",
          row[7] ?? "",
        ].where((v) => v != "").join(" · ");
        final body = (row[5] as List).map(_gloss).join("<br>");
        book.add(
          key,
          labels.isEmpty ? body : "<b>${_html(labels)}</b><br>$body",
        );
        if (reading.isNotEmpty && reading != key) {
          book.add(reading, "<b>${_html(key)}</b><br>$body");
        }
      } else if (type == "kanji") {
        book.add(key, _html([row[1], row[2], ...(row[4] as List)].join(" · ")));
      } else {
        final value = row[2];
        final reading = value is Map ? value["reading"] ?? "" : "";
        if (row[1] == "freq") {
          final freq = value is Map ? value["frequency"] ?? value : value;
          final label = freq is Map
              ? freq["displayValue"] ?? freq["value"]
              : freq;
          book.add(key, _html("$reading · Frequency: $label"));
        } else if (row[1] == "pitch" && value is Map) {
          final positions = (value["pitches"] as List)
              .map((pitch) => pitch["position"])
              .join(", ");
          book.add(key, _html("$reading · Pitch: $positions"));
        }
      }
    }
  }
}
