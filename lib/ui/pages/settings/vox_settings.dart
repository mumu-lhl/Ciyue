import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:ciyue/services/vox_speech.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";

class VoxSettings extends StatefulWidget {
  const VoxSettings({super.key});
  @override
  State<VoxSettings> createState() => _VoxSettingsState();
}

class _VoxSettingsState extends State<VoxSettings> {
  final address = TextEditingController();
  bool words = false, turns = false, ready = false, busy = false;
  String voice = "neutral";
  int cache = 0;

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final values = prefs.getStringList(VoxSpeech.key);
    if (values != null && values.length == 5) {
      address.text = values.first;
      words = values[1] == "true";
      turns = values[2] == "true";
      if (["neutral", "female", "male"].contains(values[3])) {
        voice = values[3];
      }
      final size = int.tryParse(values[4]);
      if ([0, 16, 64, 128].contains(size)) cache = size!;
    }
    setState(() => ready = true);
  }

  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> save(bool clearOnly) async {
    final messages = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context)!;
    setState(() => busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final old = prefs.getStringList(VoxSpeech.key);
      if (clearOnly ||
          old == null ||
          old.length != 5 ||
          old.last != "$cache" ||
          old.first != address.text.trim()) {
        await VoxSpeech.clear();
      }
      if (!clearOnly) {
        VoxSpeech.invalidate();
        if (!await prefs.setStringList(VoxSpeech.key, [
          address.text.trim(),
          "$words",
          "$turns",
          voice,
          "$cache",
        ])) {
          throw StateError("preferences");
        }
      }
      if (mounted) {
        messages.showSnackBar(
          SnackBar(content: Text(clearOnly ? l.voxCleared : l.voxSaved)),
        );
      }
    } catch (_) {
      if (mounted) messages.showSnackBar(SnackBar(content: Text(l.voxFailed)));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final invalid =
        (words || turns) && VoxSpeech.endpoint(address.text) == null;
    return ExpansionTile(
      title: Text(l.voxTitle),
      subtitle: Text(l.voxEnglish),
      children: [
        if (!ready)
          const LinearProgressIndicator()
        else
          AbsorbPointer(
            absorbing: busy,
            child: Column(
              children: [
                Text(l.voxNotice),
                TextField(
                  controller: address,
                  autocorrect: false,
                  keyboardType: TextInputType.url,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l.voxHost,
                    hintText: l.voxAddressHint,
                    errorText: invalid ? l.voxInvalid : null,
                  ),
                ),
                SwitchListTile(
                  title: Text(l.voxWords),
                  value: words,
                  onChanged: (v) => setState(() => words = v),
                ),
                SwitchListTile(
                  title: Text(l.voxTurns),
                  value: turns,
                  onChanged: (v) => setState(() => turns = v),
                ),
                DropdownButtonFormField<String>(
                  initialValue: voice,
                  decoration: InputDecoration(labelText: l.voxVoice),
                  items: [
                    for (final v in {
                      "neutral": l.voxNormal,
                      "female": l.voxFemale,
                      "male": l.voxMale,
                    }.entries)
                      DropdownMenuItem(value: v.key, child: Text(v.value)),
                  ],
                  onChanged: (v) => setState(() => voice = v!),
                ),
                DropdownButtonFormField<int>(
                  initialValue: cache,
                  decoration: InputDecoration(labelText: l.voxCache),
                  items: [
                    for (final v in [0, 16, 64, 128])
                      DropdownMenuItem(
                        value: v,
                        child: Text(l.voxCacheSize(v)),
                      ),
                  ],
                  onChanged: (v) => setState(() => cache = v!),
                ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: () => save(true),
                      child: Text(l.voxClear),
                    ),
                    FilledButton(
                      onPressed: invalid ? null : () => save(false),
                      child: Text(l.voxSave),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
