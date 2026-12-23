import "dart:async";
import "dart:typed_data";

import "package:ciyue/core/app_globals.dart" show prefs;
import "package:ciyue/services/dictionary_blocklist.dart";
import "package:ciyue/services/dictionary_dns.dart";
import "package:ciyue/services/dictionary_resources.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:path_provider/path_provider.dart";
import "package:url_launcher/url_launcher.dart";

/// Separate from local dictionary views. No entry scripts or native JS bridge.
class OnlineLookup extends StatefulWidget {
  const OnlineLookup({super.key, required this.uri});
  final Uri uri;
  @override
  State<OnlineLookup> createState() => _OnlineLookupState();
}

class _OnlineLookupState extends State<OnlineLookup> {
  static Future<DictionaryBlocklist?>? _shared;
  static Future<DictionaryBlocklist?> _openList() async {
    try {
      final list = DictionaryBlocklist(
        (await getApplicationSupportDirectory()).path,
      );
      await list.load();
      return list;
    } catch (_) {
      return null;
    }
  }

  late DictionaryDns dns;
  DictionaryResources? resources;
  DictionaryBlocklist? list;
  bool ready = false, updating = false;
  @override
  void initState() {
    super.initState();
    dns = DictionaryDns(
      mode: DictionaryDnsMode.restore(
        prefs.getString("dictionaryDnsMode"),
        prefs.getBool("dictionaryPlainDns") ?? false,
      ),
    );
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    final loaded = await (_shared ??= _openList());
    if (!mounted) return;
    list = loaded;
    _replaceFilter(dns.mode);
  }

  void _replaceFilter(DictionaryDnsMode mode) {
    resources?.close();
    dns.close();
    setState(() {
      dns = DictionaryDns(
        mode: mode,
        domains: list?.domains ?? const <String>{},
      );
      resources = DictionaryResources(widget.uri, dns.blocked);
      blocked = 0;
      offline = false;
      ready = true;
    });
  }

  Future<void> _choose(String option) async {
    final l = AppLocalizations.of(context)!;
    setState(() => updating = true);
    try {
      var mode = dns.mode;
      if (option == "update") {
        list ??= await _openList();
        if (list == null) throw StateError("No storage");
        await list!.update();
        _shared = Future.value(list);
      } else {
        mode = DictionaryDnsMode.values.byName(option);
        await prefs.setString("dictionaryDnsMode", mode.name);
      }
      if (!mounted) return;
      _replaceFilter(mode);
      if (option == "update") {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("${l.listUpdated} · ${list!.domains.length}")),
        );
      }
      try {
        await controller?.reload();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.error)));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(option == "update" ? l.listUpdateError : l.error),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => updating = false);
    }
  }

  int blocked = 0;
  bool offline = false;
  InAppWebViewController? controller;
  late final host = widget.uri.host;
  @override
  void dispose() {
    resources?.close();
    dns.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(host),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.shield_outlined),
            tooltip: "AdGuard DNS · ${l.dictionaryFilterNotice}",
            enabled: ready && !updating,
            onSelected: _choose,
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: "https",
                checked: dns.mode == DictionaryDnsMode.https,
                child: Text(l.dictionaryDoh),
              ),
              CheckedPopupMenuItem(
                value: "udp",
                checked: dns.mode == DictionaryDnsMode.udp,
                child: Text(l.dictionaryUdp),
              ),
              CheckedPopupMenuItem(
                value: "off",
                checked: dns.mode == DictionaryDnsMode.off,
                child: Text(l.dictionaryDnsOff),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: "update",
                child: Text(
                  "${l.updateLocalAds}\nHaGeZi Multi LIGHT · ${list?.domains.length ?? 0}",
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: MaterialLocalizations.of(context)
                .refreshIndicatorSemanticLabel,
            onPressed: () => controller?.reload(),
          ),
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: l.unfilteredBrowser,
            onPressed: () async {
              Uri target = widget.uri;
              try {
                final current = await controller?.getUrl();
                if (current != null &&
                    current.scheme == "https" &&
                    current.origin == widget.uri.origin) {
                  target = current;
                }
              } catch (_) {
                // The platform view may already have been disposed.
              }
              if (!context.mounted) return;
              try {
                if (await launchUrl(
                  target,
                  mode: LaunchMode.externalApplication,
                )) {
                  return;
                }
              } catch (_) {}
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(l.error)));
              }
            },
          ),
        ],
      ),
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  if (updating) const LinearProgressIndicator(),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      dns.mode == DictionaryDnsMode.off
                          ? "${l.dictionaryDnsOff} · ${l.blockedRequests} $blocked"
                          : offline
                          ? l.dnsUnavailable
                          : "AdGuard ${dns.mode == DictionaryDnsMode.udp ? "UDP" : "DoH"} · ${l.blockedRequests} $blocked",
                    ),
                  ),
                  Expanded(
                    child: InAppWebView(
                      initialUrlRequest: URLRequest(
                        url: WebUri(widget.uri.toString()),
                      ),
                      initialSettings: InAppWebViewSettings(
                        javaScriptBridgeEnabled: false,
                        allowFileAccess: false,
                        allowContentAccess: false,
                        thirdPartyCookiesEnabled: false,
                        useShouldOverrideUrlLoading: true,
                        useShouldInterceptRequest: true,
                        mixedContentMode:
                            MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
                      ),
                      onWebViewCreated: (c) => controller = c,
                      shouldOverrideUrlLoading: (_, action) async {
                        final url = action.request.url;
                        if (url == null ||
                            url.scheme != "https" ||
                            (action.isForMainFrame &&
                                url.origin != widget.uri.origin)) {
                          return NavigationActionPolicy.CANCEL;
                        }
                        return NavigationActionPolicy.ALLOW;
                      },
                      shouldInterceptRequest: (_, request) async {
                        final url = request.url;
                        final loader = resources;
                        final empty = WebResourceResponse(
                          data: Uint8List(0),
                          contentType: "text/plain",
                        );
                        if (loader == null ||
                            !mounted ||
                            url.scheme != "https") {
                          return empty;
                        }
                        if (request.isForMainFrame == true) {
                          return DictionaryResources.permitted(url, widget.uri)
                              ? null
                              : empty;
                        }
                        final result = await loader.load(
                          url,
                          request.method ?? "GET",
                          request.headers ?? const {},
                        );
                        if (!mounted || loader != resources) return empty;
                        if (result == null || offline != dns.unavailable) {
                          setState(() {
                            if (result == null) blocked++;
                            offline = dns.unavailable;
                          });
                        }
                        if (result == null) return empty;
                        return WebResourceResponse(
                          data: result.data,
                          contentType: result.mime,
                          contentEncoding: result.encoding,
                          headers: result.headers,
                          statusCode: 200,
                          reasonPhrase: "OK",
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
