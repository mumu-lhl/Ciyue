import "dart:async";

import "package:ciyue/services/proton_translate.dart";
import "package:ciyue/services/proton_web.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:material_ui/material_ui.dart";

class ProtonWebPage extends StatefulWidget {
  const ProtonWebPage({
    super.key,
    required this.text,
    required this.from,
    required this.to,
  });

  final String text, from, to;

  @override
  State<ProtonWebPage> createState() => _ProtonWebPageState();
}

class _ProtonWebPageState extends State<ProtonWebPage> {
  int generation = 0;
  int attempt = 0;
  bool failed = false;
  bool loading = true;
  bool submitted = false;
  bool discardView = false;

  Timer? timeout;

  @override
  void initState() {
    super.initState();
    startLoadTimeout();
  }

  // WebView can stall before onLoadStart. Bound the entire attempt, including
  // platform view creation, without extending the deadline on redirects.
  void startLoadTimeout() {
    timeout?.cancel();
    timeout = Timer(const Duration(seconds: 45), () {
      if (mounted && loading && !failed) showFailure(discard: true);
    });
  }

  @override
  void dispose() {
    timeout?.cancel();
    super.dispose();
  }

  Future<void> fill(InAppWebViewController controller, int id) async {
    if (submitted || widget.text.trim().isEmpty) {
      setState(() => loading = false);
      return;
    }
    final script = protonFormScript(widget.text, widget.from, widget.to);
    for (var i = 0; i < 60; i++) {
      if (!mounted || generation != id) return;
      try {
        final status = await controller.evaluateJavascript(source: script);
        if (!mounted || generation != id) return;
        if (status == "done") {
          submitted = true;
          setState(() => loading = false);
          return;
        }
        if (status != "wait") break;
      } catch (_) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    if (mounted && generation == id) showFailure();
  }

  void showFailure({bool discard = false}) {
    timeout?.cancel();
    generation++;
    setState(() {
      loading = false;
      failed = true;
      discardView = discardView || discard;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final current = attempt;
    return Scaffold(
      appBar: AppBar(title: Text(l.protonWeb)),
      body: SafeArea(
        child: Column(
          children: [
            if (loading) const LinearProgressIndicator(),
            if (failed)
              ListTile(
                title: Text(l.protonWebFailed),
                trailing: TextButton(
                  onPressed: () => setState(() {
                    generation++;
                    attempt++;
                    submitted = false;
                    discardView = false;
                    failed = false;
                    loading = true;
                    startLoadTimeout();
                  }),
                  child: Text(l.retry),
                ),
              ),
            if (!discardView)
              Expanded(
                child: InAppWebView(
                  key: ValueKey(attempt),
                  initialUrlRequest: URLRequest(
                    url: WebUri(protonWeb.toString()),
                  ),
                  initialSettings: InAppWebViewSettings(
                    javaScriptBridgeEnabled: false,
                    useOnRenderProcessGone: true,
                    allowFileAccess: false,
                    allowContentAccess: false,
                    thirdPartyCookiesEnabled: false,
                    useShouldOverrideUrlLoading: true,
                    mixedContentMode:
                        MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
                  ),
                  shouldOverrideUrlLoading: (_, action) async {
                    final url = action.request.url;
                    if (url == null ||
                        url.scheme != "https" ||
                        (action.isForMainFrame && !isProtonPage(url))) {
                      return NavigationActionPolicy.CANCEL;
                    }
                    return NavigationActionPolicy.ALLOW;
                  },
                  // Android terminates the host app for an unhandled renderer
                  // exit. Discard the dead view and wait for an explicit retry.
                  onRenderProcessGone: (_, _) {
                    if (!mounted || current != attempt) return;
                    showFailure(discard: true);
                  },
                  onLoadStart: (_, _) {
                    if (!mounted || current != attempt || failed) return;
                    generation++;
                    if (loading && timeout?.isActive != true) {
                      startLoadTimeout();
                    }
                  },
                  onLoadStop: (controller, url) async {
                    if (!mounted || current != attempt || failed) return;
                    timeout?.cancel();
                    if (url == null || !isProtonPage(url)) {
                      showFailure();
                      return;
                    }
                    final id = ++generation;
                    await fill(controller, id).timeout(
                      const Duration(seconds: 30),
                      onTimeout: () {
                        if (mounted && generation == id) showFailure();
                      },
                    );
                  },
                  onReceivedError: (_, request, _) {
                    if (mounted &&
                        current == attempt &&
                        request.isForMainFrame == true) {
                      showFailure();
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
