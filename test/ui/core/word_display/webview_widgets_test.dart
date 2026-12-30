import "dart:convert";

import "package:ciyue/ui/core/word_display/entry_anchor.dart";
import "package:ciyue/ui/core/word_display/entry_link_script.dart";
import "package:ciyue/ui/core/word_display/webview_widgets.dart";
import "package:ciyue/ui/core/word_display/webview_helpers.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";

void main() {
  testWidgets(
    "an Expansion anchor reveals its position in the outer scroll view",
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final entry = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 400,
              width: 400,
              child: SingleChildScrollView(
                controller: controller,
                child: Column(
                  children: [
                    const SizedBox(height: 120),
                    SizedBox(key: entry, height: 1800),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // The anchor is below the viewport and below the preceding header.
      expect(revealExpansionAnchor(entry.currentContext!, 840), isTrue);
      await tester.pump();
      expect(controller.offset, 960);
      expect(tester.getTopLeft(find.byKey(entry)).dy + 840, 0);
      expect(revealExpansionAnchor(entry.currentContext!, 2000), isFalse);
      expect(controller.offset, 960);
    },
  );

  test("dictionary link normalization runs at document start", () {
    final scripts = dictionaryUserScripts(useBridge: false);
    final linkScript = scripts.singleWhere(
      (script) => script.source == dictionaryEntryLinkScript(useBridge: false),
    );
    expect(linkScript.injectionTime, UserScriptInjectionTime.AT_DOCUMENT_START);
  });

  test(
    "the Windows bridge variant switches the script to the callHandler path",
    () {
      final scripts = dictionaryUserScripts(useBridge: true);
      final linkScript = scripts.singleWhere(
        (script) => script.source == dictionaryEntryLinkScript(useBridge: true),
      );
      expect(linkScript.source, contains("var __CIYUE_BRIDGE__ = true;"));
    },
  );

  test("Dark Reader activates on Windows and Linux dark mode", () {
    for (final isWindows in [true, false]) {
      expect(
        shouldUseDarkReaderForDictionary(
          isWindows: isWindows,
          isLinux: !isWindows,
          isLightTheme: false,
          enabled: true,
          hasCustomBackground: false,
        ),
        isTrue,
      );
    }
    expect(
      shouldUseDarkReaderForDictionary(
        isWindows: true,
        isLinux: false,
        isLightTheme: false,
        enabled: true,
        hasCustomBackground: true,
      ),
      isFalse,
    );
    expect(
      shouldUseDarkReaderForDictionary(
        isWindows: false,
        isLinux: false,
        isLightTheme: false,
        enabled: true,
        hasCustomBackground: false,
      ),
      isFalse,
    );
  });

  test("Dark Reader remains off unless explicitly enabled", () {
    final scripts = dictionaryUserScripts(
      darkReaderSource: "window.DarkReader = {};",
    );

    // Resource normalisation + link normalisation + app theme marker + font
    // fallback + the content zoom + the key bridge + the right click word
    // selection + entry direction + the selection highlight + the inert paging script; Dark
    // Reader stays off.
    expect(scripts, hasLength(10));
    expect(
      scripts.every((script) => !script.source.contains("DarkReader.enable")),
      isTrue,
    );
  });

  test("Dark Reader initialization is injected at document end", () {
    final script = dictionaryUserScripts(
      enableDarkReader: true,
      darkReaderSource: "window.DarkReader = { enable: function() {} };",
    ).lastWhere((script) => script.source.contains("darkReader.enable"));

    expect(script.injectionTime, UserScriptInjectionTime.AT_DOCUMENT_END);
    expect(script.source, contains("darkReader.enable({"));
    expect(script.source, contains("mode: 1"));
  });

  test("dark Windows mode uses a readable default dictionary background", () {
    expect(
      resolveDictionaryBackgroundColor(
        isWindows: true,
        isLightTheme: false,
        customColor: null,
      ),
      Colors.white,
    );
  });

  test("Dark Reader takes over the automatic Windows background", () {
    expect(
      resolveDictionaryBackgroundColor(
        isWindows: true,
        isLightTheme: false,
        customColor: null,
        darkReaderEnabled: true,
      ),
      isNull,
    );
  });

  test("custom dictionary background takes precedence over the fallback", () {
    const customColor = Color(0xFFF5F0E6);

    expect(
      resolveDictionaryBackgroundColor(
        isWindows: true,
        isLightTheme: false,
        customColor: customColor,
      ),
      customColor,
    );
  });

  test("other themes do not get an automatic background", () {
    expect(
      resolveDictionaryBackgroundColor(
        isWindows: true,
        isLightTheme: true,
        customColor: null,
      ),
      isNull,
    );
    expect(
      resolveDictionaryBackgroundColor(
        isWindows: false,
        isLightTheme: false,
        customColor: null,
      ),
      isNull,
    );
  });

  test("custom dictionary styles are injected at document end", () {
    final script =
        dictionaryUserScripts(
          customCss: "body { color: red; }",
          background: const Color(0xFFF5F0E6),
        ).lastWhere(
          (script) => script.source.contains("ciyue-custom-dictionary-css"),
        );

    expect(script.injectionTime, UserScriptInjectionTime.AT_DOCUMENT_END);
    expect(script.source, contains("#f5f0e6"));
    expect(script.source, contains("body { color: red; }"));
  });

  test("Linux WebView defers HTML loading until its controller is ready", () {
    const content = "<html><body>word</body></html>";
    const url = "http://127.0.0.1:42433/";

    final load = desktopWebViewLoad(content, url);

    expect(load.initialData, isNull);
    expect(load.deferredData.data, content);
    expect(load.deferredData.baseUrl.toString(), url);
  });

  test("Windows content reload POSTs the same body as the initial load", () {
    const content = "<html><body>café &amp; naïve</body></html>";
    const url = "http://127.0.0.1:42433/";

    final request = windowsContentPostRequest(content, url);

    expect(request.url.toString(), url);
    expect(request.method, "POST");
    expect(request.body, windowsContentPostBody(content));
    final decoded = json.decode(utf8.decode(request.body!)) as Map;
    expect(decoded, {"content": content});
  });

  test("regular WebView navigation is allowed", () {
    expect(
      navigationPolicyForUrl(WebUri("http://127.0.0.1:42433/")),
      NavigationActionPolicy.ALLOW,
    );
    for (final handled in [
      "entry://word",
      "gdlookup://localhost/word",
      "bword://word",
      "sound://word.mp3",
    ]) {
      expect(
        navigationPolicyForUrl(WebUri(handled)),
        NavigationActionPolicy.CANCEL,
        reason: handled,
      );
    }
  });

  test("a bword anchor is rewritten into the query item", () {
    final html = normalizeDictionaryUrls(
      '<a href="bword://tag#sumeru">jump</a>',
    );

    final href = RegExp(r'href="([^"]+)"').firstMatch(html)!.group(1)!;
    final uri = WebUri(href);
    expect(uri.scheme, "gdlookup");
    expect(Uri.decodeComponent(uri.path.substring(1)), "tag");
    expect(uri.queryParameters["gdanchor"], "sumeru");
    // A `#` would be read as a same-document position and never reach the
    // navigation handler.
    expect(href, isNot(contains("#")));
  });

  test("a sound reference keeps its folder inside one path segment", () {
    // OJAD's recordings sit under `female/` and `male/` inside res.zip, so the
    // file name itself carries a separator. It has to survive as a single path
    // segment: a raw `/` would read as a path boundary, and the host the old
    // shape put it in would have folded the name to lower case before the file
    // was ever looked up.
    final html = normalizeDictionaryUrls(
      '<a href="sound://female/2830_1_1_female.spx"></a>',
    );

    final encoded = RegExp(r'sound://localhost/([^"]+)"')
        .firstMatch(html)!
        .group(1)!;
    expect(encoded, isNot(contains("/")));
    expect(Uri.decodeComponent(encoded), "female/2830_1_1_female.spx");
  });

  test("sound file names keep hashes and decode percent escapes once", () {
    String decodedName(String href) {
      final html = normalizeDictionaryUrls('<a href="$href"></a>');
      final encoded = RegExp(r'sound://localhost/([^"]+)"')
          .firstMatch(html)!
          .group(1)!;
      expect(encoded, isNot(contains("#")));
      return Uri.decodeComponent(encoded);
    }

    expect(decodedName("sound://a#b.mp3"), "a#b.mp3");
    expect(decodedName("sound://a%23b.mp3"), "a#b.mp3");
    expect(decodedName("sound://a##b.mp3"), "a##b.mp3");
    expect(decodedName("sound://a%23%23b.mp3"), "a##b.mp3");
    expect(decodedName("sound://a@b.mp3"), "a@b.mp3");
    expect(decodedName("sound://a:b.mp3"), "a:b.mp3");
    expect(decodedName("sound://a?b.mp3"), "a?b.mp3");
    expect(decodedName("sound://a%20b.mp3"), "a b.mp3");
    expect(decodedName("sound://100%.mp3"), "100%.mp3");
  });

  test("parseSoundLink keeps hashes literal and decodes percent once", () {
    expect(parseSoundLink("a#b.mp3"), "a#b.mp3");
    expect(parseSoundLink("a##b.mp3"), "a##b.mp3");
    expect(parseSoundLink("a%23b.mp3"), "a#b.mp3");
    expect(parseSoundLink("a%2523b.mp3"), "a%23b.mp3");
    expect(parseSoundLink("a%23%23b.mp3"), "a##b.mp3");
    expect(parseSoundLink("中文%23名字%3A测试%40音频.mp3"), "中文#名字:测试@音频.mp3");
    expect(parseSoundLink("中文#名字:测试@音频.mp3"), "中文#名字:测试@音频.mp3");
  });

  test("normalisation is idempotent for already rewritten links", () {
    final once = normalizeDictionaryUrls(
      '<a href="bword://tag#sumeru">x</a>'
      '<a href="sound://female/2830_1_1_female.spx">y</a>',
    );
    // The Web UI and the in-app WebView both normalise; a second pass must
    // not encode the localhost/ prefix into a file name.
    expect(normalizeDictionaryUrls(once), once);
  });

  test("a rewritten sound link is not encoded a second time", () {
    final once = normalizeDictionaryUrls('<a href="sound://a#b.mp3"></a>');
    expect(normalizeDictionaryUrls(once), once);
  });

  group("linked words survive the URL container", () {
    test("the encoded path decodes back to the original word", () {
      expect(
        wordFromEntryUrl(WebUri("gdlookup://localhost/%41%62%65%6E%64")).word,
        "Abend",
      );
      expect(
        wordFromEntryUrl(WebUri("gdlookup://localhost/%41%2E%44%2E")).word,
        "A.D.",
      );
      expect(
        wordFromEntryUrl(WebUri("gdlookup://localhost/%40smk8-000001-0001"))
            .word,
        "@smk8-000001-0001",
      );
      expect(
        wordFromEntryUrl(
          WebUri("gdlookup://localhost/%74%61%67%3A%73%75%6D%65%72%75"),
        ).word,
        "tag:sumeru",
      );
      expect(
        wordFromEntryUrl(WebUri("gdlookup://localhost/a%2Fb")).word,
        "a/b",
      );
    });

    test("invalid UTF-8 escapes do not break dictionary navigation", () {
      final broken = WebUri("gdlookup://localhost/%FF");
      expect(wordFromEntryUrl(broken).word, "%FF");
      final link = WebUri("gdlookup://localhost/word?gdanchor=%FF");
      expect(wordFromEntryUrl(link).word, "word");
    });

    test("ZIM article links round-trip a UTF-8 headword and anchor", () {
      String encode(String value) => utf8
          .encode(value)
          .map(
            (byte) =>
                "%${byte.toRadixString(16).padLeft(2, "0").toUpperCase()}",
          )
          .join();
      final target = wordFromEntryUrl(
        WebUri(
          "gdlookup://localhost/${encode("1千紀")}"
          "?gdanchor=${encode("第一節")}",
        ),
      );
      expect(target.word, "1千紀");
      expect(target.anchor, "第一節");
    });

    test("legacy entry and bword links still resolve", () {
      // Lower case only: a host is folded, which is the reason words moved into
      // the path in the first place.
      expect(wordFromEntryUrl(WebUri("entry://abend")).word, "abend");
      expect(wordFromEntryUrl(WebUri("bword://abend")).word, "abend");
    });

    test("a babylon link carries the same headword and anchor", () {
      // `bword://` is the Babylon spelling of `entry://`, so the `#` rules are
      // the same for both; only the pre-rewriting differs (see
      // normalizeDictionaryUrls).
      final target = wordFromEntryUrl(WebUri("bword://tag#sumeru"));
      expect(target.word, "tag");
      expect(target.anchor, "sumeru");

      final literal = wordFromEntryUrl(WebUri("bword://tag##sumeru"));
      expect(literal.word, "tag#sumeru");
      expect(literal.anchor, isNull);
    });

    test("new-tab queries preserve dots and ignore empty targets", () {
      for (final word in [".", "..", "A+B/سلام"]) {
        final encoded = Uri.encodeComponent(word);
        final url = WebUri("ciyue-open-new-tab://localhost/?word=$encoded");
        expect(wordFromEntryUrl(url).word, word);
      }
      final empty = WebUri("ciyue-open-new-tab://localhost/");
      expect(wordFromEntryUrl(empty).word, isEmpty);
    });

    test("new-tab links keep their word", () {
      final target = WebUri(
        "ciyue-open-new-tab://localhost/Haus%3A%D8%A8%2FAb",
      );
      expect(wordFromEntryUrl(target).word, "Haus:ب/Ab");
      expect(
        wordFromEntryUrl(WebUri("ciyue-open-new-tab://haus")).word,
        "haus",
      );
    });
  });

  group("anchors", () {
    test("a gdanchor query item is read next to the headword", () {
      final target = wordFromEntryUrl(
        WebUri("gdlookup://localhost/%74%61%67?gdanchor=%73%75%6D%65%72%75"),
      );
      expect(target.word, "tag");
      expect(target.anchor, "sumeru");
    });

    test("a legacy entry link splits at a single hash", () {
      final target = wordFromEntryUrl(WebUri("entry://tag#sumeru"));
      expect(target.word, "tag");
      expect(target.anchor, "sumeru");
    });

    test("a doubled hash stays a literal hash in the headword", () {
      final target = wordFromEntryUrl(WebUri("entry://tag##sumeru"));
      expect(target.word, "tag#sumeru");
      expect(target.anchor, isNull);
    });

    test("a link without an anchor carries none", () {
      expect(
        wordFromEntryUrl(WebUri("gdlookup://localhost/tag")).anchor,
        isNull,
      );
    });
  });

  group("entryLinkHref", () {
    test("puts the word in the path and the anchor in the query", () {
      final href = entryLinkHref(
        const EntryLinkTarget(word: "tag", anchor: "sumeru"),
      );
      final uri = WebUri(href);
      expect(uri.scheme, "gdlookup");
      expect(Uri.decodeComponent(uri.path.substring(1)), "tag");
      expect(uri.queryParameters["gdanchor"], "sumeru");
    });

    test("keeps a literal hash escaped in the headword", () {
      final href = entryLinkHref(const EntryLinkTarget(word: "tag#sumeru"));
      expect(href, isNot(contains("#")));
      expect(Uri.decodeComponent(WebUri(href).path.substring(1)), "tag#sumeru");
    });

    test("returns nothing when there is no word", () {
      expect(entryLinkHref(const EntryLinkTarget(word: "", anchor: "foo")), "");
    });

    test(
      "carries dot-only headwords in the query so they survive URL parsing",
      () {
        for (final word in [".", ".."]) {
          final href = entryLinkHref(
            EntryLinkTarget(word: word, anchor: "sumeru"),
          );
          expect(href, startsWith("gdlookup://localhost/?word="));
          expect(
            wordFromEntryUrl(WebUri(href)),
            EntryLinkTarget(word: word, anchor: "sumeru"),
          );
        }
      },
    );
  });
}
