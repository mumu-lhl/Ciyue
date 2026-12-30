import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/adaptive_segmented_button.dart";
import "package:material_ui/material_ui.dart";

/// Picks where the bookmark and entry-translation buttons sit on a
/// phone-sized entry page.
class EntrySecondaryActionsPlacementSelector extends StatefulWidget {
  const EntrySecondaryActionsPlacementSelector({super.key});

  @override
  State<EntrySecondaryActionsPlacementSelector> createState() =>
      _EntrySecondaryActionsPlacementSelectorState();
}

class _EntrySecondaryActionsPlacementSelectorState
    extends State<EntrySecondaryActionsPlacementSelector> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;

    return ListTile(
      leading: const Icon(Icons.layers_outlined),
      title: Text(locale.entrySecondaryActionsPlacement),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: AdaptiveSegmentedButton<EntrySecondaryActionsPlacement>(
          segments: [
            ButtonSegment(
              value: EntrySecondaryActionsPlacement.floating,
              icon: const Icon(Icons.layers_outlined),
              label: Text(locale.entrySecondaryActionsFloating),
            ),
            ButtonSegment(
              value: EntrySecondaryActionsPlacement.overflow,
              icon: const Icon(Icons.more_vert),
              label: Text(locale.entrySecondaryActionsOverflow),
            ),
          ],
          selected: {settings.entrySecondaryActionsPlacement},
          onSelectionChanged: (selected) async {
            if (selected.first != settings.entrySecondaryActionsPlacement) {
              await settings.setEntrySecondaryActionsPlacement(selected.first);
              if (!mounted) return;
              setState(() {});
            }
          },
          showSelectedIcon: false,
        ),
      ),
    );
  }
}
