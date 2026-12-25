import "dart:async";
import "dart:io";

import "package:ciyue/models/ocr_image.dart";
import "package:ciyue/services/image_ocr.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/image_ocr/image_ocr_picker.dart";
import "package:ciyue/ui/pages/image_ocr/ocr_image_view.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

enum ImageOcrMode { lookup, translate }

/// Recognizes the words in a chosen picture and either opens the dictionary
/// for the word or phrase the user taps or drags over, or returns the full
/// recognized text to the caller (translation input).
class ImageOcrPage extends StatefulWidget {
  const ImageOcrPage({
    super.key,
    this.imagePath,
    this.mode = ImageOcrMode.lookup,
  });

  final String? imagePath;
  final ImageOcrMode mode;

  @override
  State<ImageOcrPage> createState() => _ImageOcrPageState();
}

class _ImageOcrPageState extends State<ImageOcrPage> {
  String? _imagePath;
  ImageOcrResult? _result;
  String? _errorCode;
  bool _loading = false;
  int _generation = 0;
  int _rotationDegrees = 0;
  String? _previewPath;

  @override
  void initState() {
    super.initState();
    final path = widget.imagePath;
    if (path != null) {
      _imagePath = path;
      _loading = true;
      unawaited(_recognize(path));
    }
  }

  @override
  void dispose() {
    _deletePreview(_previewPath);
    super.dispose();
  }

  Future<void> _recognize(String path) async {
    final generation = ++_generation;
    final rotation = _rotationDegrees;
    try {
      final result = await ImageOcr.recognize(path, rotation: rotation);
      if (!mounted || generation != _generation) {
        _deletePreview(result.previewPath);
        return;
      }
      final previous = _previewPath;
      setState(() {
        _result = result;
        _previewPath = result.previewPath;
        _loading = false;
        _errorCode = null;
      });
      _deletePreview(previous);
    } on ImageOcrException catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _errorCode = error.code;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _errorCode = "recognize_failed";
        _loading = false;
      });
    }
  }

  Future<void> _pickAnother() async {
    final path = await pickImageForOcr(context);
    if (path == null || !mounted) return;
    final previous = _previewPath;
    setState(() {
      _imagePath = path;
      _result = null;
      _previewPath = null;
      _errorCode = null;
      _loading = true;
      _rotationDegrees = 0;
    });
    _deletePreview(previous);
    unawaited(_recognize(path));
  }

  void _rotate(int degrees) {
    final path = _imagePath;
    if (path == null || _loading) return;
    setState(() {
      _rotationDegrees = (_rotationDegrees + degrees) % 360;
      _errorCode = null;
      _loading = true;
    });
    unawaited(_recognize(path));
  }

  void _retry() {
    final path = _imagePath;
    if (path == null) return;
    setState(() {
      _errorCode = null;
      _loading = true;
    });
    unawaited(_recognize(path));
  }

  void _openLookup(String text) {
    final query = text.trim();
    if (query.isEmpty) return;
    unawaited(context.push("/word/${Uri.encodeComponent(query)}"));
  }

  void _useText() {
    final text = _result?.text.trim() ?? "";
    if (text.isEmpty) return;
    context.pop<String>(text);
  }

  Future<void> _openModelStore() async {
    await context.push("/store?type=ocr_model");
    if (!mounted) return;
    _retry();
  }

  void _deletePreview(String? path) {
    if (path == null || path.isEmpty) return;
    unawaited(File(path).delete().then<void>((_) {}, onError: (Object _) {}));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isTranslate = widget.mode == ImageOcrMode.translate;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isTranslate ? l10n.imageOcrTranslateTitle : l10n.imageOcrAction,
        ),
        actions: [
          IconButton(
            tooltip: l10n.imageOcrPickAnother,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: _pickAnother,
          ),
        ],
      ),
      body: _buildBody(context, l10n),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    if (_imagePath == null) {
      return Center(
        child: FilledButton.icon(
          onPressed: _pickAnother,
          icon: const Icon(Icons.image_search),
          label: Text(l10n.imageOcrChooseImage),
        ),
      );
    }
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.imageOcrRecognizing),
          ],
        ),
      );
    }
    final errorCode = _errorCode;
    if (errorCode != null) {
      return _buildError(context, l10n, errorCode);
    }
    final result = _result;
    if (result == null) return const SizedBox.shrink();
    final isTranslate = widget.mode == ImageOcrMode.translate;
    final hasTokens = result.tokens.isNotEmpty;
    final hasText = result.text.trim().isNotEmpty;
    final hasContent = isTranslate ? hasText : hasTokens;
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: OcrImageView(
            result: result,
            onLookup: isTranslate ? null : _openLookup,
          ),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      hasContent
                          ? (isTranslate
                                ? Icons.translate
                                : Icons.touch_app_outlined)
                          : Icons.search_off,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hasContent
                            ? (isTranslate
                                  ? l10n.imageOcrTranslateHint
                                  : l10n.imageOcrSelectHint)
                            : l10n.imageOcrNoText,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final degrees in const [90, 180, 270])
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _rotate(degrees),
                        child: Text(l10n.imageOcrRotate(degrees)),
                      ),
                  ],
                ),
                if (isTranslate) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: hasText ? _useText : null,
                      icon: const Icon(Icons.check),
                      label: Text(l10n.imageOcrTranslateUseText),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context, AppLocalizations l10n, String code) {
    final theme = Theme.of(context);
    final noModel = code == "no_model";
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              noModel
                  ? Icons.download_for_offline_outlined
                  : Icons.error_outline,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              noModel
                  ? l10n.screenOcrModelMissing
                  : l10n.imageOcrRecognizeFailed,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (noModel) ...[
              const SizedBox(height: 8),
              Text(
                l10n.imageOcrModelMissingHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 24),
            if (noModel)
              FilledButton.icon(
                onPressed: () => unawaited(_openModelStore()),
                icon: const Icon(Icons.storefront_outlined),
                label: Text(l10n.screenOcrModelsManage),
              )
            else
              FilledButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
          ],
        ),
      ),
    );
  }
}
