import "package:ciyue/core/providers.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

/// Shows the current dictionary group name next to the compact home app bar's
/// sidebar icon. The name stays hidden while the sidebar icon itself is off.
class GroupNameInAppBarSwitch extends ConsumerWidget {
  const GroupNameInAppBarSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = AppLocalizations.of(context)!;
    final showGroupName = ref.watch(
      settingsProvider.select((settings) => settings.showGroupNameInAppBar),
    );

    return SwitchListTile(
      title: Text(locale.groupNameInAppBar),
      subtitle: Text(locale.groupNameInAppBarDescription),
      value: showGroupName,
      onChanged: (value) =>
          ref.read(settingsProvider).setShowGroupNameInAppBar(value),
      secondary: const Icon(Icons.label_outline),
    );
  }
}
