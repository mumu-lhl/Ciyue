import "dart:async";

import "package:ciyue/services/conversation.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:permission_handler/permission_handler.dart";

class PeerPanel extends StatefulWidget {
  const PeerPanel({
    super.key,
    required this.sdk,
    required this.busy,
    required this.onReplay,
    required this.onConnected,
  });
  final int sdk;
  final bool busy;
  final void Function(String, String) onReplay;
  final ValueChanged<bool> onConnected;
  @override
  PeerPanelState createState() => PeerPanelState();
}

class PeerPanelState extends State<PeerPanel>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin<PeerPanel> {
  @override
  bool get wantKeepAlive => true;

  static const channel = MethodChannel("ciyue/conversation");
  String? peer, received;
  bool connected = false;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) disconnect();
  }

  @override
  void dispose() {
    revision++;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(channel.invokeMethod<void>("peerClose"));
    super.dispose();
  }

  void disconnect() {
    revision++;
    unawaited(channel.invokeMethod<void>("peerClose"));
    if (peer == null) return;
    setState(() {
      peer = null;
      received = null;
      connected = false;
    });
    widget.onConnected(false);
  }

  void notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void message(String value) {
    if (peer == null) return;
    if (value == "closed") {
      disconnect();
      notice(AppLocalizations.of(context)!.conversationPeerError);
    } else if (value == "connected") {
      setState(() => connected = true);
      widget.onConnected(true);
    } else if (connected &&
        ConversationPair.targets.keys.any(
          (code) => value.startsWith("$code:"),
        )) {
      setState(() => received = value);
    }
  }

  Future<void> send(String text, String language) async {
    if (!connected) return;
    final id = revision;
    final l = AppLocalizations.of(context)!;
    final frame = "$language:$text";
    if (frame.length > 8003) {
      notice(l.conversationPeerLength);
      return;
    }
    try {
      await channel
          .invokeMethod<void>("peerSend", frame)
          .timeout(const Duration(seconds: 10));
      if (mounted && id == revision) notice(l.conversationSent);
    } catch (_) {
      if (mounted && id == revision) {
        disconnect();
        notice(l.conversationPeerError);
      }
    }
  }

  Future<void> connect(bool host) async {
    final id = ++revision;
    final l = AppLocalizations.of(context)!;
    try {
      if (widget.sdk >= 31 &&
          !await Permission.bluetoothConnect.request().isGranted) {
        throw StateError("permission");
      }
      if (!mounted || id != revision) return;
      final devices = await channel.invokeMapMethod<String, String>(
        "peerDevices",
      );
      if (!mounted || id != revision) return;
      if (devices == null || devices.isEmpty) throw StateError("pairing");
      final address = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final d in devices.entries)
                ListTile(
                  title: Text(d.value),
                  subtitle: Text(d.key),
                  onTap: () => Navigator.pop(ctx, d.key),
                ),
            ],
          ),
        ),
      );
      if (!mounted || id != revision || address == null) return;
      setState(() => peer = devices[address]);
      await channel.invokeMethod<void>(host ? "peerHost" : "peerJoin", address);
    } catch (_) {
      if (mounted && id == revision) {
        disconnect();
        notice(l.conversationPeerError);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = AppLocalizations.of(context)!;
    final data = received;
    return Column(
      children: [
        ExpansionTile(
          leading: Icon(
            connected ? Icons.bluetooth_connected : Icons.bluetooth,
          ),
          title: Text(l.conversationPeer),
          subtitle: peer == null
              ? null
              : Text(
                  "${connected ? l.conversationConnected : l.conversationWaiting} · $peer",
                ),
          children: [
            Text(l.conversationPeerHelp),
            if (peer == null)
              Wrap(
                children: [
                  TextButton(
                    onPressed: widget.busy || widget.sdk == 0
                        ? null
                        : () => connect(true),
                    child: Text(l.conversationHost),
                  ),
                  TextButton(
                    onPressed: widget.busy || widget.sdk == 0
                        ? null
                        : () => connect(false),
                    child: Text(l.conversationJoin),
                  ),
                ],
              )
            else
              TextButton(
                onPressed: disconnect,
                child: Text(l.conversationDisconnect),
              ),
          ],
        ),
        if (data != null)
          ListTile(
            title: Text(l.conversationReceived),
            subtitle: Text(
              data.substring(3),
              textDirection: data.startsWith("${ConversationPair.persian}:")
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            ),
            trailing: IconButton(
              tooltip: l.conversationReplay,
              icon: const Icon(Icons.volume_up),
              onPressed: widget.busy
                  ? null
                  : () => widget.onReplay(
                      data.substring(3),
                      data.substring(0, 2),
                    ),
            ),
          ),
      ],
    );
  }
}
