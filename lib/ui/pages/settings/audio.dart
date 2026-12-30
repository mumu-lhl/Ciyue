import "dart:async";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/models/audio.dart";
import "package:ciyue/services/audio.dart";
import "package:ciyue/services/android_speech.dart";
import "package:flutter/services.dart" show MethodChannel, PlatformException;
import "package:ciyue/services/linux_tts.dart";
import "package:ciyue/services/linux_tts_driver.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/services/tts.dart";
import "package:ciyue/services/windows_pronunciation.dart";
import "package:ciyue/ui/core/speech.dart";
import "package:ciyue/ui/core/app_dropdown.dart";
import "package:ciyue/ui/core/language_names.dart";
import "package:ciyue/ui/core/title_text.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/services/platform.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/utils.dart";
import "package:ciyue/core/providers.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:simple_secure_storage/simple_secure_storage.dart";
import "package:url_launcher/url_launcher.dart";

class AudioSettingsPage extends ConsumerWidget {
  const AudioSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Rebuild when settings change so the texts that depend on the
    // pronunciation mode (pack description, TTS card note) stay current.
    ref.watch(settingsProvider);
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.of(context)!.audioSettings),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                // See the Hunspell page: keep the last row clear of the navigation bar.
                bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              children: [
                const SizedBox(height: 8),
                const PronunciationModeSelector(),
                const SizedBox(height: 24),
                const AudioList(),
                const SizedBox(height: 24),
                const OnlinePronunciationSettings(),
                const SizedBox(height: 24),
                if (Platform.isAndroid) const TTSEngines(),
                const TTSLanguages(),
                if (Platform.isLinux) const LinuxTtsSettings(),
                const TTSSpeechControls(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PronunciationModeSelector extends ConsumerWidget {
  const PronunciationModeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the settings so the dropdown field follows the selected mode
    // immediately. This widget is const, and Flutter skips rebuilding a
    // child whose widget instance did not change, so the parent rebuild
    // alone never refreshes it.
    ref.watch(settingsProvider);
    final localizations = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitleText(localizations.pronunciation),
        const SizedBox(height: 12),
        AppDropdown<PronunciationMode>(
          value: settings.pronunciationMode,
          label: localizations.pronunciation,
          items: [
            DropdownMenuItem(
              value: PronunciationMode.packFirst,
              child: Text(localizations.pronunciationPackFirst),
            ),
            DropdownMenuItem(
              value: PronunciationMode.packOnly,
              child: Text(localizations.pronunciationPackOnly),
            ),
            DropdownMenuItem(
              value: PronunciationMode.ttsOnly,
              child: Text(localizations.pronunciationTtsOnly),
            ),
          ],
          onChanged: (mode) {
            if (mode != null) {
              unawaited(settings.setPronunciationMode(mode));
            }
          },
        ),
      ],
    );
  }
}

class AudioList extends ConsumerWidget {
  const AudioList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localizations = AppLocalizations.of(context)!;
    // Watch the settings so the pack description follows the
    // pronunciation mode. This widget is const, and Flutter skips
    // rebuilding a child whose widget instance did not change, so the
    // parent rebuild alone never refreshes it.
    ref.watch(settingsProvider);
    ref.watch(audioModelProvider.select((model) => model.mddAudioListState));
    final mddAudioList = ref.read(audioModelProvider).mddAudioList;
    final packsOff = settings.pronunciationMode == PronunciationMode.ttsOnly;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitleText(localizations.pronunciationPacks),
        const SizedBox(height: 8),
        Text(
          packsOff
              ? localizations.pronunciationPacksDescriptionPacksOff
              : localizations.pronunciationPacksDescription,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FilledButton.tonalIcon(
              icon: const Icon(Icons.add),
              label: Text(localizations.addPronunciationPack),
              onPressed: () async {
                if (Platform.isAndroid) {
                  if (isFullFlavor()) {
                    final isGranted = await requestManageExternalStorage(
                      context,
                    );
                    if (isGranted) {
                      final path = await getDirectoryPath();
                      if (path != null) {
                        await prefs.setString("audioDirectory", path);

                        final paths = await findAudioPackFilesOnAndroid(path);
                        if (paths.isEmpty) {
                          if (context.mounted) {
                            await ToastService.show(
                              localizations.noMddAudioFound,
                              context,
                              type: ToastType.info,
                            );
                          }
                        } else if (context.mounted) {
                          await selectAudioMdd(context, paths);
                        }
                      }
                    }
                  } else {
                    await PlatformMethod.openAudioDirectory();
                  }
                } else {
                  await selectMddOnDesktop(context);
                }
              },
            ),
          ],
        ),
        if (mddAudioList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              localizations.noPronunciationPacks,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const AudioItems(),
      ],
    );
  }
}

class AudioItems extends ConsumerWidget {
  const AudioItems({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the settings so the TTS card note follows the pronunciation
    // mode. This widget is const, and Flutter skips rebuilding a child
    // whose widget instance did not change, so the parent rebuild alone
    // never refreshes it.
    ref.watch(settingsProvider);
    ref.watch(audioModelProvider.select((model) => model.mddAudioListState));
    final audioModel = ref.read(audioModelProvider);
    final mddAudioList = audioModel.mddAudioList;

    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: mddAudioList.length + 1,
      itemBuilder: (context, index) {
        final theme = Theme.of(context);
        if (index == mddAudioList.length) {
          return Card(
            key: const ValueKey("tts_option"),
            elevation: 0,
            color: theme.colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            child: ListTile(
              title: const Text("TTS"),
              subtitle: Text(_ttsCardNote(context)),
            ),
          );
        }
        final mddAudio = mddAudioList[index];
        final count = audioModel.mddAudioCounts[mddAudio.id];
        return Card(
          elevation: 0,
          color: theme.colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          key: ValueKey(mddAudio.id),
          child: ListTile(
            leading: ReorderableDragStartListener(
              index: index,
              child: IconButton(
                icon: const Icon(Icons.drag_handle_rounded),
                onPressed: () {},
              ),
            ),
            title: Text(mddAudio.title),
            subtitle: count == null
                ? null
                : Text(
                    AppLocalizations.of(context)!
                        .pronunciationPackEntryCount(count),
                  ),
            trailing: IconButton(
              icon: Icon(Icons.delete, color: theme.colorScheme.error),
              onPressed: () =>
                  _confirmRemove(context, ref, mddAudio.id, mddAudio.title),
            ),
          ),
        );
      },
      onReorderItem: (oldIndex, newIndex) {
        if (oldIndex >= mddAudioList.length ||
            newIndex >= mddAudioList.length) {
          return;
        }
        ref.read(audioModelProvider).reorderMddAudio(oldIndex, newIndex);
      },
    );
  }

  String _ttsCardNote(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return switch (settings.pronunciationMode) {
      PronunciationMode.packFirst => localizations.ttsFallbackNote,
      PronunciationMode.packOnly => localizations.ttsPacksOffNote,
      PronunciationMode.ttsOnly => localizations.ttsOnlyModeNote,
    };
  }

  Future<void> _confirmRemove(
    BuildContext context,
    WidgetRef ref,
    int id,
    String title,
  ) async {
    final localizations = AppLocalizations.of(context)!;
    // The file is deleted with the entry only when it is an app-owned
    // copy (Android common flavor imports); full-flavor packs point at
    // the user's own files, which are kept.
    final copyDeleted = Platform.isAndroid && !isFullFlavor();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(localizations.removePronunciationPackTitle(title)),
        content: Text(
          copyDeleted
              ? localizations.removePronunciationPackBodyCopyDeleted
              : localizations.removePronunciationPackBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(localizations.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(localizations.remove),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(audioModelProvider).removeMddAudio(id);
    }
  }
}

class OnlinePronunciationSettings extends ConsumerStatefulWidget {
  const OnlinePronunciationSettings({super.key});

  @override
  ConsumerState<OnlinePronunciationSettings> createState() =>
      _OnlinePronunciationSettingsState();
}

class _OnlinePronunciationSettingsState
    extends ConsumerState<OnlinePronunciationSettings> {
  static const _forvoApiKeyStorageKey = "forvoApiKey";
  static const _forvoApiKeyPlaceholder = "••••••••";
  static const _onlinePronunciationLanguages = <String>[
    "en",
    "de",
    "fr",
    "es",
    "it",
    "pt",
    "ru",
    "ja",
    "ko",
    "zh",
    "nl",
    "sv",
    "da",
    "no",
    "fi",
    "pl",
    "cs",
    "hu",
    "tr",
    "ar",
    "fa",
    "he",
    "hi",
    "th",
    "vi",
    "id",
    "uk",
    "el",
  ];

  final _forvoApiKeyController = TextEditingController();
  final _forvoApiKeyFocusNode = FocusNode();

  bool _hasStoredForvoApiKey = false;
  bool _forvoApiKeyDirty = false;
  bool _placeholderClearedOnFocus = false;

  /// Guards programmatic controller writes (placeholder load/restore)
  /// from the field's onChanged handler: setting controller text
  /// programmatically fires onChanged, and without this guard merely
  /// focusing and leaving the field would mark it edited and delete
  /// the stored key on blur.
  bool _suppressForvoApiKeyChanged = false;

  @override
  void initState() {
    super.initState();
    _forvoApiKeyFocusNode.addListener(_onForvoApiKeyFocusChanged);
    unawaited(_loadForvoApiKey());
  }

  @override
  void dispose() {
    _forvoApiKeyFocusNode.removeListener(_onForvoApiKeyFocusChanged);
    _forvoApiKeyFocusNode.dispose();
    _forvoApiKeyController.dispose();
    super.dispose();
  }

  Future<void> _loadForvoApiKey() async {
    final storedKey = await SimpleSecureStorage.read(_forvoApiKeyStorageKey);
    if (!mounted) return;
    if (storedKey != null && storedKey.isNotEmpty) {
      _hasStoredForvoApiKey = true;
      // Show obscured placeholder dots, never the stored key itself.
      // Suppressed: this programmatic write must not mark the field edited.
      _suppressForvoApiKeyChanged = true;
      _forvoApiKeyController.text = _forvoApiKeyPlaceholder;
      _suppressForvoApiKeyChanged = false;
    }
    setState(() {});
  }

  void _onForvoApiKeyFocusChanged() {
    if (!_forvoApiKeyFocusNode.hasFocus) {
      if (_placeholderClearedOnFocus) {
        // Focused but nothing was typed: restore the placeholder
        // instead of treating the cleared field as a key deletion.
        _placeholderClearedOnFocus = false;
        _suppressForvoApiKeyChanged = true;
        _forvoApiKeyController.text = _forvoApiKeyPlaceholder;
        _suppressForvoApiKeyChanged = false;
        return;
      }
      unawaited(_saveForvoApiKey());
      return;
    }
    if (_hasStoredForvoApiKey && !_forvoApiKeyDirty) {
      // Editing replaces the stored key, so start from an empty field
      // rather than letting the placeholder dots become part of the key.
      _placeholderClearedOnFocus = true;
      _suppressForvoApiKeyChanged = true;
      _forvoApiKeyController.clear();
      _suppressForvoApiKeyChanged = false;
    }
  }

  Future<void> _saveForvoApiKey() async {
    if (!_forvoApiKeyDirty) return;
    final value = _forvoApiKeyController.text.trim();
    if (value.isEmpty) {
      await SimpleSecureStorage.delete(_forvoApiKeyStorageKey);
    } else {
      await SimpleSecureStorage.write(_forvoApiKeyStorageKey, value);
    }
    if (!mounted) return;
    _hasStoredForvoApiKey = value.isNotEmpty;
    _forvoApiKeyDirty = false;
    _placeholderClearedOnFocus = false;
    if (value.isNotEmpty) {
      _suppressForvoApiKeyChanged = true;
      _forvoApiKeyController.text = _forvoApiKeyPlaceholder;
      _suppressForvoApiKeyChanged = false;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Watch the settings so the switches and language dropdowns follow
    // their toggles immediately. This widget is const, and Flutter skips
    // rebuilding a child whose widget instance did not change, so the
    // parent rebuild alone never refreshes it.
    ref.watch(settingsProvider);
    final localizations = AppLocalizations.of(context)!;
    final helperStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final packsFirst =
        settings.pronunciationMode == PronunciationMode.packFirst;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitleText(localizations.onlinePronunciation),
        const SizedBox(height: 8),
        Text(localizations.onlinePronunciationDescription, style: helperStyle),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(localizations.onlinePronunciationWiktionary),
          value: settings.wiktionaryPronunciationEnabled,
          onChanged: (value) {
            unawaited(settings.setWiktionaryPronunciationEnabled(value));
          },
        ),
        _languageDropdown(
          localizations: localizations,
          enabled: settings.wiktionaryPronunciationEnabled,
          value: settings.wiktionaryPronunciationLanguage,
          onChanged: (language) {
            unawaited(settings.setWiktionaryPronunciationLanguage(language));
          },
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(localizations.onlinePronunciationForvo),
          value: settings.forvoPronunciationEnabled,
          onChanged: (value) {
            unawaited(settings.setForvoPronunciationEnabled(value));
          },
        ),
        _languageDropdown(
          localizations: localizations,
          enabled: settings.forvoPronunciationEnabled,
          value: settings.forvoPronunciationLanguage,
          onChanged: (language) {
            unawaited(settings.setForvoPronunciationLanguage(language));
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _forvoApiKeyController,
          focusNode: _forvoApiKeyFocusNode,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: localizations.onlinePronunciationForvoApiKey,
            helperText: localizations.onlinePronunciationForvoApiKeyHint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onChanged: (_) {
            // Programmatic controller writes (placeholder load/restore)
            // must not mark the field edited: without this guard,
            // merely focusing and leaving the field would delete the
            // stored key.
            if (_suppressForvoApiKeyChanged) return;
            _placeholderClearedOnFocus = false;
            _forvoApiKeyDirty = true;
          },
          onSubmitted: (_) {
            unawaited(_saveForvoApiKey());
            _forvoApiKeyFocusNode.unfocus();
          },
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => launchUrl(Uri.parse("https://forvo.com")),
          child: Text(
            localizations.onlinePronunciationForvoAttribution,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
        if (!packsFirst) ...[
          const SizedBox(height: 8),
          Text(
            localizations.onlinePronunciationDisabledNote,
            style: helperStyle,
          ),
        ],
      ],
    );
  }

  Widget _languageDropdown({
    required AppLocalizations localizations,
    required bool enabled,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    final effectiveValue = _onlinePronunciationLanguages.contains(value)
        ? value
        : "";
    return AppDropdown<String>(
      value: effectiveValue,
      label: localizations.onlinePronunciationLanguage,
      items: [
        DropdownMenuItem(
          value: "",
          child: Text(localizations.onlinePronunciationFollowSystemLanguage),
        ),
        for (final code in _onlinePronunciationLanguages)
          DropdownMenuItem(
            value: code,
            child: Text(localizedLanguageName(code, localizations)),
          ),
      ],
      onChanged: enabled
          ? (language) {
              if (language != null) {
                onChanged(language);
              }
            }
          : null,
    );
  }
}

class TTSEngines extends ConsumerStatefulWidget {
  const TTSEngines({super.key});
  @override
  ConsumerState<TTSEngines> createState() => _EnginesState();
}

class _EnginesState extends ConsumerState<TTSEngines>
    with WidgetsBindingObserver {
  bool busy = false, failed = false;
  bool installing = false;
  bool refreshFailed = false;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !installing) {
      unawaited(refresh());
    }
  }

  bool apkSupported = false;
  bool autoChecked = false;
  bool get autoVoice => prefs.getBool("autoVoiceUpdate") ?? false;

  Future<void> installApk({bool online = false}) async {
    if (installing || busy) return;
    setState(() {
      installing = true;
      failed = false;
    });
    try {
      const channel = MethodChannel("ciyue/voiceInstall");
      final ok = await channel.invokeMethod<bool>(online ? "online" : "apk");
      if (!mounted) return;
      await refresh(
        loadLanguages: ok != true || settings.ttsEngine != companionPackage,
      );
      if (mounted && ok == true && settings.ttsEngine == companionPackage) {
        if (refreshFailed || !ttsEngines.contains(companionPackage)) {
          setState(() => failed = true);
          return;
        }
        // Android stops the bound TTS service during an APK upgrade.
        installing = false;
        await choose(companionPackage);
      }
      if (mounted && ok == false) setState(() => failed = true);
    } on PlatformException catch (error) {
      if (!mounted) return;
      if (error.code == "signature") {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.voiceSignature)),
        );
      } else {
        setState(() => failed = true);
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => installing = false);
    }
  }

  Future<void> refresh({bool loadLanguages = true}) async {
    final request = ++revision;
    try {
      final engines = engineNames(await flutterTts.getEngines as List);
      const channel = MethodChannel("ciyue/voiceInstall");
      final supported =
          Platform.isAndroid &&
          await channel.invokeMethod<bool>("supported") == true;
      if (!mounted || revision != request) return;
      final selected = settings.ttsEngine;
      if (!busy &&
          loadLanguages &&
          isCompanion(selected) &&
          engines.contains(selected)) {
        final languages = await flutterTts.getLanguages as List;
        if (!mounted || revision != request) return;
        if (busy || settings.ttsEngine != selected) return;
        ttsLanguages
          ..clear()
          ..addAll(languages.whereType<String>().toList()..sort());
        settings.refresh();
      }
      if (mounted && revision == request) {
        setState(() {
          apkSupported = supported;
          ttsEngines = engines;
          refreshFailed = false;
        });
        if (!autoChecked &&
            supported &&
            autoVoice &&
            settings.ttsEngine != stableCompanion &&
            engines.contains(companionPackage) &&
            !busy &&
            !installing) {
          autoChecked = true;
          unawaited(installApk(online: true));
        }
      }
    } catch (_) {
      if (mounted && revision == request) setState(() => refreshFailed = true);
    }
  }

  Future<void> choose(String? id) async {
    if (id == null || busy || installing || !ttsEngines.contains(id)) return;
    revision++;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await TtsHelper.stop();
      await flutterTts.setEngine(id);
      await settings.setTTSEngine(id);
      final languages = await flutterTts.getLanguages as List;
      ttsLanguages
        ..clear()
        ..addAll(languages.whereType<String>().toList()..sort());
      settings.refresh();
      final language = settings.ttsLanguage;
      if (language != null && ttsLanguages.contains(language)) {
        await flutterTts.setLanguage(language);
      }
      await flutterTts.setSpeechRate(playbackSpeechRate);
      await flutterTts.setPitch(settings.ttsPitch);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> installVoice(String model, String label) async {
    if (busy || installing) return;
    setState(() {
      installing = true;
      failed = false;
    });
    const channel = MethodChannel("ciyue/voiceInstall");
    try {
      final stable =
          settings.ttsEngine == stableCompanion ||
          !ttsEngines.contains(companionPackage);
      var status = await channel.invokeMethod<String>(
        stable ? "installStable" : "install",
        model,
      );
      if (!mounted) return;
      if (status == "unsupported") {
        final message = AppLocalizations.of(context)!.voiceUpdateRequired;
        final messenger = ScaffoldMessenger.of(context);
        messenger.showSnackBar(SnackBar(content: Text(message)));
        return;
      }
      const prefix = "conflict:";
      if (status != null && status.startsWith(prefix)) {
        final previous = status.substring(prefix.length);
        final l = AppLocalizations.of(context)!;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(label),
            content: Text(l.voiceConflict),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(l.replaceVoice),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
        status = await channel.invokeMethod<String>(
          stable ? "replaceStable" : "replace",
          {"model": model, "previous": previous},
        );
        if (!mounted) return;
      }
      if (status == "installed") {
        await refresh();
        if (mounted && settings.ttsEngine == null) {
          installing = false;
          await choose(stable ? stableCompanion : companionPackage);
        }
      } else if (status != "cancelled") {
        setState(() => failed = true);
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => installing = false);
    }
  }

  Future<void> manage(bool installed) async {
    try {
      const channel = MethodChannel("org.eu.mumulhl.ciyue");
      final ok = installed
          ? await channel.invokeMethod<bool>("openSherpaTts")
          : await launchUrl(
              Uri.parse(
                "https://f-droid.org/packages/org.woheller69.ttsengine/",
              ),
              mode: LaunchMode.externalApplication,
            );
      if (ok != true) throw StateError("Unavailable engine");
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(settingsProvider);
    final engines = engineNames(ttsEngines);
    final installed = engines.contains(sherpaPackage);
    final locked = busy || installing;
    final l = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitleText(l.ttsEngines),
        const SizedBox(height: 12),
        AppDropdown<String>(
          value: selectedEngine(engines, settings.ttsEngine),
          label: l.ttsEngines,
          items: [
            for (final id in engines)
              DropdownMenuItem(value: id, child: Text(engineLabel(id))),
          ],
          onChanged: locked ? null : choose,
        ),
        if (busy) const LinearProgressIndicator(),
        if (failed || refreshFailed) Text(l.ttsEngineError),
        if (apkSupported && settings.ttsEngine != stableCompanion) ...[
          TextButton.icon(
            key: const ValueKey("voice-online"),
            onPressed: locked ? null : () => installApk(online: true),
            icon: const Icon(Icons.cloud_download),
            label: Text(l.voiceOnline),
          ),
          SwitchListTile(
            title: Text(l.voiceAuto),
            value: autoVoice,
            onChanged: locked
                ? null
                : (value) async {
                    await prefs.setBool("autoVoiceUpdate", value);
                    if (!mounted) return;
                    setState(() => autoChecked = value);
                    if (value) await installApk(online: true);
                  },
          ),
          TextButton.icon(
            key: const ValueKey("voice-apk"),
            onPressed: locked ? null : installApk,
            icon: const Icon(Icons.install_mobile),
            label: Text(l.companionApk),
          ),
        ],
        if (engines.any(isCompanion))
          Wrap(
            children: [
              for (final (model, label) in [
                ("fa_IR-gyro-medium", l.downloadGyro),
                ("en_US-ryan-medium", l.downloadRyan),
              ])
                TextButton.icon(
                  icon: const Icon(Icons.download),
                  label: Text(label),
                  onPressed: locked ? null : () => installVoice(model, label),
                ),
            ],
          ),
        Text(l.sherpaTtsHelp),
        Wrap(
          children: [
            TextButton(
              onPressed: () => manage(installed),
              child: Text(installed ? l.manageSherpaTts : l.installSherpaTts),
            ),
            IconButton(
              tooltip: MaterialLocalizations.of(context)
                  .refreshIndicatorSemanticLabel,
              onPressed: refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Linux TTS settings: backend status, a voice picker populated
/// from the active backend, and a refresh affordance.
///
/// The voice list comes from [LinuxTtsDriver.voices], already
/// language-filtered by the service for [settings.ttsLanguage]; it
/// is capped so a long espeak voice list stays usable in a
/// dropdown. The saved voice is [settings.linuxTtsVoice]; when it
/// is unset (or no longer offered) the default option is shown and
/// the backend picks its default voice for the language. Detection
/// failures leave the no-backend hint in place rather than
/// erroring: TTS simply falls through to unavailable at speak time.
class LinuxTtsSettings extends ConsumerStatefulWidget {
  const LinuxTtsSettings({super.key});

  @override
  ConsumerState<LinuxTtsSettings> createState() => _LinuxTtsSettingsState();
}

class _LinuxTtsSettingsState extends ConsumerState<LinuxTtsSettings> {
  /// Voices shown in the picker; capped for dropdown usability.
  static const _maxVoices = 50;

  LinuxTtsAvailability? _availability;
  List<LinuxVoice> _voices = [];
  bool _loading = true;
  String? _loadedLanguage;

  @override
  void initState() {
    super.initState();
    _loadedLanguage = settings.ttsLanguage;
    unawaited(_load());
  }

  Future<void> _load({bool refreshLanguages = false}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        // Never offer the previous language's voice while the new
        // language's list is loading.
        if (settings.ttsLanguage != _loadedLanguage) {
          _voices = [];
        }
      });
    }
    LinuxTtsAvailability? availability;
    List<LinuxVoice> voices = [];
    String? language;
    try {
      if (refreshLanguages) {
        // Re-discovers languages (and re-probes backends) when the user
        // starts a backend after startup and refreshes the list.
        await refreshLinuxTtsLanguages(refresh: true);
      }
      language = settings.ttsLanguage;
      if (mounted && language != _loadedLanguage && _voices.isNotEmpty) {
        setState(() => _voices = []);
      }
      availability = await linuxTtsDriver.detect(refresh: !refreshLanguages);
      voices = await linuxTtsDriver.voices(language: language);
    } catch (_) {
      // Detection/listing failure: keep the no-backend state.
    }
    if (!mounted) return;
    if (settings.ttsLanguage != language) {
      // The language changed while we were loading; fetch the current
      // language's voices instead of showing the old ones.
      unawaited(_load());
      return;
    }
    final savedVoice = settings.linuxTtsVoice;
    final capped = voices.take(_maxVoices).toList();
    // Keep a valid saved voice in the menu even when it falls beyond
    // the display cap, so the picker shows the voice that will speak.
    if (savedVoice != null && !capped.any((voice) => voice.id == savedVoice)) {
      for (final voice in voices) {
        if (voice.id == savedVoice) {
          capped.add(voice);
          break;
        }
      }
    }
    setState(() {
      _availability = availability;
      _voices = capped;
      _loadedLanguage = language;
      _loading = false;
    });
    // A saved voice belongs to a language (and SSIP variant ids may no
    // longer be offered): drop it when the full backend list no longer
    // contains it (not just the capped display list), so speaking falls
    // back to the backend default instead of a stale voice.
    if (savedVoice != null &&
        voices.isNotEmpty &&
        !voices.any((voice) => voice.id == savedVoice)) {
      await settings.setLinuxTtsVoice(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch the settings so the dropdown field follows the selected voice
    // immediately. This widget is const, and Flutter skips rebuilding a
    // child whose widget instance did not change, so the parent rebuild
    // alone never refreshes it.
    ref.watch(settingsProvider);
    ref.listen(settingsProvider, (previous, next) {
      if (!_loading && settings.ttsLanguage != _loadedLanguage) {
        unawaited(_load());
      }
    });
    final localizations = AppLocalizations.of(context)!;
    final helperStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final availability = _availability;
    final savedVoice = settings.linuxTtsVoice;
    final effectiveValue =
        savedVoice != null && _voices.any((voice) => voice.id == savedVoice)
        ? savedVoice
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          availability == null || !availability.any
              ? localizations.linuxTtsNoBackend
              : localizations.linuxTtsBackends(
                  [
                    if (availability.ssip)
                      localizations.linuxTtsBackendSpeechDispatcher,
                    if (availability.espeak)
                      localizations.linuxTtsBackendEspeak,
                  ].join(", "),
                ),
          style: helperStyle,
        ),
        const SizedBox(height: 12),
        // AppDropdown is controlled, so the selected voice follows the
        // async voice list without a ValueKey rebuild (long espeak names
        // still ellipsize in the field and in the menu).
        AppDropdown<String?>(
          value: effectiveValue,
          label: localizations.linuxTtsVoice,
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(localizations.linuxTtsVoiceDefault),
            ),
            for (final voice in _voices)
              DropdownMenuItem(
                value: voice.id,
                child: Text(voice.displayName, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _loading || _loadedLanguage != settings.ttsLanguage
              ? null
              : (voice) => settings.setLinuxTtsVoice(voice),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.refresh),
            label: Text(localizations.linuxTtsRefreshVoices),
            onPressed: _loading
                ? null
                : () => unawaited(_load(refreshLanguages: true)),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class TTSLanguages extends ConsumerWidget {
  const TTSLanguages({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the settings so the list follows added and removed favorites
    // immediately. The parent page also watches them, but this widget is
    // const, and Flutter skips rebuilding a child whose widget instance did
    // not change, so the parent rebuild alone never refreshes this list.
    ref.watch(settingsProvider);
    final locale = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final favorites = _favorites();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitleText(locale.ttsLanguages),
        if (Platform.isWindows &&
            settings.ttsLanguage != null &&
            espeakSupportsLanguage(settings.ttsLanguage!) &&
            windowsEspeakPath() == null)
          FutureBuilder<dynamic>(
            future: flutterTts.getLanguages,
            builder: (context, snapshot) {
              final languages = snapshot.data;
              if (languages is! List ||
                  windowsVoiceTag(settings.ttsLanguage!, languages) != null) {
                return const SizedBox.shrink();
              }
              return ListTile(
                title: const Text("eSpeak NG"),
                subtitle: Text(locale.windowsVoiceMissing),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => launchUrl(
                  Uri.parse(
                    "https://github.com/espeak-ng/espeak-ng/releases/latest",
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 12),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: favorites.length,
          itemBuilder: (context, index) {
            final language = favorites[index];
            final isCurrent = language == settings.ttsLanguage;
            // The last voice cannot be removed: there would be nothing left
            // to switch to.
            final canRemove = favorites.length > 1;
            return ListTile(
              key: ValueKey(language),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              dense: true,
              selected: isCurrent,
              selectedTileColor: colorScheme.surfaceContainerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canRemove)
                    ReorderableDragStartListener(
                      index: index,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.drag_handle_rounded,
                          color: colorScheme.outline,
                          size: 20,
                        ),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    tooltip: locale.remove,
                    onPressed: canRemove
                        ? () => _removeFavorite(language)
                        : null,
                  ),
                ],
              ),
              title: Text(language),
              trailing: isCurrent
                  ? Icon(Icons.check, color: colorScheme.primary)
                  : null,
              onTap: () => _setCurrent(language),
            );
          },
          onReorderItem: (oldIndex, newIndex) {
            unawaited(_reorder(oldIndex, newIndex));
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _addFavorite(context),
            icon: const Icon(Icons.add),
            label: Text(locale.ttsLanguages),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  /// The favorites list, seeded from the current voice so settings created
  /// before this feature still show one selectable entry.
  List<String> _favorites() {
    if (settings.ttsLanguageFavorites.isNotEmpty) {
      // A copy: the stored list must not be mutated by accident.
      return List.of(settings.ttsLanguageFavorites);
    }
    final current = settings.ttsLanguage ?? _defaultLanguage();
    return current.isEmpty ? [] : [current];
  }

  Future<void> _setCurrent(String language) async {
    await settings.setTTSLanguage(language);
    if (!Platform.isLinux) {
      await flutterTts.setLanguage(language);
    }
  }

  Future<void> _removeFavorite(String language) async {
    final remaining = _favorites().where((item) => item != language).toList();
    if (remaining.isEmpty) return;
    await settings.setTTSLanguageFavorites(remaining);
    // The voice in use may have been the removed one, so switch to another
    // one instead of leaving the current voice out of the list.
    if (settings.ttsLanguage == language) {
      await _setCurrent(remaining.first);
    }
  }

  /// Persists a new order for the voices. They are stored as a JSON array,
  /// so the order they are saved in is the order they are shown in.
  Future<void> _reorder(int oldIndex, int newIndex) async {
    final list = _favorites();
    if (oldIndex < 0 || oldIndex >= list.length) return;
    if (newIndex < 0 || newIndex >= list.length) return;
    final reordered = List.of(list);
    final item = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, item);
    await settings.setTTSLanguageFavorites(reordered);
  }

  Future<void> _addFavorite(BuildContext context) async {
    final currentFavorites = _favorites();
    // Keep setup-only options out of the installed voices used for defaults.
    final available = [
      ...ttsLanguages.whereType<String>(),
      if (Platform.isWindows)
        ...windowsEspeakSetupLanguages.where(
          (tag) => windowsVoiceTag(tag, ttsLanguages) == null,
        ),
    ].where((item) => !currentFavorites.contains(item)).toList();
    if (available.isEmpty) return;

    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(AppLocalizations.of(context)!.ttsLanguages),
        children: [
          for (final language in available)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(language),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(language),
              ),
            ),
        ],
      ),
    );
    if (selected == null) return;
    // Re-read the favorites: the stored list is replaced rather than
    // mutated, so the snapshot taken before the dialog opened may be stale.
    final updated = _favorites();
    if (updated.contains(selected)) return;
    await settings.setTTSLanguageFavorites([...updated, selected]);
  }

  String _defaultLanguage() {
    if (ttsLanguages.contains("en-US")) {
      return "en-US";
    }

    if (ttsLanguages.isNotEmpty) {
      return ttsLanguages.first;
    }

    return "";
  }
}

/// Speech rate / pitch sliders plus a preview button, so TTS changes can
/// be heard immediately instead of only when looking up a word.
class TTSSpeechControls extends StatefulWidget {
  const TTSSpeechControls({super.key});

  @override
  State<TTSSpeechControls> createState() => _TTSSpeechControlsState();
}

class _TTSSpeechControlsState extends State<TTSSpeechControls> {
  late double _rate = settings.ttsSpeechRate;
  late double _pitch = settings.ttsPitch;

  /// Editable preview text. The fixed sentence used to follow the UI
  /// language, so choosing a voice in another language made macOS loop or
  /// stay silent. A neutral default works with every voice.
  final TextEditingController _previewController = TextEditingController(
    text: "1, 2, 3, 4, 5, 10, 100, 1000, 10000",
  );

  @override
  void dispose() {
    _previewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sliderRow(
          label: localizations.ttsSpeechRate,
          value: _rate,
          min: 0.1,
          max: 1.0,
          divisions: 18,
          onChanged: (value) => setState(() => _rate = value),
          onChangeEnd: (value) async {
            await settings.setTTSSpeechRate(value);
            // Linux speech reads the saved settings on every
            // utterance, so there is no live instance to update;
            // flutter_tts is never touched on Linux.
            if (!Platform.isLinux) {
              await flutterTts.setSpeechRate(playbackSpeechRate);
            }
          },
        ),
        _sliderRow(
          label: localizations.ttsPitch,
          value: _pitch,
          min: 0.5,
          max: 2.0,
          divisions: 15,
          onChanged: (value) => setState(() => _pitch = value),
          onChangeEnd: (value) async {
            await settings.setTTSPitch(value);
            if (!Platform.isLinux) {
              if (Platform.isAndroid) {
                await flutterTts.setSpeechRate(playbackSpeechRate);
              }
              await flutterTts.setPitch(value);
            }
          },
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _previewController,
          decoration: InputDecoration(
            labelText: localizations.ttsPreview,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.play_arrow),
            label: Text(localizations.ttsPreview),
            onPressed: () async {
              final text = _previewController.text.trim();
              if (text.isEmpty) return;
              if (Platform.isLinux || Platform.isWindows) {
                await toggleSpeech(context, text);
                return;
              }
              await TtsHelper.preview(text, () => mounted);
            },
          ),
        ),
      ],
    );
  }

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
  }) {
    return Row(
      children: [
        SizedBox(width: 92, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: value.toStringAsFixed(2),
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            value.toStringAsFixed(2),
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
