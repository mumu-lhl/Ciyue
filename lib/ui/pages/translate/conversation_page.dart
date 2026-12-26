import "dart:async";
import "dart:typed_data" show Int16List;

import "package:ciyue/ui/core/word_display/buttons.dart"
    show WordStarIconButton;

import "dart:io";

import "package:path_provider/path_provider.dart";
import "package:url_launcher/url_launcher.dart";
import "package:ciyue/services/whisper.dart";
import "package:ciyue/ui/pages/translate/conversation_peer.dart";

import "package:ciyue/services/conversation.dart";
import "package:ciyue/ui/core/custom_context_menu.dart" show LookupMenuItem;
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
  String partial = "";
  bool automatic = false, slow = false, checking = false, looping = false;
  SpeechSupport? support;
  final packs = <String, String>{};
  final peer = GlobalKey<PeerPanelState>();
  bool connected = false, detect = false;
  String? modelRoot;
  SpeechModel? whisper;
  bool persian = false;
  final history = ConversationHistory();
  bool canStart(String language) => allowMic || (language == "fa" && persian);
  void select(SpeechModel size, bool enabled) {
    if (size == SpeechModel.shenava) {
      persian = enabled;
    } else {
      whisper = enabled ? size : null;
    }
    if (!allowMic) automatic = false;
  }

  HttpClient? download;
  bool get allowMic =>
      whisper != null || (support?.canListen(local: local) ?? false);
  String modelDir(SpeechModel size) => "$modelRoot/${size.model}";

  Future<void> loadModels() async {
    try {
      final path = (await getApplicationSupportDirectory()).path;
      if (!mounted) return;
      setState(() => modelRoot = path);
    } catch (_) {
      if (mounted) {
        report(AppLocalizations.of(context)!.conversationInstallError);
      }
    }
  }

  Future<void> manage(SpeechModel size) async {
    if (busy) return;
    final path = modelDir(size);
    final installed = hasSpeechModel(path, size);
    if (!installed && size == SpeechModel.shenava) {
      final l = AppLocalizations.of(context)!;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(size.label),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l.conversationShenava),
                TextButton(
                  onPressed: () async {
                    final url = Uri.https(
                      "creativecommons.org",
                      "/licenses/by-nc/4.0/",
                    );
                    try {
                      if (await launchUrl(url)) return;
                    } catch (_) {
                      // The license URL is still useful without a browser.
                    }
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(
                        ctx,
                      ).showSnackBar(SnackBar(content: Text(url.toString())));
                    }
                  },
                  child: const Text("CC BY-NC 4.0"),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.conversationInstall),
            ),
          ],
        ),
      );
      if (!mounted || accepted != true || busy) return;
    }
    final id = ++generation;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    download = client;
    setState(() => checking = true);
    try {
      if (installed) {
        if (size == SpeechModel.shenava || whisper == size) select(size, false);
        await Directory(path).delete(recursive: true);
      } else {
        await installSpeechModel(
          path,
          client,
          size,
          () => !mounted || generation != id,
        );
        if (mounted && generation == id) select(size, true);
      }
    } catch (_) {
      if (mounted && id == generation) {
        report(AppLocalizations.of(context)!.conversationInstallError);
      }
    } finally {
      client.close(force: true);
      if (download == client) download = null;
      if (mounted && generation == id) setState(() => checking = false);
    }
  }

  Widget models(AppLocalizations l) => ExpansionTile(
    title: Text(l.conversationModels),
    subtitle: !persian && whisper == null
        ? null
        : Text(
            [
              if (persian) SpeechModel.shenava.label,
              if (whisper != null) "Whisper ${whisper!.label}",
            ].join(" · "),
          ),
    children: [
      Text(l.conversationWhisperHelp),
      for (final size in SpeechModel.values)
        if (hasSpeechModel(modelDir(size), size))
          ListTile(
            title: Text(size.label),
            subtitle: size == SpeechModel.shenava
                ? Text(l.conversationShenava)
                : null,
            leading: Switch(
              value: size == SpeechModel.shenava ? persian : whisper == size,
              onChanged: busy ? null : (v) => setState(() => select(size, v)),
            ),
            trailing: IconButton(
              tooltip: l.delete,
              onPressed: busy ? null : () => manage(size),
              icon: const Icon(Icons.delete_outline),
            ),
          )
        else
          TextButton.icon(
            icon: const Icon(Icons.download),
            label: Text("${l.conversationInstall} · ${size.label}"),
            onPressed: busy ? null : () => manage(size),
          ),
      if (whisper != null)
        SwitchListTile(
          title: Text(l.conversationDetect),
          value: detect,
          onChanged: busy ? null : (v) => setState(() => detect = v),
        ),
    ],
  );

  bool get active => session.busy || playing || checking;

  int generation = 0;
  bool get busy => active || looping;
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
    unawaited(loadModels());
    channel.setMethodCallHandler((call) async {
      if (mounted && call.method == "peer") {
        peer.currentState?.message(call.arguments as String);
      }
      if (mounted && call.method == "partial" && listening != null) {
        setState(() => partial = call.arguments as String);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(checkSupport(warn: true));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        busy) {
      stop();
    }
    if (state == AppLifecycleState.resumed &&
        !busy &&
        local &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(checkSupport());
    }
  }

  void cancel() {
    generation++;
    download?.close(force: true);
    looping = false;
    checking = false;
    partial = "";
    session.cancel();
    listening = null;
    playing = false;
    unawaited(channel.invokeMethod<void>("stop"));
  }

  void stop() => setState(cancel);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    channel.setMethodCallHandler(null);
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
            "slow": slow,
            "text": text,
          })
          .timeout(Duration(seconds: method == "support" ? 4 : 45)))!;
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

  Future<void> checkSupport({bool warn = false, String? download}) async {
    if (busy) return;
    final id = ++generation;
    setState(() => checking = true);
    var info = const SpeechSupport(0, false);
    try {
      final data = await channel
          .invokeMapMethod<String, dynamic>("capability")
          .timeout(const Duration(seconds: 5));
      if (!mounted || id != generation) return;
      info = SpeechSupport(data!["sdk"] as int, data["recognition"] as bool);
      setState(() {
        support = info;
        packs.clear();
      });
      if (info.packs && local && whisper == null) {
        for (final lang in fields.keys) {
          try {
            final value = await audio(
              lang == download ? "download" : "support",
              lang,
            );
            if (!mounted || id != generation) return;
            setState(() => packs[lang] = value);
          } catch (_) {
            if (!mounted || id != generation) return;
            setState(() => packs[lang] = "unknown");
          }
        }
      }
    } catch (_) {
      if (mounted && id == generation) setState(() => support = info);
    } finally {
      if (mounted && id == generation) setState(() => checking = false);
    }
    if (!mounted ||
        id != generation ||
        !warn ||
        info.localMic ||
        whisper != null) {
      return;
    }
    final l = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.conversationTitle),
        content: Text(
          info.legacy ? l.conversationLegacy : l.conversationUnavailable,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
  }

  Future<void> testLocal() async {
    if (busy || !local) return;
    final l = AppLocalizations.of(context)!;
    final id = ++generation;
    setState(() => checking = true);
    var error = l.conversationTestFail;
    try {
      for (final lang in fields.keys) {
        final target = lang == "fa" ? "en" : "fa";
        error = l.conversationTestFail;
        final output = await offlineText(
          lang == "fa" ? "سلام" : "Hello",
          lang,
          target,
        ).timeout(const Duration(seconds: 65));
        if (!mounted || id != generation) return;
        error = l.conversationVoiceError;
        await speak(output, target);
        if (!mounted || id != generation) return;
      }
      report(l.conversationReady);
    } catch (_) {
      if (mounted && id == generation) report(error);
    } finally {
      if (mounted && id == generation) setState(() => checking = false);
    }
  }

  Future<void> start(String first) async {
    if (busy || !canStart(first)) return;
    final id = ++generation;
    setState(() => looping = true);
    try {
      await alternateTurns(first, (lang) async {
        if (!mounted || generation != id) return false;
        final success = await run(lang, mic: true);
        if (!success || !mounted || generation != id || !automatic) {
          return false;
        }
        await Future<void>.delayed(const Duration(milliseconds: 450));
        return mounted &&
            generation == id &&
            ModalRoute.of(context)?.isCurrent == true;
      });
    } finally {
      if (mounted && generation == id) setState(() => looping = false);
    }
  }

  Future<bool> run(String from, {bool mic = false}) async {
    if (active || (!mic && looping)) return false;
    FocusScope.of(context).unfocus();
    final id = mic ? generation : ++generation;
    final l = AppLocalizations.of(context)!;
    var source = from;
    final result = session.turn(
      from: from,
      local: local,
      detectedLanguage: () => source,
      input: () async {
        if (!mic) return fields[from]!.text;
        if (!await Permission.microphone.request().isGranted ||
            id != generation) {
          return "";
        }
        setState(() {
          listening = from;
          partial = "";
        });
        final model = whisper;
        final usePersian = persian && from == "fa";
        if (model == null && !usePersian) return audio("listen", from);
        final data = await channel
            .invokeMethod<Uint8List>("capture")
            .timeout(
              const Duration(seconds: 30),
              onTimeout: () async {
                if (generation == id) await channel.invokeMethod<void>("stop");
                return null;
              },
            );
        if (!mounted || id != generation || data == null) return "";
        setState(() => partial = l.conversationProcessing);
        final pcm = Int16List.view(Uint8List.fromList(data).buffer);
        final result = await decodeSpeech(
          modelDir(model ?? SpeechModel.shenava),
          pcm,
          detect && model != null ? "" : from,
          persianDir: persian ? modelDir(SpeechModel.shenava) : null,
        );
        if (detect) source = result.language;
        return result.text;
      },
      onInput: (text) => setState(() {
        listening = null;
        fields[source]!.text = text;
        translations.remove(source);
      }),
      onOutput: (output) => setState(() {
        translations[source] = output;
        history.add((
          language: source,
          original: fields[source]!.text,
          translation: output,
        ));
      }),
      speak: speak,
      inputError: l.conversationMicError,
      translationError: local ? l.conversationTestFail : l.translationFailed,
      voiceError: l.conversationVoiceError,
    );
    setState(() {});
    final error = await result;
    if (!mounted || generation != id) return false;
    setState(() => listening = null);
    report(error);
    return error == null;
  }

  Future<void> backTranslate(String from, String text) async {
    if (busy) return;
    final id = ++generation;
    final l = AppLocalizations.of(context)!;
    setState(() => checking = true);
    try {
      final back = await (local ? session.offline : session.online)(
        text,
        from == "fa" ? "en" : "fa",
        from,
      ).timeout(const Duration(seconds: 65));
      if (!mounted || id != generation) return;
      if (back.trim().isEmpty) throw StateError("empty");
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.conversationBack),
          content: SingleChildScrollView(
            child: SelectableText(
              back,
              textDirection: from == "fa"
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted && id == generation) report(l.translationFailed);
    } finally {
      if (mounted && id == generation) setState(() => checking = false);
    }
  }

  Future<void> review(String word) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListTile(
          title: Text(word),
          trailing: WordStarIconButton(word: word),
        ),
      ),
    );
  }

  Future<void> exportHistory(BuildContext sheet) async {
    final l = AppLocalizations.of(context)!;
    final format = await showDialog<String>(
      context: sheet,
      builder: (ctx) => SimpleDialog(
        title: Text(l.export),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(l.conversationExport),
          ),
          for (final type in ["txt", "pdf", "srt"])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, type),
              child: Text(type.toUpperCase()),
            ),
        ],
      ),
    );
    if (!sheet.mounted || format == null || history.isEmpty) return;
    const channel = MethodChannel("ciyue/conversationExport");
    try {
      final saved = await channel.invokeMethod<bool>(
        format,
        format == "srt" ? history.subtitles() : history.transcript(),
      );
      if (mounted && saved == true) report(l.conversationSaved);
    } catch (_) {
      if (mounted) report(l.conversationFailed);
    }
  }

  Widget historyText(String text, bool rtl) => SelectableText(
    text,
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    contextMenuBuilder: (ctx, state) {
      final value = state.textEditingValue;
      final selection = value.selection;
      final phrase = selection.isValid
          ? selection.textInside(value.text).trim()
          : "";
      return AdaptiveTextSelectionToolbar.buttonItems(
        anchors: state.contextMenuAnchors,
        buttonItems: [
          if (phrase.isNotEmpty)
            LookupMenuItem(context: ctx, textToLookup: phrase),
          ...state.contextMenuButtonItems,
        ],
      );
    },
  );

  Future<void> showHistory() async {
    final l = AppLocalizations.of(context)!;
    var lines = history.search("");
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: FractionallySizedBox(
          heightFactor: 0.88,
          child: SafeArea(
            child: StatefulBuilder(
              builder: (sheet, update) {
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          ListTile(
                            title: Text(l.conversationSession),
                            subtitle: Text(l.conversationSessionInfo),
                          ),
                          Wrap(
                            children: [
                              TextButton.icon(
                                icon: const Icon(Icons.file_download_outlined),
                                label: Text(l.export),
                                onPressed: () => exportHistory(ctx),
                              ),
                              TextButton.icon(
                                icon: const Icon(Icons.delete_outline),
                                label: Text(l.conversationClearSession),
                                onPressed: () async {
                                  final clear = await showDialog<bool>(
                                    context: ctx,
                                    builder: (dialog) => AlertDialog(
                                      title: Text(l.clearHistoryConfirm),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialog, false),
                                          child: Text(l.cancel),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialog, true),
                                          child: Text(l.delete),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (!ctx.mounted ||
                                      !mounted ||
                                      clear != true) {
                                    return;
                                  }
                                  setState(() {
                                    history.clear();
                                    translations.clear();
                                    for (final field in fields.values) {
                                      field.clear();
                                    }
                                  });
                                  Navigator.pop(ctx);
                                },
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: TextField(
                              decoration: InputDecoration(
                                labelText: l.conversationFilter,
                                prefixIcon: const Icon(Icons.search),
                              ),
                              onChanged: (v) =>
                                  update(() => lines = history.search(v)),
                            ),
                          ),
                          if (lines.isEmpty) Text(l.conversationEmpty),
                        ],
                      ),
                    ),
                    SliverList.builder(
                      itemCount: lines.length,
                      itemBuilder: (context, index) {
                        final line = lines[index];
                        final fa = line.language == "fa";
                        return ListTile(
                          title: historyText(line.original, fa),
                          subtitle: historyText(line.translation, !fa),
                          trailing: IconButton(
                            tooltip: l.conversationReplay,
                            icon: const Icon(Icons.volume_up),
                            onPressed: () {
                              Navigator.pop(ctx);
                              unawaited(
                                replay(line.translation, fa ? "en" : "fa"),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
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
              if (listening == from && partial.isNotEmpty)
                Text(
                  partial,
                  textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
                ),
              if (local &&
                  !(fa && persian) &&
                  whisper == null &&
                  support?.packs == true &&
                  packs.containsKey(from)) ...[
                Text(switch (packs[from]) {
                  "installed" => l.conversationInstalled,
                  "pending" => l.conversationPending,
                  "available" => l.conversationAvailable,
                  _ => l.conversationUnknown,
                }),
                if (packs[from] == "available")
                  TextButton.icon(
                    onPressed: busy ? null : () => checkSupport(download: from),
                    icon: const Icon(Icons.download),
                    label: Text(l.conversationGet),
                  ),
              ],
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: busy || !canStart(from)
                        ? null
                        : () => start(from),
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
                  if (output != null) ...[
                    IconButton(
                      onPressed: busy
                          ? null
                          : () => backTranslate(from, output),
                      tooltip: l.conversationBack,
                      icon: const Icon(Icons.swap_horiz),
                    ),
                    IconButton(
                      onPressed: busy
                          ? null
                          : () =>
                                Clipboard.setData(ClipboardData(text: output)),
                      tooltip: l.copy,
                      icon: const Icon(Icons.copy),
                    ),
                  ],
                  if (output != null && connected)
                    IconButton(
                      tooltip: l.conversationSend,
                      icon: const Icon(Icons.send),
                      onPressed: busy
                          ? null
                          : () => peer.currentState?.send(
                              output,
                              fa ? "en" : "fa",
                            ),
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
                        onLongPress: busy || lookupToken(token).isEmpty
                            ? null
                            : () => review(lookupToken(token)),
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
                  l.conversationReview,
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
          if (!history.isEmpty)
            IconButton(
              tooltip: l.conversationSession,
              onPressed: busy ? null : showHistory,
              icon: const Icon(Icons.history),
            ),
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
            if (local && support?.legacy == true)
              Text(l.conversationLegacy)
            else if (local && support != null && !allowMic && !persian)
              Text(l.conversationUnavailable),
            PeerPanel(
              key: peer,
              sdk: support?.sdk ?? 0,
              busy: busy,
              onReplay: replay,
              onConnected: (v) => setState(() => connected = v),
            ),
            if ((support?.sdk ?? 0) >= 31 && modelRoot != null) models(l),
            side("en"),
            SwitchListTile(
              title: Text(l.conversationCloud),
              subtitle: Text(
                local ? l.conversationLocal : l.conversationPrivacy,
              ),
              value: !local,
              onChanged: busy
                  ? null
                  : (value) {
                      setState(() {
                        local = !value;
                        translations.clear();
                        automatic = false;
                      });
                      if (local) unawaited(checkSupport(warn: true));
                    },
            ),
            SwitchListTile(
              title: Text(l.conversationAuto),
              value: automatic && allowMic,
              onChanged: busy || !allowMic
                  ? null
                  : (v) => setState(() => automatic = v),
            ),
            SwitchListTile(
              title: Text(l.conversationSlow),
              value: slow,
              onChanged: busy ? null : (v) => setState(() => slow = v),
            ),
            side("fa"),
            if (local) ...[
              TextButton(
                onPressed: busy ? null : () => checkSupport(),
                child: Text(l.conversationRefresh),
              ),
              if (whisper == null &&
                  support?.localMic == true &&
                  support?.packs == false)
                Text(l.conversationUnknown),
              TextButton(
                onPressed: busy ? null : testLocal,
                child: Text(l.conversationCheck),
              ),
            ],
            if (local)
              IgnorePointer(ignoring: busy, child: const OfflineSetup()),
          ],
        ),
      ),
    );
  }
}
