import "package:material_ui/material_ui.dart";

/// Moves the focus to [node] once the current key event has been dispatched.
///
/// Asking for the focus straight from a key handler does not hold: the text
/// field's dismiss intent unfocuses the box right after it returns, and the
/// entry's platform view takes the native focus back a frame later. Doing it
/// inside a post-frame callback, after dropping whatever currently holds the
/// focus, is what made the home page's search box stay focused.
///
/// A key press on an idle page schedules no frame of its own, and a post-frame
/// callback only runs when a frame is drawn, so a frame is requested here.
void focusNodeAfterFrame(FocusNode node) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (node.hasFocus) return;
    FocusManager.instance.primaryFocus?.unfocus();
    node.requestFocus();
  });
  WidgetsBinding.instance.scheduleFrame();
}
