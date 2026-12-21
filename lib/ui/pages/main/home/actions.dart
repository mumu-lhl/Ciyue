import "dart:async";

import "package:ciyue/services/image_ocr.dart";
import "package:ciyue/services/reading.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/image_ocr/image_ocr_picker.dart";
import "package:ciyue/ui/pages/main/main.dart" show MainPage;
import "package:material_ui/material_ui.dart";
import "package:go_router/go_router.dart";

class ActionButtons extends StatelessWidget {
  const ActionButtons({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ActionChip(
                  avatar: Icon(
                    Icons.spellcheck_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  label: Text(l10n.writingCheck),
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLow,
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant
                        .withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  onPressed: () => context.push("/writing_check"),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: Icon(
                    Icons.style_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  label: Text(AppLocalizations.of(context)!.flashcards),
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLow,
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant
                        .withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  onPressed: () => context.push("/flashcards/review"),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: Icon(
                    Icons.shuffle,
                    size: 18,
                    color: Theme.of(context).colorScheme.tertiary,
                  ),
                  label: Text(l10n.randomWord),
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLow,
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant
                        .withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  // Reading mode owns the position; the button only picks the
                  // starting word, so a tap always lands somewhere new to read.
                  onPressed: () async {
                    final pick = await randomHeadword();
                    if (pick == null) return;
                    MainPage.openReading(
                      dictId: pick.dictionary.id,
                      word: pick.word,
                    );
                  },
                  ),
                  if (ImageOcr.isSupported) ...[
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: Icon(
                      Icons.document_scanner_outlined,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    label: Text(l10n.imageOcrAction),
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerLow,
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant
                          .withValues(alpha: 0.5),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    onPressed: () async {
                      final path = await pickImageForOcr(context);
                      if (path == null || !context.mounted) return;
                      unawaited(context.push("/image_ocr", extra: path));
                    },
                  ),
                  ],
                  ],
            ),
          ),
        ),
      ),
    );
  }
}
