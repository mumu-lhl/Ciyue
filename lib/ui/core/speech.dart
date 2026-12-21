import "package:ciyue/services/toast.dart";
import "package:ciyue/services/tts.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

Future<void> toggleSpeech(BuildContext context, String text) async {
  var unavailable = false;
  await TtsHelper.toggleSpeak(text, onUnavailable: () => unavailable = true);
  if (unavailable && context.mounted) {
    await ToastService.show(
      AppLocalizations.of(context)!.pronunciationUnavailable,
      context,
      type: ToastType.info,
    );
  }
}
