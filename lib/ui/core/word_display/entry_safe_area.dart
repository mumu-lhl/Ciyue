import "package:material_ui/material_ui.dart";

/// Keeps entry content clear of the end-floating pronunciation and bookmark
/// buttons, including when the dictionary and the app use opposite directions.
class EntrySafeArea extends StatelessWidget {
  const EntrySafeArea({
    super.key,
    required this.hasFloatingActions,
    required this.child,
  });

  final bool hasFloatingActions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Scaffold places its FAB inside the system inset. Reserve its tap target
    // and margin in addition to the inset, on the same side as the FAB.
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          end: hasFloatingActions
              ? kFloatingActionButtonMargin + kMinInteractiveDimension
              : 0,
        ),
        child: child,
      ),
    );
  }
}
