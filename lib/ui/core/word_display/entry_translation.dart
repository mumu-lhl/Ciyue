import "dart:async";
import "dart:convert";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/models/language.dart" show languageCodeFromGroupName;
import "package:ciyue/repositories/dictionary.dart" show dictManager;
import "package:ciyue/repositories/settings.dart" show settings;
import "package:ciyue/services/offline_translation.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/word_display/entry_pager.dart";
import "package:ciyue/ui/pages/translate/translate_settings_page.dart";
import "package:ciyue/viewModels/translate_view_model.dart"
    show resolveTranslateTargetDefault;
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:flutter_smart_dialog/flutter_smart_dialog.dart";
import "package:material_ui/material_ui.dart";

export "package:ciyue/services/offline_translation.dart"
    show translateEntrySnippets;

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

/// Whether the entry page [context] belongs to is still in the navigator stack
/// (not popped). Uses `isActive` rather than `isCurrent` so temporary overlays
/// (popup menus, bottom sheets, dialogs) pushing a route on top do not make the
/// entry's WebView appear unavailable and clear its translation controller.
bool isEntryRouteActive(BuildContext context) =>
    ModalRoute.of(context)?.isActive ?? false;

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

/// Reports whether the WebView has a non-collapsed selection and whether it
/// already carries inserted entry translations.
const detectEntryTranslationState = r"""
(() => ({
  selection: (window.getSelection()?.toString().trim().length ?? 0) > 0,
  translated: document.querySelectorAll('bdi[data-ciyue-translation="1"]').length > 0,
}))()
""";

/// Which WebView currently has inserted translations, and whether it does.
/// Keyed by controller so a translation finishing on an old entry (or on a
/// description page) cannot flip the label of a different WebView.
final entryPageTranslated =
    ValueNotifier<({InAppWebViewController controller, bool translated})?>(
      null,
    );

/// Whether [controller] currently has inserted translations.
bool isEntryPageTranslated(InAppWebViewController? controller) {
  final state = entryPageTranslated.value;
  return controller != null &&
      state != null &&
      identical(state.controller, controller) &&
      state.translated;
}

int _translationProbeGeneration = 0;

/// Publishes a translated state for [controller] and invalidates any in-flight
/// probe so a stale result cannot overwrite it.
void _publishEntryPageTranslated(
  InAppWebViewController controller,
  bool translated,
) {
  _translationProbeGeneration++;
  entryPageTranslated.value = (controller: controller, translated: translated);
}

/// Re-probes the active entry's DOM to keep [entryPageTranslated] in sync with
/// page loads, word changes and active controller switches. A generation guard
/// discards out-of-order results.
Future<void> refreshEntryPageTranslated() async {
  final controller = activeEntryTranslationController.value;
  if (controller == null) {
    // Invalidate pending probes so a late result cannot resurrect a state for
    // an entry that is no longer active.
    _translationProbeGeneration++;
    entryPageTranslated.value = null;
    return;
  }
  final gen = ++_translationProbeGeneration;
  try {
    final state = await controller.evaluateJavascript(
      source: detectEntryTranslationState,
    );
    if (gen != _translationProbeGeneration) return;
    entryPageTranslated.value = (
      controller: controller,
      translated: state is Map && state["translated"] == true,
    );
  } catch (_) {
    if (gen == _translationProbeGeneration) {
      entryPageTranslated.value = null;
    }
  }
}

void _onActiveEntryTranslationControllerChanged() =>
    unawaited(refreshEntryPageTranslated());

bool _activeEntryTranslationControllerListenerAttached = false;

void _ensureActiveEntryTranslationControllerListener() {
  if (_activeEntryTranslationControllerListenerAttached) return;
  _activeEntryTranslationControllerListenerAttached = true;
  activeEntryTranslationController.addListener(
    _onActiveEntryTranslationControllerChanged,
  );
}

/// Resolves the source language for entry translation using the same shared
/// setting as AI word explanations ("fixed" including "auto", or "groupName").
String resolveEntryTranslationSourceLanguage() {
  if (settings.aiExplainSourceLanguageMode != "groupName") {
    return settings.aiExplainSourceLanguage;
  }
  final groupName = dictManager.groups
      .where((group) => group.id == dictManager.groupId)
      .map((group) => group.name)
      .firstOrNull;
  if (groupName == null || groupName == "Default") return "auto";
  return languageCodeFromGroupName(groupName) ?? "auto";
}

enum EntryTranslationAction { translateSelection, translateFull, restore }

/// One-tap decision: a selection always wins (translate just that text);
/// otherwise an already-translated entry restores, and a clean entry translates
/// in full.
EntryTranslationAction entryTranslationAction({
  required bool hasSelection,
  required bool translated,
}) {
  if (hasSelection) return EntryTranslationAction.translateSelection;
  if (translated) return EntryTranslationAction.restore;
  return EntryTranslationAction.translateFull;
}

bool _entryTranslationBusy = false;

/// One-tap entry translation. All entry translation buttons (floating,
/// overflow menu, app bar, reading mode) funnel through here:
///
/// - No selection, already translated: restore the original entry text (no
///   source required, so translations are always removable).
/// - No default source configured yet: guide the reader to translate settings
///   to pick one, so a fresh install never silently guesses a backend.
/// - Active selection: translate just the selected text and insert it in place.
/// - No selection, not translated: translate the whole entry.
Future<void> showEntryTranslation(
  BuildContext context,
  InAppWebViewController controller,
) async {
  if (!context.mounted || _entryTranslationBusy) return;
  _ensureActiveEntryTranslationControllerListener();
  final l = AppLocalizations.of(context)!;

  _entryTranslationBusy = true;
  try {
    final state = await controller.evaluateJavascript(
      source: detectEntryTranslationState,
    );
    final hasSelection = state is Map && state["selection"] == true;
    final translated = state is Map && state["translated"] == true;
    if (!context.mounted) return;

    final action = entryTranslationAction(
      hasSelection: hasSelection,
      translated: translated,
    );
    // Restoring only removes inserted nodes; it must work even after the user
    // has cleared the default source. Only translation actions need a source.
    if (action != EntryTranslationAction.restore &&
        !hasEntryTranslationSource) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const AiTranslateSettingsPage(),
        ),
      );
      return;
    }

    unawaited(
      SmartDialog.showLoading<void>(
        alignment: Alignment.bottomCenter,
        maskColor: Colors.transparent,
        usePenetrate: true,
        animationType: SmartAnimationType.fade,
        builder: (dialogContext) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewPaddingOf(dialogContext).bottom,
          ),
          child: const SizedBox(
            width: double.infinity,
            height: 4,
            child: LinearProgressIndicator(),
          ),
        ),
      ),
    );

    if (action == EntryTranslationAction.restore) {
      await controller.evaluateJavascript(source: restoreEntryText);
      _publishEntryPageTranslated(controller, false);
      return;
    }

    final texts = await controller.evaluateJavascript(
      source:
          "$collectEntryText(${action == EntryTranslationAction.translateSelection})",
    );
    if (texts is! List || texts.isEmpty || texts.length > 200) {
      throw StateError("No entry text");
    }
    final target = resolveTranslateTargetDefault();
    var remaining = 32000;
    for (final text in texts.cast<String>()) {
      remaining -= text.length;
      if (!context.mounted) return;
      if (remaining < 0) throw StateError("Entry too long");
    }
    if (!context.mounted) return;
    final values = await translateEntryWithSource(
      context,
      texts.cast<String>(),
      resolveEntryTranslationSourceLanguage(),
      target,
      shouldCancel: () => !context.mounted,
    );
    if (!context.mounted) return;
    final ok = await controller.evaluateJavascript(
      source:
          "window.__ciyueApplyTranslations && window.__ciyueApplyTranslations(${jsonEncode(values)})",
    );
    if (ok != true) throw StateError("Entry changed");
    _publishEntryPageTranslated(controller, true);
  } catch (e, st) {
    talker.warning("Entry translation failed: $e\n$st");
    if (context.mounted) {
      unawaited(
        ToastService.show(l.translationFailed, context, type: ToastType.error),
      );
    }
  } finally {
    unawaited(SmartDialog.dismiss());
    _entryTranslationBusy = false;
  }
}
