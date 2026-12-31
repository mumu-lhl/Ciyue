import "dart:async";

import "package:ciyue/ui/core/word_display/entry_translation.dart";

import "dart:collection";
import "dart:convert";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/services/audio.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/e_ink.dart";
import "package:ciyue/ui/core/word_display/content_scale_script.dart";
import "package:ciyue/ui/core/word_display/desktop_context_menu_actions.dart";
import "package:ciyue/ui/core/word_display/desktop_context_menu_script.dart";
import "package:ciyue/ui/core/word_display/dictionary_selection_gesture_recognizer.dart";
import "package:ciyue/ui/core/word_display/entry_anchor.dart";
import "package:ciyue/ui/core/word_display/entry_direction_script.dart";
import "package:ciyue/ui/core/word_display/entry_link_script.dart";
import "package:ciyue/ui/core/word_display/entry_pager.dart";
import "package:ciyue/ui/core/word_display/font_fallback_script.dart";
import "package:ciyue/ui/core/word_display/gesture_actions.dart";
import "package:ciyue/ui/core/word_display/gesture_script.dart";
import "package:ciyue/ui/core/word_display/key_bridge_script.dart";
import "package:ciyue/ui/core/word_display/paging_script.dart";
import "package:ciyue/ui/core/word_display/resource_url_script.dart";
import "package:ciyue/ui/core/word_display/selection_style_script.dart";
import "package:ciyue/ui/core/word_display/text_selection_script.dart";
import "package:ciyue/ui/core/word_display/webview_helpers.dart";
import "package:ciyue/ui/core/word_display/windows_rocker_edge.dart";
import "package:ciyue/ui/pages/main/home/shortcuts.dart";
import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:html_unescape/html_unescape_small.dart";

typedef DesktopWebViewLoad = ({
  InAppWebViewInitialData deferredData,
  InAppWebViewInitialData? initialData,
});

DesktopWebViewLoad desktopWebViewLoad(String content, String baseUrl) {
  return (
    deferredData: InAppWebViewInitialData(
      data: normalizeDictionaryUrls(content),
      baseUrl: WebUri(baseUrl),
    ),
    initialData: null,
  );
}

/// The POST body the Windows WebView uses to load dictionary content: the
/// whole HTML JSON-encoded under the `content` key, as served by the
/// dictionary's loopback server.
Uint8List windowsContentPostBody(String content) {
  return Uint8List.fromList(utf8.encode(json.encode({"content": content})));
}

/// Builds the POST request the Windows WebView uses to load dictionary
/// content. Windows cannot reload through [InAppWebViewController.loadData]:
/// the WebView2 backend implements it as `NavigateToString`, which has no
/// base URL, so relative `res/` resource links would not resolve. The
/// initial load therefore POSTs the content to the dictionary's loopback
/// server, and content updates must use the same request.
URLRequest windowsContentPostRequest(String content, String baseUrl) {
  return URLRequest(
    url: WebUri(baseUrl),
    method: "POST",
    body: windowsContentPostBody(content),
  );
}

/// Enable Dark Reader only on supported platforms in dark mode, and only when
/// the user has not chosen a custom dictionary background.
bool shouldUseDarkReaderForDictionary({
  required bool isWindows,
  required bool isLinux,
  required bool isLightTheme,
  required bool enabled,
  required bool hasCustomBackground,
}) {
  return (isWindows || isLinux) &&
      !isLightTheme &&
      enabled &&
      !hasCustomBackground;
}

Color? resolveDictionaryBackgroundColor({
  required bool isWindows,
  required bool isLightTheme,
  required Color? customColor,
  bool darkReaderEnabled = false,
}) {
  if (customColor != null) return customColor;
  return isWindows && !isLightTheme && !darkReaderEnabled ? Colors.white : null;
}

/// Cache for the DarkReader wrapper script. The 346KB `darkReaderSource` is
/// loaded once and reused as the same String instance, so an identity check
/// avoids re-interpolating it on every WebView build.
String? _cachedDarkReaderSource;
String? _cachedDarkReaderScript;

/// Applies the app theme to a dictionary page.
///
/// MediaWiki skins (Wikipedia and its sister projects, the bulk of ZIM
/// content) ship a complete dark theme behind `skin-theme-clientpref-*`.
/// `-os` follows the operating system, not the app, so it is removed in both
/// directions; light is the skin's default with no theme class at all.
///
/// This only runs when a WebView is created. The view is keyed on the theme,
/// so flipping it rebuilds the view and runs this script again rather than
/// trying to patch a live document.
String dictionaryThemeScript({required bool isDarkTheme}) =>
    """
(function() {
  var dark = ${isDarkTheme ? "true" : "false"};

  function apply() {
    var root = document.documentElement;
    if (!root) return false;
    var unwanted = dark
      ? ["skin-theme-clientpref-day", "skin-theme-clientpref-os"]
      : ["skin-theme-clientpref-night", "skin-theme-clientpref-os"];
    for (var i = 0; i < unwanted.length; i++) {
      root.classList.remove(unwanted[i]);
    }
    if (dark) root.classList.add("skin-theme-clientpref-night");
    // The app's own hook for custom CSS.
    root.classList.toggle("ciyue-dark", dark);
    return true;
  }

  if (!apply()) {
    // <html> does not exist yet.
    var observer = new MutationObserver(function() {
      if (apply()) observer.disconnect();
    });
    observer.observe(document, { childList: true, subtree: true });
  }
  // The parser may write the class onto <html> after this script runs, and
  // the skin's own scripts may set it again when the document is ready.
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", apply, { once: true });
  }
  window.addEventListener("load", apply, { once: true });
})();
""";

String _darkReaderScript(String darkReaderSource) {
  if (!identical(_cachedDarkReaderSource, darkReaderSource)) {
    _cachedDarkReaderSource = darkReaderSource;
    _cachedDarkReaderScript =
        """
$darkReaderSource
(function() {
  const darkReader = window.DarkReader;
  if (darkReader && !darkReader.isEnabled()) {
    darkReader.enable({
      mode: 1,
      brightness: 100,
      contrast: 100,
      sepia: 0,
      darkSchemeBackgroundColor: "#181a1b",
      darkSchemeTextColor: "#e8e6e3",
      styleSystemControls: true
    });
  }
})();
""";
  }
  return _cachedDarkReaderScript!;
}

UnmodifiableListView<UserScript> dictionaryUserScripts({
  String customCss = "",
  Color? background,
  bool enableDarkReader = false,
  String darkReaderSource = "",
  bool isDarkTheme = false,
  double contentScale = 1.0,
  bool? useBridge,
  String entryDirection = "auto",
  bool tapToLookup = false,
  bool routeLocalAnchors = false,
  bool isDesktop = false,
  bool desktopContextMenu = false,
}) {
  // Tells the page which theme the app is in and, for MediaWiki skins, hands
  // them their matching theme class. `html.ciyue-dark` stays the hook custom
  // CSS can key off.
  final themeScript = dictionaryThemeScript(isDarkTheme: isDarkTheme);
  final encodedCss = jsonEncode(customCss);
  final color = background;
  final backgroundColor = color == null
      ? "null"
      : jsonEncode(
          "#${(color.toARGB32() & 0x00FFFFFF).toRadixString(16).padLeft(6, "0")}",
        );
  final darkReaderScript = enableDarkReader && darkReaderSource.isNotEmpty
      ? _darkReaderScript(darkReaderSource)
      : null;
  final customCssScript =
      """
(function() {
  const css = $encodedCss;
  const backgroundColor = $backgroundColor;
  if (!css && !backgroundColor) return;
  const applyCss = function() {
    const root = document.head || document.documentElement;
    if (!root) return false;
    let style = document.getElementById('ciyue-custom-dictionary-css');
    if (!style) {
      style = document.createElement('style');
      style.id = 'ciyue-custom-dictionary-css';
      root.appendChild(style);
    }
    style.textContent = (backgroundColor
      ? 'html, body { background-color: ' + backgroundColor + ' !important; }'
      : '') + css;
    return true;
  };
  if (!applyCss()) {
    const observer = new MutationObserver(function() {
      if (applyCss()) observer.disconnect();
    });
    observer.observe(document, { childList: true, subtree: true });
  }
})();
""";

  return UnmodifiableListView([
    UserScript(
      source: dictionaryEntryLinkScript(
        useBridge: useBridge ?? Platform.isWindows,
        tapToLookup: tapToLookup,
        routeLocalAnchors: routeLocalAnchors,
      ),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    UserScript(
      source: resourceUrlScript,
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    UserScript(
      source: themeScript,
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    UserScript(
      source: entryDirectionScript(entryDirection),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
    ),
    UserScript(
      source: fontFallbackScript(),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    UserScript(
      source: contentScaleScript(contentScale),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    UserScript(
      source: keyBridgeScript(),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    // Mouse gestures are also useful on Android with a mouse (or in Waydroid,
    // which maps the desktop pointer to an Android mouse input). The script
    // already excludes a touch long-press by checking the button, so a plain
    // tap-and-hold never reaches a rocker.
    if (isDesktop || Platform.isAndroid)
      UserScript(
        source: gestureScript(bitmaskFallback: Platform.isLinux),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
    // macOS keeps its engine menu (and its system dictionary services), so
    // only Windows and Linux swap the word script for the app's own menu.
    UserScript(
      source: desktopContextMenu
          ? desktopContextMenuScript()
          : contextWordScript(),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    if (desktopContextMenu)
      UserScript(
        source: textSelectionScript(),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
    UserScript(
      source: selectionStyleScript(),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
    if (darkReaderScript != null)
      UserScript(
        source: darkReaderScript,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
      ),
    if (customCss.isNotEmpty || color != null)
      UserScript(
        source: customCssScript,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
      ),
    // Inert until the e-ink mode calls `ciyueSetPaging(true)`, but present
    // from the start: the mode can be switched on while the entry is already
    // open, and rebuilding the WebView to add a script would blank it.
    UserScript(
      source: pagingScript(),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
  ]);
}

/// Scrolls the loaded page to [anchor].
///
/// The anchor target only exists once the document is in the DOM, and images
/// or fonts that arrive afterwards can move it, so a miss earns one retry.
/// Beyond that the miss is reported back: polling a page that has no such
/// element would only burn frames.
///
/// Returns whether the element was found (and scrolled).
Future<bool> _scrollToAnchor(
  InAppWebViewController controller,
  String anchor, {
  Future<bool> Function(double)? revealOffset,
  int attempt = 0,
}) async {
  var found = false;
  try {
    final result = await controller.evaluateJavascript(
      source: revealOffset == null
          ? scrollToAnchorScript(anchor)
          : entryAnchorOffsetScript(anchor),
    );
    found = revealOffset == null
        ? result == true
        : result is num && await revealOffset(result.toDouble());
  } catch (e) {
    talker.warning("Failed to scroll to anchor $anchor: $e");
  }
  if (found || attempt >= 1) return found;
  await Future<void>.delayed(const Duration(milliseconds: 150));
  return _scrollToAnchor(
    controller,
    anchor,
    revealOffset: revealOffset,
    attempt: attempt + 1,
  );
}

/// Applies [anchor] to the entry rendered by [dictId] and consumes the pending
/// request, so a rebuild does not scroll the entry a second time.
///
/// The request is only consumed when the anchor was actually found. A group can
/// answer one headword from several dictionaries, and the sibling entries are
/// built at the same time; dropping the request on a miss would let a
/// dictionary that has the headword but not the anchor take it away from the
/// entry that does have it.
Future<void> _applyPendingAnchor(
  InAppWebViewController controller,
  WidgetRef ref,
  int dictId,
  String word,
  String? anchor, {
  Future<bool> Function(double)? revealOffset,
}) async {
  if (anchor == null || anchor.isEmpty) return;
  final found = await _scrollToAnchor(
    controller,
    anchor,
    revealOffset: revealOffset,
  );
  if (!found) return;
  try {
    final pending = ref.read(pendingAnchorProvider);
    if (pending?.word == word &&
        pending?.dictId == dictId &&
        pending?.anchor == anchor) {
      ref.read(pendingAnchorProvider.notifier).clear();
    }
  } catch (_) {
    // The widget was disposed while the scroll was in flight; dropping the
    // request is harmless, a later entry can ask for its own anchor.
  }
}

/// Registers the handler the key bridge script calls into.
///
/// * `Enter` looks up the text the user selected in the entry. The word is
///   opened the same way a link inside the entry is, so it keeps the
///   dictionary it was read from.
/// * `Zoom` is a zoom key the engine would have turned into a page zoom of
///   its own; the app zooms the entry instead.
/// * `Shortcut` is any other key the home page binds; it is replayed through
///   the same table the Flutter focus tree uses.
/// * `Gesture` is a desktop mouse gesture; its action is looked up in the
///   appearance settings and resolves against the current layout.
/// * `ContextWord` is the word a right click selected, so the menu can use it
///   even when the native menu has already cleared the selection.
/// * `DesktopContextMenu` is a Windows/Linux right click: its position and
///   selected word open the app's own menu.
void _registerKeyBridgeHandler(
  InAppWebViewController controller, {
  required BuildContext context,
  required int? dictId,
  required WidgetRef ref,
  required void Function(String key) onZoomKey,
  void Function(String word)? onContextWord,
  void Function(String payload)? onDesktopContextMenu,
}) {
  controller.addJavaScriptHandler(
    handlerName: "ciyueKey",
    callback: (args) {
      final name = args.isNotEmpty ? args[0].toString() : "";
      final payload = args.length > 1 ? args[1].toString() : "";
      if (name == "Enter" || name == "EnterNewTab") {
        handleOpenWordNavigation(
          context,
          payload,
          newTab: name == "EnterNewTab",
          dictId: dictId,
        );
      } else if (name == "Zoom") {
        onZoomKey(payload);
      } else if (name == "Shortcut") {
        _dispatchShortcut(ref, context, payload);
      } else if (name == "Gesture") {
        handleGesture(ref, payload);
      } else if (name == "ContextWord") {
        onContextWord?.call(payload);
      } else if (name == "DesktopContextMenu") {
        onDesktopContextMenu?.call(payload);
      }
      return null;
    },
  );
}

/// Replays a shortcut the WebView swallowed through the home page's table.
///
/// `forBridge` keeps Esc in this table alone: a physical key is already
/// handled by [SearchEscapeCloser], and a second binding in the focus tree
/// would close the search view the first handler just opened.
void _dispatchShortcut(WidgetRef ref, BuildContext context, String payload) {
  final activator = bridgeShortcutActivator(payload);
  if (activator == null) return;
  // The reading tab registers its own table while it is on screen. Its arrows
  // and Ctrl+G must not reach the home page's table, where the same keys mean
  // something else (or nothing at all).
  final reading = readingShortcutBindings;
  if (reading != null) {
    final action = shortcutActionFor(reading, activator);
    if (action != null) {
      action();
      return;
    }
  }
  shortcutDispatcher.dispatch(
    homeShortcutBindings(ref, context, forBridge: true),
    activator,
  );
}

/// Pushes the entry zoom into a page that is already open.
///
/// The scale script only runs when a document starts, so a change made while
/// an entry is on screen has to be applied to that page directly.
void _applyContentScale(InAppWebViewController? controller, double scale) {
  if (controller == null) return;
  unawaited(
    controller.evaluateJavascript(
      source:
          "window.ciyueSetZoom && window.ciyueSetZoom(${scale.toStringAsFixed(3)})",
    ),
  );
}

/// Applies the theme once the document has finished loading.
///
/// The user script runs at document start, but the skin's own scripts load
/// afterwards and write their `-os` class back onto `<html>`. Re-applying on
/// load stop is the cheap equivalent of reloading the entry, without the
/// scroll jump.
void _applyDictionaryTheme(
  InAppWebViewController? controller, {
  required bool isDarkTheme,
}) {
  if (controller == null) return;
  unawaited(
    controller.evaluateJavascript(
      source: dictionaryThemeScript(isDarkTheme: isDarkTheme),
    ),
  );
}

/// Registers the pager of an entry WebView and the handler its script reports
/// the boundary state through.
///
/// The expansion layout is skipped by the caller: there the WebView is as tall
/// as its content and the page is scrolled by the outer Flutter container.
void _registerEntryPager({
  required Object owner,
  required BuildContext context,
  required int Function() dictId,
  required WebViewEntryPager pager,
  required InAppWebViewController controller,
}) {
  registerEntryPager(
    owner,
    dictId: dictId,
    isCurrent: () => ModalRoute.of(context)?.isCurrent ?? false,
    pager: pager,
  );
  _attachEntryPagerHandler(controller, pager);
}

/// Wires a (possibly new) controller to [pager] and pushes the current mode.
///
/// The controller is replaced whenever the platform view is rebuilt, while
/// the pager stays: the handler has to be re-added on every controller.
void _attachEntryPagerHandler(
  InAppWebViewController controller,
  WebViewEntryPager pager,
) {
  controller.addJavaScriptHandler(
    handlerName: "ciyuePageState",
    callback: (args) {
      if (args.isNotEmpty && args[0] is String) {
        pager.updateFromPayload(args[0] as String);
      }
      return null;
    },
  );
  unawaited(pager.syncPagingSetting());
}

/// Sizes an expansion panel's WebView to its content.
///
/// `body.scrollHeight` alone is short by the body's margins, and the viewport
/// then clips the last line. Measure the border box plus those margins and
/// round up; also re-measure once the viewport has settled, because a floating
/// window can still be laying out when the page commits and a wider card
/// reflows the text into fewer (or more) lines.
const _webViewHeightScript = r"""
(function() {
  if (!document.body) return;
  var body = document.body;
  var lastHeight = -1;
  function measure() {
    var style = getComputedStyle(body);
    var margins = (parseFloat(style.marginTop) || 0) +
        (parseFloat(style.marginBottom) || 0);
    var box = body.getBoundingClientRect().height;
    return Math.ceil(Math.max(body.scrollHeight, box) + margins);
  }
  function reportHeight() {
    var currentHeight = measure();
    if (currentHeight !== lastHeight) {
      lastHeight = currentHeight;
      window.flutter_inappwebview.callHandler('WebViewHeight', currentHeight);
    }
  }
  new MutationObserver(reportHeight).observe(body, {
    childList: true, subtree: true, attributes: true, characterData: true
  });
  if (window.ResizeObserver) {
    new ResizeObserver(reportHeight).observe(body);
  }
  window.addEventListener('resize', reportHeight);
  if (document.fonts && document.fonts.ready) {
    document.fonts.ready.then(reportHeight);
  }
  requestAnimationFrame(function() {
    requestAnimationFrame(reportHeight);
  });
  setTimeout(reportHeight, 300);
  reportHeight();
})();
""";

class WebviewAndroid extends ConsumerStatefulWidget {
  final String word;
  final String content;
  final int dictId;
  final bool isExpansion;

  /// Entry anchor to scroll to once the page has loaded, if any.
  final String? anchor;

  /// Notified when the platform controller becomes available or is disposed.
  /// Used by callers (such as dictionary-description pages) that host their own
  /// translation control rather than the entry floating/overflow actions.
  final ValueChanged<InAppWebViewController?>? onControllerChanged;

  const WebviewAndroid({
    super.key,
    this.word = "",
    required this.content,
    required this.dictId,
    required this.isExpansion,
    this.anchor,
    this.onControllerChanged,
  });

  @override
  ConsumerState<WebviewAndroid> createState() => _WebviewAndroidState();
}

class _WebviewAndroidState extends ConsumerState<WebviewAndroid> {
  InAppWebViewController? _webViewController;
  String _selectedText = "";
  String _contextWord = "";

  /// The pager of this entry, when it is the tab layout's scrolling WebView.
  WebViewEntryPager? _entryPager;

  void _notifyControllerChanged(InAppWebViewController? controller) {
    final callback = widget.onControllerChanged;
    if (callback == null) return;
    // Report after the frame: the controller is created/disposed while the
    // surrounding tree may still be building or unmounting.
    WidgetsBinding.instance.addPostFrameCallback((_) => callback(controller));
  }

  @override
  void dispose() {
    _notifyControllerChanged(null);
    unregisterEntryPager(this);
    unregisterEntryTranslationTarget(this);
    _entryPager?.dispose();
    entryFocusTargets.remove(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(WebviewAndroid oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When the word/content changes, reload the WebView with new data.
    // Without this, the WebView keeps showing the previous word's content
    // (initialData is only used at creation time).
    if (widget.content != oldWidget.content && _webViewController != null) {
      _normalizedContentSource = null;
      _normalizedContentCache = null;
      _cachedInitialData = null;
      unawaited(
        _webViewController!.loadData(
          // A reload has to be normalised like the initial load. Without this,
          // `sound://` and `bword://` links lose their rewriting every time the
          // word changes, and an entry shown on the second lookup stops playing
          // its audio while the same entry played fine right after startup.
          data: _normalizedContent(),
          mimeType: "text/html",
          encoding: "utf-8",
          baseUrl: WebUri("http://ciyue.internal/"),
        ),
      );
      return;
    }

    // The same entry can be asked to scroll again, because a second anchor
    // link was tapped without the content changing; there is no reload whose
    // completion could carry the anchor.
    if (widget.anchor != oldWidget.anchor && widget.anchor != null) {
      final controller = _webViewController;
      if (controller != null) {
        unawaited(_applyAnchor(controller));
      }
    }
  }

  Future<bool> Function(double) _expansionAnchorScroller(
    InAppWebViewController controller,
  ) {
    final target = widget;
    return (offset) async {
      // The WebView reports its document height before Flutter lays out the
      // expanded panel. Wait for that frame before reading the scroll bounds.
      await WidgetsBinding.instance.endOfFrame;
      // Callbacks can wrap the same Android controller in different objects.
      return mounted &&
          _webViewController?.platform == controller.platform &&
          widget.dictId == target.dictId &&
          widget.word == target.word &&
          widget.content == target.content &&
          widget.anchor == target.anchor &&
          revealExpansionAnchor(context, offset);
    };
  }

  Future<void> _applyAnchor(InAppWebViewController controller) =>
      _applyPendingAnchor(
        controller,
        ref,
        widget.dictId,
        widget.word,
        widget.anchor,
        revealOffset: widget.isExpansion
            ? _expansionAnchorScroller(controller)
            : null,
      );

  Future<bool> _scrollLocalExpansionAnchor(
    InAppWebViewController controller,
    String anchor,
  ) => _scrollToAnchor(
    controller,
    anchor,
    revealOffset: _expansionAnchorScroller(controller),
  );

  // Memoized build objects (3.8): avoid recreating on every build.
  InAppWebViewSettings? _cachedSettings;
  bool? _cachedIsLightTheme;
  int? _cachedSettingsDictId;
  ContextMenu? _cachedContextMenu;
  String? _cachedMenuLocaleKey;
  String? _normalizedContentSource;
  String? _normalizedContentCache;
  InAppWebViewInitialData? _cachedInitialData;
  UnmodifiableListView<UserScript>? _cachedUserScripts;
  int? _cachedUserScriptsKey;

  String _normalizedContent() {
    if (!identical(_normalizedContentSource, widget.content) ||
        _normalizedContentCache == null) {
      _normalizedContentSource = widget.content;
      _normalizedContentCache = normalizeDictionaryUrls(widget.content);
      _cachedInitialData = InAppWebViewInitialData(
        data: _normalizedContentCache!,
        baseUrl: WebUri("http://ciyue.internal/"),
      );
    }
    return _normalizedContentCache!;
  }

  InAppWebViewInitialData _initialData() {
    _normalizedContent();
    return _cachedInitialData!;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    // The scale script runs when a document starts, so a change made while an
    // entry is on screen has to be pushed into the page that is already open.
    ref.listen<double>(settingsProvider.select((s) => s.contentScale), (
      previous,
      next,
    ) {
      if (previous == next) return;
      _applyContentScale(_webViewController, next);
    });
    // Switching screen paging changes whether the page reports its scroll
    // bounds; tell the open page without rebuilding it.
    ref.listen(settingsProvider.select((s) => s.screenPaging), (
      previous,
      next,
    ) {
      if (previous == next) return;
      final pager = _entryPager;
      if (pager != null) unawaited(pager.syncPagingSetting());
    });
    final dictManager = ref.watch(dictManagerProvider);
    final height =
        ref.watch(
          webviewHeightsProvider.select(
            (m) => m["${widget.word}:${widget.dictId}"],
          ),
        ) ??
        0;

    final isLightTheme =
        settings.themeMode == ThemeMode.light ||
        settings.themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.light;
    // Rebuild settings only when dependencies change.
    var webviewSettings = _cachedSettings;
    if (webviewSettings == null ||
        _cachedIsLightTheme != isLightTheme ||
        _cachedSettingsDictId != widget.dictId) {
      webviewSettings = InAppWebViewSettings(
        useWideViewPort: false,
        algorithmicDarkeningAllowed: !isLightTheme,
        resourceCustomSchemes: ["entry", "gdlookup", "sound", "bword"],
        transparentBackground: true,
        useHybridComposition: true,
        webViewAssetLoader: WebViewAssetLoader(
          domain: "ciyue.internal",
          httpAllowed: true,
          pathHandlers: [
            LocalResourcesPathHandler(path: "/", dictId: widget.dictId),
          ],
        ),
      );
      _cachedSettings = webviewSettings;
      _cachedIsLightTheme = isLightTheme;
      _cachedSettingsDictId = widget.dictId;
    }

    final locale = AppLocalizations.of(context)!;
    final localeKey = "${locale.copy}|${locale.lookup}|${locale.readLoudly}";

    // Rebuild context menu only when locale strings change.
    var contextMenu = _cachedContextMenu;
    if (contextMenu == null || _cachedMenuLocaleKey != localeKey) {
      contextMenu = ContextMenu(
        settings: ContextMenuSettings(hideDefaultSystemContextMenuItems: true),
        menuItems: [
          ContextMenuItem(
            id: 1,
            title: locale.copy,
            action: () async {
              await _webViewController!.clearFocus();
              unawaited(Clipboard.setData(ClipboardData(text: _selectedText)));
            },
          ),
          ContextMenuItem(
            id: 2,
            title: locale.lookup,
            action: () async {
              // A right click does not raise the long-press selection, and
              // the menu can be clicked before onCreateContextMenu has read
              // it; the word the bridge captured is the reliable one.
              final word = _contextWord.isNotEmpty
                  ? _contextWord.trim()
                  : _selectedText.trim();
              if (word.isEmpty || !context.mounted) return;
              // The same path Enter uses: in the split view it updates the
              // entry pane instead of pushing a full-screen word page.
              handleOpenWordNavigation(
                context,
                word,
                newTab: false,
                dictId: widget.dictId,
              );
            },
          ),
          ContextMenuItem(
            id: 3,
            title: locale.readLoudly,
            action: () async {
              await _webViewController!.clearFocus();
              if (context.mounted) {
                await playSoundOfWord(
                  _selectedText,
                  ref.read(audioModelProvider).mddAudioList,
                );
              }
            },
          ),
          ContextMenuItem(
            id: 4,
            title: locale.translate,
            action: () {
              final text = _selectedText.trim();
              if (text.isNotEmpty) openTranslateWithText?.call(text);
            },
          ),
        ],
        onCreateContextMenu: (hitTestResult) async {
          final selected = await _webViewController?.getSelectedText() ?? "";
          // A non-empty selection means a long-press selection menu: prefer it
          // over a stale _contextWord left by an earlier right click, and clear
          // that fallback so Lookup also uses the current selection. A right
          // click normally has no selection and relies on onContextWord.
          if (selected.isNotEmpty) {
            _contextWord = "";
            _selectedText = selected;
          } else {
            _selectedText = _contextWord;
          }
        },
      );
      _cachedContextMenu = contextMenu;
      _cachedMenuLocaleKey = localeKey;
    }

    final userScriptsKey = Object.hash(
      settings.dictionaryCustomCss,
      settings.dictionaryBackgroundColor,
      settings.contentScale,
      settings.entryDirection,
      settings.tapToLookup,
      !isLightTheme,
      widget.isExpansion,
    );
    if (_cachedUserScripts == null || _cachedUserScriptsKey != userScriptsKey) {
      _cachedUserScripts = dictionaryUserScripts(
        customCss: settings.dictionaryCustomCss,
        background: settings.dictionaryBackgroundColor,
        isDarkTheme: !isLightTheme,
        contentScale: settings.contentScale,
        entryDirection: settings.entryDirection.name,
        tapToLookup: settings.tapToLookup,
        routeLocalAnchors: widget.isExpansion,
      );
      _cachedUserScriptsKey = userScriptsKey;
    }

    final webview = InAppWebView(
      // The theme only reaches a page through its user scripts, which run on
      // creation. Keying on it rebuilds the view so the new theme is applied
      // instead of leaving the old document in the previous colour scheme.
      key: ValueKey(
        "android-theme-${!isLightTheme}-tap-${settings.tapToLookup}-${settings.entryDirection.name}",
      ),
      initialUserScripts: _cachedUserScripts,
      initialData: _initialData(),
      initialSettings: webviewSettings,
      contextMenu: contextMenu,
      gestureRecognizers: {
        if (!widget.isExpansion)
          Factory<VerticalDragGestureRecognizer>(
            () => VerticalDragGestureRecognizer(),
          ),
        Factory<LongPressGestureRecognizer>(
          () =>
              LongPressGestureRecognizer(duration: Duration(milliseconds: 200)),
        ),
      },
      onLoadResourceWithCustomScheme: onLoadResourceWithCustomSchemeWarpper(
        widget.dictId,
      ),
      shouldOverrideUrlLoading: shouldOverrideUrlLoadingWarpper(
        widget.dictId,
        context,
        onLocalAnchor: widget.isExpansion ? _scrollLocalExpansionAnchor : null,
      ),
      onLoadStop: (controller, url) async {
        _applyDictionaryTheme(controller, isDarkTheme: !isLightTheme);
        final pager = _entryPager;
        if (pager != null) unawaited(pager.syncPagingSetting());
        if (!widget.isExpansion) await _applyAnchor(controller);
        // A word change reuses this WebView via loadData, so the active
        // controller may be unchanged: re-probe the DOM for inserted
        // translations. Compare .platform because callbacks can wrap the same
        // Android controller in different Dart objects.
        if (activeEntryTranslationController.value?.platform ==
            controller.platform) {
          unawaited(refreshEntryPageTranslated());
        }
      },
      onWebViewCreated: (controller) async {
        _webViewController = controller;
        _notifyControllerChanged(controller);

        controller.addJavaScriptHandler(
          handlerName: "openInNewTab",
          callback: (args) {
            if (args.isNotEmpty && args[0] is String) {
              handleOpenWordNavigation(
                context,
                args[0] as String,
                newTab: true,
                dictId: widget.dictId,
              );
            }
          },
        );

        if (widget.isExpansion) {
          controller.addJavaScriptHandler(
            handlerName: "WebViewHeight",
            callback: (args) {
              final double newHeight = args[0].toDouble();
              ref
                  .read(webviewHeightsProvider.notifier)
                  .setHeight(widget.word, widget.dictId, newHeight);
              // onLoadStop can run before Expansion has measured the page.
              // Use the height report so the outer viewport can reach the anchor.
              if (widget.anchor != null) unawaited(_applyAnchor(controller));
            },
          );
        }

        _registerKeyBridgeHandler(
          controller,
          context: context,
          dictId: widget.dictId,
          onZoomKey: (key) => applyZoomKey(ref.read(settingsProvider), key),
          onContextWord: (word) => _contextWord = word,
          ref: ref,
        );
        entryFocusTargets[this] = (
          dictId: () => widget.dictId,
          isCurrent: () => ModalRoute.of(context)?.isCurrent ?? false,
          focus: () => unawaited(controller.requestFocus()),
        );
        registerEntryTranslationTarget(
          this,
          dictId: () => widget.dictId,
          isCurrent: () => isEntryRouteActive(context),
          controller: () => _webViewController,
        );
        if (!widget.isExpansion) {
          final pager = WebViewEntryPager(() => _webViewController);
          _entryPager = pager;
          _registerEntryPager(
            owner: this,
            context: context,
            dictId: () => widget.dictId,
            pager: pager,
            controller: controller,
          );
        }
      },
      onPageCommitVisible: (controller, url) async {
        // A reload starts a fresh document, which drops the inline zoom the
        // scale script set on the old one.
        _applyContentScale(controller, settings.contentScale);
        // Only the expansion panels need live height reports, and only they
        // register the 'WebViewHeight' handler. Use MutationObserver +
        // ResizeObserver instead of a requestAnimationFrame loop so there is
        // zero JS cost once the content settles (images/fonts loading late
        // still trigger an update via these observers).
        if (widget.isExpansion) {
          unawaited(
            controller.evaluateJavascript(source: _webViewHeightScript),
          );
        }

        final loadedDict = dictManager.dicts[widget.dictId];
        if (loadedDict is Mdict && loadedDict.fontName != null) {
          await controller.evaluateJavascript(
            source:
                """
const font = new FontFace('Custom Font', 'url(/${loadedDict.fontName})');
font.load();
document.fonts.add(font);
document.body.style.fontFamily = 'Custom Font';
            """,
          );
        }
      },
    );

    return widget.isExpansion
        ? SizedBox(height: height, child: webview)
        : webview;
  }
}

class WebviewDisplayDescription extends ConsumerStatefulWidget {
  final int dictId;

  const WebviewDisplayDescription({super.key, required this.dictId});

  @override
  ConsumerState<WebviewDisplayDescription> createState() =>
      _WebviewDisplayDescriptionState();
}

class _WebviewDisplayDescriptionState
    extends ConsumerState<WebviewDisplayDescription> {
  final ValueNotifier<InAppWebViewController?> _controller =
      ValueNotifier<InAppWebViewController?>(null);
  LoadedDictionary? _loadingDict;
  Future<void>? _loadingFuture;
  Future<String>? _inactiveHtmlFuture;

  @override
  void didUpdateWidget(covariant WebviewDisplayDescription oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dictId != widget.dictId) {
      _loadingDict = null;
      _loadingFuture = null;
      _inactiveHtmlFuture = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onControllerChanged(InAppWebViewController? controller) {
    if (!mounted) return;
    _controller.value = controller;
  }

  Future<void> _waitForLoading(LoadedDictionary dict) {
    if (!identical(_loadingDict, dict)) {
      _loadingDict = dict;
      _loadingFuture = dict.waitForLoading();
    }
    return _loadingFuture!;
  }

  Widget _buildScaffold(String html) {
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (Platform.isAndroid)
            ValueListenableBuilder<InAppWebViewController?>(
              valueListenable: _controller,
              builder: (context, controller, _) {
                if (controller == null) return const SizedBox.shrink();
                return ValueListenableBuilder(
                  valueListenable: entryPageTranslated,
                  builder: (context, _, _) => IconButton(
                    tooltip: isEntryPageTranslated(controller)
                        ? AppLocalizations.of(context)!.removeEntryTranslation
                        : AppLocalizations.of(context)!.translateEntry,
                    icon: const Icon(Icons.translate),
                    onPressed: () =>
                        unawaited(showEntryTranslation(context, controller)),
                  ),
                );
              },
            ),
        ],
      ),
      body: _descriptionView(html),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dictId = widget.dictId;
    final dictManager = ref.watch(dictManagerProvider);
    final dict = dictManager.dicts[dictId];
    if (dict != null) {
      return FutureBuilder<void>(
        future: _waitForLoading(dict),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: EInkAwareSpinner());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                AppLocalizations.of(context)!
                    .errorDetails(snapshot.error.toString()),
              ),
            );
          }
          return _buildDescription(dict);
        },
      );
    }

    final html = _inactiveHtmlFuture ??= getDescriptionFromInactiveDict();
    return FutureBuilder(
      future: html,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return _buildScaffold(snapshot.data!);
        } else {
          return const Center(child: EInkAwareSpinner());
        }
      },
    );
  }

  /// Renders description HTML with the platform's WebView. The Android
  /// implementation depends on `WebViewAssetLoader`, which no other platform
  /// provides, so building it on desktop threw as soon as the page opened.
  Widget _descriptionView(String html) {
    if (Platform.isAndroid) {
      return WebviewAndroid(
        content: html,
        dictId: widget.dictId,
        isExpansion: false,
        onControllerChanged: _onControllerChanged,
      );
    }
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      return WebviewWindows(content: html, dictId: widget.dictId);
    }
    return FakeWebViewByAI(html: html);
  }

  Widget _buildDescription(LoadedDictionary dict) {
    var html = dict.description;
    html = HtmlUnescape().convert(html);
    html = dict.wrapContentWithResources(html);

    return _buildScaffold(html);
  }

  Future<String> getDescriptionFromInactiveDict() async {
    final dictId = widget.dictId;
    final path = await dictionaryListDao.getPath(dictId);
    if (path == null) {
      return "";
    }
    final type = await dictionaryListDao.getType(dictId);
    final dict = createLoadedDictionary(path: path, type: type);
    await dict.initOnlyMetadata(dictId);
    var html = dict.description;
    html = HtmlUnescape().convert(html);
    html = dict.wrapContentWithResources(html);
    await dict.close();
    return html;
  }
}

typedef _WindowsWebViewSetup = ({
  WebViewEnvironment environment,
  String darkReaderSource,
});

Future<WebViewEnvironment>? _windowsWebViewEnvironmentFuture;
Future<String>? _darkReaderSourceFuture;

Future<String> _loadDarkReaderSource() => _darkReaderSourceFuture ??= rootBundle
    .loadString("assets/third_party/darkreader/darkreader.js");

Future<_WindowsWebViewSetup> _prepareWindowsWebView({
  required bool useDarkReader,
}) async {
  final environment = await (_windowsWebViewEnvironmentFuture ??=
      WebViewEnvironment.create(
        settings: WebViewEnvironmentSettings(
          userDataFolder: windowsWebview2Directory,
        ),
      ));
  final darkReaderSource = useDarkReader ? await _loadDarkReaderSource() : "";
  return (environment: environment, darkReaderSource: darkReaderSource);
}

class WebviewWindows extends ConsumerStatefulWidget {
  final String word;
  final String content;
  final int dictId;
  final bool isExpansion;

  /// Entry anchor to scroll to once the page has loaded, if any.
  final String? anchor;

  const WebviewWindows({
    super.key,
    this.word = "",
    required this.content,
    required this.dictId,
    this.isExpansion = false,
    this.anchor,
  });

  @override
  ConsumerState<WebviewWindows> createState() => _WebviewWindowsState();
}

class _WebviewWindowsState extends ConsumerState<WebviewWindows> {
  Uint8List? _postData;
  String? _postDataContent;
  InAppWebViewController? _desktopController;
  Future<void> _desktopContentLoad = Future<void>.value();

  /// Local server port the document on screen was loaded from.
  ///
  /// Disabling a dictionary and enabling it again keeps the id and the HTML
  /// but starts a new server on a new port. Comparing content alone does not
  /// notice that, so the old document would keep asking the closed server for
  /// resources and render blank.
  int _loadedPort = 0;

  /// Wraps the WebView so the CSS coordinates of a right click can be turned
  /// into the overlay coordinates `showMenu` needs.
  final _webViewAnchorKey = GlobalKey();

  /// WebView2 never sees a chorded right press; see [WindowsRockerEdgeDetector].
  final _windowsRockerEdge = WindowsRockerEdgeDetector();

  /// The pager of this entry, when it is the tab layout's scrolling WebView.
  WebViewEntryPager? _entryPager;

  /// Registers this entry's pager, reusing it across controller rebuilds.
  void _ensureEntryPager(InAppWebViewController controller) {
    if (widget.isExpansion) return;
    final pager = _entryPager ??= WebViewEntryPager(() => _desktopController);
    registerEntryPager(
      this,
      dictId: () => widget.dictId,
      isCurrent: () => ModalRoute.of(context)?.isCurrent ?? false,
      pager: pager,
    );
    _attachEntryPagerHandler(controller, pager);
  }

  void _updateWindowsButtonEdge(int buttons) {
    if (!_windowsRockerEdge.update(buttons)) return;
    final controller = _desktopController;
    if (controller == null) return;
    unawaited(
      controller.evaluateJavascript(
        source: "window.ciyueRocker && window.ciyueRocker()",
      ),
    );
  }

  /// Clears the page-side button flags that a menu route can leave latched
  /// when it swallows the matching mouseup.
  void _resetWebviewPointerState() {
    final controller = _desktopController;
    if (controller == null) return;
    unawaited(
      controller.evaluateJavascript(
        source:
            "window.ciyueResetGestureState && window.ciyueResetGestureState();"
            "window.ciyueResetContextMenuState && window.ciyueResetContextMenuState();",
      ),
    );
  }

  void _handleDesktopContextMenu(String payload) {
    final request = parseDesktopContextMenu(payload);
    if (request == null || request.word.isEmpty) return;
    _resetWebviewPointerState();
    // The caller is a WebKit script-message handler. Push the route only after
    // that handler has returned: showing it inline changes Flutter focus while
    // WebKit is still inside the message callback, and WPE then terminates the
    // WebProcess.
    unawaited(
      Future<void>.delayed(Duration.zero, () {
        if (!mounted || !context.mounted) return;
        final anchorContext = _webViewAnchorKey.currentContext;
        if (anchorContext == null || !anchorContext.mounted) return;
        unawaited(
          showDesktopContextMenu(
            context: context,
            anchorContext: anchorContext,
            ref: ref,
            dictId: widget.dictId,
            request: request,
          ).whenComplete(_resetWebviewPointerState),
        );
      }),
    );
  }

  @override
  void dispose() {
    unregisterEntryPager(this);
    _entryPager?.dispose();
    entryFocusTargets.remove(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(WebviewWindows oldWidget) {
    super.didUpdateWidget(oldWidget);
    final contentChanged =
        widget.content != oldWidget.content ||
        widget.dictId != oldWidget.dictId;
    if (contentChanged) {
      final controller = _desktopController;
      if (controller != null) {
        unawaited(_scheduleDesktopContentLoad(controller));
      }
      return;
    }

    // A new anchor for the entry already on screen: no reload will happen, so
    // the scroll is applied straight away.
    if (widget.anchor != oldWidget.anchor && widget.anchor != null) {
      final controller = _desktopController;
      if (controller != null) {
        unawaited(
          _applyPendingAnchor(
            controller,
            ref,
            widget.dictId,
            widget.word,
            widget.anchor,
          ),
        );
      }
    }
  }

  Future<void> _scheduleDesktopContentLoad(InAppWebViewController controller) {
    final requestedContent = widget.content;
    final requestedDictId = widget.dictId;
    final load = _desktopContentLoad
        .catchError((Object error) {
          talker.warning("Previous dictionary content load failed: $error");
        })
        .then((_) async {
          if (!mounted ||
              !identical(_desktopController, controller) ||
              requestedContent != widget.content ||
              requestedDictId != widget.dictId) {
            return;
          }

          var dict = ref.read(dictManagerProvider).dicts[requestedDictId];
          if (dict == null) return;
          if (dict.port == 0) {
            // A dictionary that was just enabled still has its local server
            // starting. Waiting is what makes the first paint possible: a port
            // that arrives later does not rebuild the WebView, so returning
            // here would leave the tab blank until the next word.
            await dict.waitForLoading();
            if (!mounted ||
                !identical(_desktopController, controller) ||
                requestedContent != widget.content ||
                requestedDictId != widget.dictId) {
              return;
            }
            dict = ref.read(dictManagerProvider).dicts[requestedDictId];
            if (dict == null || dict.port == 0) return;
          }
          _loadedPort = dict.port;
          final baseUrl = "http://127.0.0.1:${dict.port}/";
          if (Platform.isWindows) {
            // Same POST request the initial Windows load uses; loadData
            // would drop the base URL on WebView2.
            await controller.loadUrl(
              urlRequest: windowsContentPostRequest(requestedContent, baseUrl),
            );
            return;
          }
          final desktopLoad = desktopWebViewLoad(requestedContent, baseUrl);
          await controller.loadData(
            data: desktopLoad.deferredData.data,
            mimeType: desktopLoad.deferredData.mimeType,
            encoding: desktopLoad.deferredData.encoding,
            baseUrl: desktopLoad.deferredData.baseUrl,
          );
        })
        .catchError((Object error) {
          talker.warning("Failed to update dictionary content: $error");
        });
    _desktopContentLoad = load;
    return load;
  }

  /// Cached future for Windows WebView setup. Creating a new future on every
  /// build causes the FutureBuilder to restart and the WebView to be destroyed
  /// and recreated. Only recreate when useDarkReader changes.
  Future<_WindowsWebViewSetup>? _setupFuture;
  bool? _setupFutureDarkReader;

  /// The POST body is the whole dictionary HTML (up to MBs) JSON-encoded.
  /// Recompute only when the content actually changes, not on every build.
  Uint8List _getPostData() {
    if (_postDataContent != widget.content) {
      _postDataContent = widget.content;
      _postData = windowsContentPostBody(widget.content);
    }
    return _postData!;
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final content = widget.content;
    final dictId = widget.dictId;
    final dictManager = ref.watch(dictManagerProvider);
    final settings = ref.watch(settingsProvider);
    // The scale script runs when a document starts, so a change made while an
    // entry is on screen has to be pushed into the page that is already open.
    ref.listen<double>(settingsProvider.select((s) => s.contentScale), (
      previous,
      next,
    ) {
      if (previous == next) return;
      _applyContentScale(_desktopController, next);
    });
    // Switching screen paging changes whether the page reports its scroll
    // bounds; tell the open page without rebuilding it.
    ref.listen(settingsProvider.select((s) => s.screenPaging), (
      previous,
      next,
    ) {
      if (previous == next) return;
      final pager = _entryPager;
      if (pager != null) unawaited(pager.syncPagingSetting());
    });
    final darkReaderSetting = ref.watch(dictionaryDarkReaderProvider);
    // A group edit removes dictionaries before the old WebView is torn down,
    // so the id can be gone for a frame. Fall back to the loading state
    // instead of crashing with a null check.
    final port = dictManager.dicts[dictId]?.port ?? 0;
    // The document on screen came from a server that has since been closed:
    // the dictionary was disabled and enabled again, keeping its id and its
    // HTML but not its port. Content equality cannot catch this, so reload.
    if (port != 0 && _loadedPort != 0 && port != _loadedPort) {
      final controller = _desktopController;
      if (controller != null) {
        talker.info(
          "Dictionary content reload: dict=$dictId port $_loadedPort -> $port",
        );
        _loadedPort = port;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !identical(_desktopController, controller)) return;
          unawaited(_scheduleDesktopContentLoad(controller));
        });
      }
    }
    final Widget webview;

    final isLightTheme =
        settings.themeMode == ThemeMode.light ||
        settings.themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.light;

    if (port == 0) {
      webview = const Center(child: EInkAwareSpinner());
    } else {
      final url = "http://127.0.0.1:$port/";

      final useDarkReader = shouldUseDarkReaderForDictionary(
        isWindows: Platform.isWindows,
        isLinux: Platform.isLinux,
        isLightTheme: isLightTheme,
        enabled: darkReaderSetting,
        hasCustomBackground: settings.dictionaryBackgroundColor != null,
      );
      final dictionaryBackgroundColor = resolveDictionaryBackgroundColor(
        isWindows: Platform.isWindows,
        isLightTheme: isLightTheme,
        customColor: settings.dictionaryBackgroundColor,
        darkReaderEnabled: useDarkReader,
      );

      // WebView2 and WPE show a bare engine menu. Windows and Linux replace
      // it with the app's own; macOS keeps WKWebView's menu for the system
      // dictionary services.
      final useDesktopContextMenu = Platform.isWindows || Platform.isLinux;

      final webviewSettings = InAppWebViewSettings(
        useWideViewPort: false,
        algorithmicDarkeningAllowed: !isLightTheme,
        resourceCustomSchemes: ["entry", "gdlookup", "sound", "bword"],
        transparentBackground: true,
        disableContextMenu: useDesktopContextMenu,
      );

      // macOS uses the same local-server load path as Linux; only Windows
      // loads through a WebView2 environment.
      if (!Platform.isWindows) {
        final load = desktopWebViewLoad(content, url);

        Widget buildDesktopWebView(String darkReaderSource) {
          final darkReaderReady = useDarkReader && darkReaderSource.isNotEmpty;
          return InAppWebView(
            key: ValueKey(
              "theme-${!isLightTheme}-dark-reader-$darkReaderReady-tap-${settings.tapToLookup}-${settings.entryDirection.name}",
            ),
            // Mouse drags belong to the WebView (text selection); touch drags
            // only do so after a hold, otherwise an enclosing PageView is free
            // to switch dictionary tabs.
            gestureRecognizers: {
              Factory<OneSequenceGestureRecognizer>(
                () => DictionarySelectionGestureRecognizer(),
              ),
            },
            initialUserScripts: dictionaryUserScripts(
              customCss: settings.dictionaryCustomCss,
              background: dictionaryBackgroundColor,
              enableDarkReader: darkReaderReady,
              darkReaderSource: darkReaderSource,
              isDarkTheme: !isLightTheme,
              contentScale: settings.contentScale,
              entryDirection: settings.entryDirection.name,
              tapToLookup: settings.tapToLookup,
              isDesktop: true,
              desktopContextMenu: useDesktopContextMenu,
            ),
            initialSettings: webviewSettings,
            initialData: load.initialData,
            onLoadResourceWithCustomScheme:
                onLoadResourceWithCustomSchemeWarpper(dictId),
            shouldOverrideUrlLoading: shouldOverrideUrlLoadingWarpper(
              dictId,
              context,
            ),
            onLoadStop: (controller, url) async {
              _applyDictionaryTheme(controller, isDarkTheme: !isLightTheme);
              // A lookup in another tab can leave this WebView alive while the
              // document is replaced; re-arm the touch-selection hooks there.
              unawaited(
                controller.evaluateJavascript(source: textSelectionScript()),
              );
              if (activeEntryTranslationController.value?.platform ==
                  controller.platform) {
                unawaited(refreshEntryPageTranslated());
              }
              await _applyPendingAnchor(
                controller,
                ref,
                widget.dictId,
                widget.word,
                widget.anchor,
              );
            },
            onWebViewCreated: (controller) async {
              _desktopController = controller;
              controller.addJavaScriptHandler(
                handlerName: "openInNewTab",
                callback: (args) {
                  if (args.isNotEmpty && args[0] is String) {
                    handleOpenWordNavigation(
                      context,
                      args[0] as String,
                      newTab: true,
                      dictId: dictId,
                    );
                  }
                },
              );
              if (widget.isExpansion) {
                controller.addJavaScriptHandler(
                  handlerName: "WebViewHeight",
                  callback: (args) {
                    final double newHeight = (args[0] as num).toDouble();
                    ref
                        .read(webviewHeightsProvider.notifier)
                        .setHeight(widget.word, dictId, newHeight);
                  },
                );
              }
              _registerKeyBridgeHandler(
                controller,
                context: context,
                dictId: dictId,
                onZoomKey: (key) =>
                    applyZoomKey(ref.read(settingsProvider), key),
                ref: ref,
                onDesktopContextMenu: _handleDesktopContextMenu,
              );
              entryFocusTargets[this] = (
                dictId: () => widget.dictId,
                isCurrent: () => ModalRoute.of(context)?.isCurrent ?? false,
                focus: () => unawaited(controller.requestFocus()),
              );
              _ensureEntryPager(controller);
              await _scheduleDesktopContentLoad(controller);
            },
            onPageCommitVisible: (controller, url) async {
              // Report content height for expansion panels so the WebView is
              // sized to its content (like Android). This avoids nested scrolling
              // (WebView internal scroll + Flutter outer scroll fighting).
              if (widget.isExpansion) {
                unawaited(
                  controller.evaluateJavascript(
                    source: """
(function() {
  if (!document.body) return;
  var lastHeight = 0;
  var isMouseDown = false;
  window.addEventListener('mousedown', function() { isMouseDown = true; }, true);
  window.addEventListener('mouseup', function() {
    if (isMouseDown) {
      isMouseDown = false;
      reportHeight();
    }
  }, true);
  function reportHeight() {
    if (isMouseDown) return;
    var currentHeight = document.body.scrollHeight;
    // Only report if changed by more than 2px to avoid micro-oscillation
    // feedback loops (resize -> relayout -> slightly different height).
    if (Math.abs(currentHeight - lastHeight) > 2) {
      lastHeight = currentHeight;
      window.flutter_inappwebview.callHandler('WebViewHeight', currentHeight);
    }
  }
  new MutationObserver(reportHeight).observe(document.body, {
    childList: true, subtree: true, attributes: true, characterData: true
  });
  if (window.ResizeObserver) {
    new ResizeObserver(reportHeight).observe(document.body);
  }
  reportHeight();
})();
""",
                  ),
                );
              }
              // A reload starts a fresh document, which drops the inline zoom
              // the scale script set on the old one.
              _applyContentScale(controller, settings.contentScale);
            },
            onRenderProcessGone: (controller, detail) async {
              if (!mounted || !identical(controller, _desktopController)) {
                return;
              }
              talker.warning("InAppWebView render process gone, reloading...");
              // WPE FDO is still destroying the dead WebProcess's Wayland
              // client when this signal fires. Reloading inline re-enters the
              // compositor mid-teardown; yield once so it can finish.
              await Future<void>.delayed(Duration.zero);
              if (!mounted || !identical(controller, _desktopController)) {
                return;
              }
              await controller.reload();
            },
          );
        }

        if (useDarkReader) {
          webview = FutureBuilder<String>(
            future: _loadDarkReaderSource(),
            builder: (context, snapshot) {
              if (!snapshot.hasData && !snapshot.hasError) {
                return const Center(child: EInkAwareSpinner());
              }
              return buildDesktopWebView(snapshot.data ?? "");
            },
          );
        } else {
          webview = buildDesktopWebView("");
        }
      } else {
        // Cache the setup future to avoid recreating the WebView on every
        // rebuild. Only recreate when useDarkReader changes.
        if (_setupFuture == null || _setupFutureDarkReader != useDarkReader) {
          _setupFutureDarkReader = useDarkReader;
          _setupFuture = _prepareWindowsWebView(useDarkReader: useDarkReader);
        }
        webview = FutureBuilder<_WindowsWebViewSetup>(
          future: _setupFuture,
          builder: (context, snapshot) {
            if (snapshot.hasData || snapshot.hasError) {
              final darkReaderSource = snapshot.data?.darkReaderSource ?? "";
              final darkReaderReady =
                  useDarkReader && darkReaderSource.isNotEmpty;
              final background = resolveDictionaryBackgroundColor(
                isWindows: true,
                isLightTheme: isLightTheme,
                customColor: settings.dictionaryBackgroundColor,
                darkReaderEnabled: darkReaderReady,
              );
              return InAppWebView(
                key: ValueKey(
                  "theme-${!isLightTheme}-dark-reader-$darkReaderReady-tap-${settings.tapToLookup}-${settings.entryDirection.name}",
                ),
                initialUserScripts: dictionaryUserScripts(
                  customCss: settings.dictionaryCustomCss,
                  background: background,
                  enableDarkReader: darkReaderReady,
                  darkReaderSource: darkReaderSource,
                  isDarkTheme: !isLightTheme,
                  contentScale: settings.contentScale,
                  entryDirection: settings.entryDirection.name,
                  tapToLookup: settings.tapToLookup,
                  isDesktop: true,
                  desktopContextMenu: useDesktopContextMenu,
                ),
                webViewEnvironment: snapshot.data?.environment,
                initialSettings: webviewSettings,
                initialUrlRequest: URLRequest(
                  url: WebUri(url),
                  method: "POST",
                  body: _getPostData(),
                ),
                initialData: InAppWebViewInitialData(
                  data: normalizeDictionaryUrls(content),
                  baseUrl: WebUri(url),
                ),
                onLoadResourceWithCustomScheme:
                    onLoadResourceWithCustomSchemeWarpper(dictId),
                shouldOverrideUrlLoading: shouldOverrideUrlLoadingWarpper(
                  dictId,
                  context,
                ),
                onLoadStop: (controller, url) async {
                  _applyDictionaryTheme(controller, isDarkTheme: !isLightTheme);
                  unawaited(
                    controller.evaluateJavascript(
                      source: textSelectionScript(),
                    ),
                  );
                  if (activeEntryTranslationController.value?.platform ==
                      controller.platform) {
                    unawaited(refreshEntryPageTranslated());
                  }
                  await _applyPendingAnchor(
                    controller,
                    ref,
                    widget.dictId,
                    widget.word,
                    widget.anchor,
                  );
                },
                onWebViewCreated: (controller) async {
                  // The initial load is covered by initialUrlRequest; keep
                  // the controller so didUpdateWidget can reload content
                  // through the same POST request.
                  _desktopController = controller;
                  controller.addJavaScriptHandler(
                    handlerName: "openInNewTab",
                    callback: (args) {
                      if (args.isNotEmpty && args[0] is String) {
                        handleOpenWordNavigation(
                          context,
                          args[0] as String,
                          newTab: true,
                          dictId: dictId,
                        );
                      }
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: "openEntry",
                    callback: (args) {
                      if (args.isNotEmpty && args[0] is String) {
                        try {
                          final map = jsonDecode(
                            args[0] as String,
                          ) as Map<String, dynamic>;
                          final word = (map["word"] as String?) ?? "";
                          final anchor =
                              (map["anchor"] as String?)?.isNotEmpty == true
                              ? map["anchor"] as String
                              : null;
                          if (word.isNotEmpty) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (context.mounted) {
                                handleOpenWordNavigation(
                                  context,
                                  word,
                                  newTab: false,
                                  dictId: dictId,
                                  anchor: anchor,
                                );
                              }
                            });
                          }
                        } catch (e, st) {
                          talker.error("openEntry handler failed", e, st);
                        }
                      }
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: "playSoundResource",
                    callback: (args) {
                      if (args.isNotEmpty && args[0] is String) {
                        final filename = args[0] as String;
                        try {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (context.mounted) {
                              unawaited(
                                playDictionarySound(
                                  context: context,
                                  dictId: dictId,
                                  filename: filename,
                                ),
                              );
                            }
                          });
                        } catch (e, st) {
                          talker.error(
                            "playSoundResource handler failed",
                            e,
                            st,
                          );
                        }
                      }
                    },
                  );
                  _registerKeyBridgeHandler(
                    controller,
                    context: context,
                    dictId: dictId,
                    onZoomKey: (key) =>
                        applyZoomKey(ref.read(settingsProvider), key),
                    ref: ref,
                    onDesktopContextMenu: _handleDesktopContextMenu,
                  );
                  entryFocusTargets[this] = (
                    dictId: () => widget.dictId,
                    isCurrent: () => ModalRoute.of(context)?.isCurrent ?? false,
                    focus: () => unawaited(controller.requestFocus()),
                  );
                  _ensureEntryPager(controller);
                },
                onPageCommitVisible: (controller, url) async {
                  // A reload starts a fresh document, which drops the inline
                  // zoom the scale script set on the old one.
                  _applyContentScale(controller, settings.contentScale);
                },
              );
            }
            return const Center(child: EInkAwareSpinner());
          },
        );
      }
    }

    // In expansion mode, size the WebView to its content height (reported via
    // JS) so only the outer Flutter SingleChildScrollView scrolls. This avoids
    // nested scrolling where the WebView's internal scroll fights the outer
    // scroll, causing rapid jitter on tall pages.
    // In non-expansion mode (full page), constrain to screen height and let
    // the WebView scroll internally.
    // The key is the anchor for right-click CSS coordinates. Keep it outside
    // the FutureBuilders so a rebuild that swaps the WebView does not move it.
    Widget wrapped = KeyedSubtree(key: _webViewAnchorKey, child: webview);
    if (Platform.isWindows) {
      // Only WebView2 misses the chorded second button. Linux forwards it in
      // its platform view and macOS already sees the right press.
      wrapped = Listener(
        onPointerDown: (e) => _updateWindowsButtonEdge(e.buttons),
        onPointerMove: (e) => _updateWindowsButtonEdge(e.buttons),
        onPointerUp: (e) => _updateWindowsButtonEdge(e.buttons),
        child: wrapped,
      );
    }
    if (widget.isExpansion) {
      final height =
          ref.watch(
            webviewHeightsProvider.select(
              (m) => m["${widget.word}:${widget.dictId}"],
            ),
          ) ??
          0;
      // ExpansionPanelList gives unbounded height; the Linux platform view
      // uses SizedBox.expand internally so it needs a finite constraint.
      // Use at least 1 to avoid zero-size issues before JS reports height.
      return SizedBox(height: height > 0 ? height : 1, child: wrapped);
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height),
      child: wrapped,
    );
  }
}
