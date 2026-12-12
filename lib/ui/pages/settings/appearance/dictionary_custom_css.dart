import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

class DictionaryCustomCss extends StatelessWidget {
  const DictionaryCustomCss({super.key});

  Future<void> _editCss(BuildContext context) async {
    final css = await showDialog<String>(
      context: context,
      builder: (context) =>
          DictionaryCustomCssDialog(initialCss: settings.dictionaryCustomCss),
    );
    if (css == null) return;
    await settings.setDictionaryCustomCss(css);
    refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return ListTile(
      leading: const Icon(Icons.code),
      title: Text(locale.dictionaryCustomCss),
      subtitle: Text(locale.dictionaryCustomCssDescription),
      onTap: () => _editCss(context),
    );
  }
}

/// The CSS editor dialog.
///
/// The controller belongs to this widget's state rather than to the caller:
/// `showDialog` completes as soon as the route is popped, while the dialog is
/// still rebuilt through its exit transition. Disposing the controller right
/// after the future completes leaves that animating [TextField] holding a
/// disposed one, which throws and replaces the app with the error screen.
class DictionaryCustomCssDialog extends StatefulWidget {
  final String initialCss;

  const DictionaryCustomCssDialog({super.key, required this.initialCss});

  @override
  State<DictionaryCustomCssDialog> createState() =>
      _DictionaryCustomCssDialogState();
}

class _DictionaryCustomCssDialogState extends State<DictionaryCustomCssDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialCss,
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
      title: Text(locale.dictionaryCustomCss),
      content: SizedBox(
        width: 600,
        child: TextField(
          controller: _controller,
          autofocus: true,
          minLines: 10,
          maxLines: 20,
          style: const TextStyle(fontFamily: "monospace"),
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: locale.dictionaryCustomCssHint,
            alignLabelWithHint: true,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(locale.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(locale.save),
        ),
      ],
    );
  }
}
