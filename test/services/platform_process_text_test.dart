import "package:ciyue/core/app_router.dart";
import "package:ciyue/services/floating_window_preferences.dart";
import "package:ciyue/services/platform.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("process text navigation works before the router is mounted", () {
    expect(() => navigateToProcessText("hello world"), returnsNormally);
    expect(
      router.routeInformationProvider.value.uri,
      Uri.parse("/word/hello%20world"),
    );
  });

  test("an older process text request cannot change OCR mode or anchor", () {
    floatingWindowMode.value = FloatingWindowMode.transparent;
    floatingWindowAnchor.value = null;
    addTearDown(() {
      floatingWindowMode.value = FloatingWindowMode.transparent;
      floatingWindowAnchor.value = null;
    });

    navigateToProcessText(
      "first",
      requestId: 10,
      mode: FloatingWindowMode.ocr,
      anchor: const Rect.fromLTRB(1, 2, 3, 4),
    );
    navigateToProcessText(
      "stale",
      requestId: 9,
      mode: FloatingWindowMode.halfScreen,
      anchor: const Rect.fromLTRB(5, 6, 7, 8),
    );

    expect(floatingWindowMode.value, FloatingWindowMode.ocr);
    expect(floatingWindowAnchor.value, const Rect.fromLTRB(1, 2, 3, 4));
    expect(router.routeInformationProvider.value.uri, Uri.parse("/word/first"));
  });
}
