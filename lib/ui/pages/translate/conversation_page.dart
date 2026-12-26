import "dart:async";

import "package:ciyue/services/conversation.dart";
import "package:ciyue/services/offline_translator.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:go_router/go_router.dart";
import "package:permission_handler/permission_handler.dart";

class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key});
  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage>
    with WidgetsBindingObserver {
  static const channel = MethodChannel("ciyue/conversation");
  final fields = {"fa": TextEditingController(), "en": TextEditingController()};
  final translations = <String, String>{};
  bool local = true, flip = false, playing = false;
  String? listening;
  int generation = 0;
  bool get busy => session.busy || playing;
  late final session = Conversation(
    offline: offlineText,
    online: (text, from, to) async => (await const GoogleFreeSource().translate(
      context,
      text: text,
      sourceLanguage: from,
      targetLanguage: to,
    )).text,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && busy) stop();
  }

  void cancel() {
    generation++;
    session.cancel();
    listening = null;
    playing = false;
    unawaited(channel.invokeMethod<void>("stop"));
  }

  void stop() => setState(cancel);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cancel();
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<String> audio(String method, String lang, [String? text]) async {
    final id = generation;
    try {
      return (await channel
          .invokeMethod<String>(method, {
            "language": lang == "fa" ? "fa-IR" : "en-US",
            "local": local,
            "text": text,
          })
          .timeout(const Duration(seconds: 45)))!;
    } on TimeoutException {
      if (id == generation) await channel.invokeMethod<void>("stop");
      rethrow;
    }
  }

  Future<void> speak(String text, String lang) async {
    await audio("speak", lang, text);
  }

  void report(String? message) {
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> replay(String text, String lang) async {
    if (busy) return;
    final id = ++generation;
    setState(() => playing = true);
    try {
      await speak(text, lang);
    } catch (_) {
      if (mounted && generation == id) {
        report(AppLocalizations.of(context)!.conversationVoiceError);
      }
    } finally {
      if (mounted && generation == id) setState(() => playing = false);
    }
  }

  Future<void> run(String from, {bool mic = false}) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final id = ++generation;
    final l = AppLocalizations.of(context)!;
    final field = fields[from]!;
    final result = session.turn(
      from: from,
      local: local,
      input: () async {
        if (!mic) return field.text;
        if (!await Permission.microphone.request().isGranted ||
            id != generation) {
          return "";
        }
        setState(() => listening = from);
        return audio("listen", from);
      },
      onInput: (text) => setState(() {
        listening = null;
        field.text = text;
        translations.remove(from);
      }),
      onOutput: (output) => setState(() => translations[from] = output),
      speak: speak,
      inputError: l.conversationMicError,
      translationError: l.translationFailed,
      voiceError: l.conversationVoiceError,
    );
    setState(() {});
    final error = await result;
    if (!mounted || generation != id) return;
    setState(() => listening = null);
    report(error);
  }

  Widget side(String from) {
    final l = AppLocalizations.of(context)!;
    final fa = from == "fa";
    final output = translations[from];
    final field = fields[from]!;
    return RotatedBox(
      quarterTurns: !fa && flip ? 2 : 0,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              TextField(
                controller: field,
                readOnly: busy,
                minLines: 1,
                maxLines: 4,
                textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
                onChanged: (_) => setState(() => translations.remove(from)),
                decoration: InputDecoration(
                  labelText: fa ? l.languageNameFa : l.languageNameEn,
                ),
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : () => run(from, mic: true),
                    icon: const Icon(Icons.mic),
                    label: Text(
                      listening == from
                          ? l.conversationListening
                          : l.conversationListen,
                    ),
                  ),
                  TextButton(
                    onPressed: busy || field.text.trim().isEmpty
                        ? null
                        : () => run(from),
                    child: Text(l.translate),
                  ),
                  if (output != null)
                    IconButton(
                      tooltip: l.conversationReplay,
                      onPressed: busy
                          ? null
                          : () => replay(output, fa ? "en" : "fa"),
                      icon: const Icon(Icons.volume_up),
                    ),
                ],
              ),
              if (output != null) ...[
                Wrap(
                  textDirection: fa ? TextDirection.ltr : TextDirection.rtl,
                  children: [
                    for (final token in output.split(RegExp(r"\s+")))
                      TextButton(
                        onPressed: busy || lookupToken(token).isEmpty
                            ? null
                            : () => unawaited(
                                context.push<void>(
                                  "/word/${Uri.encodeComponent(lookupToken(token))}",
                                ),
                              ),
                        child: Text(
                          token,
                          textDirection: fa
                              ? TextDirection.ltr
                              : TextDirection.rtl,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                  ],
                ),
                Text(
                  l.conversationLookup,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.conversationTitle),
        actions: [
          if (busy)
            IconButton(
              tooltip: l.cancel,
              onPressed: stop,
              icon: const Icon(Icons.stop_circle_outlined),
            ),
          IconButton(
            tooltip: l.conversationFlip,
            onPressed: busy ? null : () => setState(() => flip = !flip),
            icon: const Icon(Icons.screen_rotation),
          ),
        ],
        bottom: busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            side("en"),
            SwitchListTile(
              title: Text(l.conversationCloud),
              subtitle: Text(
                local ? l.conversationLocal : l.conversationPrivacy,
              ),
              value: !local,
              onChanged: busy
                  ? null
                  : (value) => setState(() {
                      local = !value;
                      translations.clear();
                    }),
            ),
            side("fa"),
            if (local) const OfflineSetup(),
          ],
        ),
      ),
    );
  }
}
