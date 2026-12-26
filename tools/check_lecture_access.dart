import "package:ciyue/services/lecture_access.dart";

Future<void> main() async {
  for (final consent in [true, false, null]) {
    for (final currentBefore in [true, false]) {
      for (final currentAfter in [true, false]) {
        var prompted = false;
        final granted = await confirmLectureAccess(
          current: () => prompted ? currentAfter : currentBefore,
          prompt: () async {
            if (prompted) throw StateError("Repeated permission dialog");
            prompted = true;
            return consent;
          },
        );
        if (prompted != currentBefore ||
            granted != (currentBefore && currentAfter && consent == true)) {
          throw StateError(
            "Invalid grant for $consent / $currentBefore / $currentAfter",
          );
        }
      }
    }
  }
}
