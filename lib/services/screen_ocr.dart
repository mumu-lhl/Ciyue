import "dart:io";

import "package:flutter/services.dart";

/// Dart side of the Android on-screen OCR service.
///
/// The service, the floating button and the MediaProjection live natively;
/// this class only starts and stops the service and reports the overlay
/// permission to the settings page.
class ScreenOcr {
  const ScreenOcr._();

  static const _platform = MethodChannel("org.eu.mumulhl.ciyue");

  static bool get isSupported => Platform.isAndroid;

  /// Starts the persistent floating button. Returns false when the overlay
  /// permission is missing or the service could not be started.
  static Future<bool> start() async {
    if (!isSupported) return false;
    try {
      return await _platform.invokeMethod<bool>("screenOcrStart") ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> stop() async {
    if (!isSupported) return;
    try {
      await _platform.invokeMethod("screenOcrStop");
    } on PlatformException {
      // The service is already gone; nothing to do.
    }
  }

  static Future<bool> isRunning() async {
    if (!isSupported) return false;
    try {
      return await _platform.invokeMethod<bool>("screenOcrIsRunning") ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> canDrawOverlays() async {
    if (!isSupported) return false;
    try {
      return await _platform.invokeMethod<bool>("screenOcrCanDrawOverlays") ??
          false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the system "display over other apps" screen for Ciyue.
  static Future<void> openOverlaySettings() async {
    if (!isSupported) return;
    try {
      await _platform.invokeMethod("screenOcrOpenOverlaySettings");
    } on PlatformException {
      // The settings screen could not be opened; the page re-checks on resume.
    }
  }

  /// Whether accessibility screenshots are available (Android 11+).
  static Future<bool> isAccessibilitySupported() async {
    if (!isSupported) return false;
    try {
      return await _platform.invokeMethod<bool>(
            "screenOcrAccessibilitySupported",
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  /// Whether the user enabled the capture-only accessibility service.
  static Future<bool> isAccessibilityEnabled() async {
    if (!isSupported) return false;
    try {
      return await _platform.invokeMethod<bool>(
            "screenOcrAccessibilityEnabled",
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the system accessibility service list for the one-time toggle.
  static Future<void> openAccessibilitySettings() async {
    if (!isSupported) return;
    try {
      await _platform.invokeMethod("screenOcrOpenAccessibilitySettings");
    } on PlatformException {
      // The settings screen could not be opened; the page re-checks on resume.
    }
  }
}
