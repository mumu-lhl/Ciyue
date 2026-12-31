import "package:ciyue/core/providers.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

/// Whether the phone-sized entry bottom bar shows the new-tab button and the
/// tab count. The bar itself rebuilds from [settingsProvider], so toggling
/// takes effect immediately on the next entry page.
class MobileTabControlsSwitch extends ConsumerWidget {
  const MobileTabControlsSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = AppLocalizations.of(context)!;
    final value = ref.watch(
      settingsProvider.select((settings) => settings.showMobileTabControls),
    );
    return SwitchListTile(
      title: Text(locale.showMobileTabControls),
      subtitle: Text(locale.mobileTabControlsSubtitle),
      value: value,
      onChanged: (value) async {
        await ref.read(settingsProvider).setShowMobileTabControls(value);
      },
      secondary: const Icon(Icons.tab_rounded),
    );
  }
}
