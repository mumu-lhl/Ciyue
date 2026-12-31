import "dart:async";

import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/services/offline_translator.dart" show OfflineSetup;
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

/// Source picker + configuration for entry translation, hosted in the
/// translate settings page. Allows choosing any configured source as the
/// default for one-tap entry translation, with a one-time consent prompt
/// before entry text leaves the device. The [entryTranslationSourceUnset]
/// option keeps a fresh install distinct from an explicit Bergamot choice.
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

  Future<void> _select(String id) async {
    if (id == entryTranslationSourceUnset) {
      await clearEntryTranslationSource();
      return;
    }
    final source = translationSourceById(id);
    if (source == null || id == entryTranslationSource.value) return;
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
    await setEntryTranslationSource(id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final sources = availableEntryTranslationSources();
    final currentId = entryTranslationSource.value;
    final current = translationSourceById(currentId);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButton<String>(
          value: sources.any((s) => s.id == currentId)
              ? currentId
              : entryTranslationSourceUnset,
          isExpanded: true,
          onChanged: (id) {
            if (id != null) unawaited(_select(id));
          },
          items: [
            DropdownMenuItem<String>(
              value: entryTranslationSourceUnset,
              child: Text(l.entryTranslationSourceNotSet),
            ),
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
        if (current?.id == companionAppSource.id)
          const OfflineSetup()
        else if (current != null && current.isOnDevice)
          const BergamotPackConfig(),
      ],
    );
  }
}
