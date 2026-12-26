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
  bool busy = false, pivot = false, failed = false;

  void change(void Function() update) => setState(() {
    update();
    failed = false;
    output = "";
  });

  Future<void> translate() async {
    if (busy || input.length > 32000) return;
    change(() => busy = true);
    try {
      final result = await translateOffline(input, from, to, pivot);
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
          const OfflineSetup(),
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
                      enabled: !busy,
                    ),
                    const Icon(Icons.arrow_forward),
                    OfflineLanguage(
                      to,
                      (v) => change(() => to = v),
                      enabled: !busy,
                    ),
                  ],
                ),
                if (from != "en" && to != "en" && from != to)
                  SwitchListTile(
                    title: Text(l.viaEnglish),
                    value: pivot,
                    onChanged: busy ? null : (v) => change(() => pivot = v),
                  ),
                TextField(
                  enabled: !busy,
                  minLines: 4,
                  maxLines: 12,
                  decoration: InputDecoration(
                    hintText: l.enterTextToTranslate,
                    counterText: "${input.length}/32000",
                    errorText: input.length > 32000
                        ? l.offlineTextTooLong
                        : null,
                  ),
                  onChanged: (v) => change(() => input = v),
                ),
                FilledButton(
                  onPressed:
                      busy || input.length > 32000 || input.trim().isEmpty
                      ? null
                      : translate,
                  child: Text(l.translate),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (busy) const LinearProgressIndicator(),
          if (failed) Text(l.translationFailed),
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
