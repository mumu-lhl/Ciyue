import "package:ciyue/ui/core/word_display/entry_translation.dart"
    show resolveEntryTranslationSourceLanguage;
import "package:ciyue/ui/pages/translate/translate_settings_page.dart";
import "package:ciyue/viewModels/translate_view_model.dart"
    show resolveTranslateTargetDefault;
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/services/offline_translation.dart";
import "package:ciyue/ui/core/word_display/entry_translation_source_panel.dart";
import "package:ciyue/services/offline_translator.dart"
    show OfflineLanguage, offlineRtl;
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:xml/xml.dart";

String entryPlainText(String type, String? text) {
  if (text == null || type == "t") return "";
  if (type != "g" && type != "x") return text.trim();
  try {
    final root = XmlDocument.parse("<root>$text</root>").rootElement;
    for (final node in root.descendants.whereType<XmlElement>().toList()) {
      if (const {
            "k",
            "tr",
            "audio",
            "rref",
            "script",
            "style",
          }.contains(node.name.local) ||
          node.getAttribute("translate") == "no" ||
          node.getAttribute("class")?.split(" ").contains("notranslate") ==
              true) {
        node.parent?.children.remove(node);
      }
    }
    for (final node in root.descendants.whereType<XmlElement>().toList()) {
      if (const {"def", "sr", "ex"}.contains(node.name.local)) {
        node.children.insert(0, XmlText("\n"));
        node.children.add(XmlText("\n"));
      }
    }
    return root.innerText.trim().replaceAll(RegExp(r"\n[ \t]*\n+"), "\n");
  } on XmlException {
    return "";
  }
}

class NativeEntryTranslation extends StatefulWidget {
  const NativeEntryTranslation(this.text, {super.key});
  final String text;
  @override
  State<NativeEntryTranslation> createState() => _NativeEntryTranslationState();
}

class _NativeEntryTranslationState extends State<NativeEntryTranslation> {
  String? target;
  bool busy = false, failed = false;
  String output = "";

  @override
  void initState() {
    super.initState();
    entryTranslationSource.addListener(_onBackendChanged);
  }

  @override
  void dispose() {
    entryTranslationSource.removeListener(_onBackendChanged);
    super.dispose();
  }

  void _onBackendChanged() => setState(() {});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final language = target ?? resolveTranslateTargetDefault();
    return ExpansionTile(
      title: Text(l.translateEntry),
      children: [
        AbsorbPointer(
          absorbing: busy,
          child: const EntryTranslationSourcePanel(),
        ),
        if (busy)
          const LinearProgressIndicator()
        else
          Wrap(
            children: [
              OfflineLanguage(
                language,
                (v) => setState(() {
                  target = v;
                  output = "";
                  failed = false;
                }),
              ),
              TextButton(
                onPressed: () async {
                  // The picker shows "Not set" while translateEntryWithSource
                  // would otherwise guess the shared backend. Guide to settings
                  // instead, matching showEntryTranslation.
                  if (!hasEntryTranslationSource) {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const AiTranslateSettingsPage(),
                      ),
                    );
                    return;
                  }
                  setState(() {
                    busy = true;
                    failed = false;
                  });
                  try {
                    final result = (await translateEntryWithSource(
                      context,
                      [widget.text],
                      resolveEntryTranslationSourceLanguage(),
                      language,
                    )).single;
                    if (mounted) setState(() => output = result);
                  } catch (_) {
                    if (mounted) setState(() => failed = true);
                  } finally {
                    if (mounted) setState(() => busy = false);
                  }
                },
                child: Text(l.translate),
              ),
            ],
          ),
        if (failed) Text(l.translationFailed),
        if (output.isNotEmpty)
          SelectableText(
            output,
            textDirection: offlineRtl(language)
                ? TextDirection.rtl
                : TextDirection.ltr,
          ),
      ],
    );
  }
}
