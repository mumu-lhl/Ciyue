import "dart:io";

import "package:ciyue/ui/core/word_display/native_entry_translation.dart";

import "dart:typed_data";

import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/repositories/stardict.dart";
import "package:ciyue/services/stardict_html.dart";
import "package:ciyue/ui/core/word_display/webview_helpers.dart";
import "package:dict_reader/dict_reader.dart";
import "package:flutter/gestures.dart" show TapGestureRecognizer;
import "package:flutter/rendering.dart" show SelectedContent;
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;
import "package:xml/xml.dart";

class StardictNativeEntry {
  final String headword;
  final List<StarDictField> fields;

  const StardictNativeEntry({required this.headword, required this.fields});
}

/// The entries [dict] can show with native widgets, or null when its section
/// has to keep the WebView.
///
/// The native renderer has no DOM, so it can only show what the fields carry
/// themselves. Two cases have to stay on the WebView:
///
/// * an entry with an `h` field is HTML, and the widgets would lose its markup;
/// * a dictionary that ships a `<name>.css` is linked from every entry
///   ([Stardict.wrapContentWithResources]) and expects to be rendered with it,
///   so rendering the section natively would drop the stylesheet silently.
///
/// Structured fields only exist once a lookup has read the entry; a miss keeps
/// the WebView, which reads the HTML from the reader instead.
List<StardictNativeEntry>? nativeEntriesFor(
  Stardict dict,
  List<DictionaryEntryData> entries,
) {
  if (entries.isEmpty || dict.hasCss) return null;
  final nativeEntries = <StardictNativeEntry>[];
  for (final entry in entries) {
    final fields = dict.structuredFieldsFor(entry.headword);
    if (fields == null || fields.any((field) => field.type == "h")) {
      return null;
    }
    nativeEntries.add(
      StardictNativeEntry(headword: entry.headword, fields: fields),
    );
  }
  return nativeEntries;
}

/// Renders StarDict entries with native widgets instead of a WebView.
///
/// XDXF articles, Pango markup and the plain-text field types map onto
/// text spans and blocks styled from the app theme, so entries follow the
/// app's font, colors and text scaling, and cross-references navigate
/// through the same path the WebView's `entry://` links use. Entries
/// containing HTML fields never reach this widget: the word display falls
/// back to the WebView for the whole dictionary section in that case.
class StardictEntryListView extends StatelessWidget {
  final List<StardictNativeEntry> entries;
  final String resourceDirectory;
  final int dictId;
  final bool isExpansion;

  /// Resolves a resource file name (as referenced by an entry) to its
  /// bytes, consulting the `res/` directory and any `res.zip` archive.
  /// When null, images are read from `res/` files only.
  final Future<Uint8List?> Function(String file)? resourceResolver;

  /// Zooms the entry: the body text, the XDXF headword and the embedded
  /// images are all multiplied by it.
  final double scale;

  const StardictEntryListView({
    super.key,
    required this.entries,
    required this.resourceDirectory,
    required this.dictId,
    required this.isExpansion,
    this.resourceResolver,
    this.scale = 1.0,
  });

  Widget _translationFor(StardictNativeEntry entry) {
    final text = entry.fields
        .map((field) => entryPlainText(field.type, field.text))
        .where((value) => value.isNotEmpty)
        .join("\n");
    return text.isEmpty
        ? const SizedBox.shrink()
        : NativeEntryTranslation(text, key: ValueKey((entry.headword, text)));
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(height: 20),
          _EntryBlock(
            entry: entries[i],
            resourceDirectory: resourceDirectory,
            dictId: dictId,
            resourceResolver: resourceResolver,
            scale: scale,
          ),
          if (Platform.isAndroid) _translationFor(entries[i]),
        ],
      ],
    );
    if (isExpansion) {
      // The expansion panel's body sits in a loose-width parent and centres
      // anything narrower than the panel, which would centre a short entry.
      // Claim the full width, as the scroll view below does for the tab
      // layout.
      return SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: content,
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: content,
    );
  }
}

class _EntryBlock extends StatefulWidget {
  final StardictNativeEntry entry;
  final String resourceDirectory;
  final int dictId;
  final Future<Uint8List?> Function(String file)? resourceResolver;
  final double scale;

  const _EntryBlock({
    required this.entry,
    required this.resourceDirectory,
    required this.dictId,
    this.resourceResolver,
    this.scale = 1.0,
  });

  @override
  State<_EntryBlock> createState() => _EntryBlockState();
}

class _EntryBlockState extends State<_EntryBlock> {
  /// The entry is rebuilt on every theme flip, zoom step or settings
  /// notification, and a fresh future would send its `FutureBuilder` back to
  /// `waiting`: the picture would blank out (taking its layout slot with it)
  /// while the file is read again. Handing out the same future keeps the
  /// picture in place.
  final Map<String, Future<Uint8List?>> _resources = {};

  final Map<String, TapGestureRecognizer> _krefRecognizers = {};

  Future<Uint8List?>? _resolveResource(String file) {
    final resolver = widget.resourceResolver;
    if (resolver == null) return null;
    return _resources.putIfAbsent(file, () => resolver(file));
  }

  TapGestureRecognizer _krefRecognizer(String word) =>
      _krefRecognizers.putIfAbsent(
        word,
        () => TapGestureRecognizer()
          ..onTap = () => handleOpenWordNavigation(
            context,
            word,
            newTab: false,
            dictId: widget.dictId,
          ),
      );

  @override
  void didUpdateWidget(_EntryBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The resolver and the resource directory belong to one dictionary, so the
    // cached reads cannot be carried over to another one.
    if (oldWidget.dictId != widget.dictId) _resources.clear();
  }

  @override
  void dispose() {
    for (final recognizer in _krefRecognizers.values) {
      recognizer.dispose();
    }
    _krefRecognizers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => _buildEntry(context),
    );
  }

  Widget _buildEntry(BuildContext context) {
    final renderer = _Renderer(
      context: context,
      resourceDirectory: widget.resourceDirectory,
      dictId: widget.dictId,
      resolveResource: _resolveResource,
      krefRecognizer: _krefRecognizer,
      scale: widget.scale,
    );
    final blocks = <Widget>[];
    for (final field in widget.entry.fields) {
      final text = field.text;
      if (text == null) continue; // Binary fields are not displayable.
      switch (field.type) {
        case "x":
          blocks.addAll(renderer.xdxfBlocks(text));
        case "g":
          blocks.add(renderer.pangoBlock(text));
        case "t":
          blocks.add(renderer.phonetic("[$text]"));
        default:
          blocks.add(renderer.paragraph(text));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          blocks[i],
        ],
      ],
    );
  }
}

/// Holds the build context so the recursive XDXF/Pango walkers can resolve theme styles.
class _Renderer {
  final BuildContext context;
  final String resourceDirectory;
  final int dictId;

  /// Resolves a resource file to its bytes, memoized by the entry block so a
  /// rebuild does not start the read over. Null when the dictionary has no
  /// resolver and the loose `res/` directory is used instead.
  final Future<Uint8List?>? Function(String file)? resolveResource;

  /// Returns the tap recognizer for an XDXF `kref` word. The owning entry
  /// block keeps it alive so the whole line stays a single selectable.
  final TapGestureRecognizer Function(String word) krefRecognizer;

  /// The body text and the headword both take it, and they are the base every
  /// inline size is derived from.
  final double scale;

  _Renderer({
    required this.context,
    required this.resourceDirectory,
    required this.dictId,
    required this.krefRecognizer,
    this.resolveResource,
    this.scale = 1.0,
  });

  ThemeData get _theme => Theme.of(context);
  TextStyle get _body {
    final base = _theme.textTheme.bodyMedium ?? const TextStyle();
    if (scale == 1.0) return base;
    return base.copyWith(fontSize: (base.fontSize ?? 14) * scale);
  }

  TextStyle get _variant =>
      _body.copyWith(color: _theme.colorScheme.onSurfaceVariant);

  /// It comes from a different theme style than the body, so it has to take
  /// [scale] on its own: left at the theme size it would end up smaller than
  /// the definition once the entry is zoomed in.
  TextStyle get _headword {
    final base = _theme.textTheme.titleMedium ?? const TextStyle();
    return base.copyWith(
      fontWeight: FontWeight.w700,
      fontSize: scale == 1.0 ? base.fontSize : (base.fontSize ?? 16) * scale,
    );
  }

  /// The cap follows [scale], and the image is laid out `scale` times larger on
  /// top of that, so a picture grows with the text it sits in. A picture that
  /// is already wider than the entry pane stays bound to the pane: the layout
  /// has no horizontal scrolling, so growing past it would only hide content.
  BoxConstraints get _imageConstraints =>
      BoxConstraints(maxHeight: 260 * scale, maxWidth: 320 * scale);

  Widget paragraph(String text) => _text(text, _body);

  Widget _text(String text, TextStyle style) {
    final lines = text.split(RegExp(r"\r\n?|\n|\u2029"));
    if (lines.length == 1) {
      return SizedBox(
        width: double.infinity,
        child: SelectableText(
          text,
          style: style,
          textDirection: entryTextDirection(text, settings.entryDirection),
        ),
      );
    }
    return _selectableLines([
      for (final line in lines) [TextSpan(text: line, style: style)],
    ]);
  }

  Widget _rich(List<InlineSpan> spans) {
    final lines = <List<InlineSpan>>[[]];
    void append(InlineSpan span, TextStyle? inherited) {
      if (span is! TextSpan) {
        lines.last.add(span);
        return;
      }
      final style = inherited?.merge(span.style) ?? span.style;
      final parts = span.text?.split(RegExp(r"\r\n?|\n|\u2029"));
      if (parts != null) {
        for (var i = 0; i < parts.length; i++) {
          if (i != 0) lines.add([]);
          lines.last.add(
            TextSpan(text: parts[i], style: style, recognizer: span.recognizer),
          );
        }
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        append(child, style);
      }
    }

    for (final span in spans) {
      append(span, null);
    }
    return _selectableLines(lines);
  }

  Widget _selectableLines(List<List<InlineSpan>> lines) => SelectionArea(
    child: _SelectionGroup(
      separateLines: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final line in lines) _richLine(line)],
      ),
    ),
  );

  Widget _richLine(List<InlineSpan> spans) {
    final visible = spans.map((span) => span.toPlainText()).join();
    final direction = entryTextDirection(visible, settings.entryDirection);
    final empty = visible.isEmpty && spans.every((s) => s is TextSpan);
    return _SelectionGroup(
      emptyLine: empty,
      child: Directionality(
        textDirection: direction,
        child: Text.rich(
          // Empty paragraphs need a selectable fragment to retain their place.
          empty
              ? const TextSpan(text: _emptyLineMarker)
              : TextSpan(children: spans),
          style: _body,
          textDirection: direction,
        ),
      ),
    );
  }

  Widget phonetic(String text) => _text(text, _variant);

  // --- XDXF ---------------------------------------------------------------

  List<Widget> xdxfBlocks(String xdxf) {
    final root = parseXdxfRoot(xdxf);
    if (root == null) return [paragraph(xdxf)];
    return _xdxfBlockWidgets(root.children);
  }

  List<Widget> _xdxfBlockWidgets(List<XmlNode> nodes) {
    final widgets = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      widgets.add(_rich(spans));
      spans = <InlineSpan>[];
    }

    for (final node in nodes) {
      if (node is XmlElement) {
        switch (node.name.local) {
          case "k":
            flush();
            widgets.add(_text(node.innerText.trim(), _headword));
            continue;
          case "def":
            flush();
            widgets.addAll(_xdxfBlockWidgets(node.children));
            continue;
          case "ex":
            flush();
            widgets.add(_exampleBlock(node));
            continue;
          case "sr":
            flush();
            widgets.addAll(_xdxfBlockWidgets(node.children));
            continue;
        }
      }
      spans.addAll(_xdxfSpans([node], _body));
    }
    flush();
    return widgets;
  }

  Widget _exampleBlock(XmlElement node) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: _theme.colorScheme.primary, width: 2),
        ),
      ),
      child: _rich(_xdxfSpans(node.children, _body)),
    );
  }

  List<InlineSpan> _xdxfSpans(List<XmlNode> nodes, TextStyle base) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node is XmlText) {
        if (node.value.isNotEmpty) spans.add(TextSpan(text: node.value));
        continue;
      }
      if (node is! XmlElement) continue;
      switch (node.name.local) {
        case "gr" || "co":
          spans.addAll(
            _xdxfSpans(
              node.children,
              base.copyWith(fontStyle: FontStyle.italic, color: _variant.color),
            ),
          );
        case "tr":
          spans.add(const TextSpan(text: "["));
          spans.addAll(_xdxfSpans(node.children, _variant));
          spans.add(const TextSpan(text: "]"));
        case "abbr":
          spans.addAll(
            _xdxfSpans(
              node.children,
              base.copyWith(fontStyle: FontStyle.italic),
            ),
          );
        case "c":
          final color = _parseColor(node.getAttribute("color"));
          spans.addAll(
            _xdxfSpans(
              node.children,
              color == null ? base : base.copyWith(color: color),
            ),
          );
        case "b":
          spans.addAll(
            _xdxfSpans(
              node.children,
              base.copyWith(fontWeight: FontWeight.bold),
            ),
          );
        case "i":
          spans.addAll(
            _xdxfSpans(
              node.children,
              base.copyWith(fontStyle: FontStyle.italic),
            ),
          );
        case "sup":
          spans.addAll(
            _xdxfSpans(
              node.children,
              base.copyWith(fontSize: (base.fontSize ?? 14) * 0.75),
            ),
          );
        case "sub":
          spans.addAll(
            _xdxfSpans(
              node.children,
              base.copyWith(fontSize: (base.fontSize ?? 14) * 0.75),
            ),
          );
        case "kref":
          final word = node.innerText.trim();
          if (word.isNotEmpty) {
            spans.add(
              TextSpan(
                text: word,
                style: base.copyWith(
                  color: _theme.colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
                recognizer: krefRecognizer(word),
              ),
            );
          }
        case "rref":
          final image = _resourceImage(node.innerText.trim());
          if (image != null) spans.add(image);
        case "exorig":
          spans.addAll(
            _xdxfSpans(
              node.children,
              base.copyWith(fontStyle: FontStyle.italic),
            ),
          );
        case "extr":
          spans.addAll(_xdxfSpans(node.children, _variant));
        default:
          spans.addAll(_xdxfSpans(node.children, base));
      }
    }
    return spans;
  }

  InlineSpan? _resourceImage(String file) {
    if (!RegExp(
      r"\.(png|jpe?g|gif|bmp|webp)$",
      caseSensitive: false,
    ).hasMatch(file)) {
      return null;
    }
    final resolve = resolveResource;
    final future = resolve?.call(file);
    if (future != null) {
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: ConstrainedBox(
          constraints: _imageConstraints,
          child: FutureBuilder<Uint8List?>(
            future: future,
            builder: (context, snapshot) {
              final data = snapshot.data;
              if (data == null) return const SizedBox.shrink();
              return Image.memory(
                data,
                fit: BoxFit.contain,
                // Divide by the zoom so the picture is laid out `scale` times
                // larger, the way the web view's CSS zoom enlarges it.
                scale: 1 / scale,
                // A zoom step swaps the provider (its scale is part of the
                // image key), so keeping the old frame avoids a blank picture
                // while the new one decodes.
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              );
            },
          ),
        ),
      );
    }
    final candidate = p.normalize(p.join(resourceDirectory, "res", file));
    final resRoot = p.normalize(p.join(resourceDirectory, "res"));
    if (!p.isWithin(resRoot, candidate)) return null;
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: ConstrainedBox(
        constraints: _imageConstraints,
        child: Image.file(
          File(candidate),
          fit: BoxFit.contain,
          scale: 1 / scale,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }

  // --- Pango --------------------------------------------------------------

  Widget pangoBlock(String markup) {
    final XmlDocument document;
    try {
      document = XmlDocument.parse("<root>$markup</root>");
    } on XmlException {
      return paragraph(markup);
    }
    return _rich(_pangoSpans(document.rootElement.children, _body));
  }

  List<InlineSpan> _pangoSpans(List<XmlNode> nodes, TextStyle base) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node is XmlText) {
        if (node.value.isNotEmpty) spans.add(TextSpan(text: node.value));
        continue;
      }
      if (node is! XmlElement) continue;
      var style = base;
      switch (node.name.local) {
        case "b":
          style = base.copyWith(fontWeight: FontWeight.bold);
        case "i":
          style = base.copyWith(fontStyle: FontStyle.italic);
        case "u":
          style = base.copyWith(decoration: TextDecoration.underline);
        case "s":
          style = base.copyWith(decoration: TextDecoration.lineThrough);
        case "small":
          style = base.copyWith(fontSize: (base.fontSize ?? 14) * 0.85);
        case "big":
          style = base.copyWith(fontSize: (base.fontSize ?? 14) * 1.15);
        case "span":
          final color = _parseColor(node.getAttribute("foreground"));
          if (color != null) style = style.copyWith(color: color);
          if (node.getAttribute("font_style") == "italic" ||
              node.getAttribute("style") == "italic") {
            style = style.copyWith(fontStyle: FontStyle.italic);
          }
          if (node.getAttribute("font_weight") == "bold" ||
              node.getAttribute("weight") == "bold") {
            style = style.copyWith(fontWeight: FontWeight.bold);
          }
      }
      spans.add(
        TextSpan(
          style: style == base ? null : style,
          children: _pangoSpans(node.children, style),
        ),
      );
    }
    return spans;
  }

  Color? _parseColor(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final hex = raw.startsWith("#") ? raw.substring(1) : null;
    if (hex != null) {
      final value = int.tryParse(hex, radix: 16);
      if (value == null) return null;
      return Color(hex.length <= 6 ? 0xFF000000 | value : value);
    }
    return switch (raw.toLowerCase()) {
      "red" => const Color(0xFFF44336),
      "green" => const Color(0xFF4CAF50),
      "blue" => const Color(0xFF2196F3),
      "gray" || "grey" => const Color(0xFF9E9E9E),
      "purple" => const Color(0xFF9C27B0),
      "orange" => const Color(0xFFFF9800),
      "brown" => const Color(0xFF795548),
      _ => null,
    };
  }
}

// Group inline fragments before joining logical lines. Soft wraps and links
// within a line must not introduce extra separators in the clipboard.
class _SelectionGroup extends StatefulWidget {
  const _SelectionGroup({
    required this.child,
    this.separateLines = false,
    this.emptyLine = false,
  });

  final Widget child;
  final bool separateLines;
  final bool emptyLine;

  @override
  State<_SelectionGroup> createState() => _SelectionGroupState();
}

class _SelectionGroupState extends State<_SelectionGroup> {
  late final StaticSelectionContainerDelegate delegate = widget.separateLines
      ? _DefinitionSelectionDelegate()
      : _LineSelectionDelegate(() => widget.emptyLine);

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: delegate, child: widget.child);

  @override
  void dispose() {
    delegate.dispose();
    super.dispose();
  }
}

const _emptyLineMarker = "\u200B";

class _LineSelectionDelegate extends StaticSelectionContainerDelegate {
  _LineSelectionDelegate(this.isEmptyLine);

  final bool Function() isEmptyLine;

  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    if (content == null || !isEmptyLine()) return content;
    return const SelectedContent(plainText: "");
  }
}

class _DefinitionSelectionDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final buffer = StringBuffer();
    int? previous;
    for (var i = 0; i < selectables.length; i++) {
      final selected = selectables[i].getSelectedContent();
      if (selected == null) continue;
      if (previous != null) buffer.write("\n" * (i - previous));
      buffer.write(selected.plainText);
      previous = i;
    }
    return previous == null
        ? null
        : SelectedContent(plainText: buffer.toString());
  }
}

final _letter = RegExp(r"\p{L}", unicode: true);
final _rtlLetter = RegExp(
  r"[\u0590-\u08ff\ufb1d-\ufdff\ufe70-\ufefc\u{10800}-\u{10fff}\u{1e800}-\u{1efff}]",
  unicode: true,
);

/// Ignore leading punctuation, vowel marks and both Latin and Arabic digits.
TextDirection entryTextDirection(String text, EntryDirection mode) {
  if (mode == EntryDirection.rtl) return TextDirection.rtl;
  if (mode == EntryDirection.ltr) return TextDirection.ltr;
  final first = _letter.firstMatch(text)?.group(0);
  return first != null && _rtlLetter.hasMatch(first)
      ? TextDirection.rtl
      : TextDirection.ltr;
}
