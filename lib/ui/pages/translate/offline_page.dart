import "dart:async";

import "package:ciyue/services/tinytranslate/packs.dart";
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
  bool get external => offlineTranslationBackend.value == companionAppSource.id;
  String? damaged;
  bool busy = false, pivot = false, failed = false;

  int revision = 0;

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

  void _onBackendChanged() => change(() {});

  void change(void Function() update) => setState(() {
    revision++;
    update();
    failed = false;
    damaged = null;
    output = "";
  });

  Future<void> translate() async {
    if (busy || input.length > 32000) return;
    change(() => busy = true);
    final request = revision;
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
      if (mounted && revision == request) setState(() => output = result);
    } on DamagedTinyPack catch (error) {
      if (mounted && revision == request) {
        setState(() => damaged = error.component);
      }
    } catch (_) {
      if (mounted && revision == request) setState(() => failed = true);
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
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          // See the Hunspell page: keep the last row clear of the navigation bar.
          bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          AbsorbPointer(absorbing: busy, child: const PackPanel()),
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
                if (external &&
                    from != "en" &&
                    to != "en" &&
                    offlineCode(from) != offlineCode(to))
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
          if (damaged != null) Text(l.tinyDamaged(damaged!)),
          if (output.isNotEmpty)
            IconButton(
              tooltip: l.readAloud,
              onPressed: () => toggleSpeech(context, output),
              icon: const Icon(Icons.volume_up),
            ),
          if (output.isNotEmpty)
            SelectableText(
              output,
              textDirection: offlineRtl(to)
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            ),
        ],
      ),
    );
  }
}
