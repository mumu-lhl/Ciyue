import "dart:async";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/main/home/actions.dart";
import "package:ciyue/ui/pages/settings/appearance.dart";
import "package:ciyue/ui/pages/settings/appearance/action_button_labels_switch.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";
import "package:shared_preferences_platform_interface/types.dart";

final class _ControllablePrefs extends InMemorySharedPreferencesAsync {
  _ControllablePrefs() : super.empty();

  Completer<void>? gateActionButtonLabelsWrite;
  int actionButtonLabelWrites = 0;

  @override
  Future<bool> setBool(
    String key,
    bool value,
    SharedPreferencesOptions options,
  ) async {
    if (key == "showActionButtonLabels") {
      actionButtonLabelWrites++;
      final gate = gateActionButtonLabelsWrite;
      if (gate != null) await gate.future;
    }
    return super.setBool(key, value, options);
  }
}

void main() {
  late _ControllablePrefs prefsPlatform;

  setUpAll(() async {
    prefsPlatform = _ControllablePrefs();
    SharedPreferencesAsyncPlatform.instance = prefsPlatform;
    await initPrefs();
  });

  setUp(() async {
    prefsPlatform.gateActionButtonLabelsWrite = null;
    await settings.setShowActionButtonLabels(true);
    prefsPlatform.actionButtonLabelWrites = 0;
  });

  Future<void> pumpActionButtons(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ActionButtons()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group("action button labels", () {
    testWidgets("labels are shown by default", (tester) async {
      await pumpActionButtons(tester);

      expect(find.text("Writing Check"), findsOneWidget);
      expect(find.text("Flashcards"), findsOneWidget);
      expect(find.text("Random word"), findsOneWidget);
    });

    testWidgets("turning labels off leaves icon buttons with tooltips", (
      tester,
    ) async {
      await pumpActionButtons(tester);
      await settings.setShowActionButtonLabels(false);
      await tester.pumpAndSettle();

      expect(find.text("Writing Check"), findsNothing);
      expect(find.text("Flashcards"), findsNothing);
      expect(find.text("Random word"), findsNothing);
      expect(find.byType(IconButton), findsNWidgets(3));
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Tooltip && widget.message == "Writing Check",
        ),
        findsOneWidget,
      );
    });

    testWidgets("toggling the setting back restores the labels immediately", (
      tester,
    ) async {
      await pumpActionButtons(tester);
      await settings.setShowActionButtonLabels(false);
      await tester.pumpAndSettle();
      await settings.setShowActionButtonLabels(true);
      await tester.pumpAndSettle();

      expect(find.text("Writing Check"), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);
    });
  });

  testWidgets("the appearance page switch toggles the setting", (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The switch lives in the Advanced card, which only renders once the
    // Advanced toggle is on.
    await settings.setAdvance(true);
    addTearDown(() => settings.setAdvance(false));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AppearanceSettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final switchWidget = find.byType(ActionButtonLabelsSwitch);
    expect(switchWidget, findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(ActionButtonLabelsSwitch),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();

    expect(settings.showActionButtonLabels, isFalse);
  });

  testWidgets("the switch disables itself while a save is pending", (
    tester,
  ) async {
    final gate = Completer<void>();
    prefsPlatform.gateActionButtonLabelsWrite = gate;
    addTearDown(() {
      if (!gate.isCompleted) gate.complete();
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ActionButtonLabelsSwitch()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(settings.showActionButtonLabels, isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(settings.showActionButtonLabels, isFalse);
    expect(prefsPlatform.actionButtonLabelWrites, 1);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );

    // A second tap while the first save is pending must be ignored.
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(prefsPlatform.actionButtonLabelWrites, 1);
    expect(settings.showActionButtonLabels, isFalse);

    gate.complete();
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNotNull,
    );
    expect(settings.showActionButtonLabels, isFalse);
  });

  testWidgets("a failed save rolls the switch back and allows retrying", (
    tester,
  ) async {
    final gate = Completer<void>();
    prefsPlatform.gateActionButtonLabelsWrite = gate;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ActionButtonLabelsSwitch()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(settings.showActionButtonLabels, isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(settings.showActionButtonLabels, isFalse);

    gate.completeError(StateError("save failed"));
    await tester.pumpAndSettle();

    expect(settings.showActionButtonLabels, isTrue);
    final switchTile = tester.widget<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect(switchTile.value, isTrue);
    expect(switchTile.onChanged, isNotNull);

    prefsPlatform.gateActionButtonLabelsWrite = null;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(settings.showActionButtonLabels, isFalse);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
  });
}
