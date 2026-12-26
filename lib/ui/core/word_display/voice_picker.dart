import "package:ciyue/core/app_globals.dart";
import "package:ciyue/services/neural_voice.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";

class VoicePicker extends StatefulWidget {
  const VoicePicker({super.key});
  @override
  State<VoicePicker> createState() => _VoicePickerState();
}

class _VoicePickerState extends State<VoicePicker> {
  bool busy = false, failed = false;
  Future<void> select(String name, bool active, {bool delete = false}) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (active) {
        await forgetVoice(name, delete: delete);
      } else {
        await installVoice(name);
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ExpansionTile(
      title: Text(l.neuralVoice),
      children: [
        Text(l.voiceFolder),
        if (failed) Text(l.invalidVoice),
        if (busy) const LinearProgressIndicator(),
        for (final name in voices.keys)
          ListTile(
            title: Text(name),
            leading: FutureBuilder<bool>(
              future: voiceDirectory(name).then((dir) => dir.exists()),
              builder: (context, snapshot) => snapshot.data == true
                  ? IconButton(
                      tooltip: l.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: busy
                          ? null
                          : () => select(name, true, delete: true),
                    )
                  : const SizedBox.shrink(),
            ),
            trailing: Icon(
              prefs.getString(voiceKey(name)) == name
                  ? Icons.check_circle
                  : Icons.download,
            ),
            onTap: busy
                ? null
                : () => select(name, prefs.getString(voiceKey(name)) == name),
          ),
        for (final tag in ["fa", "en"])
          if (prefs.getString(voiceKey(tag)) != null)
            Row(
              children: [
                Text("${l.voiceSpeed} ($tag)"),
                Expanded(
                  child: Slider(
                    value: prefs.getDouble(speedKey(tag)) ?? 1,
                    min: 0.5,
                    max: 2,
                    divisions: 15,
                    onChanged: (v) async {
                      await prefs.setDouble(speedKey(tag), v);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ],
            ),
      ],
    );
  }
}
