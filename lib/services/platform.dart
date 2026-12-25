import "dart:async";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_router.dart";
import "package:ciyue/services/audio.dart";
import "package:ciyue/services/floating_window_preferences.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/ui/pages/main/main.dart";
import "package:ciyue/repositories/hunspell.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/utils.dart";
import "package:ciyue/ui/core/loading_dialog.dart";
import "package:flutter/services.dart";
import "package:path/path.dart" as p;
import "package:flutter_local_notifications/flutter_local_notifications.dart";
import "package:ciyue/core/providers.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

const _platform = MethodChannel("org.eu.mumulhl.ciyue");

class _ProcessTextRequest {
  final int id;
  final String text;
  final FloatingWindowMode mode;
  final Rect? anchor;

  const _ProcessTextRequest({
    required this.id,
    required this.text,
    required this.mode,
    this.anchor,
  });

  factory _ProcessTextRequest.fromPlatform(Object? arguments) {
    if (arguments is! Map) {
      throw const FormatException("Invalid process-text request");
    }

    final id = arguments["id"];
    final text = arguments["text"];
    if (id is! num || text is! String) {
      throw const FormatException("Invalid process-text request");
    }

    final modeValue = arguments["mode"];
    return _ProcessTextRequest(
      id: id.toInt(),
      text: text,
      // Older payloads and requests from the main engine have no mode.
      mode: FloatingWindowMode.parse(modeValue is String ? modeValue : null),
      anchor: _parseAnchor(arguments["anchor"]),
    );
  }

  /// Android sends the OCR word box as `[left, top, right, bottom]` in
  /// screenshot pixels. Anything else is ignored rather than failing a lookup.
  static Rect? _parseAnchor(Object? value) {
    if (value is! List || value.length != 4) return null;
    final numbers = value.whereType<num>().map((number) => number.toDouble());
    if (numbers.length != 4) return null;
    final box = numbers.toList(growable: false);
    return Rect.fromLTRB(box[0], box[1], box[2], box[3]);
  }
}

/// Outcome of [PlatformMethod.pickDictionaryDirectoryPath] (full flavor,
/// #800). The three cases must stay distinct: a cancelled pick is silent,
/// while an unresolvable pick falls back to the SAF-copy flow.
class DictionaryDirectoryPick {
  const DictionaryDirectoryPick._({this.path, required this.unresolvable});

  const DictionaryDirectoryPick.cancelled() : this._(unresolvable: false);

  /// The picked tree could not be resolved to a readable filesystem path.
  const DictionaryDirectoryPick.unresolvable() : this._(unresolvable: true);

  const DictionaryDirectoryPick.resolved(String path)
    : this._(path: path, unresolvable: false);

  /// The resolved filesystem path, or null when cancelled/unresolvable.
  final String? path;

  /// True when resolution failed (as opposed to the user cancelling).
  final bool unresolvable;

  bool get cancelled => path == null && !unresolvable;
}

/// Brings this engine's `settings` up to date before a lookup is shown.
///
/// The floating window is a second isolate whose engine lives as long as the
/// process, so its copy of the preferences was taken when the engine started
/// and the settings page cannot notify it: listeners do not cross isolates.
/// Without this, a change made there — the entry zoom, the e-ink switch, the
/// theme — never reached an already warm window.
///
/// Everything is re-read, including the few values this window can change on
/// its own (the dictionary group, the voice). That is safe because every setter
/// writes to the store before it notifies, so the reload reads back exactly the
/// value the window just chose. The list behind the group switcher comes from
/// the database rather than from the preferences, so it is refreshed separately.
Future<void> _refreshSettingsForLookup() async {
  try {
    final secureScreen = settings.secureScreen;
    await settings.reloadFromPrefs();

    // The group *list* is a snapshot as well, and this window has no group
    // management page: a group created, renamed or reordered in the main app
    // never reached its switcher. The current group is left alone — the
    // switcher in this window owns it.
    dictManager.groups = await dictGroupDao.getAllGroups();

    // The dictionary set is a snapshot too: the warm floating engine keeps its
    // own DictManager for the process lifetime, so a dictionary added or
    // toggled in the main engine must be synced before this lookup.
    final navigatorContext = navigatorKey.currentContext;
    if (navigatorContext != null && navigatorContext.mounted) {
      final container = ProviderScope.containerOf(
        navigatorContext,
        listen: false,
      );
      await container.read(dictManagerModelProvider).refreshCurrentGroup();
    } else {
      await dictManager.syncCurrentGroup();
    }

    // The theme, the locale and the e-ink page transitions are read by the
    // MaterialApp above the router, which looks at the singleton rather than
    // watching the provider.
    refreshAll();

    if (settings.secureScreen != secureScreen) {
      // The flag belongs to the native window, not to the settings object.
      await PlatformMethod.setSecureFlag(settings.secureScreen);
    }
  } catch (error, stackTrace) {
    // A lookup must not be lost to a failed settings read. The window then
    // keeps the values its engine started with, which is what it used to do.
    talker.error(
      "Failed to refresh settings for the lookup",
      error,
      stackTrace,
    );
  }
}

int? _lastNavigatedProcessTextRequestId;

void navigateToProcessText(
  String text, {
  int? requestId,
  FloatingWindowMode? mode,
  Rect? anchor,
}) {
  final normalizedText = text.trim();
  if (normalizedText.isEmpty) {
    return;
  }

  if (requestId != null) {
    final lastRequestId = _lastNavigatedProcessTextRequestId;
    if (lastRequestId != null && requestId <= lastRequestId) {
      return;
    }
    _lastNavigatedProcessTextRequestId = requestId;
  }

  // Android sends the current mode with every lookup, including the pending
  // one consumed during a cold start. The settings page lives in the main
  // engine, so this is how the floating engine learns about a mode change.
  if (mode != null) {
    floatingWindowMode.value = mode;
  }
  // A normal lookup has no OCR word to anchor to, so a stale box must not
  // place the next card.
  if (mode == FloatingWindowMode.ocr) {
    floatingWindowAnchor.value = anchor;
  } else if (mode != null) {
    floatingWindowAnchor.value = null;
  }

  searchWordFromProcessText = normalizedText;
  final location = "/word/${Uri.encodeComponent(normalizedText)}";
  // `router.state` reads the last parsed route and is unavailable while the
  // floating engine is booting, before `runApp` mounts its Navigator.
  final currentUri = router.routeInformationProvider.value.uri;
  final isAlreadyShowingWord =
      currentUri.pathSegments.length == 2 &&
      currentUri.pathSegments.first == "word" &&
      currentUri.pathSegments[1] == normalizedText;
  if (!isAlreadyShowingWord) {
    router.go(location);
  }
}

class PlatformMethod {
  static void Function()? onHunspellDirectoryImported;
  static void Function(String path)? onOcrModelDirectoryImported;
  static void Function(String path, String? name)? onOcrModelZipImported;

  static Future<void> createFile(String content) async {
    await _platform.invokeMethod("createFile", content);
  }

  static Future<void> getDirectory() async {
    await _platform.invokeMethod("getDirectory");
  }

  /// Android: launches the folder picker. The copied directory path arrives
  /// later through [onOcrModelDirectoryImported].
  static Future<void> openOcrModelDirectory() async {
    await _platform.invokeMethod("openOcrModelDirectory");
  }

  /// Android: launches the ZIP picker. The streamed staging path arrives
  /// later through [onOcrModelZipImported].
  static Future<void> openOcrModelZip() async {
    await _platform.invokeMethod("openOcrModelZip");
  }

  static void initHandler() {
    _platform.setMethodCallHandler((call) async {
      switch (call.method) {
        case "processText":
          final request = _ProcessTextRequest.fromPlatform(call.arguments);

          try {
            // The settings page runs in the main isolate; pick up a card-size
            // or position change before showing the next lookup.
            await reloadFloatingWindowConfig();
            if (runningInFloatingWindow) {
              await _refreshSettingsForLookup();
            }
            navigateToProcessText(
              request.text,
              requestId: request.id,
              mode: request.mode,
              anchor: request.anchor,
            );
            await _acknowledgeProcessText(request);
          } catch (error, stackTrace) {
            talker.error("Failed to handle process text", error, stackTrace);
          }
          break;

        case "inputDirectory":
          await prefs.setString(
            "dictionariesDirectory",
            call.arguments as String,
          );

          final List<String> mdxFiles;
          final List<String> ifoFiles;
          final List<String> zimFiles;
          try {
            mdxFiles = await findMdxFilesOnAndroid(null);
            ifoFiles = await findStardictFilesOnAndroid(null);
            zimFiles = await findZimFilesOnAndroid(null);
          } catch (e, stack) {
            talker.error("Failed to scan dictionaries directory", e, stack);
            final context = navigatorKey.currentContext;
            if (context != null && context.mounted) {
              closeLoadingDialog(context);
            }
            break;
          }
          try {
            final mdxHandled =
                mdxFiles.isNotEmpty || (ifoFiles.isEmpty && zimFiles.isEmpty);
            if (mdxHandled) {
              await selectMdx(
                navigatorKey.currentContext!,
                mdxFiles,
                closeLoadingWhenEmpty: true,
              );
            }
            if (ifoFiles.isNotEmpty) {
              if (mdxHandled) {
                showLoadingDialog(navigatorKey.currentContext!);
              }
              await selectStardict(
                navigatorKey.currentContext!,
                ifoFiles,
                closeLoadingWhenEmpty: true,
              );
            }
            if (zimFiles.isNotEmpty) {
              if (mdxHandled || ifoFiles.isNotEmpty) {
                showLoadingDialog(navigatorKey.currentContext!);
              }
              await selectZim(
                navigatorKey.currentContext!,
                zimFiles,
                closeLoadingWhenEmpty: true,
              );
            }
            await addHunspellPairs(await findHunspellPairsOnAndroid(null));
          } catch (e, stack) {
            talker.error("Failed to import dictionaries directory", e, stack);
          }

          break;

        case "inputHunspellDirectory":
          final context = navigatorKey.currentContext;
          try {
            await addHunspellPairs(
              await findHunspellPairsOnAndroid(null, subdirectory: "hunspell"),
            );
          } finally {
            if (context != null && context.mounted) {
              router.pop();
            }
          }
          onHunspellDirectoryImported?.call();
          break;

        case "inputOcrModelDirectory":
          final path = call.arguments as String;
          final ocrContext = navigatorKey.currentContext;
          if (ocrContext != null && ocrContext.mounted) {
            closeLoadingDialog(ocrContext);
          }
          final ocrHandler = onOcrModelDirectoryImported;
          if (ocrHandler != null) {
            ocrHandler(path);
          } else {
            // The import tile may already be disposed; do not leave the
            // native copy behind in ocr_model_import.
            unawaited(_deleteOcrModelImportStaging(path));
          }
          break;

        case "inputOcrModelZip":
          final arguments = call.arguments as Map?;
          final path = arguments?["path"] as String;
          final name = arguments?["name"] as String?;
          final ocrContext = navigatorKey.currentContext;
          if (ocrContext != null && ocrContext.mounted) {
            closeLoadingDialog(ocrContext);
          }
          final ocrZipHandler = onOcrModelZipImported;
          if (ocrZipHandler != null) {
            ocrZipHandler(path, name);
          } else {
            unawaited(_deleteOcrModelZipStaging(path));
          }
          break;

        case "inputAudioDirectory":
          await prefs.setString("audioDirectory", call.arguments as String);

          final context = navigatorKey.currentContext;
          try {
            final paths = await findAudioPackFilesOnAndroid(null);
            if (paths.isEmpty) {
              // Nothing was copied in: close the native loading dialog
              // (selectAudioMdd would have closed it) and say why.
              if (context != null && context.mounted) {
                final message = AppLocalizations.of(context)!.noMddAudioFound;
                closeLoadingDialog(context);
                if (context.mounted) {
                  await ToastService.show(
                    message,
                    context,
                    type: ToastType.info,
                  );
                }
              }
            } else {
              final selectContext = navigatorKey.currentContext;
              if (selectContext != null && selectContext.mounted) {
                await selectAudioMdd(selectContext, paths, dismissDialog: true);
              }
            }
          } catch (e) {
            talker.error("Failed to import audio directory: $e");
            final catchContext = navigatorKey.currentContext;
            if (catchContext != null && catchContext.mounted) {
              closeLoadingDialog(catchContext);
            }
          }

          break;

        case "showLoadingDialog":
          showLoadingDialog(
            navigatorKey.currentContext!,
            text: AppLocalizations.of(navigatorKey.currentContext!)!
                .copyingFiles,
          );
          break;

        case "copyDirectoryError":
          final context = navigatorKey.currentContext;
          if (context != null && context.mounted) {
            closeLoadingDialog(context);
          }
          talker.error("Failed to copy directory: ${call.arguments}");
          // Shared with the non-full flavor: a failed copy used to end in
          // silence (dialog closed, nothing shown). Surface it, following
          // the inputAudioDirectory catch block below.
          if (context != null && context.mounted) {
            await ToastService.show(
              AppLocalizations.of(context)!.failedToCopyDirectory,
              context,
              type: ToastType.error,
            );
          }
          break;

        case "getDirectory":
          final directory = call.arguments as String;
          settings.exportDirectory = directory;
          await prefs.setString("exportDirectory", directory);
          // Notify listeners since this bypasses a setter.
          settings.refresh();
          break;
      }
    });

    unawaited(_consumePendingProcessText());
  }

  static Future<void> _deleteOcrModelImportStaging(String path) async {
    final directory = Directory(path);
    if (p.basename(directory.parent.path) != "ocr_model_import") return;
    try {
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
    } catch (_) {}
  }

  static Future<void> _deleteOcrModelZipStaging(String path) async {
    final file = File(path);
    if (p.basename(file.parent.parent.path) != "ocr_model_import") return;
    try {
      if (await file.parent.exists()) {
        await file.parent.delete(recursive: true);
      }
    } catch (_) {}
  }

  static Future<void> _consumePendingProcessText() async {
    try {
      final pending = await _platform.invokeMethod<Object?>(
        "getPendingProcessText",
      );
      if (pending == null) {
        return;
      }

      final request = _ProcessTextRequest.fromPlatform(pending);

      // A cold start must not depend on the entrypoint having reloaded the
      // configuration already: the pending request is consumed from here.
      await reloadFloatingWindowConfig();
      navigateToProcessText(
        request.text,
        requestId: request.id,
        mode: request.mode,
        anchor: request.anchor,
      );
      await _acknowledgeProcessText(request);
    } catch (error, stackTrace) {
      talker.error("Failed to consume pending process text", error, stackTrace);
    }
  }

  static Future<void> _acknowledgeProcessText(
    _ProcessTextRequest request,
  ) async {
    try {
      await _platform.invokeMethod("processTextHandled", {"id": request.id});
    } catch (error, stackTrace) {
      talker.error("Failed to acknowledge process text", error, stackTrace);
    }
  }

  static Future<void> openDirectory() async {
    await _platform.invokeMethod("openDirectory");
  }

  /// Asks Android to let the user pick a directory tree and resolve it to
  /// a filesystem path Dart can scan directly (full flavor, #800).
  ///
  /// Native resolution throws no exception for a cancelled pick (null),
  /// but reports an error when the tree cannot be resolved — e.g. a
  /// removable volume whose root cannot be derived. Any error, and a
  /// returned path that no longer exists, become [DictionaryDirectoryPick]
  /// unresolvable so the caller can fall back to [openDirectory].
  static Future<DictionaryDirectoryPick> pickDictionaryDirectoryPath() async {
    try {
      final path = await _platform.invokeMethod<String?>(
        "pickDictionaryDirectoryPath",
      );
      if (path == null) {
        return const DictionaryDirectoryPick.cancelled();
      }
      if (path.isEmpty || !await Directory(path).exists()) {
        talker.warning(
          "Picked dictionary directory is not a readable directory: $path",
        );
        return const DictionaryDirectoryPick.unresolvable();
      }
      return DictionaryDirectoryPick.resolved(path);
    } on PlatformException catch (error, stackTrace) {
      talker.error(
        "Failed to resolve picked dictionary directory: $error",
        error,
        stackTrace,
      );
      return const DictionaryDirectoryPick.unresolvable();
    } catch (error, stackTrace) {
      talker.error(
        "Failed to resolve picked dictionary directory: $error",
        error,
        stackTrace,
      );
      return const DictionaryDirectoryPick.unresolvable();
    }
  }

  static Future<void> openAudioDirectory() async {
    await _platform.invokeMethod("openAudioDirectory");
  }

  static Future<void> openHunspellDirectory() async {
    await _platform.invokeMethod("openHunspellDirectory");
  }

  static Future<void> setSecureFlag(bool value) async {
    try {
      await _platform.invokeMethod("setSecureFlag", value);
    } catch (error, stackTrace) {
      talker.error("Failed to set secure screen flag", error, stackTrace);
    }
  }

  static Future<void> updateDictionaries() async {
    final directory = prefs.getString("dictionariesDirectory");
    if (directory == null) {
      return;
    }

    if (!isFullFlavor()) {
      await _platform.invokeMethod("updateDictionaries", directory);
    } else {
      // NOTE (#800): when the last import fell back to the SAF-copy flow,
      // this pref holds a content:// URI (saved by the inputDirectory
      // handler), not a filesystem path. Scanning it as a path finds
      // nothing and reports "No dictionaries found"; the dictionaries
      // copied in by that import stay registered. Startup never reads
      // this pref, so the URI is only ever misread by this manual rescan.
      showLoadingDialog(navigatorKey.currentContext!);
      final List<String> paths;
      final List<String> ifoPaths;
      final List<String> zimPaths;
      try {
        paths = await findMdxFilesOnAndroid(directory);
        ifoPaths = await findStardictFilesOnAndroid(directory);
        zimPaths = await findZimFilesOnAndroid(directory);
      } catch (e, stack) {
        talker.error("Failed to scan dictionaries directory", e, stack);
        final context = navigatorKey.currentContext;
        if (context != null && context.mounted) {
          closeLoadingDialog(context);
        }
        return;
      }
      try {
        final mdxHandled =
            paths.isNotEmpty || (ifoPaths.isEmpty && zimPaths.isEmpty);
        if (mdxHandled) {
          await selectMdx(
            navigatorKey.currentContext!,
            paths,
            closeLoadingWhenEmpty: true,
          );
        }
        if (ifoPaths.isNotEmpty) {
          if (mdxHandled) {
            showLoadingDialog(navigatorKey.currentContext!);
          }
          await selectStardict(
            navigatorKey.currentContext!,
            ifoPaths,
            closeLoadingWhenEmpty: true,
          );
        }
        if (zimPaths.isNotEmpty) {
          if (mdxHandled || ifoPaths.isNotEmpty) {
            showLoadingDialog(navigatorKey.currentContext!);
          }
          await selectZim(
            navigatorKey.currentContext!,
            zimPaths,
            closeLoadingWhenEmpty: true,
          );
        }
      } catch (e, stack) {
        talker.error("Failed to rescan dictionaries", e, stack);
      }
    }
  }

  static Future<void> writeFile(Map<String, String?> info) async {
    await _platform.invokeMethod("writeFile", info);
  }

  static final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> initNotifications() async {
    try {
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings("ic_launcher_foreground");

      const InitializationSettings initializationSettings =
          InitializationSettings(android: initializationSettingsAndroid);

      await flutterLocalNotificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse:
            (NotificationResponse notificationResponse) {
              router.go("/");
              MainPage.setScreenIndex(0);

              final model = ProviderScope.containerOf(
                navigatorKey.currentContext!,
                listen: false,
              ).read(homeModelProvider);
              model.searchWord = "";
              model.focusSearchBar();
            },
      );
    } catch (error, stackTrace) {
      talker.error("Failed to initialize notifications", error, stackTrace);
    }
  }

  static Future<void> createPersistentNotification(bool create) async {
    try {
      if (create) {
        const AndroidNotificationDetails androidNotificationDetails =
            AndroidNotificationDetails(
              "persistent_notification",
              "Persistent Notification",
              channelDescription: "Persistent notification for Ciyue",
              importance: Importance.min,
              priority: Priority.low,
              ongoing: true,
              autoCancel: false,
            );
        const NotificationDetails notificationDetails = NotificationDetails(
          android: androidNotificationDetails,
        );
        await flutterLocalNotificationsPlugin.show(
          id: 0,
          title: "Ciyue",
          body: "Ciyue is running in the background",
          notificationDetails: notificationDetails,
        );
      } else {
        await flutterLocalNotificationsPlugin.cancel(id: 0);
      }
    } catch (error, stackTrace) {
      talker.error(
        "Failed to update persistent notification",
        error,
        stackTrace,
      );
    }
  }
}
