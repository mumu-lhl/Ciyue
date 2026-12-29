import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/viewModels/history_view_model.dart";
import "package:ciyue/viewModels/word_tab.dart";
import "package:ciyue/viewModels/wordbook.dart";
import "package:dict_reader/dict_reader.dart" show normalizeKey;
import "package:material_ui/material_ui.dart";

class HistoryModel extends HistoryViewModel<HistoryData> {
  bool get enableHistory => settings.enableHistory;

  void addHistory(String word) async {
    if (!settings.enableHistory) {
      return;
    }
    // The DAO stores the NFC spelling, so the in-memory list has to use the
    // same one: inserting the raw input would fail to replace the stored row
    // (the strings differ) and the list would briefly show two entries for one
    // word.
    final stored = normalizeKey(word);
    final id = await historyDao.addHistory(stored);
    setHistory(mergedHistory(HistoryData(id: id, word: stored), history));
  }

  /// Puts [entry] first and drops any existing row showing the same word.
  ///
  /// Update the in-memory list directly instead of reloading the whole table:
  /// the new entry goes first, matching `ORDER BY id DESC`. Kept separate from
  /// [addHistory] so the de-duplication can be tested without a database.
  static List<HistoryData> mergedHistory(
    HistoryData entry,
    List<HistoryData> existing,
  ) {
    return [
      entry,
      for (final row in existing)
        if (row.word != entry.word) row,
    ];
  }

  void clearHistory() async {
    await historyDao.clearHistory();
    await loadHistory();
  }

  @override
  Future<void> deleteHistory(int id) async {
    final word = history.firstWhere((element) => element.id == id).word;
    await historyDao.removeHistory(word);
    await loadHistory();
  }

  @override
  Future<void> deleteSelected() async {
    await historyDao.removeHistories(selectedIds);
    clearSelection();
    await loadHistory();
  }

  Future<void> addSelectedToWordbook([WordbookModel? wordbookModel]) async {
    final words = history
        .where((element) => selectedIds.contains(element.id))
        .map((e) => e.word)
        .toList();
    final existWords = await wordbookDao.wordsExist(words);

    // Batch the adds/deletes instead of looping with individual ops.
    final toAdd = <String>[];
    final toDelete = <String>[];
    for (final word in words) {
      if (existWords.contains(word)) {
        toDelete.add(word);
      } else {
        toAdd.add(word);
      }
    }

    if (wordbookModel != null) {
      if (toDelete.isNotEmpty) {
        await wordbookModel.removeWords(
          toDelete
              .map((w) => WordbookData(word: w, createdAt: DateTime.now()))
              .toList(),
        );
      }
      if (toAdd.isNotEmpty) {
        await wordbookModel.addAllWords(
          toAdd
              .map((w) => WordbookData(word: w, createdAt: DateTime.now()))
              .toList(),
        );
      }
    } else {
      if (toDelete.isNotEmpty) {
        await wordbookDao.removeWords(
          toDelete
              .map((w) => WordbookData(word: w, createdAt: DateTime.now()))
              .toList(),
        );
      }
      if (toAdd.isNotEmpty) {
        await wordbookDao.addAllWords(
          toAdd
              .map((w) => WordbookData(word: w, createdAt: DateTime.now()))
              .toList(),
        );
      }
    }
    clearSelection();
  }

  @override
  Iterable<int> get historyIds => history.map((e) => e.id);

  @override
  Future<void> loadHistory() async {
    final history = await historyDao.getAllHistory();
    setHistory(history);
  }

  void setEnableHistory(bool value) {
    unawaited(settings.setEnableHistory(value));
    notifyListeners();
  }
}

class HomeModel extends ChangeNotifier {
  int state = 0;
  String _searchWord = "";
  String? _selectedWord;
  final List<WordTab> _tabs = [];
  int _activeTabIndex = -1;
  bool _isTabOverviewOpen = false;

  final searchController = SearchController();
  final searchBarFocusNode = FocusNode();
  final homeTabActive = ValueNotifier<bool>(true);

  @override
  void dispose() {
    homeTabActive.dispose();
    super.dispose();
  }

  List<String> get tabs =>
      List.unmodifiable(_tabs.map((tab) => tab.currentWord));
  List<WordTab> get wordTabs => List.unmodifiable(_tabs);
  int get activeTabIndex => _activeTabIndex;

  WordTab? get activeTab =>
      _activeTabIndex >= 0 && _activeTabIndex < _tabs.length
      ? _tabs[_activeTabIndex]
      : null;

  int? get activeDictId => activeTab?.currentDictId;

  bool get canGoBack => activeTab?.canGoBack ?? false;
  bool get canGoForward => activeTab?.canGoForward ?? false;

  bool get isTabOverviewOpen => _isTabOverviewOpen;

  void toggleTabOverview() {
    _isTabOverviewOpen = !_isTabOverviewOpen;
    notifyListeners();
  }

  void setTabOverviewOpen(bool open) {
    if (_isTabOverviewOpen != open) {
      _isTabOverviewOpen = open;
      notifyListeners();
    }
  }

  void goBack() {
    if (activeTab != null && activeTab!.goBack()) {
      _selectedWord = activeTab!.currentWord;
      notifyListeners();
    }
  }

  void goForward() {
    if (activeTab != null && activeTab!.goForward()) {
      _selectedWord = activeTab!.currentWord;
      notifyListeners();
    }
  }

  void navigateInCurrentTab(String word, {int? dictId}) {
    final trimmed = word.trim();
    if (trimmed.isEmpty) return;

    if (_tabs.isEmpty) {
      _tabs.add(
        WordTab(
          initialHistory: [WordTabEntry(word: trimmed, dictId: dictId)],
        ),
      );
      _activeTabIndex = 0;
    } else if (_activeTabIndex >= 0 && _activeTabIndex < _tabs.length) {
      _tabs[_activeTabIndex].navigateTo(trimmed, dictId: dictId);
    } else {
      _tabs.add(
        WordTab(
          initialHistory: [WordTabEntry(word: trimmed, dictId: dictId)],
        ),
      );
      _activeTabIndex = _tabs.length - 1;
    }
    _selectedWord = trimmed;
    notifyListeners();
  }

  String get searchWord => _searchWord;

  set searchWord(String word) {
    _searchWord = word;
    notifyListeners();
  }

  String? get selectedWord {
    if (_activeTabIndex >= 0 && _activeTabIndex < _tabs.length) {
      final tabWord = _tabs[_activeTabIndex].currentWord;
      if (tabWord.isNotEmpty) {
        return tabWord;
      }
    }
    return _selectedWord;
  }

  set selectedWord(String? word) {
    if (word == null) {
      _selectedWord = null;
      notifyListeners();
      return;
    }

    final trimmed = word.trim();
    if (trimmed.isEmpty) return;

    final existingIndex = _tabs.indexWhere((t) => t.currentWord == trimmed);
    if (existingIndex != -1) {
      _activeTabIndex = existingIndex;
      _selectedWord = trimmed;
      notifyListeners();
      return;
    }

    navigateInCurrentTab(trimmed);
  }

  void openWordInNewTab(String word, {int? dictId, bool switchTo = true}) {
    final trimmed = word.trim();
    if (trimmed.isEmpty) return;

    final existingIndex = _tabs.indexWhere((t) => t.currentWord == trimmed);
    if (existingIndex != -1) {
      if (switchTo) {
        _activeTabIndex = existingIndex;
        _selectedWord = trimmed;
        notifyListeners();
      }
      return;
    }

    if (_activeTabIndex >= 0 &&
        _activeTabIndex < _tabs.length &&
        _tabs[_activeTabIndex].currentWord.isEmpty) {
      _tabs[_activeTabIndex].navigateTo(trimmed, dictId: dictId);
      _selectedWord = trimmed;
      notifyListeners();
      return;
    }

    _tabs.add(
      WordTab(
        initialHistory: [WordTabEntry(word: trimmed, dictId: dictId)],
      ),
    );
    if (switchTo) {
      _activeTabIndex = _tabs.length - 1;
      _selectedWord = trimmed;
    }
    notifyListeners();
  }

  void newTab() {
    searchController.clear();
    final emptyIndex = _tabs.indexWhere((t) => t.currentWord.isEmpty);
    if (emptyIndex != -1) {
      _activeTabIndex = emptyIndex;
      _selectedWord = "";
    } else {
      _tabs.add(WordTab(initialHistory: [const WordTabEntry(word: "")]));
      _activeTabIndex = _tabs.length - 1;
      _selectedWord = "";
    }
    focusSearchBar();
    notifyListeners();
  }

  void switchToTab(int index) {
    if (index >= 0 && index < _tabs.length) {
      _activeTabIndex = index;
      _selectedWord = _tabs[index].currentWord;
      _isTabOverviewOpen = false;
      notifyListeners();
    }
  }

  void closeTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    _tabs.removeAt(index);
    if (_tabs.isEmpty) {
      _activeTabIndex = -1;
      _selectedWord = null;
    } else {
      if (_activeTabIndex == index) {
        _activeTabIndex = index.clamp(0, _tabs.length - 1);
        _selectedWord = _tabs[_activeTabIndex].currentWord;
      } else if (_activeTabIndex > index) {
        _activeTabIndex--;
        _selectedWord = _tabs[_activeTabIndex].currentWord;
      }
    }
    notifyListeners();
  }

  void closeOtherTabs(int index) {
    if (index < 0 || index >= _tabs.length) return;
    final keep = _tabs[index];
    _tabs.clear();
    _tabs.add(keep);
    _activeTabIndex = 0;
    _selectedWord = keep.currentWord;
    notifyListeners();
  }

  void closeAllTabs() {
    _tabs.clear();
    _activeTabIndex = -1;
    _selectedWord = null;
    _isTabOverviewOpen = false;
    notifyListeners();
  }

  void nextTab() {
    if (_tabs.length > 1) {
      _activeTabIndex = (_activeTabIndex + 1) % _tabs.length;
      _selectedWord = _tabs[_activeTabIndex].currentWord;
      notifyListeners();
    }
  }

  void previousTab() {
    if (_tabs.length > 1) {
      _activeTabIndex = (_activeTabIndex - 1 + _tabs.length) % _tabs.length;
      _selectedWord = _tabs[_activeTabIndex].currentWord;
      notifyListeners();
    }
  }

  void reorderTabs(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _tabs.length) return;
    if (newIndex < 0 || newIndex >= _tabs.length) return;

    final activeWord = selectedWord;
    final item = _tabs.removeAt(oldIndex);
    _tabs.insert(newIndex, item);
    if (activeWord != null) {
      _activeTabIndex = _tabs.indexWhere((t) => t.currentWord == activeWord);
    }
    notifyListeners();
  }

  void ensureInitialWord(String word, {int? dictId}) {
    final trimmed = word.trim();
    if (trimmed.isEmpty) return;
    if (_tabs.isEmpty) {
      _tabs.add(
        WordTab(
          initialHistory: [WordTabEntry(word: trimmed, dictId: dictId)],
        ),
      );
      _activeTabIndex = 0;
      _selectedWord = trimmed;
      notifyListeners();
    }
  }

  void focusSearchBar() {
    searchBarFocusNode.requestFocus();
    notifyListeners();
  }

  void update() {
    state++;
    notifyListeners();
  }
}
