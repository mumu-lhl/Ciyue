import "dart:io";
import "dart:async";

import "package:ciyue/services/bergamot/language_packs.dart";
import "package:ciyue/services/offline_translator.dart";
import "package:ciyue/services/translation_sources.dart"
    show
        companionAppSource,
        offlineSource,
        offlineTranslationBackend,
        setOfflineTranslationBackend;
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/language_names.dart";
import "package:dio/dio.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";

/// Manages Bergamot language packs (download, import, delete, progress).
/// Reused by [PackPanel] and the entry-translation source panel.
class BergamotPackConfig extends StatefulWidget {
  const BergamotPackConfig({super.key});
  @override
  State<BergamotPackConfig> createState() => _BergamotPackConfigState();
}

class _BergamotPackConfigState extends State<BergamotPackConfig> {
  CancelToken? token;
  Set<String> installed = {};
  String? error;
  double progress = 0;

  @override
  void initState() {
    super.initState();
    unawaited(refresh());
  }

  @override
  void dispose() {
    token?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final pairs = await installedPairs();
      if (mounted) setState(() => installed = pairs);
    } on FileSystemException {
      if (mounted) setState(() => error = "");
    }
  }

  Future<void> change(
    String pair, {
    bool remove = false,
    bool manual = false,
  }) async {
    if (token != null) return;
    final cancel = CancelToken();
    setState(() {
      token = cancel;
      error = null;
      progress = 0;
    });
    try {
      if (remove) {
        await removePair(pair);
      } else {
        final imports = manual ? await openFiles() : null;
        if (!mounted || imports?.isEmpty == true) return;
        await installPairs([pair], cancel, (i, total) {
          if (mounted) setState(() => progress = i / total);
        }, imports: imports);
      }
    } catch (_) {
      if (mounted &&
          (!cancel.isCancelled ||
              cancel.cancelError?.error is PackSizeExceeded)) {
        setState(() => error = pair);
      }
    } finally {
      if (mounted) {
        setState(() => token = null);
        await refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    String label(String code) =>
        localizedLanguageName(code == "zh_hant" ? "zh_TW" : code, l);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (token != null) ...[
          LinearProgressIndicator(value: progress == 0 ? null : progress),
          TextButton(
            onPressed: () => token?.cancel(),
            child: Text(l.storeCancelDownload),
          ),
        ],
        if (error != null) Text("${l.packFailed} $error"),
        ExpansionTile(
          title: Text("${l.localModels} (${installed.length})"),
          children: [
            Text(l.packImportHelp),
            for (final pair in modelCatalogue.keys)
              ListTile(
                title: Text(pair.split("-").map(label).join(" → ")),
                subtitle: Text(
                  "${(modelCatalogue[pair]!.fold<int>(0, (a, f) => a + f.bytes) / 1048576).toStringAsFixed(1)} MiB ${installed.contains(pair) ? l.storeInstalled : ""}",
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (installed.contains(pair))
                      IconButton(
                        tooltip: l.delete,
                        onPressed: token == null
                            ? () => change(pair, remove: true)
                            : null,
                        icon: const Icon(Icons.delete_outline),
                      )
                    else ...[
                      IconButton(
                        tooltip: l.storeOcrImportFiles,
                        onPressed: token == null
                            ? () => change(pair, manual: true)
                            : null,
                        icon: const Icon(Icons.file_open),
                      ),
                      IconButton(
                        tooltip: l.storeDownload,
                        onPressed: token == null ? () => change(pair) : null,
                        icon: const Icon(Icons.download),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Shared on-device backend selector (Bergamot language packs vs the davidv
/// companion app). Reads and writes the unified [offlineTranslationBackend], so
/// every host that embeds this panel stays in sync without its own toggle state.
class PackPanel extends StatefulWidget {
  const PackPanel({super.key});
  @override
  State<PackPanel> createState() => _PackPanelState();
}

class _PackPanelState extends State<PackPanel> {
  bool get external => offlineTranslationBackend.value == companionAppSource.id;

  @override
  void initState() {
    super.initState();
    offlineTranslationBackend.addListener(_onBackendChanged);
  }

  @override
  void dispose() {
    offlineTranslationBackend.removeListener(_onBackendChanged);
    super.dispose();
  }

  void _onBackendChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          title: Text(l.useCompanionTranslator),
          value: external,
          onChanged: (v) => unawaited(
            setOfflineTranslationBackend(
              v ? companionAppSource.id : offlineSource.id,
            ),
          ),
        ),
        if (external) const OfflineSetup() else const BergamotPackConfig(),
      ],
    );
  }
}
