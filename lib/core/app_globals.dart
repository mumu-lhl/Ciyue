import "package:ciyue/database/app/app.dart";
import "package:ciyue/ui/core/word_display/entry_pager.dart";
import "package:ciyue/database/app/daos.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_tts/flutter_tts.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:talker_flutter/talker_flutter.dart";

late final Color? accentColor;
final AppDatabase mainDatabase = appDatabase();
late final PackageInfo packageInfo;
late final SharedPreferencesWithCache prefs;

/// Rebuilds the app shell so the settings that live in `MaterialApp` itself —
/// theme, locale, the e-ink page transitions — take effect.
///
/// The shell installs the real callback when it mounts. A lookup can arrive
/// before that: the floating engine installs its method-channel handler ahead
/// of `runApp` and immediately consumes a pending request. Dropping the call
/// is right there, because the shell has not read any of these values yet.
VoidCallback refreshAll = _noopRefresh;

void _noopRefresh() {}

late final FlutterTts flutterTts;
String searchWordFromProcessText = "";

/// Set by the desktop `--no-tts` option. Only affects the current process,
/// so the user's saved pronunciation settings are left untouched.
bool ttsDisabledByCommandLine = false;

// Each FlutterEngine has its own isolate, so this flag identifies the current
// engine rather than the whole Android process.
bool runningInFloatingWindow = false;

// The shortcut that switches dictionaries lives in the home page, outside
// the entry, so it needs a way to reach the tab bar's controller. The entry
// sets it while the tab layout is on screen and clears it when it leaves.
TabController? dictTabController;

// The expansion layout's scroll controller lives in the entry page, while
// the shortcut that pages it sits in the home page, so the entry registers
// its pager with the registry in entry_pager.dart instead.

// The search box the reader last put the cursor in.
FocusNode? activeSearchFocusNode;
SearchController? activeSearchController;

// `SearchController.isOpen` cannot answer this while the view is opening, so
// Esc used to need two presses: the first one missed the open view and moved
// the focus into the box instead. The view reports itself here.
bool searchSuggestionViewOpen = false;

// Set when a temporary overlay (e.g. the ⋮ overflow menu) takes focus so that
// returning focus to the search box on close does not auto-open the suggestion
// view over whatever the overlay launched (a bottom sheet, dialog, etc.).
// Consumed once by the next focus gain in _onFocusChanged.
bool suppressSearchSuggestionAutoOpen = false;

// The search box the page on screen owns. The key bridge has no page context
// of its own, so Esc from an entry has to reach the right box through this.
FocusNode? pageSearchFocusNode;

// Switches to the translate tab and seeds its input with selected entry text.
// Installed by the main shell; entry context menus call it without needing a
// reference to the main page.
void Function(String)? openTranslateWithText;

// Reading mode's key bindings, while the reading tab is on screen.
//
// The bridge in the entry WebView has no page context: on Android, and while a
// platform view holds the native focus, Flutter never sees the key, so the
// bridge replays it. It looks here first and only then falls back to the home
// page's table — that is what keeps the arrow keys turning entries instead of
// opening history.
Map<SingleActivator, VoidCallback>? readingShortcutBindings;

// The entry WebViews that can take the focus back, keyed by the state object
// that owns them: two entries showing the same dictionary must not collide.
final Map<
  Object,
  ({int Function() dictId, bool Function() isCurrent, void Function() focus})
>
entryFocusTargets = {};

int? _activeEntryDictId;

/// The paging registry needs to know when this changes: the neighbouring
/// dictionary tabs stay alive, so the pager the buttons must talk to is the
/// one of the dictionary that is actually visible.
int? get activeEntryDictId => _activeEntryDictId;
set activeEntryDictId(int? value) {
  if (_activeEntryDictId == value) return;
  _activeEntryDictId = value;
  setActiveEntryDict(value);
}

// The TabBarView keeps the neighbouring dictionary pages alive, so simply
// asking the last created WebView would hand the focus to an off-screen tab.
// The tab controller records which dictionary is on screen, and this picks its
// WebView.
void focusActiveEntry() {
  final dictId = activeEntryDictId;
  talker.info(
    "focusActiveEntry: dict=$dictId targets=${entryFocusTargets.length}",
  );
  if (dictId == null) return;
  final current = entryFocusTargets.values.where(
    (target) => target.dictId() == dictId && target.isCurrent(),
  );
  if (current.isNotEmpty) {
    talker.info("focusActiveEntry: current=${current.length}");
    current.last.focus();
    return;
  }
  final matches = entryFocusTargets.values.where(
    (target) => target.dictId() == dictId,
  );
  if (matches.isNotEmpty) {
    talker.info("focusActiveEntry: off-route=${matches.length}");
    matches.last.focus();
  }
}

/// Gives the focus back to the entry after the current focus change settles.
///
/// The unfocus and the WebView focus request can land in the same frame, so
/// the request is repeated once after the frame. Frames are used rather than a
/// timer so widget tests do not leave a pending timer behind.
void focusActiveEntrySoon() {
  focusActiveEntry();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    focusActiveEntry();
  });
}

List<dynamic> ttsEngines = [];
final List<dynamic> ttsLanguages = [];
String? windowsWebview2Directory;

final dictGroupDao = DictGroupDao(mainDatabase);
final dictionaryListDao = DictionaryListDao(mainDatabase);
final hunspellSourceDao = HunspellSourceDao(mainDatabase);
final historyDao = HistoryDao(mainDatabase);
final mddAudioListDao = MddAudioListDao(mainDatabase);
final mddAudioResourceDao = MddAudioResourceDao(mainDatabase);
final wordbookDao = WordbookDao(mainDatabase);
final wordbookTagsDao = WordbookTagsDao(mainDatabase);
final flashcardDao = FlashcardDao(mainDatabase);
final writingCheckHistoryDao = WritingCheckHistoryDao(mainDatabase);
final translateHistoryDao = TranslateHistoryDao(mainDatabase);
final storeInstalledItemDao = StoreInstalledItemDao(mainDatabase);

final talker = TalkerFlutter.init();
