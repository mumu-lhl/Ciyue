import "package:ciyue/core/providers.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

/// Turns screen paging on or off: paging buttons, WebView paging scripts and
/// the hardware volume/page keys. Independent of [eInkMode], which only turns
/// off motion.
class ScreenPagingSwitch extends ConsumerWidget {
  const ScreenPagingSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = AppLocalizations.of(context)!;
    final isEnabled = ref.watch(
      settingsProvider.select((settings) => settings.screenPaging),
    );

    return SwitchListTile(
      secondary: const Icon(Icons.import_contacts_outlined),
      title: Text(locale.screenPaging),
      subtitle: Text(locale.screenPagingDescription),
      value: isEnabled,
      onChanged: (value) async {
        await ref.read(settingsProvider).setScreenPaging(value);
      },
    );
  }
}
