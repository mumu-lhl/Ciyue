import "dart:async";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/appearance/entry_secondary_actions_placement_selector.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";
import "package:shared_preferences_platform_interface/types.dart";

final class _DelayedPrefs extends InMemorySharedPreferencesAsync {
  _DelayedPrefs() : super.empty();

  Completer<void>? gate;

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    if (key == "entrySecondaryActionsPlacement" && gate != null) {
      await gate!.future;
    }
    return super.setString(key, value, options);
  }
}

void main() {
  late _DelayedPrefs platform;

  setUpAll(() async {
    platform = _DelayedPrefs();
    SharedPreferencesAsyncPlatform.instance = platform;
    await initPrefs();
  });

  testWidgets(
    "leaving the page while the placement write is pending does not setState",
    (tester) async {
      await settings.setEntrySecondaryActionsPlacement(
        EntrySecondaryActionsPlacement.floating,
      );
      platform.gate = Completer<void>();

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: EntrySecondaryActionsPlacementSelector()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text("More menu"));
      await tester.pump();

      // Leave the settings page before the write completes.
      await tester.pumpWidget(const SizedBox.shrink());
      platform.gate!.complete();

      expect(tester.takeException(), isNull);
      expect(
        settings.entrySecondaryActionsPlacement,
        EntrySecondaryActionsPlacement.overflow,
      );
    },
  );
}
