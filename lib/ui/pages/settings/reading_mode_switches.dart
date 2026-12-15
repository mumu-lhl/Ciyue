import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

/// The two switches that shape reading mode.
///
/// Both are preferences rather than per-entry actions, so they live in the
/// settings page instead of the reading page: one decides whether the entry
/// page offers the entry point at all, the other filters what a page turn
/// steps over.
class ReadingModeSwitches extends ConsumerStatefulWidget {
  const ReadingModeSwitches({super.key});

  @override
  ConsumerState<ReadingModeSwitches> createState() =>
      _ReadingModeSwitchesState();
}

class _ReadingModeSwitchesState extends ConsumerState<ReadingModeSwitches> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return Column(
      children: [
        SwitchListTile(
          title: Text(locale.showReadFromHereButton),
          value: settings.showReadFromHereButton,
          secondary: const Icon(Icons.auto_stories_outlined),
          onChanged: (value) async {
            await prefs.setBool("showReadFromHereButton", value);
            ref.read(homeModelProvider).update();
            setState(() {
              settings.showReadFromHereButton = value;
            });
          },
        ),
        SwitchListTile(
          title: Text(locale.skipAliasEntries),
          subtitle: Text(locale.skipAliasEntriesDescription),
          value: settings.skipAliasEntries,
          secondary: const Icon(Icons.link_off),
          onChanged: (value) async {
            await prefs.setBool("skipAliasEntries", value);
            ref.read(homeModelProvider).update();
            setState(() {
              settings.skipAliasEntries = value;
            });
          },
        ),
      ],
    );
  }
}
