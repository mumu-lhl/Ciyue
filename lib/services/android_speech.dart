const sherpaPackage = "org.woheller69.ttsengine";

const companionPackage = "org.woheller69.ttsengine.ciyue";

const stableCompanion = "org.woheller69.ttsengine.ciyue.stable";

bool isCompanion(String? id) => id == companionPackage || id == stableCompanion;

List<String> engineNames(Iterable<dynamic> engines) => engines
    .whereType<String>()
    .where((id) => id.trim().isNotEmpty)
    .toSet()
    .toList();

String? selectedEngine(List<String> installed, String? saved) =>
    installed.contains(saved) ? saved : null;

String engineLabel(String name) {
  if (name == stableCompanion) return "SherpaTTS (Stable)";
  if (name == companionPackage) return "SherpaTTS (Ciyue)";
  if (name == sherpaPackage) return "SherpaTTS";
  return name
      .replaceFirst(RegExp(r"^com\."), "")
      .split(".")
      .map(
        (part) =>
            part.isEmpty ? "" : "${part[0].toUpperCase()}${part.substring(1)}",
      )
      .join(" ");
}
