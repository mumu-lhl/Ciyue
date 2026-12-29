import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/audio.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/backup.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/tags_list.dart";
import "package:ciyue/ui/core/word_display/audio_waveform.dart";
import "package:ciyue/ui/core/word_display/entry_translation.dart";
import "package:ciyue/ui/core/word_display/long_press_detector.dart";
import "package:ciyue/ui/core/word_display/pronunciation_sheet.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:go_router/go_router.dart";

Future<void> autoExportWordbook() async {
  if (settings.autoExport &&
      (settings.exportDirectory != null || settings.exportPath != null)) {
    await Backup.export(true);
  }
}

Future<void> toggleStarWord(
  BuildContext context,
  String word, {
  required bool currentStared,
  required VoidCallback onUpdated,
}) async {
  final locale = AppLocalizations.of(context)!;
  final wordbookModel = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(wordbookModelProvider);

  Future<void> star() async {
    if (currentStared) {
      await wordbookModel.delete(word);
    } else {
      await wordbookModel.add(word);
    }

    await autoExportWordbook();
    onUpdated();
  }

  if (wordbookTagsDao.tagExist) {
    final tagsOfWord = await wordbookDao.tagsOfWord(word),
        tags = await wordbookTagsDao.getAllTags();

    final toAdd = <int>[], toDel = <int>[];

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(locale.tags),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TagsList(
                tags: tags,
                tagsOfWord: tagsOfWord,
                toAdd: toAdd,
                toDel: toDel,
              ),
              if (currentStared)
                ListTile(
                  title: Text(locale.remove),
                  leading: const Icon(Icons.delete),
                  onTap: () async {
                    Navigator.of(context).pop();
                    await wordbookModel.removeWordWithAllTags(word);
                    await autoExportWordbook();
                    onUpdated();
                  },
                ),
            ],
          ),
          actions: [
            TextButton(
              child: Text(locale.cancel),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: Text(locale.confirm),
              onPressed: () async {
                Navigator.of(context).pop();
                if (!currentStared) {
                  await wordbookModel.add(word);
                }

                if (toAdd.isNotEmpty) {
                  for (final tag in toAdd) {
                    await wordbookModel.add(word, tag: tag);
                  }
                }

                if (toDel.isNotEmpty) {
                  for (final tag in toDel) {
                    await wordbookModel.delete(word, tag: tag);
                  }
                }

                await autoExportWordbook();
                onUpdated();
              },
            ),
          ],
        );
      },
    );
  } else {
    await star();
  }
}

Future<void> playWordPronunciation(BuildContext context, String word) async {
  final audioModel = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(audioModelProvider);
  if (audioModel.isWordPlaying(word)) {
    await audioModel.stopAudio();
  } else {
    final result = await audioModel.playWord(word);
    if (result == PronunciationResult.unavailable && context.mounted) {
      await ToastService.show(
        AppLocalizations.of(context)!.pronunciationUnavailable,
        context,
        type: ToastType.info,
      );
    }
  }
}

/// Floating bookmark button used by the draggable entry action overlay.
class WordStarFloatingButton extends StatefulWidget {
  final String word;

  const WordStarFloatingButton({super.key, required this.word});

  @override
  State<WordStarFloatingButton> createState() => _WordStarFloatingButtonState();
}

class _WordStarFloatingButtonState extends State<WordStarFloatingButton> {
  Future<bool>? stared;

  @override
  void initState() {
    super.initState();
    stared = wordbookDao.wordExist(widget.word);
  }

  @override
  void didUpdateWidget(covariant WordStarFloatingButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.word != oldWidget.word) {
      checkStared();
    }
  }

  void checkStared() {
    setState(() {
      stared = wordbookDao.wordExist(widget.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final locale = AppLocalizations.of(context)!;

    return FutureBuilder<bool>(
      future: stared,
      builder: (BuildContext context, AsyncSnapshot<bool> snapshot) {
        final isStared = snapshot.data ?? false;
        final hasData = snapshot.hasData;
        return Semantics(
          button: true,
          label: locale.wordBook,
          child: FloatingActionButton.small(
            // A route can show more than one word display; skipping the hero
            // transition keeps the action independent of Hero tag uniqueness.
            heroTag: null,
            foregroundColor: colorScheme.primary,
            backgroundColor: hasData
                ? colorScheme.primaryContainer
                : colorScheme.surface,
            onPressed: hasData
                ? () => toggleStarWord(
                    context,
                    widget.word,
                    currentStared: isStared,
                    onUpdated: checkStared,
                  )
                : () {},
            child: Icon(isStared ? Icons.star : Icons.star_outline),
          ),
        );
      },
    );
  }
}

/// Floating entry-translation button, matching the floating bookmark button.
class WordTranslateFloatingButton extends StatelessWidget {
  const WordTranslateFloatingButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final locale = AppLocalizations.of(context)!;
    return Semantics(
      button: true,
      label: locale.translateEntry,
      child: FloatingActionButton.small(
        heroTag: null,
        foregroundColor: colorScheme.primary,
        backgroundColor: colorScheme.primaryContainer,
        onPressed: () => unawaited(showActiveEntryTranslation(context)),
        child: const Icon(Icons.translate),
      ),
    );
  }
}

/// App bar entry-translation button. Hidden when no WebView entry is on
/// screen so native StarDict and non-Android platforms do not get a dead icon.
class WordTranslateIconButton extends StatelessWidget {
  const WordTranslateIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: activeEntryTranslationController,
      builder: (context, controller, _) {
        if (controller == null) return const SizedBox.shrink();
        return IconButton(
          tooltip: AppLocalizations.of(context)!.translateEntry,
          icon: const Icon(Icons.translate),
          onPressed: () => unawaited(showActiveEntryTranslation(context)),
        );
      },
    );
  }
}

class WordStarIconButton extends StatefulWidget {
  final String word;

  const WordStarIconButton({super.key, required this.word});

  @override
  State<WordStarIconButton> createState() => _WordStarIconButtonState();
}

class _WordStarIconButtonState extends State<WordStarIconButton> {
  Future<bool>? stared;

  @override
  void initState() {
    super.initState();
    stared = wordbookDao.wordExist(widget.word);
  }

  @override
  void didUpdateWidget(covariant WordStarIconButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.word != oldWidget.word) {
      checkStared();
    }
  }

  void checkStared() {
    setState(() {
      stared = wordbookDao.wordExist(widget.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;

    return FutureBuilder<bool>(
      future: stared,
      builder: (context, snapshot) {
        final isStared = snapshot.data ?? false;
        return IconButton(
          tooltip: locale.wordBook,
          icon: Icon(
            isStared ? Icons.star : Icons.star_outline,
            color: isStared ? Theme.of(context).colorScheme.primary : null,
          ),
          onPressed: snapshot.hasData
              ? () => toggleStarWord(
                  context,
                  widget.word,
                  currentStared: isStared,
                  onUpdated: checkStared,
                )
              : null,
        );
      },
    );
  }
}

class WordPronounceIconButton extends ConsumerStatefulWidget {
  final String word;

  const WordPronounceIconButton({super.key, required this.word});

  @override
  ConsumerState<WordPronounceIconButton> createState() =>
      _WordPronounceIconButtonState();
}

class _WordPronounceIconButtonState
    extends ConsumerState<WordPronounceIconButton> {
  /// Set while a long press is being handled, so the tap that follows it does
  /// not also play the word.
  bool _longPressHandled = false;

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final audioModel = ref.watch(audioModelProvider);
    final isPlaying = audioModel.isWordPlaying(widget.word);
    final colorScheme = Theme.of(context).colorScheme;

    return LongPressDetector(
      onPressStart: () => _longPressHandled = false,
      onLongPress: () {
        _longPressHandled = true;
        unawaited(showPronunciationSettingsSheet(context, widget.word));
      },
      child: IconButton(
        tooltip: locale.readLoudly,
        icon: isPlaying
            ? AudioWaveformIcon(
                key: const ValueKey("playing"),
                color: colorScheme.primary,
                size: 20,
              )
            : const Icon(Icons.volume_up, key: ValueKey("idle")),
        onPressed: () {
          // A long press has already opened the settings, so the tap that
          // comes with the release must not also play the word.
          if (_longPressHandled) {
            _longPressHandled = false;
            return;
          }
          unawaited(playWordPronunciation(context, widget.word));
        },
      ),
    );
  }
}

/// Asks the AI model for a fresh explanation. Shared by the app bar button and
/// the mobile bottom bar's overflow menu.
void refreshAIExplanation(
  WidgetRef ref,
  String word, {
  String? sourceLanguage,
}) {
  final String language =
      sourceLanguage ?? ref.read(aiExplanationSourceLanguageProvider(word));
  unawaited(
    ref
        .read(
          aiExplanationModelProvider((word: word, sourceLanguage: language)),
        )
        .refreshExplanation(word),
  );
}

/// Opens the editor for the current AI explanation of [word].
void editAIExplanation(
  BuildContext context,
  WidgetRef ref,
  String word, {
  String? sourceLanguage,
}) {
  final String language =
      sourceLanguage ?? ref.read(aiExplanationSourceLanguageProvider(word));
  final model = ref.read(
    aiExplanationModelProvider((word: word, sourceLanguage: language)),
  );
  unawaited(
    context.push(
      "/edit_ai_explanation",
      extra: {
        "word": word,
        "initialExplanation": model.explanation ?? "",
        "aiExplanationModel": model,
      },
    ),
  );
}

class RefreshAIExplainIconButton extends ConsumerWidget {
  final String word;

  const RefreshAIExplainIconButton({super.key, required this.word});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sourceLanguage = ref.watch(aiExplanationSourceLanguageProvider(word));
    return IconButton(
      tooltip: AppLocalizations.of(context)!.update,
      icon: const Icon(Icons.refresh),
      onPressed: () =>
          refreshAIExplanation(ref, word, sourceLanguage: sourceLanguage),
    );
  }
}

class EditAIExplainIconButton extends ConsumerWidget {
  final String word;

  const EditAIExplainIconButton({super.key, required this.word});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sourceLanguage = ref.watch(aiExplanationSourceLanguageProvider(word));
    return IconButton(
      tooltip: AppLocalizations.of(context)!.editAIExplanation,
      icon: const Icon(Icons.edit),
      onPressed: () =>
          editAIExplanation(context, ref, word, sourceLanguage: sourceLanguage),
    );
  }
}
