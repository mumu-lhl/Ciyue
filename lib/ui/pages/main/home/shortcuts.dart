import "dart:async";
import "dart:convert";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart";
import "package:ciyue/services/lookup_popup.dart";
import "package:ciyue/ui/core/e_ink.dart";
import "package:ciyue/ui/core/search_bar.dart";
import "package:ciyue/ui/core/word_display/buttons.dart";
import "package:ciyue/ui/core/word_display/content_scale_script.dart";
import "package:ciyue/ui/core/word_display/entry_pager.dart";
import "package:ciyue/ui/core/word_display/utils.dart";
import "package:ciyue/utils.dart";
import "package:ciyue/viewModels/home.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

/// The number keys, in the order they appear on a keyboard.
const _digitKeys = <LogicalKeyboardKey>[
  LogicalKeyboardKey.digit0,
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];

/// Keys that only ever modify another key, left and right variants included.
///
/// Not `const`: [LogicalKeyboardKey] overrides `==`, which constant sets
/// reject.
final Set<LogicalKeyboardKey> _modifierKeys = {
  LogicalKeyboardKey.control,
  LogicalKeyboardKey.controlLeft,
  LogicalKeyboardKey.controlRight,
  LogicalKeyboardKey.shift,
  LogicalKeyboardKey.shiftLeft,
  LogicalKeyboardKey.shiftRight,
  LogicalKeyboardKey.alt,
  LogicalKeyboardKey.altLeft,
  LogicalKeyboardKey.altRight,
  LogicalKeyboardKey.meta,
  LogicalKeyboardKey.metaLeft,
  LogicalKeyboardKey.metaRight,
};

/// The shortcuts the home page binds.
///
/// Both the Flutter focus tree and the key bridge of the entry WebView run
/// this table. An Android WebView holds the native focus and never lets
/// Flutter see the keys, so the bridge has to reach the same actions by
/// itself instead of relying on [CallbackShortcuts].
///
/// Esc is the exception: a physical key belongs to [SearchEscapeCloser]'s
/// global handler, which owns the focus hand-off. Binding it in the focus
/// tree too runs the hand-off twice — on a page without a WebView the tree
/// is alive, so both handlers fire and the second closes the search view the
/// first one just opened. Only the bridge, standing in for keys the WebView
/// swallowed, needs its own Esc binding.
Map<SingleActivator, VoidCallback> homeShortcutBindings(
  WidgetRef ref,
  BuildContext context, {
  bool forGlobalHandler = false,
  bool forBridge = false,
}) {
  final homeModel = ref.read(homeModelProvider);
  final history = ref.read(historyModelProvider).history;
  final activeWord =
      homeModel.selectedWord ?? (history.isEmpty ? null : history.first.word);

  void selectNextHistory() {
    if (!homeModel.searchBarFocusNode.hasFocus) {
      _selectAdjacentHistory(ref, homeModel, 1);
    }
  }

  void selectPreviousHistory() {
    if (!homeModel.searchBarFocusNode.hasFocus) {
      _selectAdjacentHistory(ref, homeModel, -1);
    }
  }

  void toggleSearchPane() {
    if (!useDesktopLayout(context)) return;
    final paneSettings = ref.read(settingsProvider);
    unawaited(paneSettings.setShowSearchPane(!paneSettings.showSearchPane));
  }

  return {
    const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
      _focusNode(_nearestSearchNode(ref));
    },
    // Toggles the split view's search pane, the way a sidebar key does
    // elsewhere. Only the wide layout has one, so on every other layout the
    // key does nothing instead of toggling a setting nobody can see.
    //
    // Ctrl+B is a text-field command on Linux (caret left); like Ctrl+F above,
    // this table sits nearer the focus than the text-editing shortcuts and
    // wins. Ctrl+F already takes the symmetric key from that set.
    // Focus tree and key bridge, but not the global handler. Unlike the page
    // keys below, the WebView has no native behaviour for this one, so the
    // bridge has to carry it while an entry is being read; the global handler
    // is left out because it also sees every press the focus tree sees, and a
    // toggle applied twice puts the pane straight back.
    if (!forGlobalHandler)
      const SingleActivator(LogicalKeyboardKey.keyB, control: true):
          toggleSearchPane,
    const SingleActivator(LogicalKeyboardKey.keyT, control: true):
        homeModel.newTab,
    const SingleActivator(LogicalKeyboardKey.keyW, control: true): () {
      if (homeModel.tabs.isNotEmpty && homeModel.activeTabIndex >= 0) {
        homeModel.closeTab(homeModel.activeTabIndex);
      }
    },
    const SingleActivator(LogicalKeyboardKey.tab, control: true):
        homeModel.nextTab,
    const SingleActivator(LogicalKeyboardKey.tab, control: true, shift: true):
        homeModel.previousTab,
    // Alt is the modifier the desktop environments leave alone here: macOS
    // Mission Control takes Ctrl+Up/Down, and window tiling takes
    // Super/Win+Up/Down on KDE, GNOME and Windows. Option+Up/Down is only a
    // text-field command (paragraph start/end), which the focus guards and
    // the global handler already leave to the field.
    const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true):
        selectNextHistory,
    const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true):
        selectPreviousHistory,
    const SingleActivator(LogicalKeyboardKey.keyR, control: true): () {
      if (activeWord != null && activeWord.isNotEmpty) {
        unawaited(playWordPronunciation(context, activeWord));
      }
    },
    // Browser-like history navigation. The plain arrows belong to the entry
    // (scrolling, moving the caret) and the WebView keeps them for itself.
    const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
        homeModel.goBack,
    const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true):
        homeModel.goForward,
    // Esc is only replayed here for a WebView that swallowed the key; see the
    // note on [homeShortcutBindings]. The bare page keys belong to the WebView
    // and to text fields, so the global handler leaves them alone.
    if (forBridge)
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          _toggleSearchFocus(ref),
    if (!forGlobalHandler)
      const SingleActivator(LogicalKeyboardKey.pageDown): () =>
          _pageEntry(ref, "PageDown"),
    if (!forGlobalHandler)
      const SingleActivator(LogicalKeyboardKey.pageUp): () =>
          _pageEntry(ref, "PageUp"),
    const SingleActivator(LogicalKeyboardKey.pageDown, control: true):
        homeModel.nextTab,
    const SingleActivator(LogicalKeyboardKey.pageUp, control: true):
        homeModel.previousTab,
    const SingleActivator(
      LogicalKeyboardKey.keyS,
      control: true,
      shift: true,
    ): () =>
        unawaited(ref.read(audioModelProvider).stopAudio()),
    const SingleActivator(LogicalKeyboardKey.equal, control: true): () =>
        changeContentScale(ref.read(settingsProvider), 0.1),
    const SingleActivator(
      LogicalKeyboardKey.equal,
      control: true,
      shift: true,
    ): () =>
        changeContentScale(ref.read(settingsProvider), 0.1),
    const SingleActivator(LogicalKeyboardKey.minus, control: true): () =>
        changeContentScale(ref.read(settingsProvider), -0.1),
    const SingleActivator(LogicalKeyboardKey.digit0, control: true): () =>
        resetContentScale(ref.read(settingsProvider)),
    ..._dictionaryTabShortcuts(ref, homeModel),
    ..._groupShortcuts(ref),
  };
}

/// Runs one shortcut action per physical key press.
///
/// A platform view can hand the same press to both the global key handler and
/// the WebView bridge, so both entry points meet here. Key repeats are not
/// de-duplicated: holding a key down must keep stepping.
class ShortcutDispatcher {
  String? _lastSignature;
  DateTime? _lastAt;

  bool dispatch(
    Map<SingleActivator, VoidCallback> bindings,
    SingleActivator activator, {
    bool isRepeat = false,
  }) {
    final action = shortcutActionFor(bindings, activator);
    if (action == null) return false;
    if (!isRepeat) {
      final signature = _signature(activator);
      final now = DateTime.now();
      final lastAt = _lastAt;
      if (signature == _lastSignature &&
          lastAt != null &&
          now.difference(lastAt).inMilliseconds < 100) {
        return true;
      }
      _lastSignature = signature;
      _lastAt = now;
    }
    action();
    return true;
  }

  String _signature(SingleActivator a) =>
      "${a.trigger.keyId}:${a.control}:${a.alt}:${a.shift}:${a.meta}";
}

final shortcutDispatcher = ShortcutDispatcher();

/// Runs the home shortcuts from the Flutter focus tree and, as a fallback,
/// from the global key stream.
///
/// [CallbackShortcuts] needs a focused Flutter widget behind it. A native
/// WebView can take that focus and leave the tree deaf to keys, so the global
/// handler covers the same table without waiting for focus. Bare page keys and
/// Esc stay out of the global table: the former belong to the WebView, the
/// latter already has SearchEscapeCloser's own global handler.
class HomeShortcuts extends ConsumerStatefulWidget {
  final Widget child;

  const HomeShortcuts({super.key, required this.child});

  @override
  ConsumerState<HomeShortcuts> createState() => _HomeShortcutsState();
}

class _HomeShortcutsState extends ConsumerState<HomeShortcuts> {
  late final bool Function(KeyEvent) _handler;

  @override
  void initState() {
    super.initState();
    _handler = _handleGlobalKey;
    HardwareKeyboard.instance.addHandler(_handler);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handler);
    super.dispose();
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    // A modifier on its own is never a shortcut, and `SingleActivator` asserts
    // that its trigger is not one: building it from a Ctrl press would throw in
    // debug builds instead of ignoring the key.
    if (_modifierKeys.contains(event.logicalKey)) return false;
    if (!mounted) return false;
    // Text fields keep their own combinations (^T / ^W on macOS, for
    // example), and a focused Flutter widget is served by CallbackShortcuts.
    if (_isTypingInAField()) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final keyboard = HardwareKeyboard.instance;
    final activator = SingleActivator(
      event.logicalKey,
      control: keyboard.isControlPressed,
      alt: keyboard.isAltPressed,
      shift: keyboard.isShiftPressed,
      meta: keyboard.isMetaPressed,
    );
    return shortcutDispatcher.dispatch(
      homeShortcutBindings(ref, context, forGlobalHandler: true),
      activator,
      isRepeat: event is KeyRepeatEvent,
    );
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: homeShortcutBindings(ref, context),
    child: widget.child,
  );
}

/// Moves the focus into the inline search box.
///
/// The search view is a route of its own, and opening it here would take the
/// focus out of the home page, where the shortcuts live. Typing opens it the
/// normal way.
///
void _focusNode(FocusNode node, {bool selectAll = false}) {
  talker.info(
    "focusNode: attached=${node.context != null} selectAll=$selectAll",
  );
  // Run after the current key event has been dispatched: the text field's
  // dismiss intent can otherwise unfocus the box right after this returns.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!node.hasFocus) {
      FocusManager.instance.primaryFocus?.unfocus();
      node.requestFocus();
    }
    talker.info(
      "focusNode frame: attached=${node.context != null} "
      "hasFocus=${node.hasFocus}",
    );
    if (selectAll) {
      // The focus node only gets a context once the field is focused, so the
      // selection has to wait for the next frame as well.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        selectAllTextInField(node);
      });
      WidgetsBinding.instance.scheduleFrame();
    }
  });
  // A key press on an idle page schedules no frame of its own, and a
  // post-frame callback only runs when a frame is actually drawn. Without
  // this, Esc could leave the focus where it was until something else
  // rebuilt the window.
  WidgetsBinding.instance.scheduleFrame();
}

void _focusNodeAndSelectAll(FocusNode node) {
  _focusNode(node, selectAll: true);
}

/// Moves the focus between the search box and the entry.
///
/// The first Esc focuses the box and selects its text; the next one hands the
/// focus back to the entry, so the same key walks between the two places a
/// reader moves in.
void _toggleSearchFocus(WidgetRef ref) {
  final activeController = activeSearchController;
  if (activeController != null &&
      activeController.isAttached &&
      activeController.isOpen) {
    activeController.closeView(null);
    return;
  }
  final homeModel = ref.read(homeModelProvider);
  if (homeModel.searchController.isAttached &&
      homeModel.searchController.isOpen) {
    homeModel.searchController.closeView(null);
    return;
  }
  // The box the reader last used may be the home page's or the entry page's;
  // both register themselves here when they take the focus.
  final focused = activeSearchFocusNode;
  talker.info(
    "esc toggle: focused=${focused?.hasFocus} dict=$activeEntryDictId",
  );
  if (focused != null && focused.hasFocus) {
    focused.unfocus();
    focusActiveEntrySoon();
    return;
  }
  final target = _nearestSearchNode(ref);
  _focusNodeAndSelectAll(target);
}

/// The search box the reader means.
///
/// The home page has two of them: the one in the left column and the one in
/// the title bar of the entry. The one the reader used last is the one they
/// mean, so that is where the focus goes. Only when none of them has been
/// touched yet does it fall back to the box the page on screen owns.
FocusNode _nearestSearchNode(WidgetRef ref) {
  final active = activeSearchFocusNode;
  if (active != null) return active;
  final page = pageSearchFocusNode;
  if (page != null) return page;
  return ref.read(homeModelProvider).searchBarFocusNode;
}

/// Whether the reader is typing in a text field.
///
/// The search box of the entry has its own field, and the one of the home
/// page another one, so a shortcut that would steal the focus cannot ask a
/// fixed node: it has to look at where the focus actually is.
bool _isTypingInAField() {
  final primary = FocusManager.instance.primaryFocus;
  if (primary == null) return false;
  final context = primary.context;
  if (context == null) return false;
  return context.widget is EditableText;
}

/// Moves the selected word through the history by [delta] entries.
///
/// The plain arrow keys are left to Flutter's focus traversal, so this lives
/// on `Ctrl`+`↑`/`Ctrl`+`↓`.
void _selectAdjacentHistory(WidgetRef ref, HomeModel homeModel, int delta) {
  final history = ref.read(historyModelProvider).history;
  if (history.isEmpty) return;

  final currentWord = homeModel.selectedWord ?? history.first.word;
  final currentIndex = history.indexWhere((item) => item.word == currentWord);

  int newIndex;
  if (currentIndex == -1) {
    newIndex = delta > 0 ? 0 : history.length - 1;
  } else {
    newIndex = (currentIndex + delta).clamp(0, history.length - 1);
  }

  homeModel.selectedWord = history[newIndex].word;
}

/// Binds `Alt`+0..9 and `Alt`+PgUp/PgDn to the dictionary tabs of the entry.
///
/// The tabs live inside the entry page, but the shortcut has to sit next
/// to the other app-level ones so that it works wherever the focus is.
/// The entry registers its tab controller, which is where the action ends
/// up.
///
/// `Alt`+0 jumps to the AI explanation, `Alt`+1..9 to the first nine
/// dictionaries, and `Alt`+PgUp/PgDn step to the neighbouring tab. A key
/// that names no tab does nothing: in the expansion layout there are no
/// tabs at all, and a number past the last dictionary has nowhere to go.
Map<SingleActivator, VoidCallback> _dictionaryTabShortcuts(
  WidgetRef ref,
  HomeModel homeModel,
) {
  final shortcuts = <SingleActivator, VoidCallback>{};
  for (var number = 0; number < _digitKeys.length; number++) {
    shortcuts[SingleActivator(_digitKeys[number], alt: true)] = () {
      // Typing in any search box must not jump to another dictionary. The
      // reader may be in the entry's own box, not in the one of the home
      // page, so the check follows the focus instead of a fixed node.
      if (_isTypingInAField()) return;

      final tabController = dictTabController;
      if (tabController == null) return;

      final settings = ref.read(settingsProvider);
      final showAIExplain = isAiExplainWordEnabled(settings);
      final dictionaryCount = tabController.length - (showAIExplain ? 1 : 0);
      final index = dictTabIndexForNumber(
        number: number,
        aiExplainWord: showAIExplain,
        dictionaryCount: dictionaryCount,
      );
      if (index == null) return;
      _animateToDictTab(index);
    };
  }
  shortcuts[const SingleActivator(LogicalKeyboardKey.pageUp, alt: true)] = () =>
      _stepDictTab(-1);
  shortcuts[const SingleActivator(
    LogicalKeyboardKey.pageDown,
    alt: true,
  )] = () =>
      _stepDictTab(1);
  return shortcuts;
}

void _animateToDictTab(int index) {
  final tabController = dictTabController;
  if (tabController == null) return;
  try {
    // An e-ink panel would show the whole swipe as ghosting, so the tab is
    // switched in a single frame instead.
    if (eInkMotionless) {
      tabController.index = index;
      return;
    }
    tabController.animateTo(index);
  } catch (_) {
    // The tab bar was torn down between the check and the call.
  }
}

void _stepDictTab(int step) {
  if (_isTypingInAField()) return;
  final tabController = dictTabController;
  if (tabController == null) return;
  final index = adjacentDictTabIndex(
    current: tabController.index,
    length: tabController.length,
    step: step,
  );
  if (index == null) return;
  _animateToDictTab(index);
}

/// Binds `Ctrl`+` and `Ctrl`+1..9 to the dictionary groups.
///
/// The groups are numbered by the position they are listed in, so `Ctrl`+`
/// reaches the first one -- the default group -- and `Ctrl`+1..9 the
/// second to the tenth. A number past the last group does nothing.
Map<SingleActivator, VoidCallback> _groupShortcuts(WidgetRef ref) {
  final shortcuts = <SingleActivator, VoidCallback>{
    const SingleActivator(LogicalKeyboardKey.backquote, control: true): () =>
        _switchToGroup(ref, 1),
  };
  for (var number = 1; number < _digitKeys.length; number++) {
    shortcuts[SingleActivator(_digitKeys[number], control: true)] = () =>
        _switchToGroup(ref, number + 1);
  }
  return shortcuts;
}

void _switchToGroup(WidgetRef ref, int position) {
  unawaited(ref.read(dictManagerModelProvider).switchToGroupAt(position));
}

/// Pages the entry by one screen.
///
/// In the expansion layout the WebView is as tall as its content and has
/// nothing of its own to scroll, so the outer scroll container has to do it.
/// In the tab layout the WebView scrolls on its own: it is left to do that
/// until screen paging takes the key over, and then the pager of the page
/// moves it a screen at a time instead.
void _pageEntry(WidgetRef ref, String key) {
  final settings = ref.read(settingsProvider);
  if (!settings.screenPaging &&
      settings.dictionarySwitchStyle != DictionarySwitchStyle.expansion) {
    return;
  }
  unawaited(pageActiveEntry(key == "PageUp" ? -1 : 1));
}

/// The activator a key bridge message names, or null when the code is not
/// bound or the message is malformed.
///
/// The bridge script sends the DOM `code` plus the modifier state, so the
/// bridge can reach the same table [homeShortcutBindings] builds.
SingleActivator? bridgeShortcutActivator(String payload) {
  Object? data;
  try {
    data = jsonDecode(payload);
  } on FormatException {
    return null;
  }
  if (data is! Map) return null;
  final key = _logicalKeyForCode(data["code"]?.toString() ?? "");
  if (key == null) return null;
  return SingleActivator(
    key,
    control: data["ctrl"] == true,
    alt: data["alt"] == true,
    shift: data["shift"] == true,
    meta: data["meta"] == true,
  );
}

/// The action bound to [activator], matched by its keys.
///
/// [SingleActivator] has no value equality, so a constructed activator can
/// never find its binding with a map lookup.
VoidCallback? shortcutActionFor(
  Map<SingleActivator, VoidCallback> bindings,
  SingleActivator activator,
) {
  for (final entry in bindings.entries) {
    final candidate = entry.key;
    if (candidate.trigger == activator.trigger &&
        candidate.control == activator.control &&
        candidate.alt == activator.alt &&
        candidate.shift == activator.shift &&
        candidate.meta == activator.meta) {
      return entry.value;
    }
  }
  return null;
}

/// The key a DOM `KeyboardEvent.code` names, or null for a code the home page
/// does not bind.
LogicalKeyboardKey? _logicalKeyForCode(String code) {
  switch (code) {
    case "KeyB":
      return LogicalKeyboardKey.keyB;
    case "KeyF":
      return LogicalKeyboardKey.keyF;
    case "KeyG":
      return LogicalKeyboardKey.keyG;
    case "KeyT":
      return LogicalKeyboardKey.keyT;
    case "KeyW":
      return LogicalKeyboardKey.keyW;
    case "KeyR":
      return LogicalKeyboardKey.keyR;
    case "KeyS":
      return LogicalKeyboardKey.keyS;
    case "Tab":
      return LogicalKeyboardKey.tab;
    case "PageUp":
      return LogicalKeyboardKey.pageUp;
    case "PageDown":
      return LogicalKeyboardKey.pageDown;
    case "ArrowUp":
      return LogicalKeyboardKey.arrowUp;
    case "ArrowDown":
      return LogicalKeyboardKey.arrowDown;
    case "ArrowLeft":
      return LogicalKeyboardKey.arrowLeft;
    case "ArrowRight":
      return LogicalKeyboardKey.arrowRight;
    case "Escape":
      return LogicalKeyboardKey.escape;
    case "Backquote":
      return LogicalKeyboardKey.backquote;
    case "Digit0":
      return LogicalKeyboardKey.digit0;
    case "Digit1":
      return LogicalKeyboardKey.digit1;
    case "Digit2":
      return LogicalKeyboardKey.digit2;
    case "Digit3":
      return LogicalKeyboardKey.digit3;
    case "Digit4":
      return LogicalKeyboardKey.digit4;
    case "Digit5":
      return LogicalKeyboardKey.digit5;
    case "Digit6":
      return LogicalKeyboardKey.digit6;
    case "Digit7":
      return LogicalKeyboardKey.digit7;
    case "Digit8":
      return LogicalKeyboardKey.digit8;
    case "Digit9":
      return LogicalKeyboardKey.digit9;
  }
  return null;
}

/// Handles Esc for one page: closes the search view, moves the focus into the
/// page's search box, or hands it back to the entry.
///
/// The search view is a route of its own: it sits above the page's
/// [CallbackShortcuts] and does not handle Esc itself, so once it was opened
/// the key could neither dismiss it nor reach the shortcuts behind it.
///
/// The page passes the search box it owns: the home page's sits in the split
/// view, an entry page's in its title bar. Only the page on top handles the
/// key, so a pushed entry page is never steered by the home page below it.
class SearchEscapeCloser extends ConsumerStatefulWidget {
  final Widget child;
  final FocusNode? focusNode;
  final SearchController? controller;

  const SearchEscapeCloser({
    super.key,
    required this.child,
    this.focusNode,
    this.controller,
  });

  @override
  ConsumerState<SearchEscapeCloser> createState() => _SearchEscapeCloserState();
}

class _SearchEscapeCloserState extends ConsumerState<SearchEscapeCloser> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.escape) return false;
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return false;
    }
    if (!mounted) return false;
    // The lookup popup is a second window on top of the main window, so
    // Esc closes it wherever the focus is. This global handler runs first
    // engine-wide and claims the event, so without this the popup's own
    // Esc handler never sees the press.
    if (LookupPopupService.instance.isVisible) {
      LookupPopupService.instance.hide();
      return true;
    }
    // The suggestion view is a route of its own, and `SearchController.isOpen`
    // is still false while that route is opening: Esc used to miss the view and
    // move the focus into the box instead, so the reader had to press it twice
    // to close the list. Closing the route itself always works.
    if (searchSuggestionViewOpen) {
      searchSuggestionViewOpen = false;
      // Hand the focus back before the view goes: the entry's own search box
      // reopens its view as soon as it is focused, so a box that kept the
      // focus would bring the list straight back.
      FocusManager.instance.primaryFocus?.unfocus();
      // `closeView` pops the route through the anchor that owns it, which is
      // the only navigator guaranteed to be the one the view was pushed onto.
      final ctrl = activeSearchController ?? widget.controller;
      if (ctrl != null && ctrl.isAttached) {
        ctrl.closeView(null);
      }
      return true;
    }
    final homeModel = ref.read(homeModelProvider);
    final controller = widget.controller ?? homeModel.searchController;
    final node = widget.focusNode ?? _nearestSearchNode(ref);
    final activeController = activeSearchController;
    if (activeController != null &&
        activeController.isAttached &&
        activeController.isOpen) {
      activeController.closeView(null);
      return true;
    }
    if (controller.isAttached && controller.isOpen) {
      controller.closeView(null);
      return true;
    }
    // The text field swallows Escape (DoNothingAndStopPropagation), so the
    // press has to be handled here rather than in CallbackShortcuts. The
    // focus may also have moved to the app bar, so do not require it on the
    // search box.
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    final focused = activeSearchFocusNode;
    talker.info(
      "esc handler: focused=${focused?.hasFocus} dict=$activeEntryDictId "
      "active=${activeController?.isOpen}/${activeController?.isAttached} "
      "own=${controller.isOpen}/${controller.isAttached}",
    );
    if (focused != null && focused.hasFocus) {
      focused.unfocus();
      focusActiveEntrySoon();
    } else {
      _focusNodeAndSelectAll(node);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
