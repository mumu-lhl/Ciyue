import "dart:async";
import "dart:io";

import "package:ciyue/core/app_globals.dart";
import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/app_router.dart";
import "package:ciyue/core/ciyue_error.dart";
import "package:ciyue/core/localization_delegates.dart";
import "package:ciyue/core/locale_utils.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/command_line.dart";
import "package:ciyue/services/command_line_actions.dart";
import "package:ciyue/services/hardware_keys.dart";
import "package:ciyue/services/macos_command_line.dart";
import "package:ciyue/services/platform.dart";
import "package:ciyue/services/single_instance.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/core/e_ink.dart";
import "package:ciyue/ui/core/font_fallback.dart";
import "package:ciyue/ui/core/lookup_popup_host.dart";
import "package:ciyue/ui/pages/lookup_popup/lookup_bubble_page.dart";
import "package:ciyue/services/floating_window_preferences.dart";
import "package:ciyue/services/screen_ocr_preferences.dart";
import "package:ciyue/ui/core/floating_window_shell.dart";
import "package:ciyue/utils.dart";
import "package:drift/drift.dart" as drift;
import "package:dynamic_color/dynamic_color.dart";
// ignore: implementation_imports
import "package:flutter/src/foundation/_features.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_smart_dialog/flutter_smart_dialog.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences/util/legacy_to_async_migration_util.dart";
import "package:nativeapi/nativeapi.dart" as nativeapi;

void main(List<String> args) async {
  if (isDesktop()) {
    // The desktop lookup popup renders into a second native window through
    // Flutter's experimental multi-window API; enabling it in code keeps
    // the build free of a `flutter config --enable-windowing` flag.
    // ignore: invalid_use_of_internal_member
    isWindowingEnabled = true;
  }

  WidgetsFlutterBinding.ensureInitialized();

  var allArgs = args;
  if (Platform.isMacOS) {
    // macOS does not pass the platform entrypoint arguments to Dart, so the
    // native runner forwards them (and ciyue:// links) over a channel.
    allArgs = [...args, ...await consumeMacOSCommandLine()];
  }

  final parser = CommandLineParser();
  final CommandLineOptions options;
  try {
    options = parser.parse(allArgs);
  } on CommandLineException catch (error) {
    await _exitWithMessage(
      "${error.message}\n\n${buildCommandLineUsage(parser)}",
      stderr,
      64,
    );
    return;
  }

  if (options.showHelp) {
    await _exitWithMessage(buildCommandLineUsage(parser), stdout, 0);
    return;
  }

  if (options.showVersion) {
    await _exitWithMessage(await buildVersionText(), stdout, 0);
    return;
  }

  // Enable file logging before init so startup messages are captured too.
  if (options.logToFile) {
    try {
      await enableFileLogging();
    } catch (error, stackTrace) {
      talker.error("Failed to enable file logging", error, stackTrace);
    }
  }

  if (options.noTts) {
    ttsDisabledByCommandLine = true;
  }

  // Desktop only: hand the options to the instance that is already running
  // instead of opening a second window. Android keeps its single entrypoint
  // behaviour untouched.
  SingleInstance? singleInstance;
  if (isDesktop()) {
    singleInstance = SingleInstance();
    if (!await singleInstance.ensurePrimary(options)) {
      exit(0);
    }
  }

  // Show a splash immediately so the first frame isn't blocked on disk I/O
  // (prefs migration) and heavy init.
  runApp(
    ProviderScope(
      child: LookupBubbleHost(
        child: LookupPopupHost(child: const _StartupSplash()),
      ),
    ),
  );
  try {
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

    const SharedPreferencesOptions sharedPreferencesOptions =
        SharedPreferencesOptions();
    final SharedPreferences legacyPrefs = await SharedPreferences.getInstance();
    await migrateLegacySharedPreferencesToSharedPreferencesAsyncIfNecessary(
      legacySharedPreferencesInstance: legacyPrefs,
      sharedPreferencesAsyncOptions: sharedPreferencesOptions,
      migrationCompletedKey: "migrationCompleted",
    );

    await initApp();

    runApp(
      ProviderScope(
        child: LookupBubbleHost(child: LookupPopupHost(child: const Ciyue())),
      ),
    );

    if (options.hasUiActions) {
      unawaited(_applyOptionsWhenReady(options));
    }

    singleInstance?.setHandler(_applyOptionsWhenReady);

    initMacOSCommandLineHandler((macArgs) {
      try {
        final forwarded = parser.parse(macArgs);
        if (forwarded.hasUiActions) {
          unawaited(_applyOptionsWhenReady(forwarded));
        }
      } on CommandLineException catch (error) {
        talker.error("Invalid macOS command line: ${error.message}");
      }
    });
  } catch (e) {
    runApp(
      ProviderScope(
        child: MaterialApp(home: CiyueError(error: e)),
      ),
    );
  }
}

/// Writes [message] and exits, tolerating launches without a console.
Future<void> _exitWithMessage(String message, IOSink sink, int code) async {
  try {
    sink.writeln(message);
    await sink.flush();
  } catch (_) {
    // A desktop GUI launch may not have a console attached.
  }
  exit(code);
}

/// Waits for the navigator to mount, then applies [options] to the running UI.
///
/// The router's navigator may not exist yet when a command is forwarded right
/// after startup, so retry briefly instead of dropping it.
Future<void> _applyOptionsWhenReady(
  CommandLineOptions options, {
  int attempt = 0,
}) async {
  final context = navigatorKey.currentContext;
  if (context == null) {
    if (attempt >= 50) {
      talker.error(
        "Navigator did not become ready; dropping command line options.",
      );
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await _applyOptionsWhenReady(options, attempt: attempt + 1);
    return;
  }

  try {
    final container = ProviderScope.containerOf(context, listen: false);
    await applyCommandLineOptions(container, options);
  } catch (error, stackTrace) {
    talker.error("Failed to apply command line options", error, stackTrace);
  }
}

/// Minimal splash shown while prefs migrate and the app initializes.
class _StartupSplash extends StatelessWidget {
  const _StartupSplash();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

@pragma("vm:entry-point")
void floatingWindow(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await initApp(isFloatingWindow: true);

    // The Android side may already have delivered a newer request through the
    // pending-text channel while the app was initializing. Keep that request
    // instead of overwriting it with the entrypoint's initial argument.
    if (searchWordFromProcessText.isEmpty && args.isNotEmpty) {
      searchWordFromProcessText = args.first.trim();
    }
    await reloadFloatingWindowConfig();
    navigateToProcessText(searchWordFromProcessText);

    runApp(const ProviderScope(child: Ciyue()));
  } catch (error, stackTrace) {
    talker.error("Failed to initialize floating window", error, stackTrace);
    runApp(
      ProviderScope(
        child: MaterialApp(home: CiyueError(error: error)),
      ),
    );
  }
}

class Ciyue extends StatefulWidget {
  const Ciyue({super.key});

  @override
  State<Ciyue> createState() => _CiyueState();
}

class _CiyueState extends State<Ciyue> with WidgetsBindingObserver {
  /// Brightness last propagated to the native title bar, if any.
  Brightness? _appliedWindowBrightness;

  /// Keep the native title bar's caption buttons visible on Windows. The
  /// template code in windows/runner only follows the OS theme, and nothing
  /// ever told the window manager which brightness the app uses, so a light
  /// app theme could leave the glyphs painted against the wrong background.
  /// The window_manager plugin derives the caption theme from the OS theme
  /// and this brightness together, which keeps the glyphs visible in all
  /// four system x app combinations.
  Future<void> _syncWindowBrightness() async {
    if (!Platform.isWindows) return;
    final brightness = switch (settings.themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    if (brightness == _appliedWindowBrightness) return;
    _appliedWindowBrightness = brightness;
    try {
      nativeapi.Application.instance.setBrightness(switch (brightness) {
        Brightness.light => nativeapi.Brightness.light,
        Brightness.dark => nativeapi.Brightness.dark,
      });
    } catch (error) {
      talker.warning("Failed to sync window brightness: $error");
    }
  }

  ColorScheme _applyPureBlackDarkScheme(ColorScheme colorScheme) {
    if (colorScheme.brightness != Brightness.dark) {
      return colorScheme;
    }

    return colorScheme.copyWith(
      surface: Colors.black,
      surfaceDim: Colors.black,
      surfaceBright: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainerLow: Colors.black,
      surfaceContainer: Colors.black,
      surfaceContainerHigh: Colors.black,
      surfaceContainerHighest: Colors.black,
      surfaceTint: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Theme changes rebuild through refresh(); the OS-brightness half of
    // ThemeMode.system arrives via didChangePlatformBrightness.
    unawaited(_syncWindowBrightness());
    final locale = localeFromLanguageCode(settings.language);

    if (!settings.enableDynamicColor) {
      final Color seedColor = settings.themeSeedColor;
      final ColorScheme lightColorScheme = ColorScheme.fromSeed(
        seedColor: seedColor,
      );
      final ColorScheme darkColorScheme = ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: Brightness.dark,
      );

      return buildMaterialApp(lightColorScheme, darkColorScheme, locale);
    }

    if (!isDesktop()) {
      return DynamicColorBuilder(
        builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
          ColorScheme? lightColorScheme;
          ColorScheme? darkColorScheme;

          if (lightDynamic != null && darkDynamic != null) {
            lightColorScheme = lightDynamic.harmonized();
            darkColorScheme = darkDynamic.harmonized();
          }

          return buildMaterialApp(lightColorScheme, darkColorScheme, locale);
        },
      );
    } else {
      final lightColorScheme = accentColor != null
          ? ColorScheme.fromSeed(seedColor: accentColor!)
          : null;
      final darkColorScheme = accentColor != null
          ? ColorScheme.fromSeed(
              seedColor: accentColor!,
              brightness: Brightness.dark,
            )
          : null;

      return buildMaterialApp(lightColorScheme, darkColorScheme, locale);
    }
  }

  Widget buildMaterialApp(
    ColorScheme? lightColorScheme,
    ColorScheme? darkColorScheme,
    Locale? locale,
  ) {
    final ColorScheme resolvedDarkColorScheme;
    if (darkColorScheme != null) {
      resolvedDarkColorScheme = darkColorScheme;
    } else {
      resolvedDarkColorScheme = ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      );
    }

    final ColorScheme darkScheme;
    if (settings.pureBlackDarkMode) {
      darkScheme = _applyPureBlackDarkScheme(resolvedDarkColorScheme);
    } else {
      darkScheme = resolvedDarkColorScheme;
    }

    final smartDialogBuilder = FlutterSmartDialog.init();

    ThemeData buildTheme(ColorScheme? scheme, {required bool isDark}) {
      final resolvedScheme =
          scheme ??
          ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: isDark ? Brightness.dark : Brightness.light,
          );
      final isPureBlack = isDark && settings.pureBlackDarkMode;
      final effectiveScheme = isPureBlack
          ? _applyPureBlackDarkScheme(resolvedScheme)
          : resolvedScheme;

      final theme = ThemeData(
        colorScheme: effectiveScheme,
        // The e-ink mode removes motion instead of restyling: no ripple, and
        // every route shows its page immediately rather than sliding in.
        splashFactory: settings.eInkMode ? NoSplash.splashFactory : null,
        pageTransitionsTheme: settings.eInkMode
            ? noAnimationPageTransitions
            : null,
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: effectiveScheme.outlineVariant.withValues(alpha: 0.5),
              width: 0.8,
            ),
          ),
          clipBehavior: Clip.antiAlias,
        ),
        dialogTheme: DialogThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        listTileTheme: ListTileThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 2,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: effectiveScheme.surfaceContainerHighest.withValues(
            alpha: 0.4,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: effectiveScheme.outlineVariant.withValues(alpha: 0.4),
              width: 0.8,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: effectiveScheme.primary, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),
      );

      // On Linux the default CJK font is matched first and has no IPA glyphs;
      // Flutter then draws tofu instead of trying another family per glyph.
      return theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamilyFallback: ipaFontFallbacks),
      );
    }

    final app = SafeArea(
      top: false,
      bottom: false,
      child: MaterialApp.router(
        title: "Ciyue",
        theme: buildTheme(lightColorScheme, isDark: false),
        darkTheme: buildTheme(darkScheme, isDark: true),
        themeMode: settings.themeMode,
        locale: locale,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
          const FallbackMaterialLocalizationsDelegate(),
          const FallbackWidgetsLocalizationsDelegate(),
          const FallbackCupertinoLocalizationsDelegate(),
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        // A theme flip is a full repaint on an e-ink panel; applying it
        // instantly keeps the ghosting to a single frame.
        themeAnimationDuration: settings.eInkMode
            ? Duration.zero
            : const Duration(milliseconds: 200),
        builder: (BuildContext context, Widget? child) {
          // Widgets that honour the accessibility flag (page turn animations,
          // scrollbars, some implicit animations) also stop animating.
          Widget content = settings.eInkMode
              ? MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child ?? const SizedBox.shrink(),
                )
              : (child ?? const SizedBox.shrink());
          // The floating window is placed well inside the display, so the
          // system-bar insets it inherits would only shrink the card
          // (issue #905).
          if (runningInFloatingWindow) {
            // The OCR card needs the app's theme and localizations, so its
            // draggable shell lives inside the MaterialApp. It also captures
            // the system-bar insets before they are removed below, because
            // the card can sit against any edge of the display.
            content = floatingWindowContent(context, content);
            content = floatingWindowSafeArea(context, content);
          }
          // Some dependencies still use package:flutter/material.dart.
          // Keep their legacy ThemeData and MaterialLocalizations working
          // while they are migrated to package:material_ui.
          // ignore: deprecated_member_use
          return MaterialUiCompatibilityBridge(
            child: smartDialogBuilder(context, content),
          );
        },
      ),
    );

    if (!runningInFloatingWindow) {
      return app;
    }

    // The transparent mode keeps a centred card with a tap-outside dismiss
    // target; the half-screen mode fills its whole opaque window instead.
    return floatingWindowView(child: app);
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    refreshAll = refresh;

    // E-ink readers page with their own keys; the Android side reports them
    // through this handler. Until an entry asks for the keys they stay the
    // system's, so the volume rocker keeps working as a volume rocker.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HardwareKeyPaging.start(
        ProviderScope.containerOf(context, listen: false),
      );
      unawaited(_openPendingOcrModelStore());
    });
  }

  /// The scanner opens the Resource Store when no OCR model is installed.
  /// The native side leaves a flag so a cold start lands here too.
  Future<void> _openPendingOcrModelStore() async {
    if (!await ScreenOcrPreferences().takeOpenStoreRequest()) return;
    if (!mounted) return;
    unawaited(router.push("/store?type=ocr_model"));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_openPendingOcrModelStore());
    }
  }

  @override
  void didChangePlatformBrightness() {
    unawaited(_syncWindowBrightness());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    disposeTrayMenu();
    super.dispose();
  }

  void refresh() {
    setState(() {});
    if (isDesktop()) {
      unawaited(initTrayMenu());
    }
  }
}
