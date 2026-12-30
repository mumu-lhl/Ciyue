import "dart:async";
import "dart:convert";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/services/entry_translation_cache.dart";
import "package:ciyue/services/offline_translator.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/entry_pager.dart";
import "package:ciyue/viewModels/translate_view_model.dart"
    show resolveTranslateTargetDefault;
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:material_ui/material_ui.dart";

const collectEntryText = r"""
(selected => {
  const nodes = [];
  const selection = window.getSelection();
  const range = selected && selection.rangeCount ? selection.getRangeAt(0) : null;
  if (selected && (!range || range.collapsed)) return [];
  const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  let total = 0;
  while (walker.nextNode()) {
    const n = walker.currentNode, el = n.parentElement;
    if (!el || el.isContentEditable || el.closest('script,style,noscript,template,button,textarea,select,code,pre,audio,video,svg,rt,[contenteditable],[hidden],[aria-hidden="true"],[translate="no" i],.notranslate,.ipa,.phonetic,.pronunciation,[data-ciyue-translation]')) continue;
    if (!el.getClientRects().length || getComputedStyle(el).visibility !== 'visible') continue;
    if (range && !range.intersectsNode(n)) continue;
    const value = n.data.slice(range && range.startContainer === n ? range.startOffset : 0,
      range && range.endContainer === n ? range.endOffset : undefined).trim();
    if (!value || /^[\p{P}\p{S}\p{M}\u200D\s\d]+$/u.test(value) || /^\/[^/]+\/$/.test(value)) continue;
    if (nodes.length >= 200) break;
    const budget = 32000 - total;
    if (value.length > budget) {
      if (budget > 0) {
        let clipped = value.slice(0, budget);
        // Don't split a surrogate pair at the clip boundary.
        const last = clipped.charCodeAt(clipped.length - 1);
        if (last >= 0xD800 && last <= 0xDBFF) clipped = clipped.slice(0, -1);
        if (clipped) {
          nodes.push({n, value: clipped, original: n.data});
          total += clipped.length;
        }
      }
      break;
    }
    total += value.length;
    nodes.push({n, value, original:n.data});
  }
  const documentEntry = document.body;
  window.__ciyueApplyTranslations = values => {
    if (documentEntry !== document.body || !Array.isArray(values)) return false;
    if (nodes.length !== values.length || nodes.some(x => !x.n.isConnected || x.n.data !== x.original)) return false;
    document.querySelectorAll('bdi[data-ciyue-translation="1"]').forEach(s => s.remove());
    nodes.forEach(({n},i) => {
      if (!values[i]) return;
      const s = document.createElement('bdi');
      s.dataset.ciyueTranslation = '1';
      s.dir = 'auto';
      s.textContent = ' (' + values[i] + ')';
      n.after(s);
    });
    delete window.__ciyueApplyTranslations;
    return true;
  };
  return nodes.map(x => x.value);
})
""";

const restoreEntryText = r"""
(() => {
  delete window.__ciyueApplyTranslations;
  document.querySelectorAll('bdi[data-ciyue-translation="1"]').forEach(s => s.remove());
})()
""";

typedef _EntryTranslationTarget = ({
  int Function() dictId,
  bool Function() isCurrent,
  InAppWebViewController? Function() controller,
});

final Map<Object, _EntryTranslationTarget> _entryTranslationTargets = {};

/// The WebView controller of the entry currently on screen, or null when no
/// WebView entry is available to translate (native StarDict, loading, AI tab).
final ValueNotifier<InAppWebViewController?> activeEntryTranslationController =
    ValueNotifier<InAppWebViewController?>(null);

/// Incremented whenever the registered translation targets or the active
/// dictionary change, so controls bound to a specific displayed entry can
/// recompute their controller.
final ValueNotifier<int> entryTranslationRevision = ValueNotifier<int>(0);

bool _activeEntryDictListenerAttached = false;

void _ensureActiveEntryDictListener() {
  if (_activeEntryDictListenerAttached) return;
  _activeEntryDictListenerAttached = true;
  activeEntryDictNotifier.addListener(_onTranslationTargetsChanged);
}

void _onTranslationTargetsChanged() {
  entryTranslationRevision.value++;
  _recomputeActiveEntryTranslationController();
}

/// Recomputes which registered WebView belongs to the current route. Needed
/// when the top route changes (for example a menu covering the entry closes),
/// because the registered `isCurrent` callbacks change without a target
/// registration or dictionary change.
void refreshEntryTranslationTargets() => _onTranslationTargetsChanged();

/// Keeps the entry-translation controller fresh when routes are pushed, popped
/// or replaced.
class EntryTranslationRouteObserver extends NavigatorObserver {
  void _refresh() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshEntryTranslationTargets();
    });
  }

  @override
  void didChangeTop(
    Route<dynamic> topRoute,
    Route<dynamic>? previousTopRoute,
  ) => _refresh();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _refresh();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _refresh();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _refresh();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _refresh();
}

void registerEntryTranslationTarget(
  Object owner, {
  required int Function() dictId,
  required bool Function() isCurrent,
  required InAppWebViewController? Function() controller,
}) {
  _ensureActiveEntryDictListener();
  _entryTranslationTargets[owner] = (
    dictId: dictId,
    isCurrent: isCurrent,
    controller: controller,
  );
  _onTranslationTargetsChanged();
}

void unregisterEntryTranslationTarget(Object owner) {
  if (_entryTranslationTargets.remove(owner) != null) {
    _onTranslationTargetsChanged();
  }
}

/// Resolves the WebView controller for [dictId] on the current route, or null
/// when that dictionary has no WebView entry to translate. A hidden sibling
/// dictionary's retained WebView must never be translated in place of the
/// selected dictionary.
InAppWebViewController? entryTranslationControllerFor(int? dictId) {
  if (dictId == null) return null;
  final matches = _entryTranslationTargets.values.where(
    (target) => target.dictId() == dictId && target.isCurrent(),
  );
  return matches.isNotEmpty ? matches.last.controller() : null;
}

void _recomputeActiveEntryTranslationController() {
  final controller = entryTranslationControllerFor(activeEntryDictId);
  if (!identical(activeEntryTranslationController.value, controller)) {
    activeEntryTranslationController.value = controller;
  }
}

Future<void> showEntryTranslation(
  BuildContext context,
  InAppWebViewController controller,
) async {
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    builder: (_) => EntryTranslation(controller),
  );
}

Future<void> showActiveEntryTranslation(BuildContext context) async {
  final controller = activeEntryTranslationController.value;
  if (controller == null) return;
  await showEntryTranslation(context, controller);
}

/// Translate [texts] one by one through [translate], tolerating individual
/// refusals while bounding the total failure window to [deadline]. Once the
/// window expires, remaining positions are padded with empty strings so
/// translations already collected still reach __ciyueApplyTranslations. If
/// every snippet fails, throw so the caller shows a failure. [shouldCancel] is
/// checked before each request so dismissal stops further native bindings.
Future<List<String>> translateEntrySnippets(
  List<String> texts,
  String target, {
  Future<String> Function(String, String)? translate,
  DateTime Function()? now,
  bool Function()? shouldCancel,
  Duration deadline = const Duration(seconds: 60),
}) async {
  final run = translate ?? entryTranslations.translate;
  final clock = now ?? DateTime.now;
  final values = <String>[];
  // Native companion calls each have a 60s timeout and report every failure as
  // "unavailable", so a hung companion would otherwise start a fresh 60s
  // request for every remaining snippet. Bound the total failure window so
  // refusal recovery stays, but an unresponsive companion fails fast.
  final failureDeadline = clock().add(deadline);
  var stopped = false;
  for (final text in texts) {
    if (shouldCancel?.call() ?? false) return values;
    if (stopped) {
      values.add("");
      continue;
    }
    try {
      values.add(await run(text, target));
    } catch (_) {
      // Empty value means "no translation" to __ciyueApplyTranslations:
      // one refused snippet must not discard the whole entry. Once the failure
      // window expires, pad remaining positions with empty values so
      // already-collected translations still get applied.
      if (clock().isAfter(failureDeadline)) stopped = true;
      values.add("");
    }
  }
  if (values.every((value) => value.isEmpty)) {
    throw StateError("Entry translation failed");
  }
  return values;
}

class EntryTranslation extends StatefulWidget {
  const EntryTranslation(this.controller, {super.key});
  final InAppWebViewController controller;
  @override
  State<EntryTranslation> createState() => _EntryTranslationState();
}

class _EntryTranslationState extends State<EntryTranslation> {
  bool get external => offlineTranslationBackend.value == companionAppSource.id;
  String sourceLanguage = "auto";
  String? chosenLanguage;
  String get language => chosenLanguage ?? resolveTranslateTargetDefault();
  bool selected = false, busy = false, failed = false;

  @override
  void initState() {
    super.initState();
    offlineTranslationBackend.addListener(_onBackendChanged);
  }

  @override
  void dispose() {
    offlineTranslationBackend.removeListener(_onBackendChanged);
    super.dispose();
  }

  void _onBackendChanged() => setState(() {});
  Future<void> apply(bool restore) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final web = widget.controller;
      if (restore) {
        await web.evaluateJavascript(source: restoreEntryText);
      } else {
        final texts = await web.evaluateJavascript(
          source: "$collectEntryText($selected)",
        );
        if (texts is! List || texts.isEmpty || texts.length > 200) {
          throw StateError("No entry text");
        }
        final target = language;
        final List<String> values;
        if (external) {
          values = await translateEntrySnippets(
            texts.cast<String>(),
            target,
            shouldCancel: () => !mounted,
          );
        } else {
          var remaining = 32000;
          for (final text in texts.cast<String>()) {
            remaining -= text.length;
            if (!mounted) return;
            if (remaining < 0) throw StateError("Entry too long");
          }
          values = await offlineSource.batch(
            texts.cast<String>(),
            sourceLanguage,
            target,
          );
        }
        if (!mounted) return;
        final ok = await web.evaluateJavascript(
          source:
              "window.__ciyueApplyTranslations && window.__ciyueApplyTranslations(${jsonEncode(values)})",
        );
        if (ok != true) throw StateError("Entry changed");
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AbsorbPointer(
              absorbing: busy,
              child: PackPanel(
                external: external,
                onChanged: (v) => unawaited(
                  setOfflineTranslationBackend(
                    v ? companionAppSource.id : offlineSource.id,
                  ),
                ),
              ),
            ),
            if (!external && !busy)
              OfflineLanguage(
                sourceLanguage,
                (v) => setState(() => sourceLanguage = v),
                source: true,
              ),
            if (busy)
              const LinearProgressIndicator()
            else ...[
              OfflineLanguage(
                language,
                (v) => setState(() => chosenLanguage = v),
              ),
              CheckboxListTile(
                value: selected,
                onChanged: (v) => setState(() => selected = v ?? false),
                title: Text(l.entrySelection),
              ),
              if (failed) Text(l.translationFailed),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => apply(true),
                    child: Text(l.restoreEntry),
                  ),
                  FilledButton(
                    onPressed: () => apply(false),
                    child: Text(l.translateEntry),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
