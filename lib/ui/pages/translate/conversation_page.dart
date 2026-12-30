import "package:ciyue/services/speech_policy.dart";
import "package:ciyue/services/offline_media.dart";
import "package:ciyue/services/image_ocr.dart";
import "package:ciyue/ui/pages/image_ocr/image_ocr_picker.dart";
import "package:ciyue/services/tiny_asr.dart";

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
import "package:ciyue/services/lecture_queue.dart";
import "package:ciyue/services/lecture_access.dart";
import "package:ciyue/services/lecture_model.dart";
import "package:ciyue/services/lecture_subtitles.dart";
import "package:ciyue/core/app_globals.dart"
    show mainDatabase, dictionaryListDao, prefs;
import "package:ciyue/database/app/daos.dart" show PersonalDictionaryDao;
import "package:ciyue/models/dictionary_lookup.dart" show DictionaryType;
import "package:ciyue/services/lookup_keys.dart" show normalizePersonalHeadword;
import "package:ciyue/services/conversation_translation.dart";
import "package:ciyue/repositories/settings.dart" show settings;
import "package:ciyue/services/ai.dart" show AI, isAiProviderConfigured;
import "package:ciyue/ui/core/custom_context_menu.dart" show LookupMenuItem;
import "package:ciyue/services/bergamot/pack_panel.dart";
import "package:ciyue/services/offline_translator.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:go_router/go_router.dart";
import "package:permission_handler/permission_handler.dart";

extension on SpeechModel {
  String displayLabel(AppLocalizations l) => switch (this) {
    SpeechModel.shenava => l.conversationModelShenava,
    SpeechModel.shenavaFull => l.conversationModelShenavaFull,
    SpeechModel.tiny => l.conversationModelTiny,
    SpeechModel.small => l.conversationModelSmall,
  };
}

class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key});
  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage>
    with WidgetsBindingObserver {
  static const channel = MethodChannel("ciyue/conversation");
  final fields = {
    for (final code in ConversationPair.targets.keys)
      code: TextEditingController(),
  };
  final translations = <String, String>{};
  bool externalTranslator = prefs.getBool("conversationExternal") ?? true;

  Future<String> translateLocal(String text, String from, String to) async {
    if (externalTranslator) return offlineText(text, from, to);
    final values = await offlineSource.batch([text], from, to);
    return values.single;
  }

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
  SpeechModel persianModel = SpeechModel.shenava;
  bool tiny = false, hasTiny = false;
  String giviaState = "unsupported";
  bool giviaFiles = false, giviaMic = false;
  static const optionalPacks = {
    "baseFa": (
      "Whisper Base",
      "Q8_0",
      82,
      "https://huggingface.co/armantee/whisper-base-persian-ggml",
    ),
    "nemoFa": (
      "Nemotron",
      "INT8",
      667,
      "https://huggingface.co/mentisialog/sherpa-onnx-nemotron-asr-streaming-farsi-1120ms-int8",
    ),
  };
  Map<String, String> packStates = {};
  String? selectedPack;
  String? nemoDir;
  LectureDecoder? nemoWorker;
  bool get manualPersian =>
      local && !automatic && (giviaMic || selectedPack != null);
  bool get optionalFiles => giviaFiles || selectedPack != null;
  SpeechSession? _speech;

  static Future<Uint8List?> loadPersianWords() async {
    try {
      final bytes = await rootBundle.load("assets/third_party/hazm/words.gz");
      return Uint8List.sublistView(bytes);
    } catch (_) {
      // A missing optional lexicon must not disable offline recognition.
      return null;
    }
  }

  void _releaseSpeech() {
    unawaited(_speech?.close());
    _speech = null;
  }

  final history = ConversationHistory();
  bool canStart(String language) =>
      allowMic ||
      (language == ConversationPair.persian && (persian || manualPersian));
  SpeechProfile profile = SpeechProfile.manual;
  SpeechBudget budget = const SpeechBudget(1, 0);

  Future<SpeechBudget> readBudget() async {
    try {
      final free = await channel.invokeMethod<int>("speechBudget");
      return SpeechBudget(Platform.numberOfProcessors, free ?? 0);
    } catch (_) {
      return const SpeechBudget(1, 0);
    }
  }

  void applyProfile(SpeechProfile value) {
    profile = value;
    if (modelRoot == null) return;
    _releaseSpeech();
    final selected = budget.resolve(value);
    final defaults = installedSpeechDefaults(
      modelRoot!,
      whisperChoice: prefs.getString("conversationWhisper"),
      useShenava: prefs.getBool("conversationShenava"),
    );
    bool ready(SpeechModel m) => hasSpeechModel(modelDir(m), m);
    final manual = selected == SpeechProfile.manual;
    final preferLarge = selected == SpeechProfile.accurate;
    final preferSmall =
        preferLarge || (selected == SpeechProfile.balanced && budget.roomy);
    whisper = manual
        ? defaults.whisper
        : (preferSmall
                  ? [SpeechModel.small, SpeechModel.tiny]
                  : [SpeechModel.tiny, SpeechModel.small])
              .where(ready)
              .firstOrNull;
    tiny =
        hasTiny &&
        (manual
            ? prefs.getBool("conversationTiny") ?? false
            : selected == SpeechProfile.fast || whisper == null);
    if (tiny) continuous = false;
    persian = manual
        ? defaults.persian
        : ready(SpeechModel.shenava) || ready(SpeechModel.shenavaFull);
    persianModel = installedPersianModel(
      modelRoot!,
      preferFull: manual
          ? prefs.getBool("conversationShenavaFull") ?? false
          : preferLarge,
    );
    if (!allowMic) automatic = false;
  }

  void changeProfile(SpeechProfile value) {
    applyProfile(value);
    unawaited(prefs.setString("speechProfile", value.name));
  }

  // A direct switch edits the visible selection. Choosing Manual from the
  // profile menu instead restores the user's saved manual configuration.
  void editProfile() {
    if (profile == SpeechProfile.manual) return;
    profile = SpeechProfile.manual;
    unawaited(prefs.setString("speechProfile", profile.name));
    unawaited(prefs.setBool("conversationTiny", tiny));
    unawaited(
      prefs.setString("conversationWhisper", whisper?.name ?? "system"),
    );
    unawaited(prefs.setBool("conversationShenava", persian));
    unawaited(
      prefs.setBool(
        "conversationShenavaFull",
        persianModel == SpeechModel.shenavaFull,
      ),
    );
  }

  void select(SpeechModel size, bool enabled) {
    editProfile();
    if (size.isPersian) {
      if (!enabled || size != persianModel) _releaseSpeech();
      persianModel = size;
      unawaited(
        prefs.setBool(
          "conversationShenavaFull",
          size == SpeechModel.shenavaFull,
        ),
      );
      persian = enabled;
      unawaited(prefs.setBool("conversationShenava", enabled));
    } else {
      whisper = enabled ? size : null;
      unawaited(
        prefs.setString("conversationWhisper", whisper?.name ?? "system"),
      );
    }
    if (!allowMic) automatic = false;
  }

  HttpClient? download;
  bool get allowMic =>
      tiny || whisper != null || (support?.canListen(local: local) ?? false);
  String modelDir(SpeechModel size) => "$modelRoot/${size.model}";

  Future<void> loadModels() async {
    try {
      final path = (await getApplicationSupportDirectory()).path;
      if (!mounted) return;
      final available = await tinyAvailable();
      String? givia, directory;
      Map<String, String>? states;
      if (Platform.isAndroid) {
        try {
          givia = await channel.invokeMethod<String>("giviaState");
          directory = await channel.invokeMethod<String>("faPath");
          states = await channel.invokeMapMethod<String, String>("faStates");
        } on PlatformException {
          // Other engines remain available if the native backend is missing.
        } on MissingPluginException {
          // Older Android hosts do not implement this optional engine.
        }
      }
      if (!mounted) return;
      final resources = await readBudget();
      if (!mounted) return;
      setState(() {
        modelRoot = path;
        nemoDir = directory;
        packStates = states ?? {};
        final saved = prefs.getString("persianEngine");
        if (saved != null && !optionalPacks.containsKey(saved)) {
          unawaited(prefs.remove("persianEngine"));
        }
        selectedPack = packStates[saved] == "installed" ? saved : null;
        giviaState = givia ?? "unsupported";
        giviaFiles =
            givia == "installed" && (prefs.getBool("giviaFiles") ?? false);
        giviaMic = givia == "installed" && (prefs.getBool("giviaMic") ?? false);
        hasTiny = available;
        budget = resources;
        applyProfile(
          SpeechProfile.values
                  .where((v) => v.name == prefs.getString("speechProfile"))
                  .firstOrNull ??
              SpeechProfile.manual,
        );
      });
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
    if (!installed && size.isPersian) {
      final l = AppLocalizations.of(context)!;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(size.displayLabel(l)),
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
    final id = nextGeneration();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    download = client;
    setState(() => checking = true);
    try {
      if (installed) {
        if ((persian && size == persianModel) || whisper == size) {
          select(size, false);
        }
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

  Future<void> manageGivia(String action) async {
    if (busy) return;
    final id = nextGeneration();
    setState(() => checking = true);
    try {
      if (action == "giviaImport") {
        final picked = await pickForImport(
          () => channel.invokeMethod<bool>("pickImport", {"model": true}),
        );
        if (!mounted || generation != id || picked != true) return;
      }
      final state = await channel.invokeMethod<String>(action);
      if (!mounted || generation != id) return;
      setState(() {
        giviaState = state ?? "unsupported";
        giviaFiles = state == "installed" && selectedPack == null;
        giviaMic = false;
      });
      await prefs.setBool("giviaFiles", giviaFiles);
      await prefs.setBool("giviaMic", false);
    } catch (_) {
      if (mounted && generation == id) {
        report(AppLocalizations.of(context)!.conversationInstallError);
      }
    } finally {
      if (mounted && generation == id) setState(() => checking = false);
    }
  }

  void selectPack(String? value) {
    setState(() => selectedPack = value);
    unawaited(prefs.setString("persianEngine", value ?? ""));
  }

  Future<void> changePack(String key, bool installed) async {
    if (busy) return;
    final id = nextGeneration();
    setState(() => checking = true);
    try {
      final state = await channel.invokeMethod<String>("faPack", {
        "id": key,
        "action": installed ? "Delete" : "Download",
      });
      if (!mounted || generation != id) return;
      if (state == null) throw StateError("Missing model state");
      setState(() => packStates[key] = state);
      if (selectedPack == key && state != "installed") selectPack(null);
    } catch (_) {
      if (mounted && generation == id) {
        report(AppLocalizations.of(context)!.conversationInstallError);
      }
    } finally {
      if (mounted && generation == id) setState(() => checking = false);
    }
  }

  Future<String> optionalDecode(Uint8List pcm) async {
    final key = selectedPack;
    if (key == "nemoFa") {
      final worker = nemoWorker ??= LectureDecoder(
        nemoDir!,
        "fa",
        true,
        nemotron: true,
      );
      return worker.decode(mediaSamples(pcm));
    }
    if (key == null) {
      return (await channel.invokeMethod<String>("giviaDecode", pcm))!;
    }
    return (await channel.invokeMethod<String>("faPack", {
      "id": key,
      "action": "Decode",
      "pcm": pcm,
    }))!;
  }

  void closeNemo() {
    nemoWorker?.close();
    nemoWorker = null;
  }

  Widget models(AppLocalizations l) => ExpansionTile(
    title: Text(l.conversationModels),
    subtitle: tiny
        ? Text(l.tinyAsrName)
        : !persian && whisper == null
        ? null
        : Text(
            [
              if (persian) persianModel.displayLabel(l),
              if (whisper != null) whisper!.displayLabel(l),
            ].join(" · "),
          ),
    children: [
      if (modelRoot != null)
        ListTile(
          title: Text(l.speechProfileLabel),
          subtitle: DropdownButton<SpeechProfile>(
            isExpanded: true,
            value: profile,
            items: [
              for (final item in SpeechProfile.values)
                DropdownMenuItem(
                  value: item,
                  child: Text(switch (item) {
                    SpeechProfile.manual => l.speechManualMode,
                    SpeechProfile.automatic => l.speechAutoMode,
                    SpeechProfile.fast => l.speechFastMode,
                    SpeechProfile.balanced => l.speechBalancedMode,
                    SpeechProfile.accurate => l.speechAccurateMode,
                  }),
                ),
            ],
            onChanged: busy
                ? null
                : (v) {
                    if (v != null) setState(() => changeProfile(v));
                  },
          ),
        ),
      for (final pack in optionalPacks.entries)
        if ((packStates[pack.key] ?? "unsupported") != "unsupported") ...[
          ListTile(
            title: Text(
              l.persianSpeechPackTitle(
                pack.value.$1,
                pack.value.$2,
                pack.value.$3,
              ),
            ),
            onTap: () => launchUrl(Uri.parse(pack.value.$4)),
            subtitle: Text(switch (pack.key) {
              "baseFa" => l.baseFaHint,
              "nemoFa" => l.nemoFaHint,
              _ => l.giviaHelp,
            }),
            trailing: IconButton(
              tooltip: packStates[pack.key] == "installed"
                  ? l.delete
                  : l.conversationGet,
              icon: Icon(
                packStates[pack.key] == "installed"
                    ? Icons.delete_outline
                    : Icons.download,
              ),
              onPressed: busy
                  ? null
                  : () => changePack(
                      pack.key,
                      packStates[pack.key] == "installed",
                    ),
            ),
          ),
          if (packStates[pack.key] == "installed")
            SwitchListTile(
              title: Text(l.optionalPersian),
              value: selectedPack == pack.key,
              onChanged: busy ? null : (v) => selectPack(v ? pack.key : null),
            ),
        ],
      if (giviaState != "unsupported") ...[
        ListTile(
          title: const Text("Givia Whisper v6 · Q5_K_M"),
          subtitle: Text(l.giviaHelp),
          trailing: giviaState == "installed"
              ? IconButton(
                  tooltip: l.delete,
                  onPressed: busy ? null : () => manageGivia("giviaDelete"),
                  icon: const Icon(Icons.delete_outline),
                )
              : null,
        ),
        TextButton(
          onPressed: () => launchUrl(
            Uri.https(
              "huggingface.co",
              "/givia/whisper-large-v3-turbo-persian-gguf",
            ),
          ),
          child: const Text("Givia · CC BY 4.0"),
        ),
        if (giviaState == "installed") ...[
          if (selectedPack == null) ...[
            SwitchListTile(
              title: Text(l.giviaFiles),
              value: giviaFiles,
              onChanged: busy
                  ? null
                  : (v) {
                      setState(() => giviaFiles = v);
                      unawaited(prefs.setBool("giviaFiles", v));
                    },
            ),
            SwitchListTile(
              title: Text(l.giviaMic),
              value: giviaMic,
              onChanged: busy
                  ? null
                  : (v) {
                      setState(() => giviaMic = v);
                      unawaited(prefs.setBool("giviaMic", v));
                    },
            ),
          ],
        ] else ...[
          TextButton.icon(
            onPressed: busy ? null : () => manageGivia("giviaDownload"),
            icon: const Icon(Icons.download),
            label: Text(l.giviaDownload),
          ),
          TextButton.icon(
            onPressed: busy ? null : () => manageGivia("giviaImport"),
            icon: const Icon(Icons.folder_open),
            label: Text(l.giviaImport),
          ),
        ],
      ],
      if (hasTiny)
        SwitchListTile(
          title: Text(l.tinyEnable),
          subtitle: Text(l.tinyHelp),
          value: tiny,
          onChanged: busy
              ? null
              : (v) => setState(() {
                  editProfile();
                  tiny = v;
                  if (v) continuous = false;
                  if (!allowMic) automatic = false;
                  unawaited(prefs.setBool("conversationTiny", v));
                }),
        ),
      if (hasTiny)
        ListTile(
          leading: const Icon(Icons.folder_zip),
          title: Text(l.tinyAsrPack(l.tinyAsrName, "en-fa.tzf.gz")),
          subtitle: Text(l.tinyImportPack),
          onTap: busy
              ? null
              : () async {
                  if (busy) return;
                  final initial = generation;
                  int? id;
                  try {
                    final picked = await pickForImport(
                      () => channel.invokeMethod<bool>("pickImport", {
                        "model": true,
                      }),
                    );
                    if (picked != true ||
                        !mounted ||
                        busy ||
                        generation != initial) {
                      return;
                    }
                    id = nextGeneration();
                    setState(() => checking = true);
                    final ok = await channel.invokeMethod<bool>("tinyInstall");
                    if (mounted && generation == id) {
                      report(
                        ok == true ? l.conversationSaved : l.conversationFailed,
                      );
                    }
                  } catch (_) {
                    if (mounted && generation == (id ?? initial)) {
                      report(l.conversationFailed);
                    }
                  } finally {
                    if (mounted && generation == id) {
                      setState(() => checking = false);
                    }
                  }
                },
        ),
      if (!tiny) ...[
        Text(l.conversationWhisperHelp),
        for (final size in SpeechModel.values)
          if (hasSpeechModel(modelDir(size), size))
            ListTile(
              title: Text(size.displayLabel(l)),
              subtitle: size.isPersian ? Text(l.conversationShenava) : null,
              leading: Switch(
                value: size.isPersian
                    ? persian && size == persianModel
                    : whisper == size,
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
              label: Text("${l.conversationInstall} · ${size.displayLabel(l)}"),
              onPressed: busy ? null : () => manage(size),
            ),
      ],
      if (tiny || whisper != null)
        SwitchListTile(
          title: Text(l.conversationDetect),
          value: detect,
          onChanged: busy ? null : (v) => setState(() => detect = v),
        ),
    ],
  );

  static const lectureChannel = MethodChannel("ciyue/lecture");
  LectureQueue? lecture;
  LectureDecoder? decoder;
  bool noAudio = false;
  String draftCaption = "";
  int draftEnd = 0;
  int? captureOrigin;
  bool onlineDrafts = false;
  String draftTranslation = "";
  bool floating = false, skipped = false, playback = false;
  var subtitles = LectureSubtitles();
  int? subtitleSession;

  Future<void> saveCaptions(String format) async {
    final l = AppLocalizations.of(context)!;
    try {
      const exporter = MethodChannel("ciyue/conversationExport");
      final saved = await exporter.invokeMethod<bool>(
        format,
        subtitles.render(vtt: format == "vtt"),
      );
      if (mounted && saved == true) report(l.conversationSaved);
    } catch (_) {
      if (mounted) report(l.conversationFailed);
    }
  }

  final captions = <ConversationLine>[];

  bool continuous = false;
  bool draining = false;

  Future<void> finishLecture() async {
    if (draining) return;
    if (lecture == null || checking) {
      stop();
      return;
    }
    final id = generation;
    setState(() => draining = true);
    try {
      await lectureChannel.invokeMethod<void>("drain", {"id": id});
      await Future<void>.delayed(const Duration(seconds: 5));
      if (mounted && generation == id && draining && !receivedDrain) stop();
    } catch (_) {
      if (mounted && generation == id) stop();
    }
  }

  bool receivedDrain = false;

  Future<void> manageStream(LectureModel model) async {
    final root = modelRoot;
    if (busy || root == null) return;
    final id = nextGeneration();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    download = client;
    setState(() => checking = true);
    try {
      if (model.installed(root)) {
        await Directory("$root/${model.folder}").delete(recursive: true);
      } else {
        await model.install(root, client, () => !mounted || generation != id);
      }
    } catch (_) {
      if (mounted && generation == id) {
        report(AppLocalizations.of(context)!.conversationInstallError);
      }
    } finally {
      client.close(force: true);
      if (download == client) download = null;
      if (mounted && generation == id) setState(() => checking = false);
    }
  }

  Future<void> beginLecture(String from, {bool? retryPlayback}) async {
    final existing = lecture;
    if (retryPlayback == null
        ? busy
        : existing == null || !playback || draining) {
      return;
    }
    final targetPlayback = retryPlayback ?? playback;
    final previous = generation;
    final strings = AppLocalizations.of(context)!;
    final accepted = await confirmLectureAccess(
      current: () =>
          mounted &&
          previous == generation &&
          lecture == existing &&
          (existing == null ? !busy : !draining) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          ModalRoute.of(context)?.isCurrent == true,
      prompt: () => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(
            targetPlayback ? strings.lecturePlayback : strings.lectureMicAccess,
          ),
          content: Text(
            [
              if (targetPlayback)
                strings.lecturePlaybackHelp
              else
                strings.lectureMicConsent,
              if (targetPlayback) strings.lecturePolicy,
              if (!local) strings.lectureOnlineConsent,
              if (existing != null) strings.lectureRestart,
            ].join("\n\n"),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                targetPlayback
                    ? strings.lectureRequest
                    : strings.lectureMicAllow,
              ),
            ),
          ],
        ),
      ),
    );
    if (!accepted || !mounted) return;
    final continueFrom = existing == null ? null : previous;
    if (existing != null) {
      final retained = captions.toList();
      stop();
      setState(() {
        playback = targetPlayback;
        captions.addAll(retained);
      });
    }
    final id = nextGeneration();
    final l = AppLocalizations.of(context)!;
    setState(() => checking = true);
    try {
      if (floating && !await Permission.systemAlertWindow.isGranted) {
        if (!mounted || id != generation) return;
        report(l.conversationOverlayGrant);
        await Permission.systemAlertWindow.request();
        return;
      }
      if (!mounted || id != generation) return;
      final permission = await Permission.microphone.request();
      if (!mounted || id != generation) return;
      if (!permission.isGranted) {
        if (permission.isPermanentlyDenied) {
          final settings = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(l.lectureMicAccess),
              content: Text(l.lectureSettingsHelp),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.settings),
                ),
              ],
            ),
          );
          if (settings == true && mounted && id == generation) {
            await openAppSettings();
          }
        } else {
          report(l.lectureSettingsHelp);
        }
        return;
      }
      if ((floating || playback) && (support?.sdk ?? 0) >= 33) {
        await Permission.notification.request();
        if (!mounted || id != generation) return;
      }
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        report(l.conversationLectureFailed);
        return;
      }
      final stream = continuous ? LectureModel.values.byName(from) : null;
      if (stream != null && !stream.installed(modelRoot!)) {
        throw StateError("Missing model");
      }
      setState(() {
        if (stream == null && !tiny) {
          final model = from == "fa" && persian ? persianModel : whisper!;
          decoder = LectureDecoder(modelDir(model), from, model.isPersian);
        }
        noAudio = false;
        draftCaption = "";
        draftEnd = 0;
        draining = false;
        receivedDrain = false;
        draftTranslation = "";
        if (continueFrom == null) {
          captureOrigin = null;
        } else if (subtitleSession == continueFrom) {
          subtitleSession = id;
        }
        lecture = LectureQueue(from);
        if (continueFrom == null) captions.clear();
        skipped = false;
      });
      await lectureChannel.invokeMethod<void>("start", {
        "id": id,
        "overlay": floating,
        "playback": playback,
        if (stream != null) "streamPath": "$modelRoot/${stream.folder}",
        "title": playback ? l.lecturePlayback : l.conversationLecture,
        "stop": l.conversationLectureStop,
      });
    } catch (_) {
      if (mounted && id == generation) {
        stop();
        report(l.conversationLectureFailed);
      }
    } finally {
      if (mounted && id == generation) setState(() => checking = false);
    }
  }

  Future<void> lectureEvent(MethodCall call) async {
    final queue = lecture;
    if (!mounted || queue == null) return;
    final id = generation;
    final l = AppLocalizations.of(context)!;
    if (call.method != "chunk") {
      if (call.arguments != id) return;
      if (call.method == "requestDrain") {
        await finishLecture();
        return;
      }
      if (call.method == "drained") {
        receivedDrain = true;
        await queue.drained;
        if (mounted && generation == id) stop();
        return;
      }
      if (call.method == "silent" || call.method == "audible") {
        setState(() => noAudio = call.method == "silent");
        if (floating) {
          await displayCaption(
            id,
            noAudio ? l.lectureSilent : l.conversationListening,
          );
        }
      } else if (call.method == "skipped") {
        setState(() => skipped = true);
        if (floating) await displayCaption(id, l.conversationLectureSkipped);
      } else if (call.method == "ended" || call.method == "failed") {
        stop();
        if (call.method == "failed") report(l.conversationLectureFailed);
      }
      return;
    }
    final args = call.arguments as Map;
    if (args["id"] != id) return;
    final worker = decoder;
    final useTiny = tiny;
    final origin = args["originMs"] as int;
    captureOrigin ??= origin;
    final offset = origin - captureOrigin!;
    final end = offset + (args["endMs"] as int);
    final interim = args["preview"] == true;
    final start = offset + (args["startMs"] as int);
    var cueStart = start, cueEnd = end;
    await queue.enqueue(
      recognize: () async {
        String text;
        if (useTiny) {
          final result = await tinyDecode(args["pcm"] as Uint8List, queue.from);
          text = result.text;
          if (result.endMs > result.startMs && start + result.endMs <= end) {
            cueStart = start + result.startMs;
            cueEnd = start + result.endMs;
          }
        } else {
          text =
              args["transcript"] as String? ??
              await worker!.decode(
                Int16List.view(
                  Uint8List.fromList(args["pcm"] as Uint8List).buffer,
                ),
              );
        }
        if (mounted && id == generation && end >= draftEnd) {
          setState(() {
            draftEnd = end;
            if (text != draftCaption || text.isEmpty) draftTranslation = "";
            draftCaption = text;
          });
        }
        return text;
      },
      interim: interim,
      displayPreview: local || onlineDrafts
          ? (text) {
              if (!mounted || generation != id || noAudio) return;
              setState(() => draftTranslation = text);
              if (floating) unawaited(displayCaption(id, "$text…"));
            }
          : null,
      translate: interim
          ? (text, from, to) =>
                translateTurn(text, from, to, offline: local, preview: true)
          : local
          ? session.offline
          : session.online,
      publish: (line) {
        setState(() {
          if (draftEnd <= end) {
            draftCaption = "";
            draftTranslation = "";
          }
          if (captions.length == 4) captions.removeAt(0);
          if (subtitleSession != id) {
            subtitles.clear();
            subtitleSession = id;
          }
          subtitles.add(cueStart, cueEnd, line.translation);
          captions.add(line);
          history.add(line);
          if (sentToAI) translation.remember(line);
        });
        if (floating && !noAudio) {
          unawaited(displayCaption(id, line.translation));
        }
      },
      failed: () {
        stop();
        report(l.conversationLectureFailed);
      },
    );
  }

  Future<void> displayCaption(int id, String value) async {
    try {
      await lectureChannel.invokeMethod<void>("display", {
        "id": id,
        "text": value,
      });
    } catch (_) {
      if (mounted && generation == id) stop();
    }
  }

  Widget lecturePanel(AppLocalizations l) {
    final queue = lecture;
    if (queue != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: finishLecture,
            icon: const Icon(Icons.stop),
            label: Text(l.conversationLectureStop),
          ),
          if (draining)
            const LinearProgressIndicator()
          else
            Text(noAudio ? l.lectureSilent : l.conversationListening),
          if (playback && !draining) ...[
            if (noAudio) Text(l.lecturePolicy),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(l.lectureRetry),
              onPressed: () => beginLecture(queue.from, retryPlayback: true),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.mic),
              label: Text(l.lectureUseMic),
              onPressed: () => beginLecture(queue.from, retryPlayback: false),
            ),
          ],
          if (draftCaption.isNotEmpty && !noAudio)
            Text(
              "$draftCaption…",
              textDirection: queue.from == "fa"
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            ),
          if (draftTranslation.isNotEmpty && !noAudio)
            Text(
              "$draftTranslation…",
              textDirection: queue.from == "fa"
                  ? TextDirection.ltr
                  : TextDirection.rtl,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          if (skipped) Text(l.conversationLectureSkipped),
          for (final line in captions.reversed)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Text(
                      line.original,
                      textDirection: queue.from == "fa"
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      line.translation,
                      textDirection: queue.from == "fa"
                          ? TextDirection.ltr
                          : TextDirection.rtl,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }
    return ExpansionTile(
      title: Text(l.conversationLecture),
      leading: const Icon(Icons.closed_caption_outlined),
      children: [
        if (!subtitles.isEmpty) ...[
          Text(l.lectureSave),
          Wrap(
            children: [
              for (final format in ["srt", "vtt"])
                TextButton.icon(
                  onPressed: busy ? null : () => saveCaptions(format),
                  icon: const Icon(Icons.save_alt),
                  label: Text(format.toUpperCase()),
                ),
            ],
          ),
        ],
        if (!local)
          SwitchListTile(
            title: Text(l.lectureDrafts),
            subtitle: Text(l.lectureDraftsHelp),
            value: onlineDrafts,
            onChanged: busy ? null : (v) => setState(() => onlineDrafts = v),
          ),
        SwitchListTile(
          title: Text(l.lecturePlayback),
          subtitle: Text(
            playback ? l.lecturePlaybackHelp : l.conversationLectureHelp,
          ),
          value: playback,
          onChanged: busy ? null : (v) => setState(() => playback = v),
        ),
        Text(
          local
              ? l.conversationLocal
              : provider == null
              ? l.lectureOnlinePrivacy
              : l.conversationAIHelp,
        ),
        if (!tiny && modelRoot != null)
          SwitchListTile(
            title: Text(l.lectureStream),
            subtitle: Text(l.lectureStreamHelp),
            value: continuous,
            onChanged: busy ? null : (v) => setState(() => continuous = v),
          ),
        if (continuous && modelRoot != null)
          for (final m in LectureModel.values)
            ListTile(
              title: Text(
                m == LectureModel.fa ? l.languageNameFa : l.languageNameEn,
              ),
              subtitle: Text(
                l.lectureModelInfo(
                  "Vosk",
                  m.version,
                  m == LectureModel.fa ? 53 : 40,
                  "Apache 2.0",
                ),
              ),
              trailing: m.installed(modelRoot!)
                  ? IconButton(
                      tooltip: l.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: busy ? null : () => manageStream(m),
                    )
                  : TextButton(
                      onPressed: busy ? null : () => manageStream(m),
                      child: Text(l.conversationInstall),
                    ),
            )
        else
          Text(l.conversationLectureModel),
        SwitchListTile(
          title: Text(l.conversationOverlay),
          subtitle: playback ? null : Text(l.conversationOverlayHelp),
          value: floating,
          onChanged: busy ? null : (v) => setState(() => floating = v),
        ),
        Wrap(
          spacing: 12,
          children: [
            for (final lang in ["fa", "en"])
              FilledButton.icon(
                onPressed:
                    busy ||
                        (continuous
                            ? modelRoot == null ||
                                  !LectureModel.values
                                      .byName(lang)
                                      .installed(modelRoot!)
                            : (!tiny &&
                                  whisper == null &&
                                  !(lang == "fa" && persian)))
                    ? null
                    : () => beginLecture(lang),
                icon: Icon(playback ? Icons.volume_up : Icons.mic),
                label: Text(lang == "fa" ? l.languageNameFa : l.languageNameEn),
              ),
          ],
        ),
      ],
    );
  }

  bool get active =>
      lecture != null || session.busy || playing || checking || pickingImport;

  // Native lecture events may still be in transit when this page is recreated.
  static int _lastGeneration = 0;
  int generation = ++_lastGeneration;
  MediaImportDecoders? _importDecoders;

  int nextGeneration() {
    _importDecoders?.close();
    _importDecoders = null;
    return generation = ++_lastGeneration;
  }

  bool pickingImport = false;
  bool get busy => active || looping;

  Future<T> pickForImport<T>(Future<T> Function() pick) async {
    setState(() => pickingImport = true);
    try {
      return await pick();
    } finally {
      if (mounted) setState(() => pickingImport = false);
    }
  }

  final translation = ConversationTranslation();
  final books = <String, ({int id, String name})>{};
  ConversationTone tone = ConversationTone.natural;
  String? _provider;
  String? get provider => _provider;
  set provider(String? value) {
    // Consent for partial transcripts is specific to the selected service.
    onlineDrafts = false;
    _provider = value;
  }

  bool sentToAI = false;

  Future<Map<String, String>> lookup(int id, List<String> candidates) async {
    final dao = PersonalDictionaryDao(mainDatabase);
    final keys = {
      for (final word in candidates) word: normalizePersonalHeadword(word),
    };
    final rows = await dao.resolveHeadwords(id, keys.values);
    final articles = await dao.articlesByIds(
      keys.values
          .map((key) => rows[key]?.articleId)
          .whereType<int>()
          .toSet()
          .take(24),
    );
    final bodies = {
      for (final article in articles)
        if (article.dictionaryId == id) article.id: article.body,
    };
    final result = <String, String>{};
    for (final item in keys.entries) {
      final body = bodies[rows[item.value]?.articleId];
      if (body != null) result[item.key] = body;
    }
    return result;
  }

  Future<String> translateTurn(
    String text,
    String from,
    String to, {
    required bool offline,
    bool preview = false,
    bool reverse = false,
  }) {
    final id = generation;
    final book = books[from];
    final selected = offline ? null : provider;
    if (!preview) sentToAI = false;
    return translation.translate(
      text: text,
      from: from,
      to: to,
      reverse: reverse,
      current: () => mounted && generation == id,
      lookup: book == null ? null : (terms) => lookup(book.id, terms),
      tone: reverse ? ConversationTone.natural : tone,
      standard: offline
          ? translateLocal
          : (input, source, target) async =>
                (await const GoogleFreeSource().translate(
                  context,
                  text: input,
                  sourceLanguage: source,
                  targetLanguage: target,
                )).text,
      ai: selected == null
          ? null
          : (prompt) {
              if (settings.aiProvider != selected ||
                  !isAiProviderConfigured(selected)) {
                throw StateError("AI configuration changed");
              }
              final config = settings.getAiProviderConfig(selected);
              if (!preview) sentToAI = true;
              return AI(
                provider: selected,
                model: config["model"] ?? "",
                apikey: config["apiKey"] ?? "",
              ).request(prompt);
            },
    );
  }

  late final session = Conversation(
    offline: (text, from, to) => translateTurn(text, from, to, offline: true),
    online: (text, from, to) => translateTurn(text, from, to, offline: false),
  );

  Future<void> chooseBook(String language) async {
    final l = AppLocalizations.of(context)!;
    try {
      final dictionaries = (await dictionaryListDao.all())
          .where((d) => DictionaryType.isPersonal(d.type))
          .toList();
      if (!mounted || busy) return;
      final chosen = await showModalBottomSheet<int>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(l.conversationNoGlossary),
                onTap: () => Navigator.pop(ctx, -1),
              ),
              if (dictionaries.isEmpty)
                ListTile(title: Text(l.conversationNoBooks)),
              for (final d in dictionaries)
                ListTile(
                  title: Text(d.title ?? d.path),
                  onTap: () => Navigator.pop(ctx, d.id),
                ),
            ],
          ),
        ),
      );
      if (!mounted || chosen == null) return;
      setState(() {
        translation.clear();
        books.remove(language);
        if (chosen != -1) {
          final d = dictionaries.firstWhere((d) => d.id == chosen);
          books[language] = (id: d.id, name: d.title ?? d.path);
        }
      });
    } catch (_) {
      if (mounted) report(l.personalDictionaryLoadFailed);
    }
  }

  Widget preferences(AppLocalizations l) {
    final selected = settings.aiProvider;
    final ready = isAiProviderConfigured(selected);
    return Column(
      children: [
        ExpansionTile(
          title: Text(l.conversationGlossary),
          enabled: !busy,
          children: [
            Text(l.conversationGlossaryHelp),
            for (final lang in ConversationPair.targets.keys)
              ListTile(
                title: Text(
                  lang == ConversationPair.persian
                      ? "${l.languageNameFa} → ${l.languageNameEn}"
                      : "${l.languageNameEn} → ${l.languageNameFa}",
                  textDirection: TextDirection.ltr,
                ),
                subtitle: Text(books[lang]?.name ?? l.conversationNoGlossary),
                onTap: busy ? null : () => chooseBook(lang),
              ),
          ],
        ),
        if (!local) ...[
          SwitchListTile(
            title: Text("${l.conversationAI} · ${provider ?? selected}"),
            subtitle: Text(
              !ready
                  ? l.conversationAISetup
                  : provider == null
                  ? l.conversationAIHelp
                  : settings
                            .getAiProviderConfig(selected)["model"]
                            ?.toString() ??
                        "",
            ),
            value: provider != null,
            onChanged: busy || (!ready && provider == null)
                ? null
                : (enabled) => setState(() {
                    provider = enabled ? selected : null;
                    translation.setContext(false);
                    translations.clear();
                  }),
          ),
          if (provider != null) ...[
            SwitchListTile(
              title: Text(l.conversationContext),
              subtitle: Text(l.conversationContextHelp),
              value: translation.contextEnabled,
              onChanged: busy
                  ? null
                  : (v) => setState(() => translation.setContext(v)),
            ),
            ListTile(
              title: Text(l.conversationTone),
              trailing: DropdownButton<ConversationTone>(
                value: tone,
                onChanged: busy
                    ? null
                    : (v) {
                        if (v != null) setState(() => tone = v);
                      },
                items: [
                  for (final t in ConversationTone.values)
                    DropdownMenuItem(
                      value: t,
                      child: Text(switch (t) {
                        ConversationTone.natural => l.conversationNatural,
                        ConversationTone.formal => l.conversationFormal,
                        ConversationTone.casual => l.conversationCasual,
                      }),
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lectureChannel.setMethodCallHandler(lectureEvent);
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // An external picker pauses the activity while it owns the selection.
      if (!pickingImport &&
          busy &&
          !(lecture != null && (floating || playback))) {
        stop();
      }
      _releaseSpeech();
    }
    if (state == AppLifecycleState.resumed &&
        !busy &&
        local &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(checkSupport());
    }
  }

  void cancel() {
    closeNemo();
    nextGeneration();
    if (lecture != null) {
      lecture!.close();
      decoder?.close();
      decoder = null;
      draftCaption = "";
      lecture = null;
      captions.clear();
      unawaited(lectureChannel.invokeMethod<void>("stop"));
    }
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
    _releaseSpeech();
    WidgetsBinding.instance.removeObserver(this);
    lectureChannel.setMethodCallHandler(null);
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
            "language": ConversationPair.locale(lang),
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
    final id = nextGeneration();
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
    final id = nextGeneration();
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
      if (info.sdk >= 31 && modelRoot == null) {
        await loadModels();
        if (!mounted || id != generation) return;
      }
      if (info.packs && local && !tiny && whisper == null) {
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
        tiny ||
        whisper != null ||
        persian) {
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
    final id = nextGeneration();
    setState(() => checking = true);
    var error = l.conversationTestFail;
    try {
      for (final lang in fields.keys) {
        final target = ConversationPair.target(lang);
        error = l.conversationTestFail;
        final output = await translateLocal(
          lang == ConversationPair.persian ? "سلام" : "Hello",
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
    final id = nextGeneration();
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
    final id = mic ? generation : nextGeneration();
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
        final useOptional = manualPersian && from == ConversationPair.persian;
        final usePersian = persian && from == ConversationPair.persian;
        if (!useOptional && !tiny && model == null && !usePersian) {
          return audio("listen", from);
        }
        if (!useOptional && !tiny && usePersian && (!detect || model == null)) {
          unawaited(
            (_speech ??= SpeechSession(
              loadLexicon: loadPersianWords,
            )).preparePersian(modelDir(persianModel)),
          );
        }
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
        if (!hasSpeechSignal(data)) return "";
        setState(() => partial = l.conversationProcessing);
        if (useOptional) {
          _releaseSpeech();
          try {
            return await optionalDecode(data);
          } finally {
            if (generation == id) {
              closeNemo();
              await channel.invokeMethod<void>("giviaClose");
            }
          }
        }
        if (tiny) {
          final result = await tinyDecode(data, detect ? "auto" : from);
          if (detect && result.language.isNotEmpty) source = result.language;
          return result.text;
        }
        final pcm = Int16List.view(Uint8List.fromList(data).buffer);
        final result =
            await (_speech ??= SpeechSession(
              loadLexicon: loadPersianWords,
            )).decodeSpeech(
              modelDir(model ?? persianModel),
              pcm,
              detect && model != null ? "" : from,
              isCancelled: () => !mounted || id != generation,
              persianDir: persian ? modelDir(persianModel) : null,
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
        final line = (
          language: source,
          original: fields[source]!.text,
          translation: output,
        );
        history.add(line);
        if (sentToAI) translation.remember(line);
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
    final id = nextGeneration();
    final l = AppLocalizations.of(context)!;
    setState(() => checking = true);
    try {
      final back = await translateTurn(
        text,
        ConversationPair.target(from),
        from,
        offline: local,
        reverse: true,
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
              textDirection: from == ConversationPair.persian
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
                                    subtitles.clear();
                                    translation.clear();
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
                        final fa = line.language == ConversationPair.persian;
                        return ListTile(
                          title: historyText(line.original, fa),
                          subtitle: historyText(line.translation, !fa),
                          trailing: IconButton(
                            tooltip: l.conversationReplay,
                            icon: const Icon(Icons.volume_up),
                            onPressed: () {
                              Navigator.pop(ctx);
                              unawaited(
                                replay(
                                  line.translation,
                                  ConversationPair.target(line.language),
                                ),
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

  Future<void> importOffline(String from, {required bool image}) async {
    if (busy || !local) return;
    final l = AppLocalizations.of(context)!;
    final initial = generation;
    final decoders = MediaImportDecoders();
    LectureDecoder? worker, parallelWorker;
    final useOptional = !image && from == "fa" && optionalFiles;
    int? id;
    try {
      final path = image
          ? await pickForImport(() => pickImageForOcr(context))
          : null;
      if (image && path == null) return;
      if (!image &&
          await pickForImport(() => channel.invokeMethod<bool>("pickImport")) !=
              true) {
        return;
      }
      if (!mounted || initial != generation || busy || !local) return;
      id = nextGeneration();
      setState(() => checking = true);
      final target = ConversationPair.target(from);
      final original = <String>[];
      final translated = <String>[];
      final cues = LectureSubtitles();
      var failed = false;
      final pending = <MediaLine>[];
      final external = externalTranslator;
      bool activeImport() => mounted && generation == id;
      Future<void> flush() async {
        await translateMediaGroup(
          pending,
          (texts) async {
            final inputs = image
                ? [bookTranslationInput(texts.single, from)]
                : texts;
            if (external) {
              return [await offlineText(inputs.single, from, target)];
            }
            return offlineSource.batch(inputs, from, target);
          },
          activeImport,
          (line, output) {
            final text = line.text;
            original.add(text);
            failed |= output.isEmpty;
            if (output.isNotEmpty) translated.add(output);
            if (!image) {
              cues.add(
                line.start,
                line.end,
                output.isEmpty ? text : "$text — $output",
              );
            }
          },
        );
        pending.clear();
      }

      Future<void> accept(String raw, int start, int end) async {
        final text = raw.trim();
        if (text.isEmpty || !activeImport()) return;
        pending.add((text: text, start: start, end: end));
        if (image || external || pending.length == 4) await flush();
      }

      if (image) {
        final result = await ImageOcr.recognize(path!);
        try {
          await accept(result.text, 0, 0);
        } finally {
          final preview = File(result.previewPath);
          if (await preview.exists()) await preview.delete();
        }
      } else {
        final pcm = await channel.invokeMethod<Uint8List>("mediaPcm");
        if (!mounted || generation != id || pcm == null) return;
        if (useOptional) {
          _releaseSpeech();
        } else if (!tiny) {
          final model = from == "fa" && persian ? persianModel : whisper!;
          _importDecoders = decoders;
          worker = LectureDecoder(modelDir(model), from, model.isPersian);
          decoders.register(worker.close);
        }
        final primary = worker;
        if (primary != null && profile != SpeechProfile.manual) {
          final resources = await readBudget();
          if (!activeImport()) return;
          final large = primary.persian
              ? persianModel == SpeechModel.shenavaFull
              : whisper == SpeechModel.small;
          if (resources.parallel(profile, large: large)) {
            parallelWorker = LectureDecoder(primary.dir, from, primary.persian);
            decoders.register(parallelWorker.close);
          }
        }
        final secondary = parallelWorker;
        await decodeInOrder<({int start, int end, Uint8List data})>(
          speechWindows(
            pcm,
            shenava: primary?.persian ?? false,
          ).where((w) => hasSpeechSignal(w.data)),
          (w) async {
            if (useOptional) return optionalDecode(w.data);
            if (primary == null) return (await tinyDecode(w.data, from)).text;
            return primary.decode(mediaSamples(w.data));
          },
          secondary == null
              ? null
              : (w) => secondary.decode(mediaSamples(w.data)),
          activeImport,
          (w, text) => accept(text, w.start, w.end),
        );
        if (pending.isNotEmpty) await flush();
      }
      if (!mounted || generation != id) return;
      if (original.isEmpty) {
        report(l.conversationFailed);
        return;
      }
      setState(() {
        fields[from]!.text = original.join("\n");
        translations.remove(from);
        if (!failed) translations[from] = translated.join("\n");
        if (!image) {
          subtitles = cues;
          subtitleSession = id;
        }
      });
      if (failed) report(l.importTranscriptOnly);
    } catch (_) {
      if (mounted && generation == (id ?? initial)) {
        report(l.conversationFailed);
      }
    } finally {
      if (identical(_importDecoders, decoders)) _importDecoders = null;
      decoders.close();
      if (useOptional && id != null && id == generation) {
        closeNemo();
        await channel.invokeMethod<void>("giviaClose");
      }
      if (mounted && generation == id) setState(() => checking = false);
    }
  }

  Widget side(String from) {
    final l = AppLocalizations.of(context)!;
    final fa = from == ConversationPair.persian;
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
              if (Platform.isAndroid && local)
                Wrap(
                  children: [
                    IconButton(
                      tooltip: l.importImageText,
                      onPressed: busy
                          ? null
                          : () => importOffline(from, image: true),
                      icon: const Icon(Icons.image_search),
                    ),
                    IconButton(
                      tooltip: l.importSpeechFile,
                      onPressed:
                          busy ||
                              !(tiny ||
                                  whisper != null ||
                                  (fa && (persian || optionalFiles)))
                          ? null
                          : () => importOffline(from, image: false),
                      icon: const Icon(Icons.video_file_outlined),
                    ),
                    IconButton(
                      tooltip: l.conversationReplay,
                      onPressed: busy
                          ? null
                          : () {
                              if (field.text.isNotEmpty) {
                                unawaited(replay(field.text, from));
                              }
                            },
                      icon: const Icon(Icons.record_voice_over),
                    ),
                    IconButton(
                      tooltip: l.importLookup,
                      onPressed: busy
                          ? null
                          : () {
                              final words = field.text
                                  .split(RegExp(r"\s+"))
                                  .map(lookupToken)
                                  .where((s) => s.isNotEmpty)
                                  .toList();
                              if (words.isEmpty) return;
                              unawaited(
                                showModalBottomSheet<void>(
                                  context: context,
                                  builder: (sheet) => ListView.builder(
                                    itemCount: words.length,
                                    itemBuilder: (_, i) => ListTile(
                                      title: Text(words[i]),
                                      onTap: () {
                                        Navigator.pop(sheet);
                                        unawaited(
                                          context.push<void>(
                                            "/word/${Uri.encodeComponent(words[i])}",
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.menu_book),
                    ),
                  ],
                ),
              if (listening == from && partial.isNotEmpty)
                Text(
                  partial,
                  textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
                ),
              if (local &&
                  !tiny &&
                  !(fa && (persian || manualPersian)) &&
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
                              ConversationPair.target(from),
                            ),
                    ),
                  if (output != null)
                    IconButton(
                      tooltip: l.conversationReplay,
                      onPressed: busy
                          ? null
                          : () => replay(output, ConversationPair.target(from)),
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
              onPressed: lecture == null ? stop : finishLecture,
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
      body: conversationBody(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (local && support?.legacy == true)
              Text(l.conversationLegacy)
            else if (local &&
                support != null &&
                !allowMic &&
                !persian &&
                !manualPersian)
              Text(l.conversationUnavailable),
            PeerPanel(
              key: peer,
              sdk: support?.sdk ?? 0,
              busy: busy,
              onReplay: replay,
              onConnected: (v) => setState(() => connected = v),
            ),
            if ((support?.sdk ?? 0) >= 31 && modelRoot != null) models(l),
            if ((support?.sdk ?? 0) >= 31 && lecture == null) lecturePanel(l),
            side(ConversationPair.english),
            SwitchListTile(
              title: Text(
                provider == null ? l.conversationCloud : l.conversationOnline,
              ),
              subtitle: Text(
                local
                    ? l.conversationLocal
                    : provider == null
                    ? l.conversationPrivacy
                    : l.conversationAIHelp,
              ),
              value: !local,
              onChanged: busy
                  ? null
                  : (value) {
                      setState(() {
                        local = !value;
                        provider = null;
                        translation.setContext(false);
                        translations.clear();
                        automatic = false;
                      });
                      if (local) unawaited(checkSupport(warn: true));
                    },
            ),
            preferences(l),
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
            side(ConversationPair.persian),
            if (local) ...[
              TextButton(
                onPressed: busy ? null : () => checkSupport(),
                child: Text(l.conversationRefresh),
              ),
              if (!tiny &&
                  whisper == null &&
                  support?.localMic == true &&
                  support?.packs == false)
                Text(l.conversationUnknown),
              TextButton(
                onPressed: busy ? null : testLocal,
                child: Text(l.conversationCheck),
              ),
            ],
            if (local)
              IgnorePointer(
                ignoring: busy,
                child: PackPanel(
                  external: externalTranslator,
                  onChanged: (value) {
                    setState(() => externalTranslator = value);
                    unawaited(prefs.setBool("conversationExternal", value));
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget conversationBody({required Widget child}) {
    final l = AppLocalizations.of(context)!;
    return SafeArea(
      child: IndexedStack(
        index: lecture == null ? 0 : 1,
        children: [child, if (lecture != null) lecturePanel(l)],
      ),
    );
  }
}
