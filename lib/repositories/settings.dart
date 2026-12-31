import "dart:async";
import "dart:convert";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/models/ai/ai.dart";
import "package:ciyue/models/audio.dart";
import "package:ciyue/models/hunspell.dart";
import "package:ciyue/models/search_mode.dart";
import "package:ciyue/models/store.dart";
import "package:material_ui/material_ui.dart";

final settings = Settings();

enum EntryDirection { auto, rtl, ltr }

enum TabBarPosition { top, bottom }

enum DictionarySwitchStyle { expansion, tag }

/// How the dictionary name in an expansion panel is drawn.
enum PanelHeaderStyle { plain, primaryText, tintedBackground }

/// Which side the dictionary name in an expansion panel sits on.
enum PanelHeaderAlignment { left, right }

/// How many rows the phone-sized entry bottom bar uses for its actions.
enum MobileToolbarPreset { bottomSingle, bottomDouble }

/// Where the bookmark and entry-translation buttons sit on a phone-sized entry
/// page: draggable floating buttons over the entry, or items in the bottom
/// bar's overflow menu.
enum EntrySecondaryActionsPlacement { floating, overflow }

/// What a mouse gesture in the entry does. The dictionary tabs only exist in
/// the tab layout, so that action falls back to word tabs in the expansion
/// layout.
enum MouseGestureAction { off, dictionaryTabs, wordTabs }

enum UpdateChannel {
  stable,

  /// Beta/Alpha prereleases (excludes nightly builds).
  preview,

  /// Nightly builds (bleeding edge).
  nightly,
}

/// The range the dictionary entry content can be zoomed to.
const minContentScale = 0.5;
const maxContentScale = 2.0;

double clampContentScale(double value) =>
    value.clamp(minContentScale, maxContentScale).toDouble();

class Settings extends ChangeNotifier {
  // Deliberately does not call super.dispose(): the app uses a single
  // process-lifetime [settings] singleton, which is also what
  // `settingsProvider` exposes. Riverpod's ChangeNotifierProvider disposes
  // its notifier when the provider scope tears down; disposing the shared
  // singleton here would break every later scope
  // ("A Settings was used after being disposed").
  @override
  // ignore: must_call_super
  void dispose() {}

  late bool autoExport;
  late String exportFileName;
  late String? exportDirectory;
  late String? exportPath;

  /// Notify listeners that settings have changed. Use when a field is
  /// modified directly (bypassing a setter).
  void refresh() => notifyListeners();

  late ThemeMode themeMode;
  late bool enableDynamicColor;
  late bool pureBlackDarkMode;

  /// Whether the app runs in e-ink mode: no motion and static indicators.
  /// Screen paging is controlled separately by [screenPaging].
  late bool eInkMode;

  /// Whether entry pages are paged a screen at a time, including the on-screen
  /// paging buttons and the hardware volume/page keys.
  late bool screenPaging;
  late Color themeSeedColor;
  late String dictionaryCustomCss;
  late Color? dictionaryBackgroundColor;
  late bool dictionaryDarkReaderEnabled;
  String? language;
  late bool searchBarInAppBar;
  late TabBarPosition tabBarPosition;
  late bool showSidebarIcon;

  /// Whether the compact home app bar shows the current dictionary group
  /// name next to the sidebar icon. Only applies when [showSidebarIcon] is on.
  late bool showGroupNameInAppBar;
  late bool showSearchPane;
  late double searchPaneWidth;
  late bool showMoreOptionsButton;

  /// Whether the home page action chips show their labels next to the icons.
  late bool showActionButtonLabels;
  late bool showSearchBarInWordDisplay;

  /// Whether an entry page offers "read from here", which switches to reading
  /// mode with that dictionary and word as the starting point.
  late bool showReadFromHereButton;

  /// Whether reading mode steps over entries whose content is only a redirect
  /// to another headword. Off by default: a dictionary made entirely of
  /// index entries would read as a blank page with it on.
  late bool skipAliasEntries;
  late DictionarySwitchStyle dictionarySwitchStyle;
  late PanelHeaderStyle panelHeaderStyle;
  late PanelHeaderAlignment panelHeaderAlignment;
  late MobileToolbarPreset mobileToolbarPreset;
  late EntrySecondaryActionsPlacement entrySecondaryActionsPlacement;

  /// Whether the phone-sized entry bottom bar shows the new-tab button and
  /// the tab count. Readers who never want more than one tab can hide them;
  /// the controls only matter for managing a multi-tab session.
  late bool showMobileTabControls;
  late MouseGestureAction rockerGestureAction;
  late MouseGestureAction wheelGestureAction;

  /// How the search bar matches the query against headwords.
  late SearchMode searchMode;

  late bool autoRemoveSearchWord;
  bool tapToLookup = false;

  Future<void> setTapToLookup(bool value) async {
    tapToLookup = value;
    notifyListeners();
    await prefs.setBool("tapToLookup", value);
  }

  late bool autoFocusSearch;

  late bool secureScreen;

  late bool notification;

  late bool autoUpdate;
  late bool enableHistory;
  late UpdateChannel updateChannel;
  late bool skipTaggedWord;
  late bool advance;

  late bool enableHunspellMorphology;
  late HunspellLookupMode hunspellLookupMode;

  late bool storeOfficialCatalogEnabled;
  late List<StoreCatalogSource> storeCustomCatalogSources;
  late StoreMirrorMode storeMirrorMode;
  late String storeCustomMirrorPrefix;

  late String aiProvider;
  late bool aiExplainWord;

  /// Whether the AI page waits for an explicit tap before requesting a word
  /// explanation. Cached explanations are still shown on tap.
  late bool aiExplainWordManual;

  /// Where the fallback source language comes from: "fixed" uses
  /// [aiExplainSourceLanguage], "groupName" infers it from the active
  /// dictionary group's name.
  late String aiExplainSourceLanguageMode;

  /// Global fallback source language for AI word explanations. "auto" lets
  /// the model detect it from the word itself.
  late String aiExplainSourceLanguage;

  /// Whether AI word explanations are requested as structured data
  /// (JSON) and rendered natively, instead of markdown text.
  late bool aiExplainStructured;
  Map<String, Map<String, dynamic>> aiProviderConfigs = {};
  Map<String, List<Map<String, String>>> aiProviderFetchedModels = {};

  late String? ttsEngine;
  late String? ttsLanguage;

  /// TTS voices kept at hand for quick switching from the word page.
  /// [ttsLanguage] is the voice in use; this list is the pool it can be
  /// switched to. Settings that predate this field start empty and the UI
  /// seeds them from [ttsLanguage].
  List<String> ttsLanguageFavorites = [];

  /// Linux-only voice id for the native Linux TTS backends
  /// (speech-dispatcher / espeak-ng). Kept separate from
  /// [ttsLanguage]: that is a flutter_tts language tag on other
  /// platforms, while this is a backend voice id (an espeak voice
  /// name or a speech-dispatcher voice name). Null means "use the
  /// default voice for [ttsLanguage]".
  late String? linuxTtsVoice;
  late double ttsSpeechRate;
  late double ttsPitch;
  late PronunciationMode pronunciationMode;

  late bool wiktionaryPronunciationEnabled;
  late bool forvoPronunciationEnabled;
  late String wiktionaryPronunciationLanguage;
  late String forvoPronunciationLanguage;

  /// Zoom applied to the dictionary entry content only. The rest of the app
  /// keeps its normal size.
  EntryDirection entryDirection = EntryDirection.auto;
  late double contentScale;

  late String translationProvider;
  late String? deeplxUrl;
  late bool isRichOutput;

  // API keys for key-based translation sources.
  late String? deeplApiKey;
  late String? googleCloudApiKey;
  late String? azureApiKey;
  late String? azureRegion;
  late String? yandexApiKey;
  late String? yandexFolderId;

  late bool enableTranslationHistory;
  late bool enableWritingCheckHistory;

  late bool launchAtStartup;

  /// Whether the user enabled the desktop-wide hotkey (Ctrl+Shift+M) that
  /// minimizes or restores the main window. Off by default: the app must not
  /// grab a system-wide key unless the user asks for it.
  late bool enableGlobalHotkey;

  /// Whether the user enabled the desktop-wide hotkey that looks up the
  /// selected text in a popup window. Off by default, same as the global
  /// hotkey above: the app must not grab a system-wide key unless the user
  /// asks for it.
  late bool enableLookupHotkey;

  /// Whether the user enabled the bubble that appears when text is selected
  /// in another app. Off by default: it watches selections system-wide.
  late bool enableLookupBubble;

  /// When the lookup bubble appears: "selection" (any selection shows it)
  /// or "modifier" (only while the [lookupBubbleModifier] key is held).
  late String lookupBubbleTrigger;

  /// The modifier key that gates the bubble when [lookupBubbleTrigger] is
  /// "modifier": "control" | "alt" | "shift".
  late String lookupBubbleModifier;

  /// App ids the lookup popup never triggers for, matched case-insensitively
  /// by the lookup exclusion service. Empty by default: nothing is excluded.
  late List<String> lookupExcludedApps;

  /// The custom lookup hotkey chord, as JSON from `HotKey.toJson`. Empty
  /// means the built-in default chord; see `LookupHotkeyService.parseChord`.
  late String lookupHotkeyChord;

  late int flashcardDailyNewLimit;

  late bool enableWebServer;
  late int webServerPort;
  late bool webServerAllowLan;

  Settings() {
    _readFromPrefs();
  }

  /// Fills every field from [prefs].
  ///
  /// Shared by the constructor and [reloadFromPrefs], so a reload cannot drift
  /// away from the initial read as fields are added.
  void _readFromPrefs() {
    launchAtStartup = prefs.getBool("launchAtStartup") ?? false;
    enableGlobalHotkey = prefs.getBool("enableGlobalHotkey") ?? false;
    enableLookupHotkey = prefs.getBool("enableLookupHotkey") ?? false;
    enableLookupBubble = prefs.getBool("enableLookupBubble") ?? false;
    // Unknown stored values fall back to the defaults rather than reaching
    // the UI or the watcher.
    final lookupBubbleTriggerValue = prefs.getString("lookupBubbleTrigger");
    lookupBubbleTrigger = switch (lookupBubbleTriggerValue) {
      "modifier" => "modifier",
      "doubleClick" => "doubleClick",
      _ => "selection",
    };
    final lookupBubbleModifierValue = prefs.getString("lookupBubbleModifier");
    lookupBubbleModifier = switch (lookupBubbleModifierValue) {
      "alt" => "alt",
      "shift" => "shift",
      _ => "control",
    };
    lookupExcludedApps = prefs.getStringList("lookupExcludedApps") ?? [];
    lookupHotkeyChord = prefs.getString("lookupHotkeyChord") ?? "";
    flashcardDailyNewLimit = prefs.getInt("flashcardDailyNewLimit") ?? 20;
    enableWebServer = prefs.getBool("enableWebServer") ?? false;
    webServerPort = prefs.getInt("webServerPort") ?? 47117;
    webServerAllowLan = prefs.getBool("webServerAllowLan") ?? false;
    autoExport = prefs.getBool("autoExport") ?? false;
    exportFileName = prefs.getString("exportFileName") ?? "ciyue";
    exportDirectory = prefs.getString("exportDirectory");
    exportPath = prefs.getString("exportPath");

    autoRemoveSearchWord = prefs.getBool("autoRemoveSearchWord") ?? false;
    tapToLookup = prefs.getBool("tapToLookup") ?? false;
    autoFocusSearch = prefs.getBool("autoFocusSearch") ?? false;

    secureScreen = prefs.getBool("secureScreen") ?? false;

    language = prefs.getString("language") ?? "system";
    enableDynamicColor = prefs.getBool("enableDynamicColor") ?? true;
    pureBlackDarkMode = prefs.getBool("pureBlackDarkMode") ?? false;
    final legacyMobileToolbarPreset = prefs.getString("mobileToolbarPreset");
    eInkMode = prefs.getBool("eInkMode") ?? false;
    // Paging used to be implied by the e-ink mode or the removed eInkPaging
    // preset; keep it on for upgraded users until they choose otherwise.
    // Persist the inferred value once so later changes to eInkMode or the
    // toolbar preset cannot silently flip paging on the next reload.
    final storedScreenPaging = prefs.getBool("screenPaging");
    if (storedScreenPaging == null) {
      screenPaging = eInkMode || legacyMobileToolbarPreset == "eInkPaging";
      unawaited(prefs.setBool("screenPaging", screenPaging));
    } else {
      screenPaging = storedScreenPaging;
    }
    final int? themeSeedColorValue = prefs.getInt("themeSeedColor");
    themeSeedColor = Color(themeSeedColorValue ?? Colors.blue.toARGB32());
    dictionaryCustomCss = prefs.getString("dictionaryCustomCss") ?? "";
    final backgroundColorValue = prefs.getInt("dictionaryBackgroundColor");
    dictionaryBackgroundColor = backgroundColorValue == null
        ? null
        : Color(backgroundColorValue);
    dictionaryDarkReaderEnabled =
        prefs.getBool("dictionaryDarkReaderEnabled") ?? false;
    searchBarInAppBar = prefs.getBool("searchBarInAppBar") ?? true;
    showSidebarIcon = prefs.getBool("showSidebarIcon") ?? true;
    showGroupNameInAppBar = prefs.getBool("showGroupNameInAppBar") ?? true;
    showSearchPane = prefs.getBool("showSearchPane") ?? true;
    searchPaneWidth = prefs.getDouble("searchPaneWidth") ?? 360;
    showMoreOptionsButton = prefs.getBool("showMoreOptionsButton") ?? true;
    showActionButtonLabels = prefs.getBool("showActionButtonLabels") ?? true;
    showSearchBarInWordDisplay =
        prefs.getBool("showSearchBarInWordDisplay") ?? true;
    showReadFromHereButton = prefs.getBool("showReadFromHereButton") ?? true;
    skipAliasEntries = prefs.getBool("skipAliasEntries") ?? false;

    final dictionarySwitchStyleString = prefs.getString(
      "dictionarySwitchStyle",
    );
    if (dictionarySwitchStyleString == null) {
      dictionarySwitchStyle = DictionarySwitchStyle.expansion;
    } else {
      dictionarySwitchStyle = DictionarySwitchStyle.values.byName(
        dictionarySwitchStyleString,
      );
    }

    panelHeaderStyle = PanelHeaderStyle.values.firstWhere(
      (style) => style.name == prefs.getString("panelHeaderStyle"),
      orElse: () => PanelHeaderStyle.plain,
    );

    panelHeaderAlignment = PanelHeaderAlignment.values.firstWhere(
      (alignment) => alignment.name == prefs.getString("panelHeaderAlignment"),
      orElse: () => PanelHeaderAlignment.left,
    );

    mobileToolbarPreset = MobileToolbarPreset.values.firstWhere(
      (preset) => preset.name == legacyMobileToolbarPreset,
      orElse: () => MobileToolbarPreset.bottomSingle,
    );

    showMobileTabControls = prefs.getBool("showMobileTabControls") ?? true;

    entrySecondaryActionsPlacement = EntrySecondaryActionsPlacement.values
        .firstWhere(
          (placement) =>
              placement.name ==
              prefs.getString("entrySecondaryActionsPlacement"),
          orElse: () => EntrySecondaryActionsPlacement.floating,
        );

    rockerGestureAction = MouseGestureAction.values.firstWhere(
      (action) => action.name == prefs.getString("rockerGestureAction"),
      orElse: () => MouseGestureAction.dictionaryTabs,
    );
    wheelGestureAction = MouseGestureAction.values.firstWhere(
      (action) => action.name == prefs.getString("wheelGestureAction"),
      orElse: () => MouseGestureAction.wordTabs,
    );

    searchMode = SearchMode.values.firstWhere(
      (mode) => mode.name == prefs.getString("searchMode"),
      orElse: () => SearchMode.prefix,
    );

    autoUpdate = prefs.getBool("autoUpdate") ?? false;
    // Migrate from old bool pref to enum. Old true -> preview channel.
    final channelString = prefs.getString("updateChannel");
    if (channelString != null) {
      updateChannel = UpdateChannel.values.firstWhere(
        (c) => c.name == channelString,
        orElse: () => UpdateChannel.stable,
      );
    } else {
      // Fallback to legacy bool pref.
      final legacyPrerelease =
          prefs.getBool("includePrereleaseUpdates") ?? false;
      updateChannel = legacyPrerelease
          ? UpdateChannel.preview
          : UpdateChannel.stable;
    }

    notification = prefs.getBool("notification") ?? false;

    enableHistory = prefs.getBool("enableHistory") ?? true;

    advance = prefs.getBool("advance") ?? false;

    enableHunspellMorphology =
        prefs.getBool("enableHunspellMorphology") ?? false;
    final hunspellLookupModeName = prefs.getString("hunspellLookupMode");
    hunspellLookupMode = HunspellLookupMode.values.firstWhere(
      (mode) => mode.name == hunspellLookupModeName,
      orElse: () => HunspellLookupMode.fallback,
    );

    storeOfficialCatalogEnabled =
        prefs.getBool("storeOfficialCatalogEnabled") ?? true;
    storeCustomCatalogSources = StoreCatalogSource.decodeList(
      prefs.getString("storeCustomCatalogSources"),
    );
    storeMirrorMode = StoreMirrorMode.tryParse(
      prefs.getString("storeMirrorMode"),
    );
    storeCustomMirrorPrefix = prefs.getString("storeCustomMirrorPrefix") ?? "";

    skipTaggedWord = prefs.getBool("skipTaggedWord") ?? false;

    aiProvider = prefs.getString("aiProvider") ?? "openai";
    aiExplainWord = prefs.getBool("aiExplainWord") ?? false;
    aiExplainWordManual = prefs.getBool("aiExplainWordManual") ?? false;
    aiExplainSourceLanguageMode =
        prefs.getString("aiExplainSourceLanguageMode") ?? "fixed";
    aiExplainSourceLanguage =
        prefs.getString("aiExplainSourceLanguage") ?? "auto";
    aiExplainStructured = prefs.getBool("aiExplainStructured") ?? true;
    translationProvider = prefs.getString("translationProvider") ?? "ai";
    deeplxUrl = prefs.getString("deeplxUrl");
    isRichOutput = prefs.getBool("isRichOutput") ?? false;
    deeplApiKey = prefs.getString("deeplApiKey");
    googleCloudApiKey = prefs.getString("googleCloudApiKey");
    azureApiKey = prefs.getString("azureApiKey");
    azureRegion = prefs.getString("azureRegion");
    yandexApiKey = prefs.getString("yandexApiKey");
    yandexFolderId = prefs.getString("yandexFolderId");

    enableTranslationHistory =
        prefs.getBool("enableTranslationHistory") ?? true;
    enableWritingCheckHistory =
        prefs.getBool("enableWritingCheckHistory") ?? true;

    ttsEngine = prefs.getString("ttsEngine");
    ttsLanguage = prefs.getString("ttsLanguage");
    final ttsLanguageFavoritesString = prefs.getString("ttsLanguageFavorites");
    if (ttsLanguageFavoritesString != null) {
      try {
        ttsLanguageFavorites = (jsonDecode(ttsLanguageFavoritesString) as List)
            .whereType<String>()
            .toList();
      } catch (_) {
        ttsLanguageFavorites = [];
      }
    } else {
      ttsLanguageFavorites = [];
    }
    linuxTtsVoice = prefs.getString("linuxTtsVoice");
    // 0.5 speech rate and 1.0 pitch are the platform-normal values, so
    // applying the defaults does not change existing users' speech.
    ttsSpeechRate = prefs.getDouble("ttsSpeechRate") ?? 0.5;
    ttsPitch = prefs.getDouble("ttsPitch") ?? 1.0;
    entryDirection = EntryDirection.values.firstWhere(
      (mode) => mode.name == prefs.getString("entryDirection"),
      orElse: () => EntryDirection.auto,
    );
    contentScale = clampContentScale(prefs.getDouble("contentScale") ?? 1.0);
    pronunciationMode = PronunciationMode.values.firstWhere(
      (mode) => mode.name == prefs.getString("pronunciationMode"),
      orElse: () => PronunciationMode.packFirst,
    );
    wiktionaryPronunciationEnabled =
        prefs.getBool("wiktionaryPronunciationEnabled") ?? false;
    forvoPronunciationEnabled =
        prefs.getBool("forvoPronunciationEnabled") ?? false;
    wiktionaryPronunciationLanguage =
        prefs.getString("wiktionaryPronunciationLanguage") ?? "";
    forvoPronunciationLanguage =
        prefs.getString("forvoPronunciationLanguage") ?? "";

    final aiProviderConfigsString = prefs.getString("aiProviderConfigs");
    if (aiProviderConfigsString != null) {
      aiProviderConfigs =
          Map.castFrom<dynamic, dynamic, String, Map<String, dynamic>>(
            jsonDecode(aiProviderConfigsString),
          );
    }

    final aiProviderFetchedModelsString = prefs.getString(
      "aiProviderFetchedModels",
    );
    if (aiProviderFetchedModelsString != null) {
      try {
        final decoded =
            jsonDecode(aiProviderFetchedModelsString) as Map<String, dynamic>;
        aiProviderFetchedModels = decoded.map((k, v) {
          final list = (v as List)
              .map((item) => Map<String, String>.from(item as Map))
              .toList();
          return MapEntry(k, list);
        });
      } catch (_) {}
    }

    final tabBarPositionString = prefs.getString("tabBarPosition");
    if (tabBarPositionString == null) {
      tabBarPosition = TabBarPosition.top;
    } else {
      tabBarPosition = TabBarPosition.values.byName(tabBarPositionString);
    }

    final themeModeString = prefs.getString("themeMode");
    switch (themeModeString) {
      case "light":
        themeMode = ThemeMode.light;
      case "dark":
        themeMode = ThemeMode.dark;
      case "system" || null:
        themeMode = ThemeMode.system;
    }
  }

  /// Re-reads every field from the preference store.
  ///
  /// Each isolate keeps its own [Settings] and its own [prefs] cache, and a
  /// listener cannot cross isolates. The Android floating window therefore
  /// runs on the values its engine read when it started — and that engine is
  /// kept alive for the lifetime of the process — so a change made in the
  /// settings page never reached it. Reloading before showing an entry is how
  /// that window follows the settings page without paying a cold start.
  ///
  /// Neither this nor [prefs]'s cache may be trusted while a scale preview is
  /// in flight: [previewContentScale] deliberately avoids the store, so a
  /// reload in the middle of a drag would snap the page back.
  ///
  /// Every setter writes to the store before it notifies, so reloading cannot
  /// undo a change this isolate just made: it reads the same value back.
  Future<void> reloadFromPrefs() async {
    await prefs.reloadCache();
    _readFromPrefs();
    notifyListeners();
  }

  String get aiAPIUrl {
    return aiProviderConfigs[aiProvider]?["apiUrl"] ?? "";
  }

  Map<String, dynamic> getAiProviderConfig(String provider) {
    return aiProviderConfigs[provider] ??
        {
          "model": provider == "gmicloud"
              ? gmiCloudDefaultModel.originName
              : "",
          "apiKey": "",
        };
  }

  Future<void> saveAiProviderConfig(
    String provider,
    String model,
    String apiKey,
  ) async {
    final currentConfig = aiProviderConfigs[provider] ?? {};
    currentConfig["model"] = model;
    currentConfig["apiKey"] = apiKey;
    aiProviderConfigs[provider] = currentConfig;
    await prefs.setString("aiProviderConfigs", jsonEncode(aiProviderConfigs));
    // Word-display pages hide the AI tab when the provider becomes
    // unconfigured, so they must see config edits even while AI Settings is
    // still open on top of them.
    notifyListeners();
  }

  /// The image-generation model chosen for a provider, stored in
  /// the same per-provider config map under `imageModel`.
  Future<void> saveAiProviderImageModel(
    String provider,
    String imageModel,
  ) async {
    final currentConfig = aiProviderConfigs[provider] ?? {};
    currentConfig["imageModel"] = imageModel;
    aiProviderConfigs[provider] = currentConfig;
    await prefs.setString("aiProviderConfigs", jsonEncode(aiProviderConfigs));
  }

  List<ModelInfo> getFetchedModels(String provider) {
    final list = aiProviderFetchedModels[provider];
    if (list == null || list.isEmpty) return [];
    return list
        .map((m) => ModelInfo(m["originName"]!, m["shownName"]!))
        .toList();
  }

  Future<void> saveFetchedModels(
    String provider,
    List<ModelInfo> models,
  ) async {
    aiProviderFetchedModels[provider] = models
        .map((m) => {"originName": m.originName, "shownName": m.shownName})
        .toList();
    await prefs.setString(
      "aiProviderFetchedModels",
      jsonEncode(aiProviderFetchedModels),
    );
  }

  Future<void> setAiAPIUrl(String apiUrl) async {
    if (aiProviderConfigs[aiProvider] == null) {
      aiProviderConfigs[aiProvider] = {};
    }

    aiProviderConfigs[aiProvider]!["apiUrl"] = apiUrl;
    await prefs.setString("aiProviderConfigs", jsonEncode(aiProviderConfigs));
    notifyListeners();
  }

  Future<void> setEnableDynamicColor(bool value) async {
    enableDynamicColor = value;
    await prefs.setBool("enableDynamicColor", value);
    notifyListeners();
  }

  Future<void> setThemeSeedColor(Color color) async {
    themeSeedColor = color;
    await prefs.setInt("themeSeedColor", color.toARGB32());
    notifyListeners();
  }

  Future<void> setPureBlackDarkMode(bool value) async {
    pureBlackDarkMode = value;
    await prefs.setBool("pureBlackDarkMode", value);
    notifyListeners();
  }

  Future<void> setEInkMode(bool value) async {
    eInkMode = value;
    await prefs.setBool("eInkMode", value);
    notifyListeners();
  }

  Future<void> setScreenPaging(bool value) async {
    screenPaging = value;
    await prefs.setBool("screenPaging", value);
    notifyListeners();
  }

  Future<void> setDictionaryCustomCss(String value) async {
    dictionaryCustomCss = value;
    await prefs.setString("dictionaryCustomCss", value);
    notifyListeners();
  }

  Future<void> setDictionaryBackgroundColor(Color? color) async {
    dictionaryBackgroundColor = color;
    if (color == null) {
      await prefs.remove("dictionaryBackgroundColor");
    } else {
      await prefs.setInt("dictionaryBackgroundColor", color.toARGB32());
    }
    notifyListeners();
  }

  Future<void> setDictionaryDarkReaderEnabled(bool value) async {
    dictionaryDarkReaderEnabled = value;
    await prefs.setBool("dictionaryDarkReaderEnabled", value);
    notifyListeners();
  }

  Future<void> setShowGroupNameInAppBar(bool value) async {
    showGroupNameInAppBar = value;
    await prefs.setBool("showGroupNameInAppBar", value);
    notifyListeners();
  }

  bool _updatingActionButtonLabels = false;

  Future<void> setShowActionButtonLabels(bool value) async {
    // Ignore taps that race an in-flight save; otherwise an older failed
    // write could roll back a newer value that already succeeded.
    if (_updatingActionButtonLabels) return;
    _updatingActionButtonLabels = true;
    final previous = showActionButtonLabels;
    showActionButtonLabels = value;
    try {
      await prefs.setBool("showActionButtonLabels", value);
    } catch (_) {
      showActionButtonLabels = previous;
      rethrow;
    } finally {
      _updatingActionButtonLabels = false;
      notifyListeners();
    }
  }

  Future<void> setShowSearchPane(bool value) async {
    showSearchPane = value;
    await prefs.setBool("showSearchPane", value);
    notifyListeners();
  }

  Future<void> setSearchPaneWidth(double value) async {
    searchPaneWidth = value;
    await prefs.setDouble("searchPaneWidth", value);
    notifyListeners();
  }

  Future<void> setTabBarPosition(TabBarPosition position) async {
    tabBarPosition = position;
    await prefs.setString("tabBarPosition", position.name);
    notifyListeners();
  }

  Future<void> setDictionarySwitchStyle(DictionarySwitchStyle style) async {
    dictionarySwitchStyle = style;
    await prefs.setString("dictionarySwitchStyle", style.name);
    notifyListeners();
  }

  Future<void> setPanelHeaderStyle(PanelHeaderStyle style) async {
    panelHeaderStyle = style;
    await prefs.setString("panelHeaderStyle", style.name);
    notifyListeners();
  }

  Future<void> setPanelHeaderAlignment(PanelHeaderAlignment alignment) async {
    panelHeaderAlignment = alignment;
    await prefs.setString("panelHeaderAlignment", alignment.name);
    notifyListeners();
  }

  Future<void> setMobileToolbarPreset(MobileToolbarPreset preset) async {
    mobileToolbarPreset = preset;
    await prefs.setString("mobileToolbarPreset", preset.name);
    notifyListeners();
  }

  Future<void> setEntrySecondaryActionsPlacement(
    EntrySecondaryActionsPlacement placement,
  ) async {
    entrySecondaryActionsPlacement = placement;
    await prefs.setString("entrySecondaryActionsPlacement", placement.name);
    notifyListeners();
  }

  Future<void> setShowMobileTabControls(bool value) async {
    showMobileTabControls = value;
    await prefs.setBool("showMobileTabControls", value);
    notifyListeners();
  }

  Future<void> setRockerGestureAction(MouseGestureAction action) async {
    rockerGestureAction = action;
    await prefs.setString("rockerGestureAction", action.name);
    notifyListeners();
  }

  Future<void> setWheelGestureAction(MouseGestureAction action) async {
    wheelGestureAction = action;
    await prefs.setString("wheelGestureAction", action.name);
    notifyListeners();
  }

  Future<void> setSearchMode(SearchMode mode) async {
    searchMode = mode;
    await prefs.setString("searchMode", mode.name);
    notifyListeners();
  }

  Future<void> setAutoUpdate(bool value) async {
    autoUpdate = value;
    await prefs.setBool("autoUpdate", value);
    notifyListeners();
  }

  Future<void> setUpdateChannel(UpdateChannel channel) async {
    updateChannel = channel;
    await prefs.setString("updateChannel", channel.name);
    notifyListeners();
  }

  Future<void> setTTSEngine(String engine) async {
    ttsEngine = engine;
    await prefs.setString("ttsEngine", engine);
    notifyListeners();
  }

  Future<void> setTTSLanguage(String lang) async {
    final previous = ttsLanguage;
    ttsLanguage = lang;
    await prefs.setString("ttsLanguage", lang);
    // Linux voice ids are language-specific; switching language must
    // clear the saved voice so the new language's default applies.
    // Doing it here covers every language selector (settings page and
    // pronunciation sheet), while re-selecting the same language keeps
    // the saved voice.
    if (previous != lang && linuxTtsVoice != null) {
      linuxTtsVoice = null;
      await prefs.remove("linuxTtsVoice");
    }
    if (!ttsLanguageFavorites.contains(lang)) {
      ttsLanguageFavorites = [...ttsLanguageFavorites, lang];
      await prefs.setString(
        "ttsLanguageFavorites",
        jsonEncode(ttsLanguageFavorites),
      );
    }
    notifyListeners();
  }

  Future<void> setTTSLanguageFavorites(List<String> languages) async {
    ttsLanguageFavorites = List.of(languages);
    await prefs.setString(
      "ttsLanguageFavorites",
      jsonEncode(ttsLanguageFavorites),
    );
    notifyListeners();
  }

  Future<void> setLinuxTtsVoice(String? voice) async {
    linuxTtsVoice = voice;
    if (voice == null) {
      await prefs.remove("linuxTtsVoice");
    } else {
      await prefs.setString("linuxTtsVoice", voice);
    }
    notifyListeners();
  }

  Future<void> setTTSSpeechRate(double rate) async {
    ttsSpeechRate = rate;
    await prefs.setDouble("ttsSpeechRate", rate);
    notifyListeners();
  }

  Future<void> setEntryDirection(EntryDirection mode) async {
    entryDirection = mode;
    notifyListeners();
    await prefs.setString("entryDirection", mode.name);
  }

  Future<void> setContentScale(double scale) async {
    contentScale = clampContentScale(scale);
    await prefs.setDouble("contentScale", contentScale);
    notifyListeners();
  }

  /// Sets the content zoom without writing it to the disk.
  ///
  /// Used for the live preview while the slider is being dragged; the value
  /// is stored once the drag is over.
  void previewContentScale(double scale) {
    contentScale = clampContentScale(scale);
    notifyListeners();
  }

  Future<void> setTTSPitch(double pitch) async {
    ttsPitch = pitch;
    await prefs.setDouble("ttsPitch", pitch);
    notifyListeners();
  }

  Future<void> setPronunciationMode(PronunciationMode mode) async {
    pronunciationMode = mode;
    await prefs.setString("pronunciationMode", mode.name);
    notifyListeners();
  }

  Future<void> setWiktionaryPronunciationEnabled(bool value) async {
    wiktionaryPronunciationEnabled = value;
    await prefs.setBool("wiktionaryPronunciationEnabled", value);
    notifyListeners();
  }

  Future<void> setForvoPronunciationEnabled(bool value) async {
    forvoPronunciationEnabled = value;
    await prefs.setBool("forvoPronunciationEnabled", value);
    notifyListeners();
  }

  Future<void> setWiktionaryPronunciationLanguage(String value) async {
    wiktionaryPronunciationLanguage = value;
    await prefs.setString("wiktionaryPronunciationLanguage", value);
    notifyListeners();
  }

  Future<void> setForvoPronunciationLanguage(String value) async {
    forvoPronunciationLanguage = value;
    await prefs.setString("forvoPronunciationLanguage", value);
    notifyListeners();
  }

  Future<void> setAdvance(bool value) async {
    advance = value;
    await prefs.setBool("advance", value);
    notifyListeners();
  }

  Future<void> setEnableWebServer(bool value) async {
    enableWebServer = value;
    await prefs.setBool("enableWebServer", value);
    notifyListeners();
  }

  Future<void> setWebServerPort(int value) async {
    webServerPort = value;
    await prefs.setInt("webServerPort", value);
    notifyListeners();
  }

  Future<void> setWebServerAllowLan(bool value) async {
    webServerAllowLan = value;
    await prefs.setBool("webServerAllowLan", value);
    notifyListeners();
  }

  Future<void> setEnableHunspellMorphology(bool value) async {
    enableHunspellMorphology = value;
    await prefs.setBool("enableHunspellMorphology", value);
    notifyListeners();
  }

  Future<void> setHunspellLookupMode(HunspellLookupMode mode) async {
    hunspellLookupMode = mode;
    await prefs.setString("hunspellLookupMode", mode.name);
    notifyListeners();
  }

  Future<void> setEnableHistory(bool value) async {
    enableHistory = value;
    await prefs.setBool("enableHistory", value);
    notifyListeners();
  }

  Future<void> setTranslationProvider(String provider) async {
    translationProvider = provider;
    await prefs.setString("translationProvider", provider);
    notifyListeners();
  }

  Future<void> setDeeplxUrl(String url) async {
    deeplxUrl = url;
    await prefs.setString("deeplxUrl", url);
    notifyListeners();
  }

  Future<void> setDeeplApiKey(String? value) async {
    deeplApiKey = value;
    await prefs.setString("deeplApiKey", value ?? "");
    notifyListeners();
  }

  Future<void> setGoogleCloudApiKey(String? value) async {
    googleCloudApiKey = value;
    await prefs.setString("googleCloudApiKey", value ?? "");
    notifyListeners();
  }

  Future<void> setAzureApiKey(String? value) async {
    azureApiKey = value;
    await prefs.setString("azureApiKey", value ?? "");
    notifyListeners();
  }

  Future<void> setAzureRegion(String? value) async {
    azureRegion = value;
    await prefs.setString("azureRegion", value ?? "");
    notifyListeners();
  }

  Future<void> setYandexApiKey(String? value) async {
    yandexApiKey = value;
    await prefs.setString("yandexApiKey", value ?? "");
    notifyListeners();
  }

  Future<void> setYandexFolderId(String? value) async {
    yandexFolderId = value;
    await prefs.setString("yandexFolderId", value ?? "");
    notifyListeners();
  }

  Future<void> setRichOutput(bool value) async {
    isRichOutput = value;
    await prefs.setBool("isRichOutput", value);
    notifyListeners();
  }

  Future<void> setEnableTranslationHistory(bool value) async {
    enableTranslationHistory = value;
    await prefs.setBool("enableTranslationHistory", value);
    notifyListeners();
  }

  Future<void> setEnableWritingCheckHistory(bool value) async {
    enableWritingCheckHistory = value;
    await prefs.setBool("enableWritingCheckHistory", value);
    notifyListeners();
  }

  Future<void> setLaunchAtStartup(bool value) async {
    launchAtStartup = value;
    await prefs.setBool("launchAtStartup", value);
    notifyListeners();
  }

  Future<void> setEnableGlobalHotkey(bool value) async {
    enableGlobalHotkey = value;
    await prefs.setBool("enableGlobalHotkey", value);
    notifyListeners();
  }

  Future<void> setEnableLookupHotkey(bool value) async {
    enableLookupHotkey = value;
    await prefs.setBool("enableLookupHotkey", value);
    notifyListeners();
  }

  Future<void> setEnableLookupBubble(bool value) async {
    enableLookupBubble = value;
    await prefs.setBool("enableLookupBubble", value);
    notifyListeners();
  }

  Future<void> setLookupBubbleTrigger(String value) async {
    lookupBubbleTrigger = switch (value) {
      "modifier" => "modifier",
      "doubleClick" => "doubleClick",
      _ => "selection",
    };
    await prefs.setString("lookupBubbleTrigger", lookupBubbleTrigger);
    notifyListeners();
  }

  Future<void> setLookupBubbleModifier(String value) async {
    lookupBubbleModifier = value == "alt" || value == "shift"
        ? value
        : "control";
    await prefs.setString("lookupBubbleModifier", lookupBubbleModifier);
    notifyListeners();
  }

  Future<void> setLookupExcludedApps(List<String> apps) async {
    lookupExcludedApps = List.of(apps);
    await prefs.setStringList("lookupExcludedApps", lookupExcludedApps);
    notifyListeners();
  }

  Future<void> setLookupHotkeyChord(String value) async {
    lookupHotkeyChord = value;
    await prefs.setString("lookupHotkeyChord", value);
    notifyListeners();
  }

  Future<void> setFlashcardDailyNewLimit(int value) async {
    flashcardDailyNewLimit = value.clamp(0, 9999);
    await prefs.setInt("flashcardDailyNewLimit", flashcardDailyNewLimit);
    notifyListeners();
  }

  List<StoreCatalogSource> get storeCatalogSources => [
    StoreCatalogSource.official(enabled: storeOfficialCatalogEnabled),
    ...storeCustomCatalogSources,
  ];

  Future<void> setStoreOfficialCatalogEnabled(bool value) async {
    storeOfficialCatalogEnabled = value;
    await prefs.setBool("storeOfficialCatalogEnabled", value);
    notifyListeners();
  }

  Future<void> setStoreCustomCatalogSources(
    List<StoreCatalogSource> sources,
  ) async {
    storeCustomCatalogSources = List<StoreCatalogSource>.unmodifiable(sources);
    await prefs.setString(
      "storeCustomCatalogSources",
      StoreCatalogSource.encodeList(storeCustomCatalogSources),
    );
    notifyListeners();
  }

  Future<void> setStoreMirrorMode(StoreMirrorMode mode) async {
    storeMirrorMode = mode;
    await prefs.setString("storeMirrorMode", mode.name);
    notifyListeners();
  }

  Future<void> setStoreCustomMirrorPrefix(String value) async {
    storeCustomMirrorPrefix = value.trim();
    await prefs.setString("storeCustomMirrorPrefix", storeCustomMirrorPrefix);
    notifyListeners();
  }
}
