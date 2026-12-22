import "dart:async";

import "package:ciyue/core/providers.dart";
import "package:ciyue/services/image_ocr.dart";
import "package:ciyue/services/reading.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/image_ocr/image_ocr_picker.dart";
import "package:ciyue/ui/pages/main/main.dart" show MainPage;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:go_router/go_router.dart";

Widget _buildActionButton({
  required BuildContext context,
  required bool showLabel,
  required IconData icon,
  required Color color,
  required String label,
  required VoidCallback onPressed,
}) {
  if (!showLabel) {
    return Tooltip(
      message: label,
      child: IconButton(
        icon: Icon(icon, color: color),
        onPressed: onPressed,
      ),
    );
  }

  final colorScheme = Theme.of(context).colorScheme;
  return ActionChip(
    avatar: Icon(icon, size: 18, color: color),
    label: Text(label),
    backgroundColor: colorScheme.surfaceContainerLow,
    side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    onPressed: onPressed,
  );
}

class ActionButtons extends ConsumerWidget {
  const ActionButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final showLabels = ref.watch(
      settingsProvider.select((value) => value.showActionButtonLabels),
    );
    final colorScheme = Theme.of(context).colorScheme;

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
                _buildActionButton(
                  context: context,
                  showLabel: showLabels,
                  icon: Icons.spellcheck_rounded,
                  color: colorScheme.primary,
                  label: l10n.writingCheck,
                  onPressed: () => context.push("/writing_check"),
                ),
                const SizedBox(width: 8),
                _buildActionButton(
                  context: context,
                  showLabel: showLabels,
                  icon: Icons.style_outlined,
                  color: colorScheme.secondary,
                  label: l10n.flashcards,
                  onPressed: () => context.push("/flashcards/review"),
                ),
                const SizedBox(width: 8),
                _buildActionButton(
                  context: context,
                  showLabel: showLabels,
                  icon: Icons.shuffle,
                  color: colorScheme.tertiary,
                  label: l10n.randomWord,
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
                  _buildActionButton(
                    context: context,
                    showLabel: showLabels,
                    icon: Icons.document_scanner_outlined,
                    color: colorScheme.primary,
                    label: l10n.imageOcrAction,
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
