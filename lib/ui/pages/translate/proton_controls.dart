import "package:ciyue/ui/pages/translate/proton_web_page.dart";
import "package:ciyue/services/proton_translate.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

Future<void> _open(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Never include user text or a platform error in the notification.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.protonOpenFailed)),
    );
  }
}

class ProtonWebButton extends StatelessWidget {
  const ProtonWebButton(this.input, this.from, this.to, {super.key});
  final TextEditingController input;
  final String from, to;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return TextButton.icon(
      icon: const Icon(Icons.translate, size: 18),
      label: Text(l.protonWeb),
      onPressed: () async {
        final text = input.text;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => ProtonWebPage(text: text, from: from, to: to),
          ),
        );
      },
    );
  }
}

class ProtonKeyField extends StatefulWidget {
  const ProtonKeyField({required this.refresh, super.key});
  final VoidCallback refresh;
  @override
  State<ProtonKeyField> createState() => _ProtonKeyFieldState();
}

class _ProtonKeyFieldState extends State<ProtonKeyField> {
  final input = TextEditingController();
  bool saving = false;
  static const source = ProtonSource();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> update(String key) async {
    setState(() => saving = true);
    try {
      await source.setKey(key);
      if (!mounted) return;
      input.clear();
      widget.refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.protonSaveFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      children: [
        TextField(
          controller: input,
          enabled: !saving,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: InputDecoration(labelText: l.protonKey),
          onChanged: (_) => setState(() {}),
        ),
        Wrap(
          children: [
            TextButton(
              onPressed: () => _open(context, protonUsage),
              child: Text(l.protonGetKey),
            ),
            TextButton(
              onPressed: saving || input.text.trim().isEmpty
                  ? null
                  : () => update(input.text),
              child: Text(l.save),
            ),
            if (source.isConfigured)
              TextButton(
                onPressed: saving ? null : () => update(""),
                child: Text(l.delete),
              ),
          ],
        ),
      ],
    );
  }
}
