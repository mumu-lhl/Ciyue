import "dart:convert";
import "dart:io";

import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/image_ocr/image_ocr_page.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel("org.eu.mumulhl.ciyue");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory tempDir;
  late String previewPath;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync("ciyue_image_ocr_page_test");
    previewPath = "${tempDir.path}/preview.png";
    File(previewPath).writeAsBytesSync(
      base64Decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==",
      ),
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets("retries recognition after returning from the model store", (
    tester,
  ) async {
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      if (calls == 1) {
        throw PlatformException(code: "no_model");
      }
      return {
        "previewPath": previewPath,
        "width": 100,
        "height": 100,
        "tokens": [],
      };
    });

    final router = GoRouter(
      initialLocation: "/image_ocr",
      routes: [
        GoRoute(
          path: "/image_ocr",
          builder: (context, state) =>
              const ImageOcrPage(imagePath: "/tmp/photo.jpg"),
        ),
        GoRoute(
          path: "/store",
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.pop(),
              child: const Text("leave store"),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("No OCR model"), findsOneWidget);
    await tester.tap(find.text("Manage models"));
    await tester.pumpAndSettle();
    expect(find.text("leave store"), findsOneWidget);

    await tester.tap(find.text("leave store"));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text("No OCR model"), findsNothing);
    expect(find.text("No text was found in this image."), findsOneWidget);
  });

  testWidgets("translate mode returns the full recognized text", (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      return {
        "previewPath": previewPath,
        "width": 100,
        "height": 100,
        "text": "Hello, world!\nSecond line.",
        "tokens": [
          {
            "text": "Hello",
            "left": 1,
            "top": 2,
            "right": 30,
            "bottom": 12,
            "polygon": [],
            "lineIndex": 0,
            "order": 0,
            "hasWhitespaceBefore": false,
          },
        ],
      };
    });

    String? returned;
    final router = GoRouter(
      initialLocation: "/entry",
      routes: [
        GoRoute(
          path: "/entry",
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () async {
                returned = await context.push<String>(
                  "/image_ocr?mode=translate",
                  extra: "/tmp/photo.jpg",
                );
              },
              child: const Text("start"),
            ),
          ),
        ),
        GoRoute(
          path: "/image_ocr",
          builder: (context, state) {
            final extra = state.extra;
            final translate = state.uri.queryParameters["mode"] == "translate";
            return ImageOcrPage(
              imagePath: extra is String ? extra : null,
              mode: translate ? ImageOcrMode.translate : ImageOcrMode.lookup,
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text("start"));
    await tester.pumpAndSettle();

    expect(find.text("Image text"), findsOneWidget);
    expect(find.text("Use text"), findsOneWidget);
    await tester.tap(find.text("Use text"));
    await tester.pumpAndSettle();

    expect(returned, "Hello, world!\nSecond line.");
  });
}
