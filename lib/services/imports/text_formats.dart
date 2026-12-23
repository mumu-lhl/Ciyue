part of "dictionary_import.dart";

String _link(String key) =>
    '<a href="entry://${Uri.encodeComponent(key)}">${_html(key)}</a>';

String _markup(String text, String key) {
  final out = StringBuffer();
  final tags = RegExp(
    r"\\(.)|<<([^>]+)>>|\[ref\](.*?)\[/ref\]|\[s\](.*?)\[/s\]|\[(/?)([a-z*'!0-9]+)(?: ([^\]]+))?\]|~",
    caseSensitive: false,
  );
  var pos = 0;
  for (final m in tags.allMatches(text)) {
    out.write(_html(text.substring(pos, m.start)));
    pos = m.end;
    if (m[1] != null) {
      out.write(_html(m[1]!));
      continue;
    }
    if (m[2] != null || m[3] != null) {
      out.write(_link(m[2] ?? m[3]!));
      continue;
    }
    if (m[0] == "~") {
      out.write(_html(key));
      continue;
    }
    if (m[4] != null) {
      final file = m[4]!.trim().replaceAll("\\", "/");
      final parts = file.split("/");
      if (parts.any((part) => part.isEmpty || part == "." || part == "..") ||
          file.contains(":")) {
        out.write(_html(file));
        continue;
      }
      final src = parts.map(Uri.encodeComponent).join("/");
      final label = const HtmlEscape().convert(file);
      switch (p.extension(file).toLowerCase()) {
        case ".png" || ".jpg" || ".jpeg" || ".gif" || ".webp" || ".bmp":
          out.write('<img src="res/$src" alt="$label">');
        case ".mp3" || ".wav" || ".ogg" || ".opus" || ".m4a":
          out.write(
            '<audio controls preload="none" src="res/$src">$label</audio>',
          );
        default:
          out.write(_html(file));
      }
      continue;
    }
    final tag = m[6]!.toLowerCase();
    final end = m[5] == "/";
    if (const {"b", "i", "u", "sub", "sup"}.contains(tag)) {
      out.write("<${m[5]}$tag>");
    } else if (tag == "s") {
      out.write(end ? "</span>" : '<span class="dsl-resource">');
    } else if (tag == "c") {
      final color = m[7] ?? "green";
      out.write(
        end
            ? "</span>"
            : RegExp(r"^(?:[a-zA-Z]+|#[0-9a-fA-F]{6})$").hasMatch(color)
            ? '<span style="color:$color">'
            : "<span>",
      );
    } else if (RegExp(r"^m[0-9]?$").hasMatch(tag)) {
      out.write(
        end
            ? "</div>"
            : '<div style="margin-inline-start:${int.tryParse(tag.substring(1)) ?? 0}em">',
      );
    } else if (tag == "ex" || tag == "p" || tag == "trn" || tag == "t") {
      out.write(end ? "</span>" : '<span class="dsl-$tag">');
    } else if (tag == "br") {
      out.write("<br>");
    }
  }
  out.write(_html(text.substring(pos)));
  return out.toString();
}

void _dsl(String raw, _Book book) {
  final keys = <String>[];
  final lines = <String>[];
  void emit() {
    if (lines.isEmpty) return;
    if (keys.isEmpty) throw const FormatException("DSL article without a key");
    final main = <String>[];
    final subKeys = <String>[];
    final subLines = <String>[];
    void finishSubentry() {
      if (subKeys.isNotEmpty && subLines.isNotEmpty) {
        final subBody = _markup(subLines.join("\n"), keys.first);
        for (final sub in subKeys.toSet()) {
          book.add(sub, subBody);
          main.add(_link(sub));
        }
      }
      subKeys.clear();
      subLines.clear();
    }

    for (final line in lines) {
      if (line.startsWith("@")) {
        final sub = line.substring(1).trim().replaceAll("~", keys.first);
        if (subLines.isNotEmpty || sub.isEmpty) finishSubentry();
        if (sub.isNotEmpty) subKeys.add(sub);
      } else if (subKeys.isNotEmpty) {
        subLines.add(line);
      } else {
        main.add(_markup(line, keys.first));
      }
    }
    finishSubentry();
    final body = main.join("<br>");
    for (final k in keys.toSet()) {
      book.add(k, body);
    }
    keys.clear();
    lines.clear();
  }

  final text = raw.replaceAll(RegExp(r"(?<!\\)\{\{.*?\}\}", dotAll: true), "");
  for (final line in const LineSplitter().convert(text)) {
    if (line.trim().isEmpty) continue;
    if (line.startsWith("#")) {
      if (line.startsWith("#NAME ") || line.startsWith("#NAME\t")) {
        book.title = line.substring(6).replaceAll('"', "").trim();
      }
      continue;
    }
    if (line.startsWith(" ") || line.startsWith("\t")) {
      lines.add(line.trimLeft());
      continue;
    }
    emit();
    final head = line.replaceAll(RegExp(r"(?<!\\)\{.*?\}"), "");
    var variants = [head];
    final optional = RegExp(r"(?<!\\)\(([^()]*)\)");
    while (optional.hasMatch(variants.first)) {
      if (variants.length >= 64) {
        throw const FormatException("Too many optional parts");
      }
      variants = [
        for (final v in variants) ...[
          v.replaceFirst(optional, ""),
          v.replaceFirstMapped(optional, (m) => m[1]!),
        ],
      ];
    }
    keys.addAll(
      variants.map((v) => v.replaceAllMapped(RegExp(r"\\(.)"), (m) => m[1]!)),
    );
  }
  emit();
}

void _gls(String text, _Book book) {
  String? head;
  var rtl = false;
  var inHeader = false;
  final body = <String>[];
  void emit() {
    if (head != null && body.isNotEmpty) {
      final article = body.join("<br>");
      for (final key in head!.split("|").map((v) => v.trim()).toSet()) {
        book.add(key, rtl ? '<div dir="rtl">$article</div>' : article);
      }
    }
    head = null;
    body.clear();
  }

  for (final line in const LineSplitter().convert(text)) {
    if (line.startsWith("###")) {
      final field = line.toLowerCase();
      inHeader = !field.startsWith("### glossary section:");
      if (field.startsWith("### target language:")) {
        final language = field.substring(field.indexOf(":") + 1).trim();
        rtl = const {
          "persian",
          "farsi",
          "arabic",
          "hebrew",
          "urdu",
          "fa",
          "ar",
          "he",
          "ur",
        }.contains(language);
      }
      if (field.startsWith("### glossary title:")) {
        book.title = line.substring(line.indexOf(":") + 1).trim();
      }
    } else if (inHeader) {
      continue;
    } else if (line.trim().isEmpty) {
      emit();
    } else if (head == null) {
      head = line;
    } else {
      body.add(line);
    }
  }
  emit();
}

void _xdxf(String text, _Book book) {
  final root = XmlDocument.parse(text).rootElement;
  if (root.name.local != "xdxf") throw const FormatException("Expected XDXF");
  final title = root.getElement("full_name")?.innerText;
  if (title != null) book.title = title;
  for (final article in root.findAllElements("ar")) {
    final body = xdxfNodesToHtml(
      article.children
          .where((n) => n is! XmlElement || n.name.local != "k")
          .toList(),
    );
    for (final key in article.findElements("k")) {
      book.add(key.innerText, body);
      if (key.findElements("opt").isNotEmpty) {
        book.add(
          key.children
              .where((n) => n is! XmlElement || n.name.local != "opt")
              .map((n) => n.innerText)
              .join(),
          body,
        );
      }
    }
  }
}

void _dictd(String index, Uint8List data, _Book book) {
  int number(String digits) {
    if (digits.isEmpty || digits.length > 6) {
      throw const FormatException("Invalid DictD offset");
    }
    var value = 0;
    for (final c in digits.split("")) {
      final n =
          "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
              .indexOf(c);
      if (n < 0) throw const FormatException("Invalid DictD digit");
      value = value * 64 + n;
    }
    return value;
  }

  for (final line in const LineSplitter().convert(index)) {
    if (line.isEmpty) continue;
    final parts = line.split("\t");
    if (parts.length < 3) throw const FormatException("Invalid DictD row");
    final start = number(parts[1]);
    final end = start + number(parts[2]);
    if (end > data.length) throw const FormatException("Truncated DictD data");
    if (!parts.first.startsWith("00database")) {
      book.add(
        parts.first,
        _html(utf8.decode(Uint8List.sublistView(data, start, end))),
      );
    }
  }
}
