import "dart:io";

import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:image_picker/image_picker.dart";
import "package:material_ui/material_ui.dart";

/// Lets the user choose a picture from the gallery or take a new one and
/// returns its path, or null when the picker was cancelled or failed.
Future<String?> pickImageForOcr(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l10n.fromGallery),
            onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
          ),
          if (Platform.isAndroid || Platform.isIOS)
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.takePhoto),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    final picked = await ImagePicker().pickImage(source: source);
    return picked?.path;
  } on Exception {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.imageOcrPickFailed)),
      );
    }
    return null;
  }
}
