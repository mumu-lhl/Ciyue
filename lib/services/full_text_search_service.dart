import "dart:async";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/services/full_text_index_builder.dart";
import "package:ciyue/services/full_text_index_store.dart";
import "package:ciyue/services/full_text_search.dart";
import "package:flutter/foundation.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

enum FullTextIndexStatus { notBuilt, building, ready, failed }

class FullTextIndexState {
  final FullTextIndexStatus status;
  final int indexed;
  final int total;

  const FullTextIndexState({
    required this.status,
    this.indexed = 0,
    this.total = 0,
  });

  double get progress => total <= 0 ? 0 : indexed / total;
}

typedef FullTextBuildRunner = Future<void> Function(
  FullTextBuildRequest request, {
  required Future<void> Function(List<FullTextIndexRow>, int, int) onBatch,
  required Future<void> Function(int) onTotal,
  required FullTextBuildCancelToken cancelToken,
});

/// Coordinates per-dictionary FTS5 indexes: lazy background builds with
/// resume, fingerprint invalidation, search across the active dictionaries,
/// and cleanup when a dictionary is removed.
///
/// The store lives in the cache directory next to the `.cidx` files: it is
/// rebuildable data, so a cache clear simply triggers a rebuild.
class FullTextSearchService extends ChangeNotifier {
  final List<DictionarySource> Function() dictionaries;

  /// Where the store file lives; override in tests with a temp directory.
  final Future<String> Function() _databaseDirectory;

  final FullTextBuildRunner _buildRunner;

  /// Dictionary ids whose index state is known from [dictionaryListDao].
  /// Used once to drop indexes orphaned by a removal.
  final Future<Set<int>> Function() _knownDictionaryIds;

  /// Type of the dictionary with [id], from the dictionary list: the
  /// [dictionaries] callback only covers the current group, so a meta row
  /// for a dictionary outside it needs this lookup to be recognised as
  /// personal. Null when the type is unknown (a removed dictionary, or a
  /// lookup failure); reconcile then leaves the meta row alone.
  final Future<int?> Function(int id)? _dictionaryType;

  FullTextIndexStore? _store;
  Future<FullTextIndexStore>? _storeFuture;
  bool _reconciled = false;

  final Map<int, FullTextIndexState> _states = {};
  final Map<int, FullTextBuildCancelToken> _cancelTokens = {};
  final Map<int, Future<void>> _builds = {};
  final _replacing = <int>{};

  /// Monotonic id of the latest search. A search that finishes after a
  /// newer one started returns empty instead of its (now stale) hits:
  /// the search bar only ever shows the newest query, and with the store
  /// on a background isolate the stale query's result would otherwise
  /// arrive after the newer one and overwrite it. The query itself still
  /// runs to completion in the background isolate — drift has no
  /// interrupt — but with a reader pool it occupies one reader while the
  /// newer query runs on another, so it no longer delays the new one.
  int _searchGeneration = 0;

  /// Monotonic id of the latest [clearAllIndexes] call. A build that
  /// started before a clear must not write into the store the clear just
  /// closed and deleted: it bails out instead (see [_ensureBuilt]), so
  /// the cleared index stays not-built instead of reporting ready while
  /// its file is gone, or failed because its writes hit a closed store.
  int _indexGeneration = 0;

  FullTextSearchService({
    required this.dictionaries,
    required Future<Set<int>> Function() knownIds,
    Future<int?> Function(int id)? dictionaryType,
    Future<String> Function()? databaseDirectory,
    FullTextBuildRunner runner = runFullTextIndexBuild,
  }) : _knownDictionaryIds = knownIds,
       _dictionaryType = dictionaryType, // ignore: prefer_initializing_formals
       _databaseDirectory =
           databaseDirectory ??
           (() async => (await getApplicationCacheDirectory()).path),
       _buildRunner = runner;

  Map<int, FullTextIndexState> get states => Map.unmodifiable(_states);

  FullTextIndexState stateFor(int dictionaryId) =>
      _states[dictionaryId] ??
      const FullTextIndexState(status: FullTextIndexStatus.notBuilt);

  Future<FullTextIndexStore> _storeInstance() async {
    final pending = _storeFuture ??= _openStore();
    try {
      return await pending;
    } catch (_) {
      // Don't cache a failed open: the next call retries instead of
      // rethrowing the same failure forever.
      if (identical(_storeFuture, pending)) _storeFuture = null;
      rethrow;
    }
  }

  Future<FullTextIndexStore> _openStore() async {
    final dir = await _databaseDirectory();
    _store = await FullTextIndexStore.openFile(
      File(p.join(dir, "full_text_search.db")),
    );
    return _store!;
  }

  Future<void> _reconcileOnce() async {
    if (_reconciled) return;
    try {
      final store = await _storeInstance();
      await store.pruneExcept(await _knownDictionaryIds());
      final byId = <int, LoadedDictionary>{
        for (final d in dictionaries().whereType<LoadedDictionary>()) d.id: d,
      };
      for (final entry in await store.allMeta()) {
        // Personal dictionaries never have an index: drop any meta row
        // for one instead of trusting its state. The row is unreachable
        // through the build entries (all of them refuse type 4), but a
        // row stamped ready for a dictionary outside the current group
        // would otherwise keep reporting ready until the dictionary
        // joins the group and its first FTS query fails on the missing
        // tables. The type comes from the current group when the
        // dictionary is in it, else from the dictionary-list lookup.
        final dictionary = byId[entry.dictionaryId];
        final type = dictionary?.type ?? await _typeOf(entry.dictionaryId);
        if (type != null && DictionaryType.isPersonal(type)) {
          await store.dropDictionary(entry.dictionaryId);
          _states.remove(entry.dictionaryId);
          continue;
        }
        var status = switch (entry.state) {
          FullTextIndexDbState.ready => FullTextIndexStatus.ready,
          FullTextIndexDbState.failed => FullTextIndexStatus.failed,
          FullTextIndexDbState.building => FullTextIndexStatus.notBuilt,
        };
        if (status == FullTextIndexStatus.ready) {
          // A meta row stamped ready is only trusted while its
          // fingerprint still matches the dictionary on disk. An index
          // built by an older schema (v1 has no `headword_rev`) or for
          // a replaced dictionary file would otherwise keep reporting
          // ready while every FTS query against it throws — which
          // `_searchReady` swallows per dictionary as silent empty
          // results. The downgrade is in-memory only; the rebuild
          // itself runs through `ensureBuilt`. A fingerprint that
          // cannot be computed (dictionary file gone, e.g. an
          // unmounted SD card) leaves the index alone: the file is
          // needed to rebuild anyway, so the stale tables stay usable
          // until it comes back. Dictionaries outside the current
          // group cannot be fingerprint-checked here — they have no
          // path in scope — the auto-build entries cover them when the
          // group becomes current. (Personal dictionaries never reach
          // this branch: their meta rows are dropped above.)
          if (dictionary != null) {
            try {
              final fingerprint = await fingerprintFor(
                dictionary.type,
                dictionary.path,
              );
              if (fingerprint.isNotEmpty && fingerprint != entry.fingerprint) {
                status = FullTextIndexStatus.notBuilt;
              }
            } catch (_) {
              // A stat failure must not break startup reconcile; the
              // next `ensureBuilt` re-checks the fingerprint.
            }
          }
        }
        _states[entry.dictionaryId] = FullTextIndexState(
          status: status,
          indexed: entry.indexed,
          total: entry.total,
        );
      }
      _reconciled = true;
      notifyListeners();
    } catch (_) {
      // A corrupt cache store must not break startup; the next build
      // recreates what it needs, and reconcile retries next time.
    }
  }

  /// Type of the dictionary with [id] from the injected dictionary-list
  /// lookup, or null when there is no lookup or it fails. A null type
  /// leaves the meta row alone: without a type the row cannot be proven
  /// personal, so reconcile must not drop it.
  Future<int?> _typeOf(int id) async {
    final lookup = _dictionaryType;
    if (lookup == null) return null;
    try {
      return await lookup(id);
    } catch (_) {
      return null;
    }
  }

  /// The primary file whose size + mtime identifies a dictionary's content.
  /// Mirrors the `.cidx` fingerprint idea: a changed file rebuilds.
  ///
  /// The FTS schema version is stamped in front: when the table shape
  /// changes (v2 adds `headword_rev`), the fingerprint differs from the
  /// one stored with the old tables, so the index rebuilds instead of
  /// serving stale tables that the new queries cannot use.
  static Future<String> fingerprintFor(int type, String basePath) async {
    // Personal dictionaries have no files: the sentinel `personal:<id>`
    // is not a base path, so never let a future file-layout change read
    // `personal:<id>.mdx` (or any other spelling) as a dictionary file.
    if (DictionaryType.isPersonal(type)) return "";
    final candidates = <String>[];
    if (DictionaryType.isStardict(type)) {
      candidates.addAll([
        "$basePath.idx",
        "$basePath.idx.gz",
        "$basePath.idx.dz",
      ]);
    } else if (DictionaryType.isZim(type)) {
      candidates.add("$basePath.zim");
    } else {
      candidates.add("$basePath.mdx");
    }
    for (final candidate in candidates) {
      final file = File(candidate);
      if (await file.exists()) {
        final stat = await file.stat();
        return "v$fullTextIndexSchemaVersion:"
            "${stat.size}:${stat.modified.millisecondsSinceEpoch}";
      }
    }
    return "";
  }

  /// Makes sure [dictionary]'s index exists and is current, building it in
  /// the background when needed. Concurrent callers share one build.
  ///
  /// Personal dictionaries have no files and v1 has no definition
  /// full-text search, so there is nothing to build and no failure to
  /// report: this is a no-op for them, and the state stays notBuilt.
  Future<void> ensureBuilt(LoadedDictionary dictionary) {
    if (DictionaryType.isPersonal(dictionary.type)) {
      return Future.value();
    }
    if (_replacing.contains(dictionary.id)) return Future.value();
    final existing = _builds[dictionary.id];
    if (existing != null) return existing;
    final build = _ensureBuilt(dictionary);
    _builds[dictionary.id] = build;
    unawaited(build.whenComplete(() => _builds.remove(dictionary.id)));
    return build;
  }

  Future<void> _ensureBuilt(LoadedDictionary dictionary) async {
    await _reconcileOnce();
    final FullTextIndexStore store;
    final bool rebuild;
    // Captured against the store actually acquired below: a build that
    // got the fresh store after a clear carries the new generation and
    // proceeds, while one holding the pre-clear store bails out instead
    // of writing into the deleted file.
    var generation = -1;
    try {
      store = await _storeInstance();
      generation = _indexGeneration;
      final fingerprint = await fingerprintFor(
        dictionary.type,
        dictionary.path,
      );
      if (fingerprint.isEmpty) {
        // The dictionary file is not on disk (e.g. an unmounted SD
        // card): nothing can be built, and `ensureDictionary` would
        // drop the existing tables for a rebuild that cannot run. Leave
        // the state alone — a ready index stays usable, an unbuilt one
        // keeps its build button for when the file comes back.
        return;
      }
      if (generation != _indexGeneration) return;
      rebuild = await store.ensureDictionary(dictionary.id, fingerprint);
    } catch (e, stackTrace) {
      talker.error(
        "Failed to prepare the full-text index for dictionary "
        "${dictionary.id} (${dictionary.path}): $e",
        e,
        stackTrace,
      );
      // No usable store to record the failure in; keep it in memory so
      // the page can offer a retry instead of surfacing an unhandled
      // error from the unawaited build call.
      _states[dictionary.id] = const FullTextIndexState(
        status: FullTextIndexStatus.failed,
      );
      notifyListeners();
      return;
    }
    if (!rebuild) {
      final meta = await store.meta(dictionary.id);
      _states[dictionary.id] = FullTextIndexState(
        status: FullTextIndexStatus.ready,
        indexed: meta?.indexed ?? 0,
        total: meta?.total ?? 0,
      );
      notifyListeners();
      return;
    }
    // MDict builds need the offset index to stream in record-offset order
    // (a few MDX files are not sorted by record offset). It is the same
    // cache file the reader writes when the dictionary is opened; when it
    // is absent the builder rebuilds it.
    String? cidxPath;
    if (!DictionaryType.isStardict(dictionary.type) &&
        !DictionaryType.isZim(dictionary.type)) {
      try {
        cidxPath = p.join(
          await _databaseDirectory(),
          "dict_reader_${dictionary.id}_mdx.cidx",
        );
      } catch (_) {
        cidxPath = null;
      }
    }
    final resumeFrom = (await store.meta(dictionary.id))?.indexed ?? 0;
    // A replacement may have started while the build was still preparing
    // metadata, before there was a cancellation token to signal.
    if (_replacing.contains(dictionary.id)) return;
    final cancelToken = FullTextBuildCancelToken();
    _cancelTokens[dictionary.id] = cancelToken;
    _states[dictionary.id] = FullTextIndexState(
      status: FullTextIndexStatus.building,
      indexed: resumeFrom,
    );
    notifyListeners();
    try {
      await _buildRunner(
        FullTextBuildRequest(
          dictionaryId: dictionary.id,
          type: dictionary.type,
          basePath: dictionary.path,
          cidxPath: cidxPath,
          startOrdinal: resumeFrom,
        ),
        onBatch: (rows, indexed, total) async {
          // A clear that landed after this build started deletes the
          // store this batch would go into; skip the write.
          if (generation != _indexGeneration) return;
          // Batches arrive in order; each write is awaited before the next
          // batch is consumed so progress never runs ahead of storage.
          await store.insertBatch(dictionary.id, rows, indexed);
          _states[dictionary.id] = FullTextIndexState(
            status: FullTextIndexStatus.building,
            indexed: indexed,
            total: total,
          );
          notifyListeners();
        },
        onTotal: (total) async {
          if (generation != _indexGeneration) return;
          await store.setTotal(dictionary.id, total);
          final current = _states[dictionary.id];
          _states[dictionary.id] = FullTextIndexState(
            status: FullTextIndexStatus.building,
            indexed: current?.indexed ?? 0,
            total: total,
          );
          notifyListeners();
        },
        cancelToken: cancelToken,
      );
      if (generation != _indexGeneration) {
        // The indexes were cleared while this build ran; its partial
        // output went away with the deleted file, so report not built
        // instead of marking the deleted tables ready.
        _states[dictionary.id] = const FullTextIndexState(
          status: FullTextIndexStatus.notBuilt,
        );
      } else if (cancelToken.isCancelled) {
        // Keep the partial index: the next build resumes from it.
        final meta = await store.meta(dictionary.id);
        _states[dictionary.id] = FullTextIndexState(
          status: FullTextIndexStatus.notBuilt,
          indexed: meta?.indexed ?? 0,
          total: meta?.total ?? 0,
        );
      } else {
        final meta = await store.meta(dictionary.id);
        await store.markComplete(dictionary.id, meta?.total ?? 0);
        _states[dictionary.id] = FullTextIndexState(
          status: FullTextIndexStatus.ready,
          indexed: meta?.indexed ?? 0,
          total: meta?.total ?? 0,
        );
      }
    } catch (e, stackTrace) {
      // A clear that landed mid-build is not a failure of this index:
      // the file is simply gone, so report not built and let the next
      // search rebuild it.
      if (generation != _indexGeneration) {
        _states[dictionary.id] = const FullTextIndexState(
          status: FullTextIndexStatus.notBuilt,
        );
      } else {
        // A build that dies in the isolate only reports "failed" to the
        // page; log the underlying error so it can be diagnosed.
        talker.error(
          "Failed to build full-text index for dictionary "
          "${dictionary.id} (${dictionary.path}): $e",
          e,
          stackTrace,
        );
        // markFailed itself may fail when the store is broken; the
        // in-memory state is what the page reads, so never let this throw.
        try {
          await store.markFailed(dictionary.id);
        } catch (_) {}
        _states[dictionary.id] = const FullTextIndexState(
          status: FullTextIndexStatus.failed,
        );
      }
    } finally {
      _cancelTokens.remove(dictionary.id);
      notifyListeners();
    }
  }

  void cancelBuild(int dictionaryId) {
    _cancelTokens[dictionaryId]?.cancel();
  }

  /// Cancels the builds of every dictionary except those in [keepIds], e.g.
  /// when the active group changes and the dictionaries that left the group
  /// no longer need an index. Already-finished or never-started builds are
  /// unaffected; a cancelled build keeps its partial index and resumes if
  /// its dictionary becomes active again.
  void cancelBuildsExcept(Set<int> keepIds) {
    for (final entry in _cancelTokens.entries) {
      if (!keepIds.contains(entry.key)) {
        entry.value.cancel();
      }
    }
  }

  /// Worst index status across the active dictionaries: a build in flight
  /// anywhere reports building, then a failed build, then a dictionary
  /// never built; only when every index is ready does this report ready.
  /// The search bar shows this instead of an unexplained empty list when a
  /// mode needs the index.
  Future<FullTextIndexStatus> indexStatus() async {
    await _reconcileOnce();
    var status = FullTextIndexStatus.ready;
    for (final dictionary in dictionaries()) {
      // Personal dictionaries have no files and no index; they must not
      // drag the aggregate status to notBuilt (or failed), which would
      // make the search bar claim an index is missing for them.
      if (dictionary is LoadedDictionary &&
          DictionaryType.isPersonal(dictionary.type)) {
        continue;
      }
      switch (stateFor(dictionary.id).status) {
        case FullTextIndexStatus.building:
          return FullTextIndexStatus.building;
        case FullTextIndexStatus.failed:
          status = FullTextIndexStatus.failed;
        case FullTextIndexStatus.notBuilt:
          if (status == FullTextIndexStatus.ready) {
            status = FullTextIndexStatus.notBuilt;
          }
        case FullTextIndexStatus.ready:
          break;
      }
    }
    return status;
  }

  /// Searches every active dictionary with a ready index. Dictionaries
  /// still building or never built are skipped; the page drives builds.
  Future<List<FullTextHit>> search(
    String query, {
    bool Function()? isCurrent,
  }) async {
    final expression = buildFtsMatchExpression(query);
    if (expression.isEmpty) return const [];
    return _searchReady(
      (store, dictionaryId) =>
          store.searchOne(dictionaryId, expression, limit: 50),
      isCurrent: isCurrent,
    );
  }

  /// Suffix search across the active dictionaries: headwords ending with
  /// [query]. Same ready-only rule as [search].
  ///
  /// [browseOrder] returns the hits in reverse-dictionary order (grouped by
  /// ending) instead of by relevance, for a caller that shows them as a list
  /// to read rather than as ranked results.
  Future<List<FullTextHit>> searchSuffix(
    String query, {
    int limit = 50,
    bool browseOrder = false,
    bool Function()? isCurrent,
  }) async {
    if (buildSuffixMatchExpression(query).isEmpty) return const [];
    return _searchReady(
      (store, dictionaryId) => store.searchSuffixOne(
        dictionaryId,
        query,
        limit: limit,
        browseOrder: browseOrder,
      ),
      isCurrent: isCurrent,
    );
  }

  /// Multi-word AND search across the active dictionaries: headwords
  /// containing every character/word of [query]. Same ready-only rule as
  /// [search].
  ///
  /// [browseOrder] returns the hits in headword order instead of by
  /// relevance, for a caller that shows them as a list to read.
  Future<List<FullTextHit>> searchHeadwordAnd(
    String query, {
    int limit = 50,
    bool browseOrder = false,
    bool Function()? isCurrent,
  }) async {
    if (buildHeadwordAndMatchExpression(query).isEmpty) return const [];
    return _searchReady(
      (store, dictionaryId) => store.searchHeadwordAndOne(
        dictionaryId,
        query,
        limit: limit,
        browseOrder: browseOrder,
      ),
      isCurrent: isCurrent,
    );
  }

  Future<List<FullTextHit>> searchFuzzy(
    String query, {
    int limit = 50,
    bool browseOrder = false,
    bool Function()? isCurrent,
  }) => _searchReady(
    (store, id) =>
        store.searchFuzzyOne(id, query, limit: limit, browseOrder: browseOrder),
    isCurrent: isCurrent,
    headwordLimit: browseOrder ? limit : null,
  );

  Future<List<FullTextHit>> searchWildcard(
    String query, {
    int limit = 50,
    bool Function()? isCurrent,
  }) => _searchReady(
    (store, id) => store.searchWildcardOne(id, query, limit: limit),
    isCurrent: isCurrent,
    headwordLimit: limit,
  );

  /// Whether [error] shows the index tables do not match the query
  /// (stale or damaged tables), as opposed to a transient failure or a
  /// bad query. User input only ever reaches MATCH expressions, never a
  /// column or table position, so these SQLite messages can only come
  /// from our SQL against the wrong tables.
  bool _isIndexShapeError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains("no such column") ||
        message.contains("no such table") ||
        message.contains("column index out of range");
  }

  /// Runs [run] against every active dictionary with a ready index and
  /// merges by headword up to [headwordLimit] or by rank up to 100. A dictionary still
  /// building, never built, or unreadable contributes nothing.
  ///
  /// The per-dictionary queries run concurrently ([Future.wait]): with the
  /// store's reader pool they execute on separate isolates in parallel
  /// instead of queueing N slow queries behind each other. A newer search
  /// supersedes an older one still in flight (see [_searchGeneration]).
  Future<List<FullTextHit>> _searchReady(
    Future<List<FullTextHit>> Function(
      FullTextIndexStore store,
      int dictionaryId,
    )
    run, {
    int? headwordLimit,
    bool Function()? isCurrent,
  }) async {
    // A pane owns its own generation. It must neither cancel the overlay
    // nor be cancelled by an unrelated overlay query.
    final generation = isCurrent == null ? ++_searchGeneration : null;
    await _reconcileOnce();
    final FullTextIndexStore store;
    try {
      store = await _storeInstance();
    } catch (_) {
      // An unreadable cache store means no results, not a crash.
      return const [];
    }
    final perDictionary = <Future<List<FullTextHit>>>[];
    for (final dictionary in dictionaries()) {
      if (stateFor(dictionary.id).status != FullTextIndexStatus.ready) {
        continue;
      }
      perDictionary.add(_searchOne(store, dictionary.id, run));
    }
    final results = await Future.wait(perDictionary);
    if (!(isCurrent?.call() ?? (generation == _searchGeneration))) {
      // A newer search started while this one was running: its hits are
      // stale — the caller only ever shows the newest query.
      return const [];
    }
    final hits = results.expand((list) => list).toList();
    if (headwordLimit != null) {
      hits.sort((a, b) => compareHeadwords(a.headword, b.headword));
      final seen = <String>{};
      return hits
          .where((hit) => seen.add(hit.headword))
          .take(headwordLimit)
          .toList();
    }
    // bm25 ranks are per-table estimates, so cross-dictionary ordering is
    // approximate — good enough for a merged list.
    hits.sort((a, b) => a.rank.compareTo(b.rank));
    return hits.take(100).toList(growable: false);
  }

  /// One dictionary's query, with the per-dictionary failure handling the
  /// old serial loop used to do inline: one unreadable index must not
  /// break search across the rest.
  Future<List<FullTextHit>> _searchOne(
    FullTextIndexStore store,
    int dictionaryId,
    Future<List<FullTextHit>> Function(
      FullTextIndexStore store,
      int dictionaryId,
    )
    run,
  ) async {
    try {
      return await run(store, dictionaryId);
    } catch (e) {
      // But a query that fails because the tables do not match the
      // query — a stale index whose shape predates the columns the
      // query needs — is index corruption, not a bad query: user
      // input only ever reaches MATCH expressions, never a column or
      // table position, so "no such column/table" and "column index
      // out of range" can only come from our SQL against the wrong
      // tables. Mark it failed so the full-text page offers a retry
      // instead of silently returning nothing. Anything else (a
      // locked database, an I/O error) leaves the state alone and
      // retries on the next search.
      if (_isIndexShapeError(e)) {
        _states[dictionaryId] = const FullTextIndexState(
          status: FullTextIndexStatus.failed,
        );
        try {
          await store.markFailed(dictionaryId);
        } catch (_) {}
        notifyListeners();
      }
      return const [];
    }
  }

  /// Keep late batches and new builds out until the files have been swapped.
  Future<void> replaceDictionaryFiles(
    int id,
    Future<void> Function() publish,
  ) async {
    if (!_replacing.add(id)) {
      throw StateError("Dictionary replacement in progress");
    }
    try {
      cancelBuild(id);
      await _builds[id];
      await dropDictionary(id);
      await publish();
    } finally {
      _replacing.remove(id);
    }
  }

  /// Drops a dictionary's index entirely, e.g. when it is removed.
  ///
  /// Safe for personal dictionaries: they never have index rows, so the
  /// store drops nothing and only the in-memory state is cleared.
  Future<void> dropDictionary(int dictionaryId) async {
    final store = await _storeInstance();
    await store.dropDictionary(dictionaryId);
    _states.remove(dictionaryId);
    notifyListeners();
  }

  /// Deletes every dictionary's index and closes the store, so the next
  /// search rebuilds from scratch. Used by the storage management page.
  /// The store must be closed before the file is deleted: deleting a file
  /// an open connection still points at would leave the service reading
  /// the deleted inode until restart. A store open already in flight is
  /// awaited first, so it cannot reopen the file after the delete.
  Future<void> clearAllIndexes() async {
    // Builds that started before this clear see the new generation and
    // bail out instead of writing into the deleted store.
    _indexGeneration++;
    for (final id in _builds.keys.toList()) {
      cancelBuild(id);
    }
    for (final build in _builds.values.toList()) {
      try {
        await build;
      } catch (_) {}
    }
    final pendingOpen = _storeFuture;
    _storeFuture = null;
    var store = _store;
    _store = null;
    if (pendingOpen != null) {
      try {
        store = await pendingOpen;
      } catch (_) {
        store = null;
      }
    }
    await store?.close();
    final dir = await _databaseDirectory();
    for (final suffix in ["", "-wal", "-shm"]) {
      final file = File(p.join(dir, "full_text_search.db$suffix"));
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
    _states.clear();
    _reconciled = false;
    notifyListeners();
  }

  /// On-disk size of one dictionary's index in bytes, 0 when it has none.
  /// Never throws: the settings UI reads it on page open.
  ///
  /// Personal dictionaries have no index, so this returns 0 for them (the
  /// store sums per-dictionary tables that never exist for a personal id).
  Future<int> indexSizeBytes(int dictionaryId) async {
    try {
      final store = await _storeInstance();
      return await store.indexSizeBytes(dictionaryId);
    } catch (_) {
      return 0;
    }
  }

  /// Deletes a dictionary's index and builds it again from scratch. A
  /// build already in flight is cancelled first and awaited, so its late
  /// batches cannot land in the fresh tables.
  Future<void> rebuildDictionary(LoadedDictionary dictionary) async {
    cancelBuild(dictionary.id);
    await _builds[dictionary.id];
    await dropDictionary(dictionary.id);
    await ensureBuilt(dictionary);
  }

  @override
  void dispose() {
    for (final token in _cancelTokens.values) {
      token.cancel();
    }
    unawaited(_store?.close());
    super.dispose();
  }
}
