import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

class ActionButtonLabelsSwitch extends ConsumerStatefulWidget {
  const ActionButtonLabelsSwitch({super.key});

  @override
  ConsumerState<ActionButtonLabelsSwitch> createState() =>
      _ActionButtonLabelsSwitchState();
}

class _ActionButtonLabelsSwitchState
    extends ConsumerState<ActionButtonLabelsSwitch> {
  bool _saving = false;

  Future<void> _change(bool value) async {
    setState(() => _saving = true);
    try {
      await settings.setShowActionButtonLabels(value);
    } catch (_) {
      // The setter restored the previous value; refresh below to match it.
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SwitchListTile(
      title: Text(l10n.showActionButtonLabels),
      value: settings.showActionButtonLabels,
      onChanged: _saving ? null : _change,
      secondary: const Icon(Icons.label_outlined),
    );
  }
}
