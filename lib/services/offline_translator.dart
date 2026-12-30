import "dart:io";

import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/language_names.dart";
import "package:ciyue/ui/core/language_picker.dart";
import "package:ciyue/models/language.dart";

import "tinytranslate/catalogue.dart";
import "tinytranslate/packs.dart";

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

const offlineChannel = MethodChannel("ciyue/offline");

bool offlineRtl(String code) =>
    const {"ar", "fa", "he", "ps", "ur"}.contains(code);

String offlineCode(String code) => switch (code) {
  "auto" => "",
  "zh_TW" || "zh_HK" => "zh_hant",
  "zh" => "zh",
  _ => code,
};

Future<String> offlineText(String text, String from, String to) async {
  from = offlineCode(from);
  to = offlineCode(to);
  if (text.trim().isEmpty || from == to) return text;
  final output = await offlineChannel.invokeMethod<String>("translate", {
    "from": from,
    "to": to,
    "text": text,
  });
  if (output == null || output.trim().isEmpty) {
    throw StateError("Empty translation");
  }
  return output;
}

class OfflineLanguage extends StatelessWidget {
  const OfflineLanguage(
    this.code,
    this.change, {
    super.key,
    this.source = false,
    this.enabled = true,
  });
  final String code;
  final ValueChanged<String> change;
  final bool source, enabled;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: !enabled
        ? null
        : () async {
            final extra = <String>{};
            if (Platform.isAndroid) {
              try {
                final store = TinyStore(await tinyRoot());
                if (await store.enabled.exists()) {
                  extra.addAll(await store.installed());
                }
              } on FileSystemException {
                // Keep the regular picker usable if local storage is unavailable.
              }
            }
            if (!context.mounted) return;
            final value = await showModalBottomSheet<String>(
              context: context,
              builder: (sheet) => LanguagePicker(
                extraLanguages: {
                  for (final id in extra)
                    if (!languageMap.containsKey(id) && id != "no")
                      id: tinyLanguages[id]!,
                },
                selectedLanguage: code,
                isSource: source,
                onLanguageSelected: (v) => Navigator.pop(sheet, v),
              ),
            );
            if (value != null && context.mounted) change(value);
          },
    child: Text(
      languageMap.containsKey(code)
          ? localizedLanguageName(code, AppLocalizations.of(context)!)
          : tinyLanguages[code] ?? code,
    ),
  );
}

class OfflineSetup extends StatelessWidget {
  const OfflineSetup({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      children: [
        Text(l.offlineNotice),
        TextButton.icon(
          icon: const Icon(Icons.settings),
          label: Text(l.offlineModels),
          onPressed: () async {
            try {
              await offlineChannel.invokeMethod<void>("models");
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(l.offlineNotice)));
              }
            }
          },
        ),
      ],
    );
  }
}
