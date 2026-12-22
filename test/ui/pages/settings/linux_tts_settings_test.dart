import "dart:async";
import "dart:typed_data";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/linux_tts.dart";
import "package:ciyue/services/linux_tts_driver.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/app_dropdown.dart";
import "package:ciyue/ui/pages/settings/audio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

/// Fake Linux TTS driver: no processes or audio.
class _FakeLinuxTtsDriver implements LinuxTtsDriver {
  LinuxTtsAvailability availability = const LinuxTtsAvailability(
    ssip: true,
    espeak: true,
  );
  List<LinuxVoice> voiceList = [];
  List<String> languageList = [];
  Completer<List<LinuxVoice>>? voicesCompleter;
  int detectCalls = 0;
  int languageRefreshCalls = 0;
  String? lastVoicesLanguage;
  bool? lastLanguagesRefresh;

  @override
  Future<LinuxTtsAvailability> detect({bool refresh = false}) async {
    detectCalls++;
    return availability;
  }

  @override
  Future<List<String>> languages({bool refresh = false}) async {
    languageRefreshCalls++;
    lastLanguagesRefresh = refresh;
    return languageList;
  }

  @override
  Future<List<LinuxVoice>> voices({String? language}) async {
    lastVoicesLanguage = language;
    final completer = voicesCompleter;
    if (completer != null) return completer.future;
    return voiceList;
  }

  @override
  Future<SsipSpeakResult> speak(
    String text, {
    String? language,
    double? rate,
    double? pitch,
    String? voice,
  }) async => SsipSpeakResult.success(null);

  @override
  Future<void> stop() async {}

  @override
  Future<Uint8List?> synthesizeWav(
    String text, {
    String? language,
    String? voice,
    double? rate,
    double? pitch,
  }) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
  });

  late _FakeLinuxTtsDriver fake;

  setUp(() {
    fake = _FakeLinuxTtsDriver();
    linuxTtsDriverOverride = fake;
    ttsLanguages.clear();
    settings.ttsLanguage = "en";
    settings.linuxTtsVoice = null;
  });

  tearDown(() {
    linuxTtsDriverOverride = null;
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale("en"),
          home: const Scaffold(body: LinuxTtsSettings()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("shows backend status and voice picker", (tester) async {
    fake.voiceList = [
      const LinuxVoice(
        id: "English_(America)",
        language: "en-us",
        variant: "--/M",
        displayName: "English_(America) (en-us)",
      ),
      const LinuxVoice(
        id: "English_(Great_Britain)",
        language: "en-gb",
        variant: "--/M",
        displayName: "English_(Great_Britain) (en-gb)",
      ),
    ];

    await pumpSettings(tester);

    expect(fake.detectCalls, 1);
    expect(fake.lastVoicesLanguage, "en");
    expect(
      find.text("Available backends: Speech Dispatcher, espeak-ng"),
      findsOneWidget,
    );
    expect(find.text("Default voice"), findsOneWidget);

    await tester.tap(find.byType(AppDropdown<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("English_(America) (en-us)").last);
    await tester.pumpAndSettle();
    expect(settings.linuxTtsVoice, "English_(America)");
    expect(prefs.getString("linuxTtsVoice"), "English_(America)");
    // The dropdown field itself must show the selected voice, not the
    // previous "Default voice" value.
    expect(find.text("English_(America) (en-us)"), findsOneWidget);
    expect(find.text("Default voice"), findsNothing);
  });

  testWidgets("shows the no-backend hint when nothing is detected", (
    tester,
  ) async {
    fake.availability = const LinuxTtsAvailability(ssip: false, espeak: false);

    await pumpSettings(tester);

    expect(find.textContaining("No TTS backend was found"), findsOneWidget);
    expect(find.text("Default voice"), findsOneWidget);
  });

  testWidgets("reloads voices on language change and drops stale voice", (
    tester,
  ) async {
    fake.voiceList = [
      const LinuxVoice(
        id: "English_(America)",
        language: "en-us",
        variant: "--/M",
        displayName: "English_(America) (en-us)",
      ),
    ];
    settings.ttsLanguage = "en";
    settings.linuxTtsVoice = "English_(America)";
    await pumpSettings(tester);
    expect(fake.lastVoicesLanguage, "en");

    fake.voiceList = [
      const LinuxVoice(
        id: "Chinese_(Mandarin)",
        language: "cmn",
        variant: "--/M",
        displayName: "Chinese_(Mandarin) (cmn)",
      ),
    ];
    settings.ttsLanguage = "cmn";
    settings.refresh();
    await tester.pumpAndSettle();

    expect(fake.lastVoicesLanguage, "cmn");
    expect(settings.linuxTtsVoice, isNull);
    await tester.tap(find.byType(AppDropdown<String?>));
    await tester.pumpAndSettle();
    expect(find.text("Chinese_(Mandarin) (cmn)"), findsOneWidget);
    expect(find.text("English_(America) (en-us)"), findsNothing);
  });

  testWidgets("refresh re-probes detection and reloads languages", (
    tester,
  ) async {
    fake.languageList = ["en-US", "cmn"];
    await pumpSettings(tester);
    expect(fake.detectCalls, 1);

    await tester.tap(find.text("Refresh voices"));
    await tester.pumpAndSettle();

    expect(fake.detectCalls, 2);
    expect(fake.lastLanguagesRefresh, isTrue);
    expect(ttsLanguages, ["cmn", "en-US"]);
  });

  testWidgets("keeps a valid saved voice beyond the display cap", (
    tester,
  ) async {
    fake.voiceList = [
      for (var i = 0; i < 51; i++)
        LinuxVoice(
          id: "Voice_$i",
          language: "en",
          variant: "--/M",
          displayName: "Voice $i",
        ),
    ];
    settings.ttsLanguage = "en";
    settings.linuxTtsVoice = "Voice_50";

    await pumpSettings(tester);

    expect(settings.linuxTtsVoice, "Voice_50");
    expect(find.text("Voice 50"), findsOneWidget);
    expect(find.text("Default voice"), findsNothing);
  });

  testWidgets("clears old voice options while the new language loads", (
    tester,
  ) async {
    fake.voiceList = [
      const LinuxVoice(
        id: "English_(America)",
        language: "en-us",
        variant: "--/M",
        displayName: "English_(America) (en-us)",
      ),
    ];
    settings.ttsLanguage = "en";
    settings.linuxTtsVoice = "English_(America)";
    await pumpSettings(tester);
    expect(find.text("English_(America) (en-us)"), findsOneWidget);

    final completer = Completer<List<LinuxVoice>>();
    fake.voicesCompleter = completer;
    settings.ttsLanguage = "cmn";
    settings.refresh();
    await tester.pump();
    await tester.pump();

    expect(fake.lastVoicesLanguage, "cmn");
    expect(find.text("English_(America) (en-us)"), findsNothing);
    final dropdown = tester.widget<AppDropdown<String?>>(
      find.byType(AppDropdown<String?>),
    );
    expect(dropdown.onChanged, isNull);

    fake.voicesCompleter = null;
    completer.complete([
      const LinuxVoice(
        id: "Chinese_(Mandarin)",
        language: "cmn",
        variant: "--/M",
        displayName: "Chinese_(Mandarin) (cmn)",
      ),
    ]);
    await tester.pumpAndSettle();
    expect(settings.linuxTtsVoice, isNull);
  });

  test("changing language clears the saved Linux voice", () async {
    settings.ttsLanguage = "en";
    await settings.setLinuxTtsVoice("English_(America)");

    await settings.setTTSLanguage("en");
    expect(settings.linuxTtsVoice, "English_(America)");
    expect(prefs.getString("linuxTtsVoice"), "English_(America)");

    await settings.setTTSLanguage("cmn");
    expect(settings.linuxTtsVoice, isNull);
    expect(prefs.getString("linuxTtsVoice"), isNull);
  });
}
