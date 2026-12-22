import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/adaptive_segmented_button.dart";
import "package:material_ui/material_ui.dart";

class DictionarySwitchStyleSelector extends StatefulWidget {
  const DictionarySwitchStyleSelector({super.key});

  @override
  State<DictionarySwitchStyleSelector> createState() =>
      _DictionarySwitchStyleSelectorState();
}

class _DictionarySwitchStyleSelectorState
    extends State<DictionarySwitchStyleSelector> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;

    return ListTile(
      leading: const Icon(Icons.style),
      title: Text(locale.dictionarySwitchStyle),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: AdaptiveSegmentedButton<DictionarySwitchStyle>(
          segments: [
            ButtonSegment(
              value: DictionarySwitchStyle.expansion,
              label: Text(locale.expansion),
            ),
            ButtonSegment(
              value: DictionarySwitchStyle.tag,
              label: Text(locale.tab),
            ),
          ],
          selected: {settings.dictionarySwitchStyle},
          onSelectionChanged: (selected) async {
            if (selected.first != settings.dictionarySwitchStyle) {
              await settings.setDictionarySwitchStyle(selected.first);
              setState(() {});
            }
          },
          showSelectedIcon: false,
        ),
      ),
    );
  }
}
