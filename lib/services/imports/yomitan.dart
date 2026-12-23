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
  final data = item["data"];
  final marker = data is Map ? data["content"] : null;
  if (marker == "sense-groups" && item["content"] is List) {
    final senses = <String>[], extra = <String>[];
    for (final node in item["content"] as List) {
      if (node is! Map || node["tag"] != "li") {
        extra.add(_gloss(node));
        continue;
      }
      final attributes = node["data"];
      final role = attributes is Map ? attributes["content"] : null;
      if (role == null || role == "sense-group") {
        senses.add(
          "<section><b>${senses.length + 1}.</b> ${_gloss(node["content"])}</section>",
        );
      } else {
        extra.add(_gloss(node["content"]));
      }
    }
    return senses.join("<hr>") + extra.join();
  }
  final body = _gloss(item["content"] ?? item["text"]);
  if (marker == "example-keyword") return "<mark>$body</mark>";
  if (marker == "sense-note" ||
      marker == "xref" ||
      marker == "example-sentence") {
    final color = marker == "sense-note"
        ? "#ba862a"
        : marker == "xref"
        ? "#4285cf"
        : "currentColor";
    return '<aside style="border-inline-start:3px solid $color;padding-inline-start:0.6em;margin-block:0.4em">$body</aside>';
  }
  if (tag == "a" && item["href"] is String) {
    final uri = Uri.tryParse(item["href"] as String);
    final key = uri?.queryParameters["query"];
    if (key != null && key.isNotEmpty) {
      final target = Uri.encodeComponent(key);
      return '<a href="entry://$target">$body</a>';
    }
  }
  if (tag == "span" && item["title"] is String) {
    final title = const HtmlEscape().convert(item["title"] as String);
    return '<abbr title="$title">$body</abbr>';
  }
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

void _yomitan(InputStream data, _Book book) {
  final decoder = ZipDecoder();
  final zip = decoder.decodeStream(data, throwOnError: true);
  final names = <String>{};
  for (final header in decoder.directory.fileHeaders) {
    if (!names.add(header.filename)) {
      throw const FormatException("Duplicate ZIP member");
    }
  }
  var remaining = _limit;
  Object? read(ArchiveFile file) {
    remaining -= file.size;
    if (remaining < 0) throw const FormatException("Yomitan archive too large");
    final bytes = file.content;
    if (bytes.length != file.size || getCrc32(bytes) != file.crc32) {
      throw const FormatException("Corrupt bank");
    }
    final result = jsonDecode(utf8.decode(bytes));
    file.clear();
    return result;
  }

  final index = zip.findFile("index.json");
  if (index == null) throw const FormatException("Missing Yomitan index.json");
  final meta = read(index) as Map;
  book.title = meta["title"] as String;
  final pattern = RegExp(
    r"^(term|term_meta|kanji|kanji_meta|tag)_bank_(\d+)\.json$",
  );
  final banks = <(String, BigInt, int, ArchiveFile)>[];
  for (final file in zip) {
    final match = pattern.firstMatch(file.name);
    if (match == null) continue;
    banks.add((match[1]!, BigInt.parse(match[2]!), banks.length, file));
  }
  banks.sort((a, b) {
    final kind = a.$1.compareTo(b.$1);
    if (kind != 0) return kind;
    final number = a.$2.compareTo(b.$2);
    return number == 0 ? a.$3.compareTo(b.$3) : number;
  });
  final tags = <String, String>{};
  for (final (type, _, _, file) in banks) {
    final rows = read(file);
    if (rows is! List) throw const FormatException("Expected a bank array");
    for (final row in rows) {
      final minimum = switch (type) {
        "term" => 6,
        "kanji" => 5,
        "tag" => 4,
        _ => 3,
      };
      if (row is! List || row.length < minimum || row[0] is! String) {
        throw FormatException("Invalid row in ${file.name}");
      }
      if (type == "tag") {
        tags[row[0] as String] = row[3] as String;
        continue;
      }
      final key = row[0] as String;
      if (type == "term") {
        final reading = row[1] as String;
        final labels = [reading, row[2] ?? "", if (row.length > 7) row[7] ?? ""]
            .where((v) => v != "")
            .map(
              (v) => v
                  .toString()
                  .split(" ")
                  .map(
                    (t) => tags[t]?.isNotEmpty == true ? "$t (${tags[t]!})" : t,
                  )
                  .join(" "),
            )
            .join(" · ");
        final body =
            (meta["format"] == 1 || meta["version"] == 1
                    ? row.skip(5)
                    : row[5] as List)
                .map(_gloss)
                .join("<br>");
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
