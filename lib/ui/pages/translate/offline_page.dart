import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/ui/core/speech.dart";
import "package:ciyue/services/offline_translator.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

Future<String> translateOffline(
  String input,
  String from,
  String to,
  bool pivot, {
  Future<String> Function(String, String, String) run = offlineText,
}) async {
  from = offlineCode(from);
  to = offlineCode(to);
  final result = StringBuffer();
  for (final part in input.split(RegExp(r"(?<=\n)"))) {
    final text = part.trim();
    if (text.isEmpty || from == to) {
      result.write(part);
      continue;
    }
    final mid = pivot && from != "en" && to != "en";
    final value = mid ? await run(text, from, "en") : text;
    result.write(
      part.replaceFirst(text, await run(value, mid ? "en" : from, to)),
    );
  }
  return result.toString();
}

class OfflinePage extends StatefulWidget {
  const OfflinePage(this.source, this.target, {super.key});
  final String source, target;
  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

class _OfflinePageState extends State<OfflinePage> {
  late String from = widget.source, to = widget.target;
  String input = "", output = "";
  bool external = false;
  bool busy = false, pivot = false, failed = false;

  void change(void Function() update) => setState(() {
    update();
    failed = false;
    output = "";
  });

  Future<void> translate() async {
    change(() => busy = true);
    try {
      final String result;
      if (external) {
        result = await translateOffline(input, from, to, pivot);
      } else {
        final lines = input.split("\n");
        final texts = lines
            .map((v) => v.trim())
            .where((v) => v.isNotEmpty)
            .toList();
        final values = await offlineSource.batch(texts, from, to);
        var i = 0;
        result = lines
            .map(
              (v) =>
                  v.trim().isEmpty ? v : v.replaceFirst(v.trim(), values[i++]),
            )
            .join("\n");
      }
      if (mounted) setState(() => output = result);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.offlineTranslate)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AbsorbPointer(
            absorbing: busy,
            child: PackPanel(
              external: external,
              onChanged: (v) => change(() => external = v),
            ),
          ),
          AbsorbPointer(
            absorbing: busy,
            child: Column(
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OfflineLanguage(
                      from,
                      (v) => change(() => from = v),
                      source: true,
                    ),
                    const Icon(Icons.arrow_forward),
                    OfflineLanguage(to, (v) => change(() => to = v)),
                  ],
                ),
                if (external && from != "en" && to != "en" && from != to)
                  SwitchListTile(
                    title: Text(l.viaEnglish),
                    value: pivot,
                    onChanged: (v) => change(() => pivot = v),
                  ),
                TextField(
                  enabled: !busy,
                  minLines: 4,
                  maxLines: 12,
                  maxLength: 32000,
                  decoration: InputDecoration(hintText: l.enterTextToTranslate),
                  onChanged: (v) => change(() => input = v),
                ),
                FilledButton(
                  onPressed: busy || input.trim().isEmpty ? null : translate,
                  child: Text(l.translate),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (busy) const LinearProgressIndicator(),
          if (failed) Text(l.translationFailed),
          if (output.isNotEmpty)
            IconButton(
              tooltip: l.readAloud,
              onPressed: () => toggleSpeech(context, output),
              icon: const Icon(Icons.volume_up),
            ),
          if (output.isNotEmpty)
            SelectableText(
              output,
              textDirection: to == "fa" ? TextDirection.rtl : TextDirection.ltr,
            ),
        ],
      ),
    );
  }
}
