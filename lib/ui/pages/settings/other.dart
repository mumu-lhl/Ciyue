import "dart:async";
import "dart:convert";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/desktop_selection_atspi.dart";
import "package:ciyue/services/global_hotkey.dart";
import "package:ciyue/services/lookup_hotkey.dart";
import "package:ciyue/services/platform.dart";
import "package:ciyue/services/screen_ocr.dart";
import "package:ciyue/services/screen_ocr_preferences.dart";
import "package:ciyue/services/startup.dart";
import "package:ciyue/services/toast.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/services/floating_window_preferences.dart";
import "package:ciyue/ui/core/app_dropdown.dart";
import "package:ciyue/ui/core/badges.dart";
import "package:ciyue/ui/core/settings_group.dart";
import "package:ciyue/ui/pages/settings/mouse_gesture_selectors.dart";
import "package:ciyue/ui/pages/settings/ocr_model_import.dart";
import "package:ciyue/ui/pages/settings/reading_mode_switches.dart";
import "package:ciyue/utils.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_local_notifications/flutter_local_notifications.dart";
import "package:go_router/go_router.dart";
import "package:hotkey_manager/hotkey_manager.dart";

/// Whether the selection watcher the lookup bubble needs is available in
/// this session.
///
/// The bubble can only appear when something watches text selections in
/// other apps. The watcher exists on X11 (XFixes) and wherever AT-SPI2 is
/// available — and nowhere else, so on Windows/macOS the switch stays
/// disabled even though the hotkey above works there. On Wayland the switch
/// is only on when AT-SPI2 was actually probed available at startup.
/// (Wayland still has no focused-app resolver, so the exclusion list and
/// the own-app check cannot be enforced there; that gap belongs to the
/// bubble, not to this switch.)
@visibleForTesting
bool Function() isLookupBubbleWatcherAvailable = () =>
    AtSpiSelectionProvider.isAvailable ||
    (Platform.isLinux && !isWaylandSession());

/// Whether the bubble's "modifier key held" trigger can ever fire: only on
/// X11, where the modifier state comes from Lane A's helper. On Wayland and
/// every other platform the trigger never fires, so the option is hidden
/// from the trigger menu instead of offered and silently dead.
@visibleForTesting
bool Function() isLookupBubbleModifierTriggerAvailable = () =>
    Platform.isLinux && !isWaylandSession();

class FloatingWindow extends StatefulWidget {
  const FloatingWindow({super.key});

  @override
  State<FloatingWindow> createState() => _FloatingWindowState();
}

class _FloatingWindowState extends State<FloatingWindow> {
  final FloatingWindowPreferences _preferences = FloatingWindowPreferences();
  bool _enabled = true;
  FloatingWindowPanelFraction _fraction =
      FloatingWindowPanelFraction.defaultFraction;
  FloatingWindowPosition _position = FloatingWindowPosition.center;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final mode = await _preferences.readMode();
    final fraction = await _preferences.readPanelFraction();
    final position = await _preferences.readPosition();
    if (!mounted) return;
    setState(() {
      _enabled = mode != FloatingWindowMode.off;
      _fraction = fraction;
      _position = position;
    });
  }

  Future<void> _setEnabled(bool enabled) async {
    await _preferences.writeMode(
      enabled ? FloatingWindowMode.transparent : FloatingWindowMode.off,
    );
    if (!mounted) return;
    setState(() => _enabled = enabled);
  }

  Future<void> _setFraction(FloatingWindowPanelFraction fraction) async {
    floatingWindowPanelFraction.value = fraction;
    setState(() => _fraction = fraction);
    await _preferences.writePanelFraction(fraction);
  }

  Future<void> _setPosition(FloatingWindowPosition position) async {
    floatingWindowPosition.value = position;
    setState(() => _position = position);
    await _preferences.writePosition(position);
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.window),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(locale.floatingWindow),
              const SizedBox(width: 8),
              const BaseBadge(text: "Beta"),
            ],
          ),
          subtitle: Text(locale.floatingWindowSwitchDescription),
          value: _enabled,
          onChanged: _setEnabled,
        ),
        if (_enabled) ...[
          _PanelFractionSlider(
            icon: Icons.width_full,
            title: locale.floatingWindowCardWidth,
            value: _fraction.width,
            min: 0.4,
            max: 1.0,
            onChanged: (value) =>
                setState(() => _fraction = _fraction.copyWith(width: value)),
            onChangeEnd: (value) =>
                _setFraction(_fraction.copyWith(width: value)),
          ),
          _PanelFractionSlider(
            icon: Icons.height,
            title: locale.floatingWindowCardHeight,
            value: _fraction.height,
            min: 0.4,
            max: 1.0,
            onChanged: (value) =>
                setState(() => _fraction = _fraction.copyWith(height: value)),
            onChangeEnd: (value) =>
                _setFraction(_fraction.copyWith(height: value)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              locale.floatingWindowCardSizeHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          _PopupPositionTile(position: _position, onSelected: _setPosition),
        ],
      ],
    );
  }
}

/// Android on-screen OCR: the floating button and its capture permissions.
class ScreenOcrSection extends StatefulWidget {
  const ScreenOcrSection({super.key});

  @override
  State<ScreenOcrSection> createState() => _ScreenOcrSectionState();
}

class _ScreenOcrSectionState extends State<ScreenOcrSection>
    with WidgetsBindingObserver {
  final ScreenOcrPreferences _preferences = ScreenOcrPreferences();

  bool _loading = true;
  bool _enabled = false;
  bool _overlayGranted = false;
  bool _accessibilitySupported = false;
  bool _accessibilityEnabled = false;
  bool _running = false;
  int _operation = 0;
  Future<void> _enabledWrites = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The overlay permission and the accessibility toggle are granted in
    // system screens outside the app, and their result codes are unreliable,
    // so both are re-checked whenever the app comes back.
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermission());
    }
  }

  Future<void> _writeEnabled(bool enabled) {
    final next = _enabledWrites.then((_) => _preferences.writeEnabled(enabled));
    _enabledWrites = next.catchError((_) {});
    return next;
  }

  Future<void> _load() async {
    final operation = _operation;
    final enabled = await _preferences.readEnabled();
    final granted = await ScreenOcr.canDrawOverlays();
    final accessibilitySupported = await ScreenOcr.isAccessibilitySupported();
    final accessibilityEnabled = await ScreenOcr.isAccessibilityEnabled();
    final running = await ScreenOcr.isRunning();
    if (!mounted || operation != _operation) return;
    setState(() {
      _enabled = enabled;
      _overlayGranted = granted;
      _accessibilitySupported = accessibilitySupported;
      _accessibilityEnabled = accessibilityEnabled;
      _running = running;
      _loading = false;
    });
    if (enabled && granted && !running) {
      if (operation != _operation) return;
      final started = await ScreenOcr.start();
      if (mounted && operation == _operation && started) {
        setState(() => _running = true);
      }
    }
  }

  Future<void> _refreshPermission() async {
    if (_loading) return;
    final operation = _operation;
    // The notification can turn the feature off, so re-read the switch as
    // well as the live state instead of trusting the state kept here.
    final enabled = await _preferences.readEnabled();
    final granted = await ScreenOcr.canDrawOverlays();
    final accessibilityEnabled = await ScreenOcr.isAccessibilityEnabled();
    final running = await ScreenOcr.isRunning();
    if (!mounted || operation != _operation) return;
    setState(() {
      _enabled = enabled;
      _overlayGranted = granted;
      _accessibilityEnabled = accessibilityEnabled;
      _running = running;
    });
    if (enabled && granted && !running) {
      if (operation != _operation) return;
      final started = await ScreenOcr.start();
      if (mounted && operation == _operation && started) {
        setState(() => _running = true);
      }
    }
  }

  Future<void> _setEnabled(bool enabled) async {
    final operation = ++_operation;
    setState(() => _enabled = enabled);
    await _writeEnabled(enabled);
    if (!mounted || operation != _operation) return;

    if (!enabled) {
      await ScreenOcr.stop();
      if (mounted && operation == _operation) {
        setState(() => _running = false);
      }
      return;
    }

    // The persistent button is a foreground service, so its notification is
    // the user's way back to it. Ask once, at the moment the feature is
    // turned on.
    await PlatformMethod.flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    if (!mounted || operation != _operation) return;

    final granted = await ScreenOcr.canDrawOverlays();
    if (!mounted || operation != _operation) return;
    setState(() => _overlayGranted = granted);
    if (!granted) {
      // The service cannot show its button without this permission, so ask
      // for it immediately instead of failing silently.
      await ScreenOcr.openOverlaySettings();
      return;
    }

    final started = await ScreenOcr.start();
    if (mounted && operation == _operation) {
      setState(() => _running = started);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.document_scanner_outlined),
          title: Text(locale.screenOcrSwitchTitle),
          subtitle: Text(locale.screenOcrSwitchDescription),
          value: _enabled,
          onChanged: _loading ? null : _setEnabled,
        ),
        if (_enabled) ...[
          ListTile(
            leading: Icon(
              _overlayGranted ? Icons.check_circle : Icons.layers_outlined,
              color: _overlayGranted ? colors.primary : null,
            ),
            title: Text(locale.screenOcrOverlayPermission),
            subtitle: Text(
              _overlayGranted
                  ? locale.screenOcrOverlayGranted
                  : locale.screenOcrOverlayPermissionDescription,
            ),
            trailing: _overlayGranted
                ? null
                : TextButton(
                    onPressed: () => unawaited(ScreenOcr.openOverlaySettings()),
                    child: Text(locale.screenOcrGrant),
                  ),
          ),
          if (_accessibilitySupported)
            ListTile(
              leading: Icon(
                _accessibilityEnabled
                    ? Icons.check_circle
                    : Icons.screen_lock_portrait_outlined,
                color: _accessibilityEnabled ? colors.primary : null,
              ),
              title: Text(locale.screenOcrCaptureAccess),
              subtitle: Text(
                _accessibilityEnabled
                    ? locale.screenOcrCaptureAccessEnabled
                    : locale.screenOcrCaptureAccessDescription,
              ),
              trailing: _accessibilityEnabled
                  ? null
                  : TextButton(
                      onPressed: () =>
                          unawaited(ScreenOcr.openAccessibilitySettings()),
                      child: Text(locale.screenOcrCaptureAccessGrant),
                    ),
            ),
          if (!_running)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                _overlayGranted
                    ? locale.screenOcrStartFailed
                    : locale.screenOcrPermissionMissing,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.error),
              ),
            ),
        ],
      ],
    );
  }
}

/// Settings shared by every OCR entry point (on-screen OCR and image lookup):
/// the script used for word splitting and the installed models.
class OcrSettingsSection extends StatefulWidget {
  const OcrSettingsSection({super.key});

  @override
  State<OcrSettingsSection> createState() => _OcrSettingsSectionState();
}

class _OcrSettingsSectionState extends State<OcrSettingsSection> {
  final ScreenOcrPreferences _preferences = ScreenOcrPreferences();

  bool _scriptLoaded = false;
  bool _modelsLoaded = false;
  bool _modelsLoadFailed = false;
  int _modelsRevision = 0;
  int _refreshSequence = 0;
  ScreenOcrScript _script = ScreenOcrScript.auto;
  List<ScreenOcrModelSelection> _activeModels = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final script = await _readScript();
    final revision = _modelsRevision;
    final activeModels = await _readActiveModels();
    if (!mounted) return;
    setState(() {
      if (script != null) {
        _script = script;
        _scriptLoaded = true;
      }
      if (revision == _modelsRevision) {
        _modelsLoadFailed = activeModels == null;
        if (activeModels != null) {
          _activeModels = activeModels;
          _modelsLoaded = true;
        }
      }
    });
  }

  Future<ScreenOcrScript?> _readScript() async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _preferences.readScript();
      } catch (_) {
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
    }
    return null;
  }

  /// A concurrent model activation can delete the legacy preference files
  /// between the existence check and the read, so retry once before giving up.
  Future<List<ScreenOcrModelSelection>?> _readActiveModels() async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _preferences.readActiveModels();
      } catch (_) {
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
    }
    return null;
  }

  Future<void> _setScript(ScreenOcrScript? script) async {
    if (script == null) return;
    setState(() => _script = script);
    await _preferences.writeScript(script);
  }

  Future<void> _openModels() async {
    await context.push("/store?type=ocr_model");
    await _refreshModels();
  }

  Future<void> _refreshModels() async {
    final sequence = ++_refreshSequence;
    final activeModels = await _readActiveModels();
    if (!mounted || sequence != _refreshSequence) {
      return;
    }
    setState(() {
      _modelsLoadFailed = activeModels == null;
      if (activeModels != null) {
        _modelsRevision++;
        _activeModels = activeModels;
        _modelsLoaded = true;
      }
    });
  }

  String _scriptLabel(AppLocalizations locale, ScreenOcrScript script) =>
      switch (script) {
        ScreenOcrScript.auto => locale.screenOcrScriptAuto,
        ScreenOcrScript.latin => locale.screenOcrScriptLatin,
        ScreenOcrScript.cyrillic => locale.screenOcrScriptCyrillic,
        ScreenOcrScript.chinese => locale.screenOcrScriptChinese,
        ScreenOcrScript.japanese => locale.screenOcrScriptJapanese,
        ScreenOcrScript.korean => locale.screenOcrScriptKorean,
        ScreenOcrScript.persian => locale.screenOcrScriptPersian,
        ScreenOcrScript.devanagari => locale.screenOcrScriptDevanagari,
      };

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.translate),
          title: Text(locale.screenOcrScript),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(locale.screenOcrScriptDescription),
              const SizedBox(height: 8),
              AppDropdown<ScreenOcrScript>(
                value: _script,
                items: [
                  for (final script in ScreenOcrScript.values)
                    DropdownMenuItem(
                      value: script,
                      child: Text(_scriptLabel(locale, script)),
                    ),
                ],
                onChanged: _scriptLoaded ? _setScript : null,
              ),
            ],
          ),
        ),
        ListTile(
          leading: const Icon(Icons.memory_rounded),
          title: Text(locale.screenOcrModels),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_modelsLoadFailed) ...[
                Text(locale.screenOcrModelsLoadFailed),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => unawaited(_refreshModels()),
                  child: Text(locale.retry),
                ),
              ] else if (_modelsLoaded)
                Text(
                  _activeModels.isEmpty
                      ? locale.screenOcrModelMissing
                      : _activeModels
                            .map(
                              (model) =>
                                  model.name.isNotEmpty ? model.name : model.id,
                            )
                            .where((name) => name.isNotEmpty)
                            .join(", "),
                ),
              const SizedBox(height: 4),
              TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => unawaited(_openModels()),
                child: Text(locale.screenOcrModelsManage),
              ),
            ],
          ),
          onTap: () => unawaited(_openModels()),
        ),
        OcrModelImportTile(onImported: (_) => _refreshModels()),
      ],
    );
  }
}

/// Popup position row: shows the current direction and opens a nine-way menu.
class _PopupPositionTile extends StatelessWidget {
  const _PopupPositionTile({required this.position, required this.onSelected});

  final FloatingWindowPosition position;
  final ValueChanged<FloatingWindowPosition> onSelected;

  static String label(
    AppLocalizations locale,
    FloatingWindowPosition position,
  ) => switch (position) {
    FloatingWindowPosition.topLeft => locale.floatingWindowPositionTopLeft,
    FloatingWindowPosition.topCenter => locale.floatingWindowPositionTopCenter,
    FloatingWindowPosition.topRight => locale.floatingWindowPositionTopRight,
    FloatingWindowPosition.centerLeft =>
      locale.floatingWindowPositionCenterLeft,
    FloatingWindowPosition.center => locale.floatingWindowPositionCenter,
    FloatingWindowPosition.centerRight =>
      locale.floatingWindowPositionCenterRight,
    FloatingWindowPosition.bottomLeft =>
      locale.floatingWindowPositionBottomLeft,
    FloatingWindowPosition.bottomCenter =>
      locale.floatingWindowPositionBottomCenter,
    FloatingWindowPosition.bottomRight =>
      locale.floatingWindowPositionBottomRight,
  };

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return ListTile(
      leading: const Icon(Icons.open_with),
      title: Text(locale.floatingWindowPosition),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(locale.floatingWindowPositionHint),
          const SizedBox(height: 8),
          AppDropdown<FloatingWindowPosition>(
            value: position,
            items: [
              for (final option in FloatingWindowPosition.values)
                DropdownMenuItem(
                  value: option,
                  child: Text(label(locale, option)),
                ),
            ],
            onChanged: (selected) {
              if (selected != null) onSelected(selected);
            },
          ),
        ],
      ),
    );
  }
}

/// One percentage slider for the centred card. The value is previewed while
/// dragging and written to disk when the drag ends.
class _PanelFractionSlider extends StatelessWidget {
  const _PanelFractionSlider({
    required this.icon,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final IconData icon;
  final String title;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final percent = "${(value * 100).round()}%";
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: ((max - min) / 0.05).round(),
        label: percent,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
      ),
      trailing: Text(percent),
    );
  }
}

class NotificationSwitch extends StatefulWidget {
  const NotificationSwitch({super.key});

  @override
  State<NotificationSwitch> createState() => _NotificationSwitchState();
}

class OtherSettingsPage extends StatelessWidget {
  const OtherSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(locale.other)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: ListView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              // See the Hunspell page: keep the last row clear of the navigation bar.
              bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            children: [
              SettingsGroupCard(
                children: [
                  if (isDesktop()) ...[
                    const LaunchAtStartupSwitch(),
                    const EnableGlobalHotkeySwitch(),
                  ],
                  if (Platform.isAndroid) ...[
                    const SecureScreenSwitch(),
                    const NotificationSwitch(),
                    const FloatingWindow(),
                  ],
                ],
              ),
              if (Platform.isAndroid) ...[
                const SizedBox(height: 16),
                const SettingsGroupCard(children: [ScreenOcrSection()]),
                const SizedBox(height: 16),
                SettingsSectionLabel(locale.ocrSectionTitle),
                const SettingsGroupCard(children: [OcrSettingsSection()]),
              ],
              if (isDesktop()) ...[
                const SizedBox(height: 16),
                SettingsSectionLabel(locale.lookupPopupSection),
                const SettingsGroupCard(children: [LookupPopupSettings()]),
              ],
              const SizedBox(height: 16),
              const SettingsGroupCard(children: [ReadingModeSwitches()]),
              if (isDesktop() || Platform.isAndroid) ...[
                const SizedBox(height: 16),
                const SettingsGroupCard(children: [MouseGestureSelectors()]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SecureScreenSwitch extends StatefulWidget {
  const SecureScreenSwitch({super.key});

  @override
  State<SecureScreenSwitch> createState() => _SecureScreenSwitchState();
}

class _NotificationSwitchState extends State<NotificationSwitch> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context);
    return SwitchListTile(
      title: Text(locale!.notification),
      value: settings.notification,
      onChanged: (value) async {
        await prefs.setBool("notification", value);
        setState(() {
          settings.notification = value;
        });
        await PlatformMethod.flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
        await PlatformMethod.createPersistentNotification(value);
      },
      secondary: const Icon(Icons.notifications),
    );
  }
}

class _SecureScreenSwitchState extends State<SecureScreenSwitch> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context);
    return SwitchListTile(
      title: Text(locale!.secureScreen),
      value: settings.secureScreen,
      onChanged: (value) async {
        await PlatformMethod.setSecureFlag(value);
        await prefs.setBool("secureScreen", value);
        setState(() {
          settings.secureScreen = value;
        });
      },
      secondary: const Icon(Icons.security),
    );
  }
}

class LaunchAtStartupSwitch extends StatefulWidget {
  const LaunchAtStartupSwitch({super.key});

  @override
  State<LaunchAtStartupSwitch> createState() => _LaunchAtStartupSwitchState();
}

class _LaunchAtStartupSwitchState extends State<LaunchAtStartupSwitch> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context);
    return SwitchListTile(
      title: Text(locale!.launchAtStartup),
      value: settings.launchAtStartup,
      onChanged: (value) async {
        await settings.setLaunchAtStartup(value);
        await StartupService.setLaunchAtStartup(value);
        setState(() {});
      },
      secondary: const Icon(Icons.computer),
    );
  }
}

class EnableGlobalHotkeySwitch extends StatefulWidget {
  const EnableGlobalHotkeySwitch({super.key});

  @override
  State<EnableGlobalHotkeySwitch> createState() =>
      _EnableGlobalHotkeySwitchState();
}

class _EnableGlobalHotkeySwitchState extends State<EnableGlobalHotkeySwitch> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final supported = GlobalHotkeyService.isSupported;

    return SwitchListTile(
      title: Text(locale.enableGlobalHotkey),
      subtitle: Text(
        supported
            ? locale.enableGlobalHotkeyDescription
            : locale.enableGlobalHotkeyWaylandUnsupported,
      ),
      value: supported && settings.enableGlobalHotkey,
      onChanged: supported
          ? (value) async {
              final applied = await GlobalHotkeyService.apply(value);
              if (!applied) {
                // Another program already owns the key: leave the saved value
                // alone so the switch stays where it was, and say why.
                if (context.mounted) {
                  await ToastService.show(
                    locale.globalHotkeyRegisterFailed,
                    context,
                    type: ToastType.error,
                  );
                }
                return;
              }
              await settings.setEnableGlobalHotkey(value);
              if (mounted) setState(() {});
            }
          : null,
      secondary: const Icon(Icons.keyboard),
    );
  }
}

class EnableLookupHotkeySwitch extends StatefulWidget {
  const EnableLookupHotkeySwitch({super.key});

  @override
  State<EnableLookupHotkeySwitch> createState() =>
      _EnableLookupHotkeySwitchState();
}

class _EnableLookupHotkeySwitchState extends State<EnableLookupHotkeySwitch> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final supported = LookupHotkeyService.isSupported;

    return SwitchListTile(
      title: Text(locale.enableLookupHotkey),
      subtitle: Text(
        supported
            ? locale.enableLookupHotkeyDescription
            : locale.enableLookupHotkeyWaylandUnsupported,
      ),
      value: supported && settings.enableLookupHotkey,
      onChanged: supported
          ? (value) async {
              final applied = await LookupHotkeyService.apply(value);
              if (!applied) {
                // Another program already owns the key: leave the saved value
                // alone so the switch stays where it was, and say why.
                if (context.mounted) {
                  await ToastService.show(
                    locale.lookupHotkeyRegisterFailed,
                    context,
                    type: ToastType.error,
                  );
                }
                return;
              }
              await settings.setEnableLookupHotkey(value);
              if (mounted) setState(() {});
            }
          : null,
      secondary: const Icon(Icons.search),
    );
  }
}

/// The desktop "Lookup popup" section: the lookup shortcut and its chord,
/// the selection bubble, and the apps the popup stays silent for.
class LookupPopupSettings extends StatefulWidget {
  const LookupPopupSettings({super.key});

  @override
  State<LookupPopupSettings> createState() => _LookupPopupSettingsState();
}

class _LookupPopupSettingsState extends State<LookupPopupSettings> {
  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final watcherAvailable = isLookupBubbleWatcherAvailable();
    final modifierTriggerAvailable = isLookupBubbleModifierTriggerAvailable();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const EnableLookupHotkeySwitch(),
        ListTile(
          key: const Key("lookupChangeShortcut"),
          leading: const Icon(Icons.keyboard),
          title: Text(locale.lookupHotkeyChangeShortcut),
          trailing: Text(
            LookupHotkeyService.formatChord(
              LookupHotkeyService.parseChord(settings.lookupHotkeyChord),
            ),
          ),
          onTap: LookupHotkeyService.isSupported
              ? () async {
                  await showDialog<HotKey>(
                    context: context,
                    builder: (context) => _LookupHotkeyCaptureDialog(
                      currentChord: LookupHotkeyService.parseChord(
                        settings.lookupHotkeyChord,
                      ),
                    ),
                  );
                  if (mounted) setState(() {});
                }
              : null,
        ),
        SwitchListTile(
          key: const Key("lookupBubbleSwitch"),
          secondary: const Icon(Icons.chat_bubble_outline),
          title: Text(locale.enableLookupBubble),
          subtitle: Text(
            watcherAvailable
                ? locale.enableLookupBubbleDescription
                : locale.enableLookupBubbleWaylandUnsupported,
          ),
          value: watcherAvailable && settings.enableLookupBubble,
          onChanged: watcherAvailable
              ? (value) async {
                  await settings.setEnableLookupBubble(value);
                  unawaited(restartLookupBubble());
                  if (mounted) setState(() {});
                }
              : null,
        ),
        if (watcherAvailable && settings.enableLookupBubble) ...[
          ListTile(
            leading: const Icon(Icons.touch_app),
            title: Text(locale.lookupBubbleTrigger),
            // The modifier trigger never fires off X11, so it is not
            // offered there: AppDropdown ignores DropdownMenuItem.enabled,
            // and a listed-but-dead option would only mislead.
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!modifierTriggerAvailable) ...[
                  Text(locale.lookupBubbleTriggerModifierUnavailable),
                  const SizedBox(height: 8),
                ],
                AppDropdown<String>(
                  key: const Key("lookupBubbleTriggerDropdown"),
                  value: settings.lookupBubbleTrigger,
                  items: [
                    DropdownMenuItem(
                      value: "selection",
                      child: Text(locale.lookupBubbleTriggerSelection),
                    ),
                    if (modifierTriggerAvailable)
                      DropdownMenuItem(
                        value: "modifier",
                        child: Text(locale.lookupBubbleTriggerModifier),
                      ),
                    DropdownMenuItem(
                      value: "doubleClick",
                      child: Text(locale.lookupBubbleTriggerDoubleClick),
                    ),
                  ],
                  onChanged: (value) async {
                    if (value == null) return;
                    await settings.setLookupBubbleTrigger(value);
                    unawaited(restartLookupBubble());
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          ),
          if (modifierTriggerAvailable &&
              settings.lookupBubbleTrigger == "modifier")
            ListTile(
              leading: const Icon(Icons.keyboard),
              title: Text(locale.lookupBubbleModifier),
              subtitle: AppDropdown<String>(
                key: const Key("lookupBubbleModifierDropdown"),
                value: settings.lookupBubbleModifier,
                items: [
                  DropdownMenuItem(
                    value: "control",
                    child: Text(locale.lookupBubbleModifierControl),
                  ),
                  DropdownMenuItem(
                    value: "alt",
                    child: Text(locale.lookupBubbleModifierAlt),
                  ),
                  DropdownMenuItem(
                    value: "shift",
                    child: Text(locale.lookupBubbleModifierShift),
                  ),
                ],
                onChanged: (value) async {
                  if (value == null) return;
                  await settings.setLookupBubbleModifier(value);
                  unawaited(restartLookupBubble());
                  if (mounted) setState(() {});
                },
              ),
            ),
        ],
        const _LookupExcludedAppsEditor(),
      ],
    );
  }
}

/// Edits the list of apps the lookup popup never triggers for.
class _LookupExcludedAppsEditor extends StatefulWidget {
  const _LookupExcludedAppsEditor();

  @override
  State<_LookupExcludedAppsEditor> createState() =>
      _LookupExcludedAppsEditorState();
}

class _LookupExcludedAppsEditorState extends State<_LookupExcludedAppsEditor> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final entry = _controller.text.trim();
    if (entry.isEmpty) return;
    final apps = settings.lookupExcludedApps;
    if (apps.any((app) => app.toLowerCase() == entry.toLowerCase())) {
      _controller.clear();
      return;
    }
    await settings.setLookupExcludedApps([...apps, entry]);
    unawaited(restartLookupBubble());
    _controller.clear();
    if (mounted) setState(() {});
  }

  Future<void> _remove(String entry) async {
    await settings.setLookupExcludedApps(
      settings.lookupExcludedApps.where((app) => app != entry).toList(),
    );
    unawaited(restartLookupBubble());
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    final apps = settings.lookupExcludedApps;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: const Icon(Icons.block),
          title: Text(locale.lookupExcludedApps),
          subtitle: Text(locale.lookupExcludedAppsDescription),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key("lookupExcludedAppField"),
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: locale.lookupExcludedAppsHint,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onSubmitted: (_) => _add(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key("lookupExcludedAppAdd"),
                onPressed: _add,
                child: Text(locale.lookupExcludedAppsAdd),
              ),
            ],
          ),
        ),
        if (apps.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final app in apps)
                  InputChip(
                    key: ValueKey("lookupExcludedApp-$app"),
                    label: Text(app),
                    onDeleted: () => _remove(app),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Lets the user press a new lookup shortcut and save it.
///
/// Records the modifiers held plus the first non-modifier key pressed;
/// pure-modifier presses only update the live display. Escape cancels.
class _LookupHotkeyCaptureDialog extends StatefulWidget {
  const _LookupHotkeyCaptureDialog({required this.currentChord});

  final HotKey currentChord;

  @override
  State<_LookupHotkeyCaptureDialog> createState() =>
      _LookupHotkeyCaptureDialogState();
}

class _LookupHotkeyCaptureDialogState
    extends State<_LookupHotkeyCaptureDialog> {
  late HotKey _captured = widget.currentChord;
  bool _hasCapture = false;
  LookupHotkeyChordError? _error;

  static final _modifierPhysicalKeys = <PhysicalKeyboardKey>{
    for (final modifier in HotKeyModifier.values) ...modifier.physicalKeys,
  };

  // Fn and Caps Lock are not counted here: the platform layer drops them
  // when registering (see LookupHotkeyChordValidation), so showing them as
  // held would promise a chord that never takes effect.
  static const _modifierOrder = <HotKeyModifier>[
    HotKeyModifier.control,
    HotKeyModifier.meta,
    HotKeyModifier.alt,
    HotKeyModifier.shift,
  ];

  List<HotKeyModifier> _pressedModifiers() {
    final pressed = HardwareKeyboard.instance.physicalKeysPressed;
    return [
      for (final modifier in _modifierOrder)
        if (modifier.physicalKeys.any(pressed.contains)) modifier,
    ];
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    // Key repeats arrive as KeyRepeatEvent, so KeyDownEvent here is always
    // the first press.
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    if (_modifierPhysicalKeys.contains(event.physicalKey)) {
      // A modifier on its own is not a chord yet: wait for a real key, but
      // refresh the live display so the held modifiers show.
      setState(() {});
      return KeyEventResult.handled;
    }
    setState(() {
      _captured = HotKey(
        key: event.physicalKey,
        modifiers: _pressedModifiers(),
        scope: HotKeyScope.system,
      );
      _hasCapture = true;
      _error = null;
    });
    return KeyEventResult.handled;
  }

  String get _chordLine {
    if (_hasCapture) {
      return LookupHotkeyService.formatChord(_captured);
    }
    final held = _pressedModifiers();
    if (held.isEmpty) {
      return LookupHotkeyService.formatChord(widget.currentChord);
    }
    return "${LookupHotkeyService.formatModifiers(held)} + …";
  }

  String _errorText(AppLocalizations locale) => switch (_error!) {
    LookupHotkeyChordError.noModifier => locale.lookupHotkeyChordNoModifier,
    LookupHotkeyChordError.copyChord => locale.lookupHotkeyChordCopy,
    LookupHotkeyChordError.mainHotkeyConflict =>
      locale.lookupHotkeyChordConflict,
    LookupHotkeyChordError.unusableKey => locale.lookupHotkeyChordUnusableKey,
    LookupHotkeyChordError.droppedModifier =>
      locale.lookupHotkeyChordDroppedModifier,
    LookupHotkeyChordError.shiftOnlyLetter => locale.lookupHotkeyChordShiftOnly,
  };

  Future<void> _save() async {
    if (!_hasCapture) {
      // Nothing new pressed: keep the current chord.
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final locale = AppLocalizations.of(context)!;
    final error = LookupHotkeyChordValidation.validate(_captured);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final applied = await LookupHotkeyService.applyChord(
      _captured,
      settings.enableLookupHotkey,
    );
    if (!applied) {
      // The old chord stays registered; say why the new one did not take.
      if (mounted) {
        await ToastService.show(
          locale.lookupHotkeyRegisterFailed,
          context,
          type: ToastType.error,
        );
      }
      return;
    }
    await settings.setLookupHotkeyChord(jsonEncode(_captured.toJson()));
    if (mounted) Navigator.of(context).pop(_captured);
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(locale.lookupHotkeyCaptureTitle),
      content: Focus(
        autofocus: true,
        onKeyEvent: _onKeyEvent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _chordLine,
              key: const Key("lookupHotkeyCaptureChord"),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              locale.lookupHotkeyCaptureHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText(locale),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(MaterialLocalizations.of(context).saveButtonLabel),
        ),
      ],
    );
  }
}
