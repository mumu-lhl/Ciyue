import "dart:async";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/services/platform.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/settings_group.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";
import "package:go_router/go_router.dart";

class AutoExportSettingsPage extends StatelessWidget {
  const AutoExportSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.pop()),
        title: Text(AppLocalizations.of(context)!.autoExport),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 500),
          child: ListView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              // See the Hunspell page: keep the last row clear of the navigation bar.
              bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            children: [
              SettingsGroupCard(
                children: [
                  Enable(),
                  if (Platform.isAndroid) FileName(),
                  if (Platform.isAndroid) ExportDirectory(),
                  if (!Platform.isAndroid) ExportPath(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Enable extends StatefulWidget {
  const Enable({super.key});

  @override
  State<Enable> createState() => _EnableState();
}

class ExportDirectory extends StatefulWidget {
  const ExportDirectory({super.key});

  @override
  State<ExportDirectory> createState() => _ExportDirectoryState();
}

class ExportPath extends StatefulWidget {
  const ExportPath({super.key});

  @override
  State<ExportPath> createState() => _ExportPathState();
}

class FileName extends StatefulWidget {
  const FileName({super.key});

  @override
  State<FileName> createState() => _FileNameState();
}

class _EnableState extends State<Enable> {
  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(AppLocalizations.of(context)!.autoExport),
      secondary: Icon(Icons.backup),
      value: settings.autoExport,
      onChanged: (bool value) {
        settings.autoExport = value;
        unawaited(prefs.setBool("autoExport", value));
        setState(() {});
      },
    );
  }
}

class _ExportDirectoryState extends State<ExportDirectory> {
  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(AppLocalizations.of(context)!.exportDirectory),
      subtitle: settings.exportDirectory == null
          ? null
          : Text(settings.exportDirectory!),
      leading: Icon(Icons.folder),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: () async {
        await PlatformMethod.getDirectory();
      },
    );
  }
}

class _ExportPathState extends State<ExportPath> {
  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(AppLocalizations.of(context)!.exportPath),
      subtitle: settings.exportPath == null ? null : Text(settings.exportPath!),
      leading: Icon(Icons.folder),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: () async {
        final path = await getSaveLocation(suggestedName: "ciyue.json");
        if (path != null) {
          setState(() {
            settings.exportPath = path.path;
            unawaited(prefs.setString("exportPath", path.path));
          });
        }
      },
    );
  }
}

class _FileNameState extends State<FileName> {
  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(AppLocalizations.of(context)!.exportFileName),
      subtitle: Text(settings.exportFileName),
      leading: Icon(Icons.file_present),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: () async {
        final fileName = await showDialog<String>(
          context: context,
          builder: (context) =>
              ExportFileNameDialog(initialName: settings.exportFileName),
        );
        if (fileName != null) {
          setState(() {
            settings.exportFileName = fileName;
            unawaited(prefs.setString("exportFileName", fileName));
          });
        }
      },
    );
  }
}

/// The export file name dialog.
///
/// The controller belongs to this widget's state so that it is released once
/// the route is gone. Handing it to the caller instead leaves either a
/// controller nobody disposes, or one disposed as soon as `showDialog`
/// completes — too early, since the dialog keeps rebuilding through its exit
/// transition.
class ExportFileNameDialog extends StatefulWidget {
  final String initialName;

  const ExportFileNameDialog({super.key, required this.initialName});

  @override
  State<ExportFileNameDialog> createState() => _ExportFileNameDialogState();
}

class _ExportFileNameDialogState extends State<ExportFileNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(locale.exportFileName),
      content: TextField(
        autofocus: true,
        controller: _controller,
        decoration: const InputDecoration(hintText: "ciyue"),
        onSubmitted: (String fileName) {
          Navigator.pop(context, fileName);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(locale.close),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(locale.confirm),
        ),
      ],
    );
  }
}
