import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/adaptive_segmented_button.dart";
import "package:material_ui/material_ui.dart";

/// Picks how many rows the phone-sized entry bottom bar uses.
class MobileToolbarPresetSelector extends StatefulWidget {
  const MobileToolbarPresetSelector({super.key});

  @override
  State<MobileToolbarPresetSelector> createState() =>
      _MobileToolbarPresetSelectorState();
}

class _MobileToolbarPresetSelectorState
    extends State<MobileToolbarPresetSelector> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;

    return ListTile(
      leading: const Icon(Icons.view_quilt_outlined),
      title: Text(locale.mobileToolbarPreset),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: AdaptiveSegmentedButton<MobileToolbarPreset>(
          segments: [
            ButtonSegment(
              value: MobileToolbarPreset.bottomSingle,
              icon: const Icon(Icons.horizontal_rule),
              label: Text(locale.mobileToolbarPresetBottomSingle),
            ),
            ButtonSegment(
              value: MobileToolbarPreset.bottomDouble,
              icon: const Icon(Icons.drag_handle),
              label: Text(locale.mobileToolbarPresetBottomDouble),
            ),
          ],
          selected: {settings.mobileToolbarPreset},
          onSelectionChanged: (selected) async {
            if (selected.first != settings.mobileToolbarPreset) {
              await settings.setMobileToolbarPreset(selected.first);
              setState(() {});
            }
          },
          showSelectedIcon: false,
        ),
      ),
    );
  }
}
