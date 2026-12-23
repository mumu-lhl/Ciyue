part of "dictionary_import.dart";

// Only top-level ATX headings delimit entries. Setext headings are body text.
class _Atx extends md.HeaderSyntax {
  final headings = <md.Node>{};
  @override
  md.Node parse(md.BlockParser parser) {
    final node = super.parse(parser);
    headings.add(node);
    return node;
  }
}

void _wudict(Uint8List bytes, _Book book) {
  final lines = const LineSplitter().convert(
    utf8.decode(bytes, allowMalformed: true).replaceAll("\x00", "\uFFFD"),
  );
  if (lines.length < 2 || !RegExp(r"^#[ \t]").hasMatch(lines.first)) {
    throw const FormatException("Missing wudict title");
  }
  final version = RegExp(r"^wudict: 0*1(?:\.[0-9]+)?[ \t]*$");
  if (!version.hasMatch(lines[1])) {
    throw const FormatException("Expected wudict: 1 on line 2");
  }
  final atx = _Atx();
  final nodes = md.Document(blockSyntaxes: [atx, const md.TableSyntax()])
      .parseLines(lines);
  final decoder = HtmlUnescape();
  String title(md.Node n) =>
      decoder.convert(n.textContent.replaceAll(RegExp(r"<[^>]+>"), "")).trim();
  book.title = title(nodes.first);
  if (book.title.isEmpty) throw const FormatException("Empty wudict title");
  final keys = <String>{};
  final body = <md.Node>[];
  final redirects = <(String, String)>[];
  void emit() {
    if (body.isEmpty) return;
    final node = body.first;
    final redirect = body.length == 1 && node is md.Element && node.tag == "p"
        ? RegExp(r"^see:[ \t]+([^\n]+)$").firstMatch(node.textContent)
        : null;
    if (redirect != null) {
      final target = decoder.convert(redirect[1]!).trim();
      for (final key in keys) {
        redirects.add((key, target));
      }
    } else {
      final html = md.renderToHtml(body);
      for (final key in keys) {
        book.add(key, html);
      }
    }
    keys.clear();
    body.clear();
  }

  for (final node in nodes.skip(1)) {
    if (node is md.Element && node.tag == "h2" && atx.headings.contains(node)) {
      emit();
      final key = title(node);
      if (key.isNotEmpty) keys.add(key);
    } else if (keys.isNotEmpty) {
      body.add(node);
    }
  }
  emit();
  final targets = {for (final key in book.entries.keys) key.toLowerCase(): key};
  final original = {
    for (final e in book.entries.entries) e.key: e.value.toList(),
  };
  for (final (key, target) in redirects) {
    final matches = original[target] ?? original[targets[target.toLowerCase()]];
    for (final html in matches ?? [_link(target)]) {
      book.add(key, html);
    }
  }
}
