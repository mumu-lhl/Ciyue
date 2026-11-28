import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/app_router.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/main.dart" as app;
import "package:ciyue/models/dictionary_lookup.dart";
import "package:ciyue/models/translation_result.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/ui/pages/main/main.dart";
import "package:ciyue/ui/pages/translate/translate_page.dart";
import "package:ciyue/utils.dart";
import "package:ciyue/viewModels/translate_view_model.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;

const _screenshotLocale = String.fromEnvironment(
  "SCREENSHOT_LOCALE",
  defaultValue: "en-US",
);

bool get _isZh => _screenshotLocale.startsWith("zh");

Future<String> _writeSampleStarDict(Directory dir) async {
  final sampleDir = Directory(p.join(dir.path, "screenshot_sample_dict"));
  await sampleDir.create(recursive: true);
  final base = p.join(sampleDir.path, "ciyue_sample");

  final entries = <String, String>{
    "a": """
<div style="font-family: sans-serif; padding: 12px 16px; line-height: 1.55;">
  <h2 style="margin: 0 0 4px 0; color: #1a56db;">a</h2>
  <p style="margin: 0; color: #666;"><em>indefinite article</em> /ə, eɪ/</p>
  <p>一（个）；每一（个）。</p>
</div>
""",
    "ephemeral": """
<div style="font-family: sans-serif; padding: 12px 16px; line-height: 1.55;">
  <h2 style="margin: 0 0 4px 0; color: #1a56db;">ephemeral</h2>
  <p style="margin: 0; color: #666;"><em>adjective</em> /ɪˈfemərəl/</p>
  <p>短暂的；瞬息的；朝生暮死的。</p>
</div>
""",
    "flash": """
<div style="font-family: sans-serif; padding: 12px 16px; line-height: 1.55;">
  <h2 style="margin: 0 0 4px 0; color: #1a56db;">flash</h2>
  <p style="margin: 0; color: #666;"><em>noun, verb</em> /flæʃ/</p>
  <p>闪光；闪现；瞬间。</p>
</div>
""",
    "hello": """
<div style="font-family: sans-serif; padding: 10px 14px; line-height: 1.55; color: #222;">
  <div style="border: 1px solid #4a7c3a; border-radius: 8px; overflow: hidden; margin-bottom: 14px;">
    <div style="background: #3d6b2e; color: #fff; padding: 6px 12px; font-size: 13px; font-weight: 600;">
      <span style="background: #558b42; padding: 2px 8px; border-radius: 4px; margin-right: 6px;">Exclamation, Noun</span>
      <span style="background: #558b42; padding: 2px 8px; border-radius: 4px;">Hello!</span>
    </div>
    <div style="padding: 12px 14px; background: #fff;">
      <div style="display: flex; align-items: baseline; gap: 8px; flex-wrap: wrap;">
        <span style="display: inline-block; background: #2c4a6e; color: #fff; font-size: 11px; font-weight: 700; padding: 2px 6px; border-radius: 4px;">A1</span>
        <span style="font-size: 24px; font-weight: 700; color: #1b6ec2;">hello</span>
        <span style="font-style: italic; color: #b45309; font-size: 15px;">exclamation, noun</span>
      </div>
      <div style="margin-top: 6px; font-size: 15px;">
        <span style="color: #1b6ec2; margin-right: 12px;">🔊 /həˈləʊ/</span>
        <span style="color: #c93b2b;">🔊 /həˈloʊ/</span>
      </div>
      <div style="margin-top: 8px; font-size: 14px; color: #444;">
        (also <span style="color: #1b6ec2;">hullo</span> <span style="color: #b91c1c;">especially in British English 尤用于英式英语</span>)<br/>
        (<span style="color: #b91c1c;">British English also 英式英语也作</span> <span style="color: #1b6ec2;">hallo</span>)<br/>
        (plural <span style="color: #1b6ec2;">hellos</span>, <span style="color: #1b6ec2;">hullos</span>, <span style="color: #1b6ec2;">hallos</span>)
      </div>
    </div>
  </div>

  <div style="margin-bottom: 14px;">
    <div style="font-size: 15px; margin-bottom: 8px;">
      <span style="color: #c93b2b; font-weight: 700; margin-right: 6px;">1</span>
      <span style="display: inline-block; background: #2c4a6e; color: #fff; font-size: 11px; font-weight: 700; padding: 1px 5px; border-radius: 3px; margin-right: 6px;">A1</span>
      <span>A friendly word used to greet someone or start a conversation.</span>
    </div>
    <div style="background: #ccfbf1; color: #0f766e; padding: 6px 10px; border-radius: 4px; font-size: 14px; margin-bottom: 10px;">
      用于打招呼或开始交谈：你好，嗨。
    </div>
    <ul style="list-style: none; padding-left: 10px; margin: 0; font-size: 14px; color: #374151;">
      <li style="margin-bottom: 8px;">
        <div>🔊 <em>Hello, it's lovely to see you!</em></div>
        <div style="color: #6b7280; padding-left: 20px;">你好，很高兴见到你！</div>
      </li>
      <li style="margin-bottom: 8px;">
        <div>🔊 <em>She waved and said hello.</em></div>
        <div style="color: #6b7280; padding-left: 20px;">她挥手打了个招呼。</div>
      </li>
      <li style="margin-bottom: 8px;">
        <div>🔊 <em>Hello! Welcome to our library.</em></div>
        <div style="color: #6b7280; padding-left: 20px;">你好！欢迎来到我们的图书馆。</div>
      </li>
      <li style="margin-bottom: 8px;">
        <div>🔊 <em>We said hello to our new neighbors.</em></div>
        <div style="color: #6b7280; padding-left: 20px;">我们向新邻居问好。</div>
      </li>
    </ul>
  </div>

  <div style="border-left: 3px solid #3b82f6; padding-left: 10px; margin: 12px 0; color: #1d4ed8; font-size: 14px; font-weight: 600;">
    ⊕ More About 补充说明 <span style="color: #15803d;">greetings</span>
  </div>

  <div style="font-size: 15px;">
    <span style="color: #c93b2b; font-weight: 700; margin-right: 6px;">2</span>
    <span>Also used to attract someone's attention.</span>
    <div>也可用于引起他人的注意。</div>
  </div>
</div>
""",
    "serendipity": """
<div style="font-family: sans-serif; padding: 12px 16px; line-height: 1.55;">
  <h2 style="margin: 0 0 4px 0; color: #1a56db;">serendipity</h2>
  <p style="margin: 0; color: #666;"><em>noun</em> /ˌserənˈdɪpəti/</p>
  <p>意外发现珍奇事物的本领；机缘巧合；意外惊喜。</p>
</div>
""",
    "world": """
<div style="font-family: sans-serif; padding: 12px 16px; line-height: 1.55;">
  <h2 style="margin: 0 0 4px 0; color: #1a56db;">world</h2>
  <p style="margin: 0; color: #666;"><em>noun</em> /wɜːld/ /wɜːrld/</p>
  <p>世界；地球；界，领域。</p>
</div>
""",
  };

  final dictBuilder = BytesBuilder();
  final idxBuilder = BytesBuilder();
  final sortedKeys = entries.keys.toList()..sort();

  for (final key in sortedKeys) {
    final keyBytes = utf8.encode(key);
    final bodyBytes = utf8.encode(entries[key]!);
    final offset = dictBuilder.length;
    final length = bodyBytes.length;

    idxBuilder.add(keyBytes);
    idxBuilder.addByte(0);
    idxBuilder.add(
      Uint8List(4)..buffer.asByteData().setUint32(0, offset, Endian.big),
    );
    idxBuilder.add(
      Uint8List(4)..buffer.asByteData().setUint32(0, length, Endian.big),
    );
    dictBuilder.add(bodyBytes);
  }

  final idxBytes = idxBuilder.toBytes();
  await File("$base.dict").writeAsBytes(dictBuilder.toBytes(), flush: true);
  await File("$base.idx").writeAsBytes(idxBytes, flush: true);
  await File("$base.ifo").writeAsString(
    "StarDict's dict ifo file\n"
    "version=2.4.2\n"
    "bookname=Ciyue En-Cn Dictionary\n"
    "wordcount=${entries.length}\n"
    "idxfilesize=${idxBytes.length}\n"
    "sametypesequence=h\n"
    "description=Built-in sample dictionary for Ciyue screenshots.\n",
    flush: true,
  );

  return base;
}

Future<void> _resetAndSeedSampleData() async {
  for (final dict in dictManager.dicts.values) {
    await dict.close();
  }
  dictManager.dicts.clear();
  dictManager.dictIds = [];
  dictManager.groups = [];

  await prefs.setString("language", _isZh ? "zh" : "en");
  await prefs.setString("themeMode", "light");
  await prefs.setBool("enableDynamicColor", false);
  await prefs.setInt("themeSeedColor", Colors.blue.toARGB32());
  await prefs.setBool("autoUpdate", false);
  await prefs.setBool("enableHistory", true);
  await prefs.setBool("autoFocusSearch", false);
  await TranslationSourcesConfig.saveEnabled(["google", "yandexFree"]);
  await TranslationSourcesConfig.saveOrder(["google", "yandexFree"]);
  settings.language = _isZh ? "zh" : "en";
  settings.themeMode = ThemeMode.light;
  await settings.setEnableDynamicColor(false);
  await settings.setThemeSeedColor(Colors.blue);
  settings.autoUpdate = false;
  settings.enableHistory = true;
  settings.autoFocusSearch = false;
  settings.dictionarySwitchStyle = DictionarySwitchStyle.tag;

  // Seed sample dictionary.
  final dbDir = await databaseDirectory();
  final dictPath = await _writeSampleStarDict(dbDir);
  final dictId = await dictionaryListDao.add(
    dictPath,
    "Ciyue En-Cn Dictionary",
    type: DictionaryType.stardict,
  );
  final groupId = await dictGroupDao.addGroup("Sample", [dictId]);
  await prefs.setInt("currentDictionaryGroupId", groupId);
  await initGroup();
  await dictManager.dicts[dictId]?.waitForLoading();

  // Seed history (most recent appears first).
  for (final word in ["hello", "world", "serendipity", "ephemeral", "flash"]) {
    await historyDao.addHistory(word);
  }

  // Seed wordbook entries.
  for (final word in ["hello", "world", "ephemeral", "serendipity"]) {
    await wordbookDao.addWord(word);
  }

  // Offline deterministic translation mock.
  AiTranslateViewModel.debugTranslateOverride =
      ({
        required String sourceId,
        required String text,
        required String sourceLanguage,
        required String targetLanguage,
      }) async {
        if (_isZh) {
          return TranslationResult(
            text: sourceId == "google"
                ? "Ciyue is a cross-platform dictionary app with Android/Windows/Linux/macOS support"
                : "Ciyue is a cross-platform dictionary application supporting Android/Windows/Linux/macOS",
            detectedLanguage: "zh",
          );
        }
        return TranslationResult(
          text: sourceId == "google"
              ? "Ciyue是一款mdict词典应用程序，支持Android/Windows/Linux/macOS"
              : "Ciyue是一个mdict字典应用程序，支持Android/Windows/Linux/macOS",
          detectedLanguage: "en",
        );
      };
}

const _screenshotOutDir = String.fromEnvironment("SCREENSHOT_OUT_DIR");

Future<void> _captureScreenshot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  if (Platform.isLinux) {
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    final window = await tester.runAsync(_linuxWindowId);
    final outDir = _screenshotOutDir.isNotEmpty
        ? _screenshotOutDir
        : "metadata/$_screenshotLocale/images/phoneScreenshots";
    await Directory(outDir).create(recursive: true);
    final file = File(p.join(outDir, "$name.png"));
    final result = await tester.runAsync(
      () => Process.run("import", ["-window", window!, file.path]),
    );
    if (result == null || result.exitCode != 0) {
      throw StateError("Window capture failed: ${result?.stderr}");
    }
    return;
  }
  await binding.takeScreenshot(name);
}

Future<String> _linuxWindowId() async {
  final result = await Process.run("xdotool", [
    "search",
    "--onlyvisible",
    "--pid",
    "$pid",
    "--class",
    "ciyue",
  ]);
  final ids = (result.stdout as String).trim().split(RegExp(r"\s+"));
  if (result.exitCode != 0 || ids.length != 1 || ids.single.isEmpty) {
    throw StateError("Cannot identify the Ciyue X11 window: ${result.stderr}");
  }
  return ids.single;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("capture Ciyue screenshots", (WidgetTester tester) async {
    if (!Platform.isLinux ||
        Platform.environment["CIYUE_SCREENSHOT_ISOLATED"] != "1" ||
        (Platform.environment["XDG_DATA_HOME"] ?? "").isEmpty ||
        (Platform.environment["XDG_CONFIG_HOME"] ?? "").isEmpty) {
      throw StateError(
        "Screenshot capture requires isolated Linux XDG directories; use tools/capture_screenshots.sh.",
      );
    }
    final tempRoot = await Directory.systemTemp.resolveSymbolicLinks();
    for (final variable in ["XDG_DATA_HOME", "XDG_CONFIG_HOME"]) {
      final directory = Directory(Platform.environment[variable]!);
      if (!directory.isAbsolute || !await directory.exists()) {
        throw StateError("$variable must be an existing absolute directory.");
      }
      final resolved = await directory.resolveSymbolicLinks();
      if (!p.isWithin(tempRoot, resolved)) {
        throw StateError(
          "$variable must be inside the system temporary directory.",
        );
      }
      await for (final entity in directory.list(
        recursive: true,
        followLinks: false,
      )) {
        final name = p.basename(entity.path);
        if (entity is Link ||
            name.contains(".sqlite") ||
            name == "shared_preferences.json") {
          throw StateError(
            "$variable contains existing application data: ${entity.path}",
          );
        }
      }
    }
    if (_screenshotOutDir.isEmpty) {
      throw StateError(
        "SCREENSHOT_OUT_DIR must be set to a staging directory.",
      );
    }
    addTearDown(() => AiTranslateViewModel.debugTranslateOverride = null);
    app.main(const ["--no-tts"]);

    // Wait until initialization finishes and navigator mounts.
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (navigatorKey.currentContext != null) {
        break;
      }
    }
    expect(navigatorKey.currentContext, isNotNull);

    await _resetAndSeedSampleData();

    final context = navigatorKey.currentContext!;
    final container = ProviderScope.containerOf(context, listen: false);
    container.read(homeModelProvider).update();
    await container.read(historyModelProvider).loadHistory();
    container.read(wordbookModelProvider).refreshLists();
    await container.read(wordbookModelProvider).loadTotalWordCount();
    refreshAll();

    final window = await tester.runAsync(_linuxWindowId);
    final resize = await tester.runAsync(
      () => Process.run("xdotool", [
        "windowsize",
        "--sync",
        window!,
        "420",
        "800",
      ]),
    );
    if (resize == null || resize.exitCode != 0) {
      throw StateError("Window resize failed: ${resize?.stderr}");
    }
    // Dismiss any startup dialog.
    await tester.pump(const Duration(milliseconds: 500));
    if (Navigator.of(navigatorKey.currentContext!).canPop()) {
      Navigator.of(navigatorKey.currentContext!).pop();
      await tester.pump(const Duration(milliseconds: 500));
    }

    // 1. Home
    MainPage.setScreenIndex(0);
    await tester.pump(const Duration(milliseconds: 500));
    await _captureScreenshot(binding, tester, "1");

    // 2. Translate
    MainPage.setScreenIndex(1);
    await tester.pump(const Duration(milliseconds: 400));

    final sampleText = _isZh
        ? "词悦是一款支持 Android/Windows/Linux/macOS 的跨平台词典应用"
        : "Ciyue is a mdict dictionary app with Android/Windows/Linux/macOS support";
    await tester.enterText(find.byType(TextField).first, sampleText);
    await tester.pump(const Duration(milliseconds: 500));

    // Switch target language from default (en -> zh, or zh -> en).
    await tester.tap(
      find.descendant(
        of: find.byType(AiTranslatePage),
        matching: find.byIcon(Icons.swap_horiz),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    // Tap the Translate button.
    final translateBtn = find.byType(FilledButton).first;
    await tester.tap(translateBtn);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 600));
    await _captureScreenshot(binding, tester, "2");

    // 3. Word Book
    MainPage.setScreenIndex(2);
    await tester.pump(const Duration(milliseconds: 500));
    await _captureScreenshot(binding, tester, "3");

    // 4. Settings
    MainPage.setScreenIndex(3);
    await tester.pump(const Duration(milliseconds: 500));
    await _captureScreenshot(binding, tester, "4");

    // 5. Word Display ("hello")
    unawaited(router.push("/word/hello"));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(InAppWebView), findsOneWidget);
    await _captureScreenshot(binding, tester, "5");
  });
}
