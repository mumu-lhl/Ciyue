import "package:ciyue/ui/pages/main/reading/reading_page.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a swipe left turns to the next entry, right to the previous one", () {
    // A flick answers with its velocity, the page turning the way the finger
    // moves: the page slides left to bring the next entry in.
    expect(readingSwipeStep(distance: -20, velocity: -600), 1);
    expect(readingSwipeStep(distance: 20, velocity: 600), -1);
  });

  test("a slow drag is judged by how far it travelled", () {
    expect(readingSwipeStep(distance: -120, velocity: -40), 1);
    expect(readingSwipeStep(distance: 120, velocity: 40), -1);
  });

  test("a drag too short and too slow leaves the entry in place", () {
    expect(readingSwipeStep(distance: -16, velocity: -80), 0);
    expect(readingSwipeStep(distance: 0, velocity: 0), 0);
  });

  test("the velocity decides when the two disagree", () {
    // A flick barely moves the finger before the pointer is lifted, so the
    // short distance must not veto it.
    expect(readingSwipeStep(distance: -4, velocity: -400), 1);
  });

  test("thresholds include the boundary value", () {
    expect(readingSwipeStep(distance: 0, velocity: 250), -1);
    expect(readingSwipeStep(distance: 64, velocity: 0), -1);
    expect(readingSwipeStep(distance: 63, velocity: 249), 0);
  });
}
