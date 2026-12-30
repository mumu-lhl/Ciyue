import "dart:async";

import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/services/offline_translator.dart" show OfflineSetup;
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

/// Source picker + configuration for entry translation. Allows switching from
/// the default on-device backends to any configured online/AI source, with a
/// one-time consent prompt before entry text leaves the device.
class EntryTranslationSourcePanel extends StatefulWidget {
  const EntryTranslationSourcePanel({super.key});
  @override
  State<EntryTranslationSourcePanel> createState() =>
      _EntryTranslationSourcePanelState();
}

class _EntryTranslationSourcePanelState
    extends State<EntryTranslationSourcePanel> {
  @override
  void initState() {
    super.initState();
    entryTranslationSource.addListener(_onSourceChanged);
  }

  @override
  void dispose() {
    entryTranslationSource.removeListener(_onSourceChanged);
    super.dispose();
  }

  void _onSourceChanged() => setState(() {});

  Future<void> _select(TranslationSource source) async {
    if (source.id == entryTranslationSource.value) return;
    if (!source.isOnDevice && !entryTranslationConsentAcknowledged) {
      final l = AppLocalizations.of(context)!;
      var dontAsk = false;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l.entryTranslationSource),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.entryTranslationOffDeviceConfirm(source.name)),
              StatefulBuilder(
                builder: (context, setDialogState) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: dontAsk,
                  onChanged: (v) => setDialogState(() => dontAsk = v ?? false),
                  title: Text(l.dontAskAgain),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l.confirm),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      if (dontAsk) await acknowledgeEntryTranslationConsent();
    }
    await setEntryTranslationSource(source.id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final sources = availableEntryTranslationSources();
    final current = translationSourceById(entryTranslationSource.value);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(l.entryTranslationSource),
          trailing: DropdownButton<String>(
            value: sources.any((s) => s.id == current?.id)
                ? current!.id
                : sources.first.id,
            onChanged: (id) {
              final picked = translationSourceById(id ?? "");
              if (picked != null) unawaited(_select(picked));
            },
            items: [
              for (final source in sources)
                DropdownMenuItem<String>(
                  value: source.id,
                  child: Text(
                    source.isOnDevice
                        ? "${source.name} · ${l.entryTranslationOnDevice}"
                        : source.name,
                  ),
                ),
            ],
          ),
        ),
        if (current?.id == companionAppSource.id)
          const OfflineSetup()
        else if (current?.isOnDevice ?? true)
          const BergamotPackConfig(),
      ],
    );
  }
}
