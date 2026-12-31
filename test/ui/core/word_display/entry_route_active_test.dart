import "package:ciyue/ui/core/word_display/entry_translation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("entry route stays active under a temporary overlay", (
    tester,
  ) async {
    BuildContext? entryContext;
    bool activeBefore = false,
        activeUnderOverlay = false,
        currentUnderOverlay = true;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            entryContext = context;
            return Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text("overlay")),
                  ),
                ),
                child: const Text("open overlay"),
              ),
            );
          },
        ),
      ),
    );
    activeBefore = isEntryRouteActive(entryContext!);
    expect(activeBefore, isTrue);

    await tester.tap(find.text("open overlay"));
    await tester.pumpAndSettle();

    activeUnderOverlay = isEntryRouteActive(entryContext!);
    currentUnderOverlay = ModalRoute.of(entryContext!)!.isCurrent;
    // The overlay is now the top route, so isCurrent is false — the old
    // predicate that cleared the active translation controller.
    expect(currentUnderOverlay, isFalse);
    // isActive stays true because the entry page is still in the stack.
    expect(activeUnderOverlay, isTrue);

    Navigator.of(entryContext!).pop();
    await tester.pumpAndSettle();
    expect(isEntryRouteActive(entryContext!), isTrue);
  });
}
