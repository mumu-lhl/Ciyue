import "dart:convert";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/ui/core/word_display/stardict_native_view.dart";
import "package:dict_reader/dict_reader.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/gestures.dart" show TapGestureRecognizer;
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

/// A 20x10 two-tone PNG.
///
/// Smaller than any cap, so its rendered size can only change when the zoom is
/// applied to the picture itself.
final _testPng = base64Decode(
  "iVBORw0KGgoAAAANSUhEUgAAABQAAAAKCAIAAAA7N+mxAAAAH0lEQVR42mOQs1mAjL6uEkFG"
  "+GUZRqJmklSjyY5EzQAFgwukVtaujgAAAABJRU5ErkJggg==",
);

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
  });

  Future<void> pumpEntries(
    WidgetTester tester,
    List<StardictNativeEntry> entries, {
    Future<Uint8List?> Function(String file)? resourceResolver,
    double scale = 1.0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StardictEntryListView(
            entries: entries,
            resourceDirectory: "/nonexistent",
            dictId: 1,
            isExpansion: true,
            resourceResolver: resourceResolver,
            scale: scale,
          ),
        ),
      ),
    );
  }

  /// Decodes the picture, if any, so it has a size to assert on.
  ///
  /// Widget tests do not decode images on their own: the [Image] stays 0x0
  /// until its provider is resolved for real, which silently turns every size
  /// assertion into "0 == 0".
  Future<void> settleImage(WidgetTester tester) async {
    // The picture arrives through a FutureBuilder, so let that future land
    // before looking for the widget.
    await tester.pumpAndSettle();
    final finder = find.byType(Image);
    if (finder.evaluate().isEmpty) return;
    final provider = tester.widget<Image>(finder).image;
    await tester.runAsync(
      () => precacheImage(provider, tester.element(finder)),
    );
    await tester.pumpAndSettle();
  }

  Future<String?> copyAll(WidgetTester tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == "Clipboard.setData") {
        copied = (call.arguments as Map)["text"] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final region = tester.state<SelectableRegionState>(
      find.byType(SelectableRegion),
    );
    region.selectAll();
    await tester.pump();
    region.contextMenuButtonItems
        .firstWhere((item) => item.type == ContextMenuButtonType.copy)
        .onPressed!();
    await tester.pump();
    return copied;
  }

  Finder lineContaining(String text) => find.byWidgetPredicate(
    (widget) =>
        widget is Text &&
        (widget.textSpan?.toPlainText().contains(text) ?? false),
  );

  testWidgets("mixed lines share selection and use visible link text", (
    tester,
  ) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "example",
        fields: [
          StarDictField(
            "x",
            text: "<xdxf><def><kref>שלום</kref> English\nSecond</def></xdxf>",
          ),
        ],
      ),
    ]);
    final lines = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(SelectionArea),
            matching: find.byType(Text),
          ),
        )
        .where((text) => text.textSpan != null);
    expect(lines.map((line) => line.textDirection), [
      TextDirection.rtl,
      TextDirection.ltr,
    ]);
    expect(find.byType(SelectionArea), findsOneWidget);
    expect(
      Directionality.of(tester.element(lineContaining("שלום"))),
      TextDirection.rtl,
    );
  });

  for (final mode in EntryDirection.values) {
    for (final (definition, expected) in [
      ("<xdxf><def><kref>שלום</kref> English</def></xdxf>", "שלום English"),
      ("<xdxf><def>אב <kref>word</kref> גד</def></xdxf>", "אב word גד"),
      ("<xdxf><def>A <kref>B</kref> C</def></xdxf>", "A B C"),
    ]) {
      testWidgets("copy keeps kref logical order (${mode.name}): $expected", (
        tester,
      ) async {
        settings.entryDirection = mode;
        addTearDown(() => settings.entryDirection = EntryDirection.auto);
        await pumpEntries(tester, [
          StardictNativeEntry(
            headword: "example",
            fields: [StarDictField("x", text: definition)],
          ),
        ]);
        await tester.pumpAndSettle();
        expect(await copyAll(tester), expected);
      });
    }
  }

  for (final separator in ["\n", "\n\n", "\n\u200B\n"]) {
    testWidgets("copy preserves separator ${separator.codeUnits}", (
      tester,
    ) async {
      final definition = "first${separator}second";
      await pumpEntries(tester, [
        StardictNativeEntry(
          headword: "example",
          fields: [StarDictField("m", text: definition)],
        ),
      ]);
      await tester.pumpAndSettle();
      final first = find.text("first");
      final second = find.text("second");
      expect(tester.getSize(first).height, tester.getSize(second).height);
      expect(
        tester.getTopLeft(second).dy - tester.getTopLeft(first).dy,
        tester.getSize(first).height * "\n".allMatches(separator).length,
      );
      expect(await copyAll(tester), definition);
    });
  }

  testWidgets("renders an XDXF article natively", (tester) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "apple",
        fields: [
          StarDictField(
            "x",
            text:
                "<xdxf><k>apple</k><def><gr>noun</gr> <dtrn>a fruit</dtrn> "
                "<ex><exorig>I eat an apple.</exorig>"
                "<extr>我吃一个苹果。</extr></ex> "
                "see <kref>banana</kref></def></xdxf>",
          ),
        ],
      ),
    ]);

    expect(find.text("apple"), findsOneWidget);
    expect(find.textContaining("a fruit"), findsOneWidget);
    expect(find.textContaining("I eat an apple."), findsOneWidget);
    expect(find.textContaining("我吃一个苹果。"), findsOneWidget);
    final gloss = tester.widget<Text>(lineContaining("banana"));
    final krefSpans = <TextSpan>[];
    void collect(InlineSpan span) {
      if (span is! TextSpan) return;
      if (span.text == "banana") krefSpans.add(span);
      for (final child in span.children ?? const <InlineSpan>[]) {
        collect(child);
      }
    }

    collect(gloss.textSpan!);
    expect(krefSpans, hasLength(1));
    expect(krefSpans.single.recognizer, isA<TapGestureRecognizer>());
  });

  testWidgets("renders an XDXF fragment without a root element", (
    tester,
  ) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "frag",
        fields: [
          StarDictField("x", text: "<k>frag</k><def>fragmented gloss</def>"),
        ],
      ),
    ]);

    expect(find.textContaining("fragmented gloss"), findsOneWidget);
  });

  testWidgets("renders plain and phonetic fields", (tester) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "apple",
        fields: [
          StarDictField("m", text: "plain gloss"),
          StarDictField("t", text: "'æpl"),
        ],
      ),
    ]);

    expect(find.text("plain gloss"), findsOneWidget);
    expect(find.text("['æpl]"), findsOneWidget);
  });

  testWidgets("renders Pango markup", (tester) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "colored",
        fields: [
          StarDictField(
            "g",
            text: '<span foreground="red">colored</span> word',
          ),
        ],
      ),
    ]);

    expect(find.textContaining("colored"), findsOneWidget);
    expect(find.textContaining("word"), findsWidgets);
  });

  testWidgets("renders a resource image through the resolver", (tester) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "pic",
        fields: [
          StarDictField(
            "x",
            text: "<xdxf><k>pic</k><def><rref>pic.png</rref></def></xdxf>",
          ),
        ],
      ),
    ], resourceResolver: (file) async => file == "pic.png" ? _testPng : null);
    await settleImage(tester);

    expect(find.byType(Image), findsOneWidget);
    expect(tester.getSize(find.byType(Image)), const Size(20, 10));
  });

  testWidgets("keeps the picture read across rebuilds", (tester) async {
    var reads = 0;
    Future<Uint8List?> resolver(String file) async {
      reads++;
      return file == "pic.png" ? _testPng : null;
    }

    final entry = StardictNativeEntry(
      headword: "pic",
      fields: [
        StarDictField(
          "x",
          text: "<xdxf><k>pic</k><def><rref>pic.png</rref></def></xdxf>",
        ),
      ],
    );

    await pumpEntries(tester, [entry], resourceResolver: resolver);
    await settleImage(tester);
    expect(reads, 1);

    // A zoom step rebuilds the entry. Reading the file again would send the
    // FutureBuilder back to waiting and blank the picture for a frame.
    await pumpEntries(tester, [entry], resourceResolver: resolver, scale: 1.5);
    await settleImage(tester);

    expect(reads, 1);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets("renders nothing for an unresolvable resource image", (
    tester,
  ) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "pic",
        fields: [
          StarDictField(
            "x",
            text: "<xdxf><k>pic</k><def><rref>gone.png</rref></def></xdxf>",
          ),
        ],
      ),
    ], resourceResolver: (_) async => null);
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsNothing);
  });

  testWidgets("the entry zoom reaches the headword and the image cap", (
    tester,
  ) async {
    Future<void> pump(double scale) async {
      await pumpEntries(
        tester,
        [
          StardictNativeEntry(
            headword: "pic",
            fields: [
              StarDictField(
                "x",
                text: "<xdxf><k>pic</k><def><rref>pic.png</rref></def></xdxf>",
              ),
            ],
          ),
        ],
        resourceResolver: (file) async => file == "pic.png" ? _testPng : null,
        scale: scale,
      );
      await settleImage(tester);
    }

    double headwordSize() => tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .firstWhere((widget) => widget.data == "pic")
        .style!
        .fontSize!;

    BoxConstraints imageConstraints() => tester
        .widget<ConstrainedBox>(
          find
              .ancestor(
                of: find.byType(Image),
                matching: find.byType(ConstrainedBox),
              )
              .first,
        )
        .constraints;

    await pump(1.0);
    final baseSize = headwordSize();

    await pump(2.0);

    expect(headwordSize(), baseSize * 2);
    expect(imageConstraints().maxWidth, 320 * 2);
    expect(imageConstraints().maxHeight, 260 * 2);
    // The picture is laid out twice as large rather than merely allowed to
    // grow: this one is smaller than any cap, so raising the cap alone would
    // leave it at its natural size.
    expect(tester.getSize(find.byType(Image)), const Size(40, 20));
    final provider = tester.widget<Image>(find.byType(Image)).image;
    expect(provider, isA<MemoryImage>());
    expect((provider as MemoryImage).scale, 0.5);
  });

  testWidgets("fills the available width in expansion mode", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // The expansion panel puts its body in a loose-width parent and
          // centres whatever ends up narrower than the panel, so the native
          // entry has to claim the full width itself.
          body: Align(
            alignment: Alignment.topCenter,
            child: StardictEntryListView(
              entries: [
                StardictNativeEntry(
                  headword: "ase",
                  fields: [StarDictField("m", text: "A Short Entry")],
                ),
              ],
              resourceDirectory: "/nonexistent",
              dictId: 1,
              isExpansion: true,
            ),
          ),
        ),
      ),
    );

    expect(tester.getTopLeft(find.text("A Short Entry")).dx, 16);
  });

  testWidgets("a missing loose image degrades without crashing", (
    tester,
  ) async {
    await pumpEntries(tester, [
      StardictNativeEntry(
        headword: "pic",
        fields: [
          StarDictField(
            "x",
            text: "<xdxf><k>pic</k><def><rref>pic.png</rref></def></xdxf>",
          ),
        ],
      ),
    ]);
    await tester.pumpAndSettle();

    // The headword still renders; the missing image collapses to nothing.
    expect(find.text("pic"), findsOneWidget);
  });
}
