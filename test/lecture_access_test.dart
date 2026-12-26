import "package:ciyue/services/lecture_access.dart";
import "package:test/test.dart";

void main() {
  for (final consent in [true, false, null]) {
    for (final before in [true, false]) {
      for (final after in [true, false]) {
        test(
          "lecture consent $consent, current before $before and after $after",
          () async {
            var prompts = 0;
            final granted = await confirmLectureAccess(
              current: () => prompts == 0 ? before : after,
              prompt: () async {
                prompts++;
                return consent;
              },
            );
            expect(prompts, before ? 1 : 0);
            expect(granted, before && after && consent == true);
          },
        );
      }
    }
  }
}
