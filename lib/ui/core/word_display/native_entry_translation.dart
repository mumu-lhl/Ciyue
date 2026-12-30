import "dart:async";

import "package:ciyue/viewModels/translate_view_model.dart"
    show resolveTranslateTargetDefault;
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/services/entry_translation_cache.dart";
import "package:ciyue/services/offline_translator.dart";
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
  bool get external => offlineTranslationBackend.value == companionAppSource.id;
  String sourceLanguage = "auto";
  String? target;
  bool busy = false, failed = false;
  String output = "";

  @override
  void initState() {
    super.initState();
    offlineTranslationBackend.addListener(_onBackendChanged);
  }

  @override
  void dispose() {
    offlineTranslationBackend.removeListener(_onBackendChanged);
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
          child: PackPanel(
            external: external,
            onChanged: (v) => unawaited(
              setOfflineTranslationBackend(
                v ? companionAppSource.id : offlineSource.id,
              ),
            ),
          ),
        ),
        if (!external && !busy)
          OfflineLanguage(
            sourceLanguage,
            (v) => setState(() => sourceLanguage = v),
            source: true,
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
                  setState(() {
                    busy = true;
                    failed = false;
                  });
                  try {
                    final result = !external
                        ? (await offlineSource.batch(
                            [widget.text],
                            sourceLanguage,
                            language,
                          )).single
                        : await entryTranslations.translate(
                            widget.text,
                            language,
                          );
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
            textDirection: language == "fa"
                ? TextDirection.rtl
                : TextDirection.ltr,
          ),
      ],
    );
  }
}
