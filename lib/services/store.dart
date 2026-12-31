import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:isolate";

import "package:archive/archive_io.dart";
import "package:crypto/crypto.dart";
import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/http_client.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/models/store.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/hunspell.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/audio.dart";
import "package:ciyue/services/bergamot/language_packs.dart"
    show bergamotRuntimeFiles;
import "package:ciyue/services/hunspell.dart";
import "package:ciyue/services/mdd_reader_pool.dart";
import "package:ciyue/services/screen_ocr_preferences.dart";
import "package:ciyue/viewModels/audio.dart";
import "package:dict_reader/dict_reader.dart";
import "package:dio/dio.dart";
import "package:drift/drift.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";
import "package:yaml/yaml.dart";

typedef StoreDownloadProgressCallback = void Function(
  int receivedBytes,
  int totalBytes,
);

/// Rewrites a download or catalog URL according to the user's global mirror
/// settings.
///
/// `api.github.com` is never rewritten because third-party file/CDN mirrors
/// generally do not proxy GitHub's REST API. The jsDelivr (CN) mode also
/// rewrites `huggingface.co` to the `hf-mirror.com` mirror, which serves the
/// same `/<org>/<repo>/resolve/<ref>/<file>` paths.
String applyStoreMirror(
  String url, {
  StoreMirrorMode? mode,
  String? customPrefix,
}) {
  final effectiveMode = mode ?? settings.storeMirrorMode;
  if (effectiveMode == StoreMirrorMode.none) return url;

  final uri = Uri.tryParse(url);
  if (uri == null || !(uri.isScheme("http") || uri.isScheme("https"))) {
    return url;
  }
  if (uri.host == "api.github.com") {
    return url;
  }

  switch (effectiveMode) {
    case StoreMirrorMode.none:
      return url;
    case StoreMirrorMode.jsdelivr:
      if (uri.host == "raw.githubusercontent.com" &&
          uri.pathSegments.length >= 4) {
        final owner = uri.pathSegments[0];
        final repo = uri.pathSegments[1];
        final branch = uri.pathSegments[2];
        final filePath = uri.pathSegments.sublist(3).join("/");
        return "https://cdn.jsdelivr.net/gh/$owner/$repo@$branch/$filePath";
      }
      if (uri.host == "huggingface.co" || uri.host == "www.huggingface.co") {
        return uri.replace(host: "hf-mirror.com", scheme: "https").toString();
      }
      return url;
    case StoreMirrorMode.custom:
      final prefix = (customPrefix ?? settings.storeCustomMirrorPrefix).trim();
      if (prefix.isEmpty) return url;
      if (uri.host == "github.com" || uri.host == "raw.githubusercontent.com") {
        final normalizedPrefix = prefix.endsWith("/") || prefix.endsWith("=")
            ? prefix
            : "$prefix/";
        return "$normalizedPrefix$url";
      }
      return url;
  }
}

/// Simple wildcard (`*` and `?`) matcher for GitHub Release asset names.
bool matchStoreAssetPattern(String filename, String pattern) {
  final escaped = RegExp.escape(pattern)
      .replaceAll(r"\*", ".*")
      .replaceAll(r"\?", ".");
  return RegExp("^$escaped\$", caseSensitive: false).hasMatch(filename);
}

/// Returns the expected size of a downloaded file, or null when the response
/// body is encoded and `Content-Length` does not describe the decoded file.
int? storeDownloadExpectedLength({
  String? contentLength,
  String? contentEncoding,
}) {
  if (contentEncoding != null && contentEncoding.isNotEmpty) return null;
  return int.tryParse(contentLength ?? "");
}

class StoreReleaseAsset {
  final String name;
  final String downloadUrl;
  final int size;
  final String? updatedAt;

  const StoreReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
    this.updatedAt,
  });
}

class StoreReleaseInfo {
  final String tagName;
  final String? publishedAt;
  final List<StoreReleaseAsset> assets;

  const StoreReleaseInfo({
    required this.tagName,
    this.publishedAt,
    required this.assets,
  });

  String get versionToken => "$tagName@${publishedAt ?? ""}";
}

class StoreResolvedDownload {
  final List<StoreDirectFile> files;
  final String? remoteVersion;

  const StoreResolvedDownload({
    required this.files,
    required this.remoteVersion,
  });
}

/// Why a locally picked OCR model package could not be imported. The UI maps
/// each case to its own localized explanation.
enum OcrModelImportFailure {
  noRecognitionModel,
  noInferenceYaml,
  noCharacters,
  noDetector,
}

class OcrModelImportException implements Exception {
  const OcrModelImportException(this.failure);

  final OcrModelImportFailure failure;

  @override
  String toString() => "OcrModelImportException(${failure.name})";
}

class _OcrModelPackage {
  const _OcrModelPackage({
    required this.detection,
    required this.recognition,
    required this.inferenceYaml,
    required this.characters,
  });

  final File detection;
  final File recognition;
  final File inferenceYaml;
  final List<String> characters;
}

class _OcrModelManifest {
  const _OcrModelManifest({
    required this.local,
    required this.id,
    required this.name,
    required this.description,
    required this.author,
    required this.license,
    required this.sourceUrl,
    required this.languages,
    required this.scripts,
  });

  final bool local;
  final String id;
  final String name;
  final String description;
  final String author;
  final String license;
  final String sourceUrl;
  final List<String> languages;
  final List<String> scripts;
}

class _CachedResponse {
  final dynamic data;
  final String? etag;
  final DateTime fetchedAt;

  const _CachedResponse({
    required this.data,
    required this.etag,
    required this.fetchedAt,
  });
}

class StoreCatalogFailure {
  final StoreCatalogSource source;
  final Object error;

  const StoreCatalogFailure({required this.source, required this.error});
}

class StoreCatalogFetchResult {
  final List<StoreItemEntry> entries;
  final List<StoreCatalogFailure> failures;
  final int enabledSourceCount;
  final int remoteEntryCount;

  const StoreCatalogFetchResult({
    required this.entries,
    required this.failures,
    required this.enabledSourceCount,
    required this.remoteEntryCount,
  });

  bool get allFailed =>
      enabledSourceCount > 0 &&
      remoteEntryCount == 0 &&
      failures.length == enabledSourceCount;
}

class StoreService {
  static final StoreService instance = StoreService();

  static const _cacheTtl = Duration(minutes: 30);

  final Map<String, ({StoreCatalog catalog, DateTime fetchedAt})>
  _catalogCache = {};
  final Map<String, _CachedResponse> _apiCache = {};

  Future<StoreCatalog> fetchCatalogFromUrl(
    String rawUrl, {
    bool forceRefresh = false,
    Future<String?> Function(String url)? fetcher,
  }) async {
    final url = applyStoreMirror(rawUrl);
    final cached = _catalogCache[url];
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached.catalog;
    }

    final body = fetcher != null
        ? await fetcher(url)
        : (await AppHttp.dio.get<String>(
            url,
            options: Options(responseType: ResponseType.plain),
          )).data;
    if (body == null || body.trim().isEmpty) {
      throw const FormatException("Empty catalog response");
    }

    final catalog = StoreCatalogParser.parse(
      body,
      onWarning: (msg) => talker.warning("[Store] $msg"),
    );
    _catalogCache[url] = (catalog: catalog, fetchedAt: DateTime.now());
    return catalog;
  }

  Future<StoreCatalogFetchResult> fetchCatalogs({
    List<StoreCatalogSource>? sources,
    bool forceRefresh = false,
    Future<String?> Function(String url)? fetcher,
  }) async {
    final enabledSources = (sources ?? settings.storeCatalogSources)
        .where((s) => s.enabled)
        .toList(growable: false);

    if (enabledSources.isEmpty) {
      return const StoreCatalogFetchResult(
        entries: [],
        failures: [],
        enabledSourceCount: 0,
        remoteEntryCount: 0,
      );
    }

    final perSourceResults = await Future.wait(
      enabledSources.map((source) async {
        try {
          final catalog = await fetchCatalogFromUrl(
            source.url,
            forceRefresh: forceRefresh,
            fetcher: fetcher,
          );
          return (source: source, catalog: catalog, error: null as Object?);
        } catch (e) {
          talker.warning("[Store] Failed to load catalog ${source.url}: $e");
          return (source: source, catalog: null as StoreCatalog?, error: e);
        }
      }),
    );

    final entries = <StoreItemEntry>[];
    final seenKeys = <String>{};
    final failures = <StoreCatalogFailure>[];
    var remoteEntryCount = 0;
    for (final result in perSourceResults) {
      if (result.catalog != null) {
        for (final item in result.catalog!.items) {
          final entry = StoreItemEntry(
            source: result.source,
            item: item,
            catalogName: result.catalog!.name,
          );
          if (!seenKeys.add(entry.storageKey)) continue;
          entries.add(entry);
          remoteEntryCount++;
        }
      } else if (result.error != null) {
        failures.add(
          StoreCatalogFailure(source: result.source, error: result.error!),
        );
      }
    }

    return StoreCatalogFetchResult(
      entries: entries,
      failures: failures,
      enabledSourceCount: enabledSources.length,
      remoteEntryCount: remoteEntryCount,
    );
  }

  /// Checks whether an installed item has a newer remote version.
  ///
  /// Only `github_release` and `github_raw` support automatic update checks;
  /// `direct` items rely on manual re-download.
  Future<bool> hasUpdate(
    StoreItem item,
    StoreInstalledItem installed, {
    bool forceRefresh = false,
  }) async {
    try {
      final latestVersion = await fetchLatestRemoteVersion(
        item,
        forceRefresh: forceRefresh,
      );
      if (latestVersion == null) return false;
      if (installed.remoteVersion == null || installed.remoteVersion!.isEmpty) {
        return true;
      }
      return latestVersion != installed.remoteVersion;
    } catch (e) {
      talker.warning("[Store] Update check failed for ${item.id}: $e");
      return false;
    }
  }

  Future<String?> fetchLatestRemoteVersion(
    StoreItem item, {
    bool forceRefresh = false,
  }) async {
    switch (item.source.type) {
      case StoreSourceType.githubRelease:
        final release = await fetchReleaseInfo(
          item.source.repo!,
          tag: item.source.tag,
          forceRefresh: forceRefresh,
        );
        return release.versionToken;
      case StoreSourceType.githubRaw:
        final branch = item.source.branch ?? "main";
        final firstFile = item.source.rawFiles.first;
        return fetchRawFileVersion(
          item.source.repo!,
          branch,
          firstFile,
          forceRefresh: forceRefresh,
        );
      case StoreSourceType.direct:
        return null;
    }
  }

  Future<StoreReleaseInfo> fetchReleaseInfo(
    String repo, {
    String? tag,
    bool forceRefresh = false,
  }) async {
    final endpoint = tag == null || tag.isEmpty
        ? "https://api.github.com/repos/$repo/releases/latest"
        : "https://api.github.com/repos/$repo/releases/tags/$tag";
    final data = await _getGitHubJson(endpoint, forceRefresh: forceRefresh);
    if (data is! Map) {
      throw const FormatException("Unexpected GitHub release response");
    }

    final rawAssets = data["assets"] as List<dynamic>? ?? const [];
    final assets = <StoreReleaseAsset>[];
    for (final raw in rawAssets) {
      if (raw is! Map) continue;
      final name = raw["name"]?.toString() ?? "";
      final downloadUrl = raw["browser_download_url"]?.toString() ?? "";
      if (name.isEmpty || downloadUrl.isEmpty) continue;
      assets.add(
        StoreReleaseAsset(
          name: name,
          downloadUrl: downloadUrl,
          size: (raw["size"] as num?)?.toInt() ?? 0,
          updatedAt: raw["updated_at"]?.toString(),
        ),
      );
    }

    return StoreReleaseInfo(
      tagName: data["tag_name"]?.toString() ?? "",
      publishedAt: data["published_at"]?.toString(),
      assets: assets,
    );
  }

  Future<String?> fetchRawFileVersion(
    String repo,
    String branch,
    String filePath, {
    bool forceRefresh = false,
  }) async {
    final encodedBranch = Uri.encodeQueryComponent(branch);
    final encodedPath = Uri.encodeQueryComponent(filePath);
    final endpoint =
        "https://api.github.com/repos/$repo/commits?sha=$encodedBranch&path=$encodedPath&per_page=1";
    final data = await _getGitHubJson(endpoint, forceRefresh: forceRefresh);
    if (data is! List || data.isEmpty) return null;
    final first = data.first;
    if (first is! Map) return null;
    final sha = first["sha"]?.toString() ?? "";
    final commit = first["commit"];
    final date = commit is Map
        ? (commit["committer"] is Map
              ? commit["committer"]["date"]?.toString()
              : null)
        : null;
    if (sha.isEmpty) return null;
    return "$sha@${date ?? ""}";
  }

  Future<dynamic> _getGitHubJson(
    String url, {
    bool forceRefresh = false,
  }) async {
    final cached = _apiCache[url];
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached.data;
    }

    final headers = <String, String>{
      "Accept": "application/vnd.github+json",
      if (cached?.etag != null) "If-None-Match": cached!.etag!,
    };

    final response = await AppHttp.dio.get<dynamic>(
      url,
      options: Options(
        headers: headers,
        validateStatus: (status) =>
            status != null &&
            ((status >= 200 && status < 300) || status == 304),
      ),
    );

    if (response.statusCode == 304 && cached != null) {
      _apiCache[url] = _CachedResponse(
        data: cached.data,
        etag: cached.etag,
        fetchedAt: DateTime.now(),
      );
      return cached.data;
    }

    final etag = response.headers.value("etag");
    _apiCache[url] = _CachedResponse(
      data: response.data,
      etag: etag,
      fetchedAt: DateTime.now(),
    );
    return response.data;
  }

  Future<StoreResolvedDownload> resolveDownload(StoreItem item) async {
    switch (item.source.type) {
      case StoreSourceType.githubRelease:
        final release = await fetchReleaseInfo(
          item.source.repo!,
          tag: item.source.tag,
          forceRefresh: true,
        );
        final matched = <StoreDirectFile>[];
        for (final pattern in item.source.assetPatterns) {
          for (final asset in release.assets) {
            if (matchStoreAssetPattern(asset.name, pattern) &&
                !matched.any((e) => e.filename == asset.name)) {
              matched.add(
                StoreDirectFile(url: asset.downloadUrl, filename: asset.name),
              );
            }
          }
        }
        if (matched.isEmpty) {
          throw StateError(
            "No release assets matched ${item.source.assetPatterns.join(', ')}",
          );
        }
        return StoreResolvedDownload(
          files: matched,
          remoteVersion: release.versionToken,
        );

      case StoreSourceType.githubRaw:
        final repo = item.source.repo!;
        final branch = item.source.branch ?? "main";
        final files = item.source.rawFiles
            .map((filePath) {
              final cleanPath = filePath.startsWith("/")
                  ? filePath.substring(1)
                  : filePath;
              return StoreDirectFile(
                url:
                    "https://raw.githubusercontent.com/$repo/$branch/$cleanPath",
                filename: p.basename(cleanPath),
              );
            })
            .toList(growable: false);

        String? remoteVersion;
        try {
          remoteVersion = await fetchRawFileVersion(
            repo,
            branch,
            item.source.rawFiles.first,
            forceRefresh: true,
          );
        } catch (e) {
          talker.warning(
            "[Store] Could not fetch commit version for ${item.id}: $e",
          );
        }
        return StoreResolvedDownload(
          files: files,
          remoteVersion: remoteVersion,
        );

      case StoreSourceType.direct:
        return StoreResolvedDownload(
          files: item.source.directFiles,
          remoteVersion: null,
        );
    }
  }

  String _safeStorageDirName(String storageKey) {
    return storageKey.replaceAll(RegExp(r"[^a-zA-Z0-9._-]"), "_");
  }

  Future<Directory> _managedItemDirectory(
    StoreItem item, {
    String? storageKey,
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final category = switch (item.type) {
      StoreItemType.dictionary => "dictionaries",
      StoreItemType.hunspell => "hunspell",
      StoreItemType.audio => "audio",
      StoreItemType.ocrModel => "ocr_models",
      StoreItemType.translationModel => "translation_models",
    };
    final dirName = _safeStorageDirName(storageKey ?? item.id);
    return Directory(p.join(supportDir.path, "store", category, dirName));
  }

  Future<Directory> _ocrModelDirectory(String storageKey) async {
    final supportDir = await getApplicationSupportDirectory();
    return Directory(
      p.join(
        supportDir.path,
        "store",
        "ocr_models",
        _safeStorageDirName(storageKey),
      ),
    );
  }

  Future<StoreInstalledItem> downloadAndInstall(
    StoreItem item, {
    String? storageKey,
    required CancelToken cancelToken,
    StoreDownloadProgressCallback? onProgress,
  }) async {
    final effectiveId = storageKey ?? item.id;
    final safeDirName = _safeStorageDirName(effectiveId);
    final resolved = await resolveDownload(item);
    final supportDir = await getApplicationSupportDirectory();
    final tmpDir = Directory(
      p.join(
        supportDir.path,
        "store",
        ".tmp",
        "${safeDirName}_${DateTime.now().millisecondsSinceEpoch}",
      ),
    );
    await tmpDir.create(recursive: true);

    try {
      final downloadedFiles = <File>[];
      final totalFiles = resolved.files.length;
      // Multi-file packages have no size in the catalog. Ask for each file's
      // size first so progress reflects the whole package instead of an
      // arbitrary per-file slice.
      final fileTotals = List<int>.filled(totalFiles, 0);
      if (totalFiles > 1) {
        await Future.wait([
          for (var i = 0; i < totalFiles; i++)
            _fetchDownloadSize(
              applyStoreMirror(resolved.files[i].url),
              cancelToken,
            ).then((size) {
              if (size != null) fileTotals[i] = size;
            }),
        ]);
      }
      final hasPackageSize =
          totalFiles > 1 && fileTotals.every((size) => size > 0);
      final packageTotal = fileTotals.fold<int>(0, (sum, size) => sum + size);
      var completedBytes = 0;

      for (var i = 0; i < totalFiles; i++) {
        final spec = resolved.files[i];
        final downloadUrl = applyStoreMirror(spec.url);
        final destFile = File(p.join(tmpDir.path, spec.filename));
        await destFile.parent.create(recursive: true);

        final response = await AppHttp.dio.download(
          downloadUrl,
          destFile.path,
          options: Options(headers: {"accept-encoding": "identity"}),
          cancelToken: cancelToken,
          onReceiveProgress: (received, total) {
            if (onProgress == null) return;
            if (totalFiles == 1) {
              onProgress(received, total);
            } else {
              onProgress(
                completedBytes + received,
                hasPackageSize ? packageTotal : 0,
              );
            }
          },
        );

        final status = response.statusCode ?? 0;
        if (status < 200 || status >= 300) {
          throw HttpException("Download failed with HTTP $status");
        }
        if (!await destFile.exists() || await destFile.length() == 0) {
          throw const FileSystemException("Downloaded file is empty");
        }
        final expectedLength = storeDownloadExpectedLength(
          contentLength: response.headers.value(Headers.contentLengthHeader),
          contentEncoding: response.headers.value("content-encoding"),
        );
        if (expectedLength != null && expectedLength > 0) {
          final actualLength = await destFile.length();
          if (actualLength != expectedLength) {
            throw FileSystemException(
              "Incomplete download ($actualLength / $expectedLength bytes)",
              destFile.path,
            );
          }
        }
        downloadedFiles.add(destFile);
        completedBytes += await destFile.length();
      }

      // Close active readers before replacing files on disk when updating.
      final existing = await storeInstalledItemDao.getById(effectiveId);
      final existingTargetIds = _parseTargetIds(existing?.targetIds);
      await _prepareExistingTargetsForOverwrite(item, existingTargetIds);

      final targetDir = await _managedItemDirectory(
        item,
        storageKey: effectiveId,
      );
      final List<int> newTargetIds;
      if (item.type == StoreItemType.ocrModel) {
        // Validate and prepare the replacement in staging before touching the
        // working installation, so a bad package cannot delete a good model.
        final prepared = Directory(p.join(tmpDir.path, "prepared"));
        await prepared.create(recursive: true);
        await _populateInstallDirectory(item, downloadedFiles, prepared);
        await _registerOcrModel(item, prepared, existingTargetIds);
        await _replaceInstallDirectory(prepared, targetDir);
        newTargetIds = const [];
      } else {
        if (await targetDir.exists()) {
          await targetDir.delete(recursive: true);
        }
        await targetDir.create(recursive: true);
        await _populateInstallDirectory(item, downloadedFiles, targetDir);
        newTargetIds = await _registerInstalledFiles(
          item,
          targetDir,
          existingTargetIds,
        );
      }

      final now = DateTime.now();
      await storeInstalledItemDao.upsert(
        StoreInstalledItemsCompanion(
          itemId: Value(effectiveId),
          type: Value(item.type.name),
          format: Value(item.format.name),
          installDir: Value(targetDir.path),
          remoteVersion: Value(resolved.remoteVersion),
          installedAt: Value(now),
          targetIds: Value(newTargetIds.join(",")),
        ),
      );

      return (await storeInstalledItemDao.getById(effectiveId))!;
    } finally {
      if (await tmpDir.exists()) {
        try {
          await tmpDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<void> _populateInstallDirectory(
    StoreItem item,
    List<File> downloadedFiles,
    Directory targetDir,
  ) async {
    if (item.extract) {
      for (final file in downloadedFiles) {
        await _extractZipSafely(file, targetDir);
      }
    } else {
      for (final file in downloadedFiles) {
        final dest = File(p.join(targetDir.path, p.basename(file.path)));
        await file.copy(dest.path);
      }
    }
  }

  Future<void> _replaceInstallDirectory(
    Directory prepared,
    Directory target,
  ) async {
    await target.parent.create(recursive: true);
    Directory? backup;
    if (await target.exists()) {
      backup = Directory(
        "${target.path}.old_${DateTime.now().microsecondsSinceEpoch}",
      );
      await target.rename(backup.path);
    }
    try {
      await prepared.rename(target.path);
    } catch (_) {
      if (backup != null && await backup.exists()) {
        try {
          if (await target.exists()) {
            await target.delete(recursive: true);
          }
          await backup.rename(target.path);
        } catch (_) {}
      }
      rethrow;
    }
    if (backup != null && await backup.exists()) {
      try {
        await backup.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// Returns the size of [url] when the server reports it, so multi-file
  /// downloads can show a real package total. Missing or failed HEAD requests
  /// are ignored and progress falls back to received bytes only; a user
  /// cancellation still propagates.
  Future<int?> _fetchDownloadSize(String url, CancelToken cancelToken) async {
    try {
      final response = await AppHttp.dio.head(
        url,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            "accept-encoding": "identity",
            // Some hosts (Hugging Face's YAML files among them) answer HEAD
            // without a length unless a range is requested; the total then
            // arrives in Content-Range.
            "range": "bytes=0-0",
          },
        ),
      );
      final contentRange = response.headers.value("content-range");
      if (contentRange != null) {
        final total = int.tryParse(contentRange.split("/").last);
        if (total != null && total > 0) return total;
      }
      final length = int.tryParse(
        response.headers.value(Headers.contentLengthHeader) ?? "",
      );
      return length != null && length > 0 ? length : null;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _extractZipSafely(File zipFile, Directory targetDir) async {
    // The streaming extractor silently skips entries outside the output
    // directory. Reject them here so an import cannot succeed with a
    // tampered archive containing an escaping path.
    final input = InputFileStream(zipFile.path);
    try {
      final archive = ZipDecoder().decodeStream(
        input,
        verify: true,
        throwOnError: true,
      );
      final canonicalRoot = p.normalize(targetDir.absolute.path);
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final outPath = p.normalize(p.join(canonicalRoot, entry.name));
        if (!p.isWithin(canonicalRoot, outPath)) {
          throw FormatException("Unsafe archive path: ${entry.name}");
        }
      }
    } finally {
      await input.close();
    }

    // Keep the synchronous disk I/O of extraction off the UI isolate.
    final inputPath = zipFile.path;
    final outputPath = targetDir.path;
    await Isolate.run(
      () => extractFileToDisk(
        inputPath,
        outputPath,
        verify: true,
        throwOnError: true,
      ),
    );
  }

  Future<void> _prepareExistingTargetsForOverwrite(
    StoreItem item,
    List<int> existingTargetIds,
  ) async {
    if (existingTargetIds.isEmpty) return;

    switch (item.type) {
      case StoreItemType.dictionary:
        for (final id in existingTargetIds) {
          await dictManager.close(id);
        }
      case StoreItemType.hunspell:
        await hunspellManager.close();
      case StoreItemType.audio:
        for (final id in existingTargetIds) {
          final existingAudio = (await mddAudioListDao.allOrdered())
              .where((e) => e.id == id)
              .firstOrNull;
          if (existingAudio != null) {
            closeZipAudioReader(existingAudio.path);
            await closeMddReader(existingAudio.path);
          }
        }
      case StoreItemType.ocrModel:
      case StoreItemType.translationModel:
        break;
    }
  }

  Future<List<int>> _registerInstalledFiles(
    StoreItem item,
    Directory targetDir,
    List<int> existingTargetIds,
  ) async {
    switch (item.type) {
      case StoreItemType.dictionary:
        return _registerDictionary(item, targetDir, existingTargetIds);
      case StoreItemType.hunspell:
        return _registerHunspell(targetDir, existingTargetIds);
      case StoreItemType.audio:
        return _registerAudioPacks(item, targetDir, existingTargetIds);
      case StoreItemType.ocrModel:
        return _registerOcrModel(item, targetDir, existingTargetIds);
      case StoreItemType.translationModel:
        return _registerTranslationModel(item, targetDir);
    }
  }

  Future<List<int>> _registerDictionary(
    StoreItem item,
    Directory targetDir,
    List<int> existingTargetIds,
  ) async {
    final targetExtension = switch (item.format) {
      StoreItemFormat.stardict => ".ifo",
      StoreItemFormat.zim => ".zim",
      _ => ".mdx",
    };

    final found = <File>[];
    await for (final entity in targetDir.list(recursive: true)) {
      if (entity is File &&
          p.extension(entity.path).toLowerCase() == targetExtension) {
        found.add(entity);
      }
    }
    if (found.isEmpty) {
      throw FileSystemException(
        "No $targetExtension file found after installation",
        targetDir.path,
      );
    }

    found.sort((a, b) => a.path.compareTo(b.path));
    final dictFile = found.first;
    final dictBasePath = p.withoutExtension(dictFile.path);
    final dictType = switch (item.format) {
      StoreItemFormat.stardict => DictionaryType.stardict,
      StoreItemFormat.zim => DictionaryType.zim,
      _ => 1,
    };

    if (existingTargetIds.isNotEmpty) {
      final existingId = existingTargetIds.first;
      final existingRow = (await dictionaryListDao.all())
          .where((e) => e.id == existingId)
          .firstOrNull;
      if (existingRow != null) {
        await (mainDatabase.update(
          mainDatabase.dictionaryList,
        )..where((t) => t.id.isValue(existingId))).write(
          DictionaryListCompanion(
            path: Value(dictBasePath),
            type: Value(dictType),
          ),
        );
        if (dictManager.dictIds.contains(existingId)) {
          await dictManager.add(existingId, dictBasePath);
        }
        return [existingId];
      }
    }

    final newId = await dictionaryListDao.add(
      dictBasePath,
      item.name,
      type: dictType,
    );
    final groupIds = await dictGroupDao.getDictIds(dictManager.groupId);
    if (!groupIds.contains(newId)) {
      groupIds.add(newId);
      await dictGroupDao.updateDictIds(dictManager.groupId, groupIds);
      dictManager.dictIds = groupIds;
    }
    await dictManager.add(newId, dictBasePath);
    return [newId];
  }

  Future<List<int>> _registerHunspell(
    Directory targetDir,
    List<int> existingTargetIds,
  ) async {
    final pairs = await findHunspellPairs(targetDir);
    if (pairs.isEmpty) {
      throw FileSystemException(
        "No valid .aff/.dic Hunspell pair found",
        targetDir.path,
      );
    }

    if (existingTargetIds.isNotEmpty && pairs.length == 1) {
      final existingId = existingTargetIds.first;
      final existingRow = (await hunspellSourceDao.all())
          .where((e) => e.id == existingId)
          .firstOrNull;
      if (existingRow != null) {
        await (mainDatabase.update(
          mainDatabase.hunspellSource,
        )..where((t) => t.id.isValue(existingId))).write(
          HunspellSourceCompanion(
            affPath: Value(pairs.first.affPath),
            dicPath: Value(pairs.first.dicPath),
          ),
        );
        await reloadHunspellFromDatabase();
        return [existingId];
      }
    }

    final registeredIds = <int>[];
    final groupId = dictManager.groupId;
    final memberIds = await dictGroupDao.getHunspellIds(groupId);
    for (final pair in pairs) {
      final existing = (await hunspellSourceDao.all())
          .where((s) => s.affPath == pair.affPath && s.dicPath == pair.dicPath)
          .firstOrNull;
      final id =
          existing?.id ??
          await hunspellSourceDao.add(
            name: pair.name,
            affPath: pair.affPath,
            dicPath: pair.dicPath,
            enabled: true,
          );
      registeredIds.add(id);
      if (!memberIds.contains(id)) memberIds.add(id);
    }
    await dictGroupDao.updateHunspellIds(groupId, memberIds);
    await reloadHunspellFromDatabase(groupId: groupId);
    return registeredIds;
  }

  Future<List<int>> _registerOcrModel(
    StoreItem item,
    Directory targetDir,
    List<int> existingTargetIds,
  ) async {
    if (item.scripts.isEmpty) {
      throw const FormatException(
        "OCR model package has no supported writing systems",
      );
    }
    final files = await targetDir
        .list(recursive: true)
        .where((entity) => entity is File)
        .cast<File>()
        .toList();
    files.sort((a, b) => a.path.compareTo(b.path));
    final onnxFiles = files
        .where((file) => p.extension(file.path).toLowerCase() == ".onnx")
        .toList();
    final rootDetectorPath = p.join(targetDir.path, "det.onnx");
    final detectorCandidates = onnxFiles
        .where((file) => p.basename(file.path).toLowerCase() == "det.onnx")
        .toList();
    if (detectorCandidates.isEmpty) {
      throw FileSystemException(
        "OCR model package must contain det.onnx and a recognition .onnx",
        targetDir.path,
      );
    }
    final detection = detectorCandidates.firstWhere(
      (file) => p.equals(file.path, rootDetectorPath),
      orElse: () => detectorCandidates.first,
    );
    final recognition = await _pickRecognitionFile(
      onnxFiles
          .where(
            (file) =>
                !p.equals(file.path, detection.path) &&
                p.basename(file.path).toLowerCase() != "det.onnx",
          )
          .toList(),
    );
    if (recognition == null) {
      throw FileSystemException(
        "OCR model package must contain det.onnx and a recognition .onnx",
        targetDir.path,
      );
    }

    File? inferenceYaml;
    var characters = const <String>[];
    final yamlFiles = files.where((file) {
      final extension = p.extension(file.path).toLowerCase();
      return extension == ".yml" || extension == ".yaml";
    }).toList();
    for (final candidate in yamlFiles) {
      try {
        final parsed = _ocrCharactersFromInferenceYaml(
          await candidate.readAsString(),
        );
        if (parsed.isEmpty) continue;
        inferenceYaml = candidate;
        characters = parsed;
        break;
      } catch (_) {
        continue;
      }
    }
    if (yamlFiles.isEmpty) {
      throw FileSystemException(
        "OCR model package is missing its inference YAML",
        targetDir.path,
      );
    }
    if (inferenceYaml == null) {
      throw const FormatException(
        "OCR model inference YAML has no character dictionary",
      );
    }

    // The native engine opens fixed root filenames, so normalize packages
    // whose files are nested or use a different recognition name.
    await _moveOcrModelFileToRoot(detection, File(rootDetectorPath));
    await _moveOcrModelFileToRoot(
      recognition,
      File(p.join(targetDir.path, "rec.onnx")),
    );
    // The native decoder indexes this list directly, and PaddleOCR appends a
    // blank entry for the CTC blank token.
    await File(p.join(targetDir.path, "keys.txt"))
        .writeAsString("${characters.join("\n")}\n \n");
    await _writeOcrModelManifest(
      File(p.join(targetDir.path, ocrModelManifestFileName)),
      _OcrModelManifest(
        local: false,
        id: item.id,
        name: item.name,
        description: item.description,
        author: item.author,
        license: item.license,
        sourceUrl: item.sourceUrl,
        languages: item.languages,
        scripts: item.scripts,
      ),
    );
    return const [];
  }

  /// Decompresses downloaded Bergamot model/runtime files and verifies each
  /// decoded file against the catalog's SHA-256 digest and byte limit. Model
  /// files are single-member `.gz`; the runtime is a `.tgz` tar archive whose
  /// `package/worker/*` entries are flattened to root names.
  Future<List<int>> _registerTranslationModel(
    StoreItem item,
    Directory targetDir,
  ) async {
    final specs = item.source.directFiles;
    for (final spec in specs) {
      final downloaded = File(p.join(targetDir.path, spec.filename));
      if (!await downloaded.exists()) {
        throw FileSystemException(
          "Missing downloaded Bergamot file ${spec.filename}",
          downloaded.path,
        );
      }
      final isRuntime = spec.filename.endsWith(".tgz");
      final decodedName = spec.filename.endsWith(".gz")
          ? spec.filename.substring(0, spec.filename.length - 3)
          : spec.filename;
      if (isRuntime) {
        // The runtime digest covers the compressed `.tgz` itself.
        final raw = await downloaded.readAsBytes();
        if (spec.sha256 != null &&
            sha256.convert(raw).toString().toLowerCase() !=
                spec.sha256!.toLowerCase()) {
          throw FormatException("SHA-256 mismatch for ${spec.filename}");
        }
        // Runtime archive: extract package/worker/* to root filenames.
        final archive = TarDecoder().decodeBytes(gzip.decode(raw));
        final runtimeEntries = {
          for (final entry in archive.files)
            if (entry.isFile && entry.name.startsWith("package/worker/"))
              p.basename(entry.name): entry.content,
        };
        for (final name in bergamotRuntimeFiles) {
          final content = runtimeEntries[name];
          if (content == null) {
            throw FormatException("Runtime archive missing $name");
          }
          await File(p.join(targetDir.path, name)).writeAsBytes(content);
        }
        await downloaded.delete();
      } else {
        final bytes = await _gunzipBounded(downloaded, spec.bytes);
        if (spec.sha256 != null &&
            sha256.convert(bytes).toString().toLowerCase() !=
                spec.sha256!.toLowerCase()) {
          throw FormatException("SHA-256 mismatch for $decodedName");
        }
        await File(p.join(targetDir.path, decodedName)).writeAsBytes(bytes);
        await downloaded.delete();
      }
    }
    return const [];
  }

  Future<List<int>> _gunzipBounded(File source, int? byteLimit) async {
    final output = <int>[];
    await for (final chunk in source.openRead().transform(gzip.decoder)) {
      output.addAll(chunk);
      if (byteLimit != null && output.length > byteLimit) {
        throw const FormatException("Decompressed Bergamot file exceeds limit");
      }
    }
    return output;
  }

  Future<void> _moveOcrModelFileToRoot(File source, File destination) async {
    if (p.equals(p.normalize(source.path), p.normalize(destination.path))) {
      return;
    }
    if (await destination.exists()) {
      await destination.delete();
    }
    try {
      await source.rename(destination.path);
    } on FileSystemException {
      await source.copy(destination.path);
      await source.delete();
    }
  }

  static List<String> _ocrCharactersFromInferenceYaml(String content) {
    final document = loadYaml(content);
    if (document is! Map) return const [];
    final postProcess = document["PostProcess"];
    if (postProcess is! Map) return const [];
    final characters = postProcess["character_dict"];
    if (characters is! List) return const [];
    return characters
        .map((character) => character?.toString() ?? "")
        .toList(growable: false);
  }

  /// Installs an OCR model from a directory the user picked (a plain folder or
  /// a copy made by the Android folder picker).
  Future<StoreInstalledItem> importLocalOcrModelDirectory(
    Directory sourceDirectory, {
    required String name,
    required List<String> scripts,
  }) async {
    final files = await sourceDirectory
        .list(recursive: true, followLinks: false)
        .where((entity) => entity is File)
        .cast<File>()
        .toList();
    return _installLocalOcrModel(files, name: name, scripts: scripts);
  }

  /// Installs an OCR model from individual files (one ZIP package or the raw
  /// `det.onnx` / recognition `.onnx` / inference YAML).
  Future<StoreInstalledItem> importLocalOcrModelFiles(
    List<File> sourceFiles, {
    required String name,
    required List<String> scripts,
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final staging = Directory(
      p.join(
        supportDir.path,
        "store",
        ".tmp",
        "ocr_import_${DateTime.now().microsecondsSinceEpoch}",
      ),
    );
    await staging.create(recursive: true);
    try {
      if (sourceFiles.length == 1 &&
          p.extension(sourceFiles.single.path).toLowerCase() == ".zip") {
        await _extractZipSafely(sourceFiles.single, staging);
      } else {
        for (var i = 0; i < sourceFiles.length; i++) {
          final file = sourceFiles[i];
          var filename = p.basename(file.path);
          if (filename.isEmpty) filename = "file_$i";
          final destination = File(p.join(staging.path, filename));
          // Files picked from different folders can share a name; keep both
          // rather than overwriting one with the other.
          final finalDestination = await destination.exists()
              ? File(p.join(staging.path, "${i}_$filename"))
              : destination;
          await file.copy(finalDestination.path);
        }
      }
      final files = await staging
          .list(recursive: true, followLinks: false)
          .where((entity) => entity is File)
          .cast<File>()
          .toList();
      return await _installLocalOcrModel(files, name: name, scripts: scripts);
    } finally {
      if (await staging.exists()) {
        try {
          await staging.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  /// Every installed OCR model, reconstructed from the manifest each install
  /// writes. Local imports and catalog-installed models whose catalog entry is
  /// currently unavailable stay visible and manageable in the Store without
  /// depending on remote catalog discovery.
  Future<List<StoreItemEntry>> installedOcrModelEntries() async {
    final rows = await storeInstalledItemDao.all();
    final entries = <StoreItemEntry>[];
    for (final row in rows) {
      if (StoreItemType.tryParse(row.type) != StoreItemType.ocrModel) continue;
      final manifest = await _readOcrModelManifest(
        File(p.join(row.installDir, ocrModelManifestFileName)),
      );
      if (manifest == null) continue;
      final source = _installedOcrModelSource(row.itemId, manifest);
      if (source == null) {
        talker.warning(
          "[Store] Installed OCR model ${row.itemId} does not match manifest "
          "id ${manifest.id}; skipping Store entry",
        );
        continue;
      }
      final item = StoreItem(
        id: manifest.id,
        type: StoreItemType.ocrModel,
        name: manifest.name,
        description: manifest.description,
        author: manifest.author,
        license: manifest.license,
        sourceUrl: manifest.sourceUrl,
        languages: manifest.languages,
        format: StoreItemFormat.ppocr,
        extract: false,
        source: const StoreSourceConfig(type: StoreSourceType.direct),
        scripts: manifest.scripts,
      );
      entries.add(
        StoreItemEntry(source: source, item: item, isInstalledOnly: true),
      );
    }
    return entries;
  }

  /// Recovers the catalog source of an installed OCR model from its storage
  /// key, which is `<sourceId>::<itemId>` for non-official sources and
  /// `<itemId>` for the official source.
  StoreCatalogSource? _installedOcrModelSource(
    String storageKey,
    _OcrModelManifest manifest,
  ) {
    if (manifest.local) {
      const source = StoreCatalogSource(
        id: localStoreSourceId,
        name: "Local",
        url: "local",
      );
      return "${source.id}::${manifest.id}" == storageKey ? source : null;
    }
    if (storageKey == manifest.id) {
      return StoreCatalogSource.official();
    }
    final suffix = "::${manifest.id}";
    if (!storageKey.endsWith(suffix)) return null;
    final sourceId = storageKey.substring(0, storageKey.length - suffix.length);
    if (sourceId.isEmpty) return null;
    final configured = settings.storeCatalogSources
        .where((source) => source.id == sourceId)
        .firstOrNull;
    return configured ??
        StoreCatalogSource(id: sourceId, name: sourceId, url: "");
  }

  /// Total on-disk size of an installed item. Used by the Store cards and the
  /// storage page so both report the same number.
  Future<int> installedItemSize(StoreInstalledItem installed) async {
    final dir = Directory(installed.installDir);
    if (!await dir.exists()) return 0;
    var total = 0;
    try {
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) total += await entity.length();
      }
    } catch (_) {
      return total;
    }
    return total;
  }

  Future<StoreInstalledItem> _installLocalOcrModel(
    List<File> sourceFiles, {
    required String name,
    required List<String> scripts,
  }) async {
    if (scripts.isEmpty) {
      throw const FormatException(
        "OCR model package has no supported writing systems",
      );
    }
    final package = await _selectOcrModelPackage(sourceFiles);
    final safeName = _safeStorageDirName(name).toLowerCase();
    final localId =
        "ocr_${safeName.isEmpty ? "model" : safeName}_"
        "${DateTime.now().microsecondsSinceEpoch}";
    final storageKey = "$localStoreSourceId::$localId";
    final targetDir = await _ocrModelDirectory(storageKey);
    await targetDir.create(recursive: true);

    try {
      await package.detection.copy(p.join(targetDir.path, "det.onnx"));
      await package.recognition.copy(p.join(targetDir.path, "rec.onnx"));
      await package.inferenceYaml.copy(p.join(targetDir.path, "inference.yml"));
      await File(p.join(targetDir.path, "keys.txt"))
          .writeAsString("${package.characters.join("\n")}\n \n");
      await _writeOcrModelManifest(
        File(p.join(targetDir.path, ocrModelManifestFileName)),
        _OcrModelManifest(
          local: true,
          id: localId,
          name: name,
          description: "",
          author: "Local",
          license: "Unknown",
          sourceUrl: "",
          languages: const [],
          scripts: scripts,
        ),
      );
      await storeInstalledItemDao.upsert(
        StoreInstalledItemsCompanion(
          itemId: Value(storageKey),
          type: Value(StoreItemType.ocrModel.name),
          format: Value(StoreItemFormat.ppocr.name),
          installDir: Value(targetDir.path),
          installedAt: Value(DateTime.now()),
          targetIds: const Value(""),
        ),
      );
      return (await storeInstalledItemDao.getById(storageKey))!;
    } catch (_) {
      if (await targetDir.exists()) {
        try {
          await targetDir.delete(recursive: true);
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<_OcrModelPackage> _selectOcrModelPackage(List<File> files) async {
    final sortedFiles = [...files]..sort((a, b) => a.path.compareTo(b.path));
    final onnxFiles = sortedFiles
        .where((file) => p.extension(file.path).toLowerCase() == ".onnx")
        .toList();
    if (onnxFiles.isEmpty) {
      throw const OcrModelImportException(
        OcrModelImportFailure.noRecognitionModel,
      );
    }

    File? inferenceYaml;
    var characters = const <String>[];
    final yamlFiles = sortedFiles.where((file) {
      final extension = p.extension(file.path).toLowerCase();
      return extension == ".yml" || extension == ".yaml";
    }).toList();
    for (final candidate in yamlFiles) {
      try {
        final parsed = _ocrCharactersFromInferenceYaml(
          await candidate.readAsString(),
        );
        if (parsed.isEmpty) continue;
        inferenceYaml = candidate;
        characters = parsed;
        break;
      } catch (_) {
        continue;
      }
    }
    if (inferenceYaml == null) {
      throw OcrModelImportException(
        yamlFiles.isEmpty
            ? OcrModelImportFailure.noInferenceYaml
            : OcrModelImportFailure.noCharacters,
      );
    }

    final explicitDetection = onnxFiles
        .where((file) => p.basename(file.path).toLowerCase() == "det.onnx")
        .firstOrNull;
    final recognitionCandidates = onnxFiles
        .where((file) => file.path != explicitDetection?.path)
        .toList();
    final siblings = recognitionCandidates
        .where((file) => p.equals(file.parent.path, inferenceYaml!.parent.path))
        .toList();
    final recognition = await _pickRecognitionFile(
      siblings.isNotEmpty ? siblings : recognitionCandidates,
    );
    if (recognition == null) {
      throw const OcrModelImportException(
        OcrModelImportFailure.noRecognitionModel,
      );
    }

    File? detection = explicitDetection;
    if (detection == null) {
      final candidates = onnxFiles
          .where((file) => file.path != recognition.path)
          .toList();
      detection = _pickDetectionFile(candidates);
    }
    detection ??= await _findInstalledDetector();
    if (detection == null) {
      throw const OcrModelImportException(OcrModelImportFailure.noDetector);
    }

    return _OcrModelPackage(
      detection: detection,
      recognition: recognition,
      inferenceYaml: inferenceYaml,
      characters: characters,
    );
  }

  Future<File?> _pickRecognitionFile(List<File> candidates) async {
    if (candidates.isEmpty) return null;
    for (final name in const ["rec.onnx", "inference.onnx"]) {
      final match = candidates
          .where((file) => p.basename(file.path).toLowerCase() == name)
          .firstOrNull;
      if (match != null) return match;
    }
    final named = candidates
        .where((file) => p.basename(file.path).toLowerCase().contains("rec"))
        .firstOrNull;
    if (named != null) return named;
    // With no naming hint, the recognition model is normally the larger of
    // the remaining ONNX files.
    File? largest;
    var largestSize = -1;
    for (final file in candidates) {
      final size = await file.length();
      if (size > largestSize) {
        largest = file;
        largestSize = size;
      }
    }
    return largest;
  }

  File? _pickDetectionFile(List<File> candidates) {
    if (candidates.isEmpty) return null;
    final named = candidates
        .where((file) => p.basename(file.path).toLowerCase() == "det.onnx")
        .firstOrNull;
    if (named != null) return named;
    return candidates
        .where((file) => p.basename(file.path).toLowerCase().contains("det"))
        .firstOrNull;
  }

  /// Reuses the shared detector from an already installed model when the
  /// user only selected a recognition model and its YAML. The detector is
  /// language-independent, so this avoids requiring the same file twice.
  Future<File?> _findInstalledDetector() async {
    final supportDir = await getApplicationSupportDirectory();
    final root = Directory(p.join(supportDir.path, "store", "ocr_models"));
    if (!await root.exists()) return null;
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final detector = File(p.join(entity.path, "det.onnx"));
      if (await detector.exists()) return detector;
    }
    return null;
  }

  Future<void> _writeOcrModelManifest(
    File file,
    _OcrModelManifest manifest,
  ) async {
    await file.writeAsString(
      jsonEncode({
        "local": manifest.local,
        "id": manifest.id,
        "name": manifest.name,
        "description": manifest.description,
        "author": manifest.author,
        "license": manifest.license,
        "sourceUrl": manifest.sourceUrl,
        "languages": manifest.languages,
        "scripts": manifest.scripts,
      }),
    );
  }

  Future<_OcrModelManifest?> _readOcrModelManifest(File file) async {
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      List<String> strings(Object? value) => value is List
          ? value
                .whereType<Object>()
                .map((entry) => entry.toString())
                .where((entry) => entry.isNotEmpty)
                .toList(growable: false)
          : const [];
      final id = decoded["id"]?.toString().trim() ?? "";
      final name = decoded["name"]?.toString().trim() ?? "";
      if (id.isEmpty || name.isEmpty) return null;
      return _OcrModelManifest(
        local: decoded["local"] == true,
        id: id,
        name: name,
        description: decoded["description"]?.toString() ?? "",
        author: decoded["author"]?.toString() ?? "",
        license: decoded["license"]?.toString() ?? "",
        sourceUrl: decoded["sourceUrl"]?.toString() ?? "",
        languages: strings(decoded["languages"]),
        scripts: strings(decoded["scripts"]),
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<int>> _registerAudioPacks(
    StoreItem item,
    Directory targetDir,
    List<int> existingTargetIds,
  ) async {
    final files = <File>[];
    await for (final entity in targetDir.list(recursive: true)) {
      if (entity is! File) continue;
      final ext = p.extension(entity.path).toLowerCase().replaceFirst(".", "");
      if (audioPackExtensions.contains(ext)) {
        files.add(entity);
      }
    }
    if (files.isEmpty) {
      throw FileSystemException(
        "No audio pack (.mdd/.zip/.zips) found",
        targetDir.path,
      );
    }
    files.sort((a, b) => a.path.compareTo(b.path));

    if (existingTargetIds.isNotEmpty && files.length == 1) {
      final existingId = existingTargetIds.first;
      final existingRow = (await mddAudioListDao.allOrdered())
          .where((e) => e.id == existingId)
          .firstOrNull;
      if (existingRow != null) {
        final filePath = files.first.path;
        await (mainDatabase.update(mainDatabase.mddAudioList)
              ..where((t) => t.id.isValue(existingId)))
            .write(MddAudioListCompanion(path: Value(filePath)));
        await mddAudioResourceDao.remove(existingId);
        if (!isZipAudioPack(filePath)) {
          await _indexMddAudioFile(existingId, filePath);
        }
        await AudioModel.instance?.init();
        return [existingId];
      }
    }

    final registeredIds = <int>[];
    for (final file in files) {
      final filePath = file.path;
      final title = files.length == 1
          ? item.name
          : p.basenameWithoutExtension(filePath);
      final id = await mddAudioListDao.add(filePath, title);
      if (!isZipAudioPack(filePath)) {
        await _indexMddAudioFile(id, filePath);
      }
      registeredIds.add(id);
    }
    await AudioModel.instance?.init();
    return registeredIds;
  }

  Future<void> _indexMddAudioFile(int mddAudioListId, String filePath) async {
    final reader = DictReader(filePath);
    await reader.initDict();
    final resources = <MddAudioResourceCompanion>[];
    await for (final info in reader.readWithOffset()) {
      resources.add(
        MddAudioResourceCompanion(
          key: Value(info.keyText),
          blockOffset: Value(info.recordBlockOffset),
          startOffset: Value(info.startOffset),
          endOffset: Value(info.endOffset),
          compressedSize: Value(info.compressedSize),
          mddAudioListId: Value(mddAudioListId),
        ),
      );
    }
    if (resources.isNotEmpty) {
      await mddAudioResourceDao.add(resources);
    }
    await reader.close();
  }

  Future<void> uninstall(StoreInstalledItem installed) async {
    final targetIds = _parseTargetIds(installed.targetIds);
    final type = StoreItemType.tryParse(installed.type);

    switch (type) {
      case StoreItemType.dictionary:
        for (final id in targetIds) {
          await dictManager.close(id);
          final path = await dictionaryListDao.getPath(id);
          if (path != null) {
            await dictionaryListDao.remove(path);
          }
          await dictGroupDao.removeDictIdFromAllGroups(id);
        }
      case StoreItemType.hunspell:
        for (final id in targetIds) {
          await removeHunspellSource(id);
        }
      case StoreItemType.audio:
        for (final id in targetIds) {
          final row = (await mddAudioListDao.allOrdered())
              .where((e) => e.id == id)
              .firstOrNull;
          if (row != null) {
            closeZipAudioReader(row.path);
            await closeMddReader(row.path);
          }
          await mddAudioListDao.remove(id);
          await mddAudioResourceDao.remove(id);
        }
        await AudioModel.instance?.init();
      case StoreItemType.ocrModel:
        await ScreenOcrPreferences().clearActiveModelIfDirectory(
          installed.installDir,
        );
      case StoreItemType.translationModel:
        // Model files live in the item's own install directory; the generic
        // directory removal below cleans them up.
        break;
      case null:
        break;
    }

    final dir = Directory(installed.installDir);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await storeInstalledItemDao.remove(installed.itemId);
  }

  static List<int> _parseTargetIds(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    return raw
        .split(",")
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .toList(growable: false);
  }
}
