import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/hunspell.dart";
import "package:material_ui/material_ui.dart";

/// Returns [groups] with the group at [oldIndex] moved to [newIndex].
///
/// The default group is created at first run and always stays on top: it
/// cannot be moved, and nothing can be dropped above it, so the target index
/// is clamped to the positions below it. [groups] itself is returned when
/// nothing changes, so callers can skip the write.
List<DictGroupData> reorderGroups(
  List<DictGroupData> groups,
  int oldIndex,
  int newIndex,
) {
  if (oldIndex <= 0 || oldIndex >= groups.length) return groups;

  final target = newIndex.clamp(1, groups.length - 1);
  if (target == oldIndex) return groups;

  final reordered = List<DictGroupData>.of(groups);
  final group = reordered.removeAt(oldIndex);
  reordered.insert(target, group);
  return reordered;
}

class DictManagerModel extends ChangeNotifier {
  /// Called when the set of dictionaries to look up in changed, so that the
  /// words on screen can be looked up again with the new group.
  final VoidCallback? onDictionariesChanged;

  /// Called after a group switch with the ids of the dictionaries in the
  /// new group, so the caller can stop background work for dictionaries
  /// that left the group (the full-text service cancels their index
  /// builds). Wired by the provider that owns the full-text service; null
  /// in tests and anywhere the switch has no background work to stop.
  final void Function(Set<int> activeIds)? onGroupSwitched;

  DictManagerModel({this.onDictionariesChanged, this.onGroupSwitched});

  int get groupId => dictManager.groupId;
  bool get isEmpty => dictManager.isEmpty;
  bool get isLoading => dictManager.isLoading;
  bool isSwitchingGroup = false;
  int? pendingGroupId;

  int state = 0;
  bool _lastKnownIsEmpty = dictManager.isEmpty;

  bool checkIsEmpty() {
    if (dictManager.isEmpty != _lastKnownIsEmpty) {
      _lastKnownIsEmpty = dictManager.isEmpty;
      unawaited(Future.microtask(() => notifyListeners()));
      return true;
    } else {
      return false;
    }
  }

  Future<void> add(int id, String path) async {
    // A group that is still loading ends by assigning its stored list to
    // dictManager.dictIds, which would forget this dictionary. Wait it out so
    // the enable sticks.
    await dictManager.waitForGroupSwitch();

    await dictManager.add(id, path);
    _lastKnownIsEmpty = dictManager.isEmpty;

    talker.info(
      "dict add: id=$id dicts=${dictManager.dicts.keys.toList()} "
      "ids=${dictManager.dictIds}",
    );
    update();
  }

  Future<void> close(int id) async {
    // Same reason as add(): a running switch would reload the dictionary from
    // the group's stored list before this removal is written back.
    await dictManager.waitForGroupSwitch();

    await dictManager.close(id);
    _lastKnownIsEmpty = dictManager.isEmpty;

    talker.info(
      "dict close: id=$id dicts=${dictManager.dicts.keys.toList()} "
      "ids=${dictManager.dictIds}",
    );
    state += 1;

    notifyListeners();
  }

  Future<void> setCurrentGroup(int id) async {
    if (id == groupId || isSwitchingGroup) return;

    isSwitchingGroup = true;
    pendingGroupId = id;
    notifyListeners();

    try {
      await dictManager.setCurrentGroup(id);
      // Hunspell sources are group-scoped too. Finish reloading them before
      // bumping the lookup version, or providers would query the old word lists.
      await reloadHunspellFromDatabase(groupId: id);
      // The dictionaries that left the group no longer need an index:
      // stop their builds now instead of letting them copy the whole
      // dictionary into the build isolate and write it to SQLite.
      onGroupSwitched?.call(dictManager.dictIds.toSet());
      // Remember the selection so initGroup() restores this group on the next
      // launch instead of falling back to the one stored at first run.
      await prefs.setInt("currentDictionaryGroupId", id);
      // The group decides which dictionaries a word is looked up in, so the
      // words on screen have to be looked up again.
      onDictionariesChanged?.call();
    } finally {
      pendingGroupId = null;
      isSwitchingGroup = false;
      _lastKnownIsEmpty = dictManager.isEmpty;
      state += 1;
      notifyListeners();
    }
  }

  /// Switches to the group at [position] (1-based) in the group list.
  ///
  /// The position follows the order the groups are shown in, which the reader
  /// can change except for the default group that always stays on top.
  /// Returns false when there is no such group.
  Future<bool> switchToGroupAt(int position) async {
    final groups = dictManager.groups;
    if (position < 1 || position > groups.length) return false;
    final target = groups[position - 1];
    if (target.id == groupId) return true;
    await setCurrentGroup(target.id);
    return true;
  }

  Future<void> updateDictIds() async {
    // Deriving the group's list from dictManager.dicts is only meaningful
    // once the group has finished loading; before that the map is either
    // still being cleared or only partly filled, and the resulting list would
    // be written back to the database.
    await dictManager.waitForGroupSwitch();

    final allDicts = await dictionaryListDao.all();
    final activeDictIds = allDicts
        .where((d) => dictManager.contain(d.id))
        .map((d) => d.id)
        .toList();

    talker.info(
      "updateDictIds: dicts=${dictManager.dicts.keys.toList()} "
      "was=${dictManager.dictIds} active=$activeDictIds",
    );
    dictManager.dictIds = activeDictIds;
    await dictGroupDao.updateDictIds(dictManager.groupId, activeDictIds);

    state += 1;
    // The enabled set is the lookup set: cached lookups for the words on
    // screen have to be redone with the dictionaries that are now active.
    // Without this, toggling a dictionary in the current group leaves the
    // open tab on the previous dictionary until the app is restarted.
    onDictionariesChanged?.call();

    if (!checkIsEmpty()) {
      notifyListeners();
    }
  }

  /// Moves the group at [oldIndex] to [newIndex], the indexes being positions
  /// in the list shown to the reader.
  Future<void> moveGroup(int oldIndex, int newIndex) async {
    final groups = reorderGroups(dictManager.groups, oldIndex, newIndex);
    if (identical(groups, dictManager.groups)) return;

    dictManager.groups = groups;
    state += 1;
    notifyListeners();

    await dictGroupDao.updateOrder(groups);
  }

  Future<void> updateGroupList() async {
    dictManager.groups = await dictGroupDao.getAllGroups();

    state += 1;
    notifyListeners();
  }

  /// Reloads the current group's dictionary set from the database so a warm
  /// floating-window engine sees dictionaries added, removed, or toggled by
  /// the main engine.
  Future<void> refreshCurrentGroup() async {
    await dictManager.waitForGroupSwitch();
    final changed = await dictManager.syncCurrentGroup();
    if (!changed) return;
    _lastKnownIsEmpty = dictManager.isEmpty;
    state += 1;
    onDictionariesChanged?.call();
    notifyListeners();
  }

  void update() {
    state += 1;
    notifyListeners();
  }
}
