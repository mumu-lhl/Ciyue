import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/android_speech.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/audio.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:flutter_tts/flutter_tts.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

class _EmptyPrefs extends Fake implements SharedPreferencesWithCache {
  @override
  bool? getBool(String key) => null;

  @override
  int? getInt(String key) => null;

  @override
  double? getDouble(String key) => null;

  @override
  String? getString(String key) => null;

  @override
  List<String>? getStringList(String key) => null;
}

class _Speech extends Fake implements FlutterTts {
  late Future<List<String>> languages;

  @override
  Future<List<String>> get getEngines async => [companionPackage, "other"];

  @override
  Future<List<String>> get getLanguages => languages;
}

void main() {
  final speech = _Speech();
  const channel = MethodChannel("ciyue/voiceInstall");

  setUpAll(() {
    prefs = _EmptyPrefs();
    flutterTts = speech;
  });

  Future<void> open(WidgetTester tester) async {
    settings.ttsEngine = companionPackage;
    settings.ttsLanguage = "en";
    speech.languages = Future.value(["en"]);
    ttsLanguages.clear();
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(children: [TTSEngines(), TTSLanguages()]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("new voice appears without switching engines", (tester) async {
    await open(tester);
    final result = Completer<String>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) {
      expect(call.arguments, "fa_IR-gyro-medium");
      return result.future;
    });
    await tester.tap(find.text("Download Persian voice (Gyro)"));
    await tester.pump();
    final buttons = find.byWidgetPredicate((w) => w is TextButton);
    Iterable<TextButton> all() => tester.widgetList<TextButton>(buttons);
    expect(all().where((b) => b.onPressed == null), hasLength(2));
    speech.languages = Future.value(["en", "fa"]);
    result.complete("installed");
    await tester.pumpAndSettle();
    expect(all().where((b) => b.onPressed == null), isEmpty);
    final add = find.byIcon(Icons.add);
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text("fa"), findsOneWidget);
  });

  testWidgets("late refresh cannot overwrite another engine", (tester) async {
    await open(tester);
    final pending = Completer<List<String>>();
    speech.languages = pending.future;
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    settings.ttsEngine = "other";
    ttsLanguages
      ..clear()
      ..add("de");
    pending.complete(["fa"]);
    await tester.pumpAndSettle();
    expect(ttsLanguages, ["de"]);
  });
}
