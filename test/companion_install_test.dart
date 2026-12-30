import "dart:async";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/android_speech.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/app_dropdown.dart";
import "package:ciyue/ui/pages/settings/audio.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:flutter_tts/flutter_tts.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

class _EmptyPrefs extends Fake implements SharedPreferencesWithCache {
  @override
  Future<void> setBool(String key, bool value) async {}

  @override
  Future<void> setString(String key, String value) async {}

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
  Future<int> setEngine(String engine) async => 1;

  @override
  Future<int> setPitch(double pitch) async => 1;

  @override
  Future<int> setSpeechRate(double rate) async => 1;

  @override
  Future<int> stop() async => 1;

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

  AppDropdown<String> dropdown(WidgetTester tester) {
    return tester.widget<AppDropdown<String>>(find.byType(AppDropdown<String>));
  }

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

  testWidgets("a successful refresh preserves the install error", (
    tester,
  ) async {
    await open(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => "failed",
    );
    await tester.tap(find.text("Download Persian voice (Gyro)"));
    await tester.pumpAndSettle();
    final error = AppLocalizations.of(tester.element(find.byType(TTSEngines)))!
        .ttsEngineError;
    expect(find.text(error), findsOneWidget);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text(error), findsOneWidget);
  });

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
    expect(dropdown(tester).onChanged, isNull);
    final buttons = find.byWidgetPredicate((w) => w is TextButton);
    Iterable<TextButton> all() => tester.widgetList<TextButton>(buttons);
    expect(all().where((b) => b.onPressed == null), hasLength(2));
    speech.languages = Future.value(["en", "fa"]);
    result.complete("installed");
    await tester.pumpAndSettle();
    expect(all().where((b) => b.onPressed == null), isEmpty);
    expect(dropdown(tester).onChanged, isNotNull);
    final add = find.byIcon(Icons.add);
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text("fa"), findsOneWidget);
  });

  testWidgets("only explicit confirmation replaces the voice", (tester) async {
    await open(tester);
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == "install" ? "conflict:17:old" : "installed";
    });
    final download = find.text("Download Persian voice (Gyro)");
    await tester.tap(download);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(calls, hasLength(1));
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(calls, hasLength(2));
    await tester.tap(find.text("Replace voice"));
    await tester.pumpAndSettle();
    expect(calls, hasLength(3));
    expect(calls.last.method, "replace");
    expect(calls.last.arguments, {
      "model": "fa_IR-gyro-medium",
      "previous": "17:old",
    });
  });

  testWidgets("resume shows the first installed language", (tester) async {
    await open(tester);
    settings.ttsLanguage = null;
    speech.languages = Future.value([]);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text("fa"), findsNothing);
    speech.languages = Future.value(["fa"]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text("fa"), findsOneWidget);
  });

  testWidgets("late refresh cannot overwrite another engine", (tester) async {
    await open(tester);
    final pending = Completer<List<String>>();
    speech.languages = pending.future;
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    speech.languages = Future.value(["de"]);
    dropdown(tester).onChanged!("other");
    await tester.pumpAndSettle();
    expect(ttsLanguages, ["de"]);
    speech.languages = Future.value(["en-US"]);
    dropdown(tester).onChanged!(companionPackage);
    await tester.pumpAndSettle();
    expect(settings.ttsEngine, companionPackage);
    pending.complete(["fa"]);
    await tester.pumpAndSettle();
    expect(ttsLanguages, ["en-US"]);
  });
}
