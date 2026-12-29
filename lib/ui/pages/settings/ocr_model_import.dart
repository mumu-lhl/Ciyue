import "package:ciyue/services/khatkhan.dart";

import "dart:async";
import "dart:io";

import "package:ciyue/database/app/app.dart";
import "package:ciyue/services/ocr_model_staging.dart";
import "package:ciyue/services/platform.dart";
import "package:ciyue/services/screen_ocr_preferences.dart";
import "package:ciyue/services/store.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/loading_dialog.dart";
import "package:file_selector/file_selector.dart";
import "package:flutter/services.dart" show MethodChannel;
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

enum _OcrImportSource { folder, files }

class _OcrImportDetails {
  const _OcrImportDetails({required this.name, required this.scripts});

  final String name;
  final List<String> scripts;
}

/// Settings entry point for installing an OCR model that is already on the
/// device, mirroring the local dictionary import. The store only downloads;
/// importing offline files lives here so it does not depend on a catalog.
class OcrModelImportTile extends StatefulWidget {
  const OcrModelImportTile({super.key, required this.onImported});

  /// Called after the model is installed and its active-model preference is
  /// written, so the caller can refresh the model name shown in settings.
  final Future<void> Function(ScreenOcrModelSelection selection) onImported;

  @override
  State<OcrModelImportTile> createState() => _OcrModelImportTileState();
}

class _OcrModelImportTileState extends State<OcrModelImportTile> {
  @override
  void initState() {
    super.initState();
    PlatformMethod.onOcrModelDirectoryImported = _onOcrModelDirectoryImported;
    PlatformMethod.onOcrModelZipImported = _onOcrModelZipImported;
  }

  @override
  void dispose() {
    PlatformMethod.onOcrModelDirectoryImported = null;
    PlatformMethod.onOcrModelZipImported = null;
    super.dispose();
  }

  void _onOcrModelDirectoryImported(String path) {
    final directory = Directory(path);
    if (!mounted) {
      unawaited(_deleteImportStaging(directory));
      return;
    }
    unawaited(
      _importFromDirectory(
        directory,
        defaultName: p.basename(path),
        deleteSource: true,
      ),
    );
  }

  Future<void> _deleteImportStaging(Directory directory) async {
    if (p.basename(directory.parent.path) != "ocr_model_import") return;
    try {
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
    } catch (_) {}
  }

  Future<void> _openSourceMenu() async {
    final l10n = AppLocalizations.of(context)!;
    final source = await showModalBottomSheet<_OcrImportSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: Text(l10n.storeOcrImportFolder),
              onTap: () =>
                  Navigator.of(sheetContext).pop(_OcrImportSource.folder),
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(
                Platform.isAndroid
                    ? l10n.storeOcrImportZip
                    : l10n.storeOcrImportFiles,
              ),
              onTap: () =>
                  Navigator.of(sheetContext).pop(_OcrImportSource.files),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    switch (source) {
      case _OcrImportSource.folder:
        await _importFromFolder();
      case _OcrImportSource.files:
        // Android's file_selector reads the whole picked file into a Java
        // byte[] before returning it, which OOMs on large model ZIPs. Use the
        // native streaming picker there instead.
        if (Platform.isAndroid) {
          await PlatformMethod.openOcrModelZip();
        } else {
          await _importFromFiles();
        }
    }
  }

  Future<void> _importFromFolder() async {
    if (Platform.isAndroid) {
      // Android copies the picked tree into the app's files directory, so the
      // import works on SD cards and USB drives that file_selector cannot
      // resolve to a readable path.
      await PlatformMethod.openOcrModelDirectory();
      return;
    }
    final path = await getDirectoryPath();
    if (path == null || path.isEmpty || !mounted) return;
    await _importFromDirectory(Directory(path), defaultName: p.basename(path));
  }

  void _onOcrModelZipImported(String path, String? name) {
    final file = File(path);
    if (!mounted) {
      unawaited(_deleteZipStaging(file));
      return;
    }
    unawaited(_importZipFile(file, displayName: name, deleteSource: true));
  }

  Future<void> _deleteZipStaging(File file) async {
    if (p.basename(file.parent.parent.path) != "ocr_model_import") return;
    try {
      if (await file.parent.exists()) {
        await file.parent.delete(recursive: true);
      }
    } catch (_) {}
  }

  Future<void> _importZipFile(
    File file, {
    String? displayName,
    bool deleteSource = false,
  }) async {
    final defaultName = (displayName != null && displayName.isNotEmpty)
        ? p.basenameWithoutExtension(displayName)
        : p.basenameWithoutExtension(file.path);
    try {
      await _runImport([file], defaultName);
    } finally {
      if (deleteSource) await _deleteZipStaging(file);
    }
  }

  Future<void> _runImport(List<File> files, String defaultName) async {
    if (files.isEmpty || !mounted) return;
    final details = await _askDetails(defaultName);
    if (details == null || !mounted) return;

    final l10n = AppLocalizations.of(context)!;
    showLoadingDialog(context, text: l10n.storeOcrImporting);
    try {
      final installed = await StoreService.instance.importLocalOcrModelFiles(
        files,
        name: details.name,
        scripts: details.scripts,
      );
      await _finish(installed, details);
    } catch (error) {
      await _showError(error);
    } finally {
      if (mounted) closeLoadingDialog(context);
    }
  }

  Future<void> _importFromFiles() async {
    // Android's file picker rewrites extensions from the provider MIME type,
    // which loses `.onnx`/`.yml`, so there we only take ZIP archives; folders
    // and ZIPs cover every package the picker can hand back intact.
    final l10n = AppLocalizations.of(context)!;
    final androidZipOnly = Platform.isAndroid;
    final typeGroups = [
      XTypeGroup(
        label: l10n.screenOcrModels,
        extensions: androidZipOnly
            ? const ["zip"]
            : const ["onnx", "yml", "yaml", "zip"],
        mimeTypes: androidZipOnly
            ? const ["application/zip"]
            : const [
                "application/zip",
                "application/octet-stream",
                "text/plain",
                "text/yaml",
                "text/x-yaml",
                "application/x-yaml",
              ],
      ),
    ];
    final List<XFile> xFiles;
    if (androidZipOnly) {
      final file = await openFile(acceptedTypeGroups: typeGroups);
      xFiles = file == null ? const [] : [file];
    } else {
      xFiles = await openFiles(acceptedTypeGroups: typeGroups);
    }
    if (xFiles.isEmpty || !mounted) return;

    var defaultName = l10n.screenOcrModels;
    if (xFiles.length == 1) {
      final name = p.basenameWithoutExtension(xFiles.single.name);
      if (name.isNotEmpty) defaultName = name;
    }

    final staged = <File>[];
    Directory? staging;
    try {
      showLoadingDialog(context, text: l10n.storeOcrImporting);
      try {
        final support = await getApplicationSupportDirectory();
        staging = await Directory(
          p.join(
            support.path,
            "store",
            ".tmp",
            "ocr_import_files_${DateTime.now().microsecondsSinceEpoch}",
          ),
        ).create(recursive: true);

        for (var i = 0; i < xFiles.length; i++) {
          final xFile = xFiles[i];
          final sourceName = p.basename(xFile.name);
          final filename = sourceName.isEmpty ? "file_$i" : sourceName;
          final destination = await uniqueStagingFile(staging, filename);
          await xFile.saveTo(destination.path);
          staged.add(destination);
        }
      } catch (error) {
        await _showError(error);
        return;
      } finally {
        if (mounted) closeLoadingDialog(context);
      }

      await _runImport(staged, defaultName);
    } finally {
      if (staging != null && await staging.exists()) {
        try {
          await staging.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<void> _importFromDirectory(
    Directory directory, {
    required String defaultName,
    bool deleteSource = false,
  }) async {
    try {
      final details = await _askDetails(defaultName);
      if (details == null || !mounted) return;

      final l10n = AppLocalizations.of(context)!;
      showLoadingDialog(context, text: l10n.storeOcrImporting);
      try {
        final installed = await StoreService.instance
            .importLocalOcrModelDirectory(
              directory,
              name: details.name,
              scripts: details.scripts,
            );
        await _finish(installed, details);
      } catch (error) {
        await _showError(error);
      } finally {
        if (mounted) closeLoadingDialog(context);
      }
    } finally {
      if (deleteSource) await _deleteImportStaging(directory);
    }
  }

  Future<void> _finish(
    StoreInstalledItem installed,
    _OcrImportDetails details,
  ) async {
    final selection = ScreenOcrModelSelection(
      id: installed.itemId,
      name: details.name,
      directory: installed.installDir,
      scripts: details.scripts,
    );
    await ScreenOcrPreferences().writeActiveModel(selection);
    if (!mounted) return;
    closeLoadingDialog(context);
    await ToastService.show(
      AppLocalizations.of(context)!.storeOcrImportSuccess(details.name),
      context,
      type: ToastType.success,
    );
    await widget.onImported(selection);
  }

  Future<_OcrImportDetails?> _askDetails(String defaultName) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: defaultName);
    final selectedScripts = <String>{};
    String? error;
    final result = await showDialog<_OcrImportDetails>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l10n.storeOcrImport),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: l10n.storeOcrImportNameLabel,
                  ),
                ),
                const SizedBox(height: 16),
                Text(l10n.storeOcrImportScriptsLabel),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final script in ScreenOcrScript.values)
                      if (script != ScreenOcrScript.auto)
                        FilterChip(
                          label: Text(_scriptLabel(l10n, script)),
                          selected: selectedScripts.contains(script.value),
                          onSelected: (selected) {
                            setDialogState(() {
                              if (selected) {
                                selectedScripts.add(script.value);
                              } else {
                                selectedScripts.remove(script.value);
                              }
                            });
                          },
                        ),
                  ],
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                final name = controller.text.trim();
                if (name.isEmpty) {
                  setDialogState(() => error = l10n.storeOcrImportNameRequired);
                  return;
                }
                if (selectedScripts.isEmpty) {
                  setDialogState(() => error = l10n.storeOcrImportNoScripts);
                  return;
                }
                Navigator.of(dialogContext).pop(
                  _OcrImportDetails(
                    name: name,
                    scripts: selectedScripts.toList(growable: false),
                  ),
                );
              },
              child: Text(l10n.import),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _showError(Object error) async {
    if (!mounted) return;
    closeLoadingDialog(context);
    final l10n = AppLocalizations.of(context)!;
    final message = error is OcrModelImportException
        ? switch (error.failure) {
            OcrModelImportFailure.noRecognitionModel =>
              l10n.storeOcrImportFailureNoRecognition,
            OcrModelImportFailure.noInferenceYaml =>
              l10n.storeOcrImportFailureNoYaml,
            OcrModelImportFailure.noCharacters =>
              l10n.storeOcrImportFailureNoCharacters,
            OcrModelImportFailure.noDetector =>
              l10n.storeOcrImportFailureNoDetector,
          }
        : l10n.storeOcrImportFailed(error.toString());
    await ToastService.show(message, context, type: ToastType.error);
  }

  String _scriptLabel(AppLocalizations locale, ScreenOcrScript script) =>
      switch (script) {
        ScreenOcrScript.auto => locale.screenOcrScriptAuto,
        ScreenOcrScript.latin => locale.screenOcrScriptLatin,
        ScreenOcrScript.cyrillic => locale.screenOcrScriptCyrillic,
        ScreenOcrScript.chinese => locale.screenOcrScriptChinese,
        ScreenOcrScript.japanese => locale.screenOcrScriptJapanese,
        ScreenOcrScript.korean => locale.screenOcrScriptKorean,
        ScreenOcrScript.persian => locale.screenOcrScriptPersian,
        ScreenOcrScript.devanagari => locale.screenOcrScriptDevanagari,
      };

  Future<void> _khatkhan(bool offline) async {
    final l = AppLocalizations.of(context)!;
    File? source;
    Directory? staging;
    var loading = false;
    try {
      if (offline) {
        const channel = MethodChannel("ciyue/conversation");
        final path = await channel.invokeMethod<String>("pickK8");
        if (path == null) return;
        source = File(path);
      }
      if (!mounted) return;
      showLoadingDialog(context, text: l.storeOcrImporting);
      loading = true;
      staging = await (await getTemporaryDirectory()).createTemp("k8-");
      await stageKhatkhan(staging, source);
      if (!mounted) return;
      const details = _OcrImportDetails(
        name: "Khatkhan K8",
        scripts: ["persian"],
      );
      final installed = await StoreService.instance
          .importLocalOcrModelDirectory(
            staging,
            name: details.name,
            scripts: details.scripts,
          );
      await _finish(installed, details);
    } catch (error) {
      if (mounted) await _showError(error);
    } finally {
      if (mounted && loading) closeLoadingDialog(context);
      if (source != null) {
        try {
          await source.delete();
        } on FileSystemException {
          // The cache file may have already been evicted.
        }
      }
      if (staging != null && await staging.exists()) {
        try {
          await staging.delete(recursive: true);
        } on FileSystemException {
          // The OS can evict temporary downloads before cleanup.
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        if (Platform.isAndroid)
          ListTile(
            title: Text(l10n.khatkhanTitle("Khatkhan K8")),
            subtitle: Text(l10n.k8Help),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.k8Download,
                  icon: const Icon(Icons.download),
                  onPressed: () => _khatkhan(false),
                ),
                IconButton(
                  tooltip: l10n.k8Import,
                  icon: const Icon(Icons.folder_zip),
                  onPressed: () => _khatkhan(true),
                ),
              ],
            ),
          ),
        ListTile(
          leading: const Icon(Icons.folder_open),
          title: Text(l10n.storeOcrImportModels),
          subtitle: Text(l10n.storeOcrImportModelsDescription),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => unawaited(_openSourceMenu()),
        ),
      ],
    );
  }
}
