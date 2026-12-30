import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/translate/proton_web_page.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _FakeInAppWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    return _FakeInAppWebViewWidget(params);
  }
}

class _FakeInAppWebViewWidget extends PlatformInAppWebViewWidget {
  // ignore: use_super_parameters
  _FakeInAppWebViewWidget(PlatformInAppWebViewWidgetCreationParams params)
    : super.implementation(params);

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) {
    throw UnimplementedError();
  }

  @override
  void dispose() {}
}

void main() {
  testWidgets("a silent WebView times out on first load and retry", (
    tester,
  ) async {
    InAppWebViewPlatform.instance = _FakeInAppWebViewPlatform();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ProtonWebPage(text: "Hello", from: "en", to: "fa"),
      ),
    );
    final l = AppLocalizations.of(tester.element(find.byType(ProtonWebPage)))!;
    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.pump(const Duration(seconds: 44));
      expect(find.text(l.retry), findsNothing);
      expect(find.byType(InAppWebView), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(l.protonWebFailed), findsOneWidget);
      expect(find.byType(InAppWebView), findsNothing);
      await tester.tap(find.text(l.retry));
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
