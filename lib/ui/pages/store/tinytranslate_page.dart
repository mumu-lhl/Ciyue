import "dart:async";
import "dart:io";

import "package:ciyue/services/tinytranslate/catalogue.dart";
import "package:ciyue/services/tinytranslate/packs.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:dio/dio.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

void openTinyStore(BuildContext context) {
  unawaited(
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const TinyTranslatePage())),
  );
}

class TinyTranslatePage extends StatefulWidget {
  const TinyTranslatePage({super.key});
  @override
  State<TinyTranslatePage> createState() => _TinyTranslatePageState();
}

class _TinyTranslatePageState extends State<TinyTranslatePage> {
  TinyStore? store;
  Set<String> installed = {};
  Set<String> removable = {};
  Set<String> reusable = {};
  bool active = false;
  CancelToken? transfer;
  double progress = 0;
  String search = "";
  String? error;

  @override
  void initState() {
    super.initState();
    unawaited(refresh());
  }

  @override
  void dispose() {
    transfer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final s = TinyStore(await tinyRoot());
      final codes = await s.installed();
      final owned = await s.removable();
      final shared = await s.reusableShared();
      final enabled = await s.enabled.exists();
      if (mounted) {
        setState(() {
          store = s;
          installed = codes;
          removable = owned;
          reusable = shared;
          active = enabled;
        });
      }
    } on FileSystemException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  Future<void> change(Future<void> Function(CancelToken) action) async {
    if (transfer != null) return;
    final token = CancelToken();
    setState(() {
      transfer = token;
      error = null;
      progress = 0;
    });
    try {
      await action(token);
    } catch (e) {
      if (mounted) {
        final l = AppLocalizations.of(context)!;
        if (token.cancelError?.error == TinyFailure.oversized) {
          error = l.storeInstallFailed(l.tinyOversized);
        } else if (token.isCancelled) {
          error = l.storeDownloadCancelled;
        } else {
          error = l.storeInstallFailed(e.toString());
        }
      }
    } finally {
      if (mounted) await refresh();
      if (mounted) setState(() => transfer = null);
    }
  }

  Future<void> remove(String code) async {
    final l = AppLocalizations.of(context)!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l.storeUninstallConfirm(tinyLanguages[code]!)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.storeUninstall),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await change((_) => store!.remove(code));
  }

  String downloadSize(String code) {
    final files = tinyPack(code);
    files.removeAll(reusable);
    final bytes = files.fold<int>(0, (n, key) => n + tinyFiles[key]!.$1);
    return (bytes / 1048576).toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final busy = transfer != null || store == null;
    final codes =
        tinyLanguages.keys
            .where(
              (code) =>
                  "$code ${tinyLanguages[code]}".toLowerCase().contains(search),
            )
            .toList()
          ..sort(
            (a, b) => installed.contains(a) == installed.contains(b)
                ? a.compareTo(b)
                : installed.contains(a)
                ? -1
                : 1,
          );
    return Scaffold(
      appBar: AppBar(title: Text(l.tinyTitle(l.storeTitle))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          SwitchListTile(
            title: Text(l.tinyPrefer),
            subtitle: Text(l.tinyTranslateHelp),
            value: active,
            onChanged: busy || !TinyStore.canToggle(active, installed)
                ? null
                : (value) => change((_) => store!.activate(value)),
          ),
          TextButton(
            onPressed: () async {
              await launchUrl(
                Uri.parse(
                  "https://github.com/dkaraush/tinytranslate/blob/$tinyRevision/LICENSE",
                ),
              );
            },
            child: Text(l.tinyAttribution),
          ),
          if (error != null) Text(error!),
          if (transfer != null) ...[
            LinearProgressIndicator(value: progress),
            TextButton(
              onPressed: () => transfer?.cancel(),
              child: Text(l.storeCancelDownload),
            ),
          ],
          TextField(
            decoration: InputDecoration(
              labelText: l.searchLanguage,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
          ),
          for (final code in codes)
            ListTile(
              title: Text(tinyLanguages[code]!),
              subtitle: Text(
                installed.contains(code)
                    ? l.storeInstalled
                    : l.tinySize(downloadSize(code)),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: installed.contains(code)
                        ? l.refresh
                        : l.storeDownload,
                    icon: Icon(
                      installed.contains(code) ? Icons.refresh : Icons.download,
                    ),
                    onPressed: busy
                        ? null
                        : () => change(
                            (token) => store!.install(code, token, (v) {
                              if (mounted) setState(() => progress = v);
                            }),
                          ),
                  ),
                  if (removable.contains(code))
                    IconButton(
                      tooltip: l.storeUninstall,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: busy ? null : () => remove(code),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
