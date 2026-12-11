import "dart:io";

import "package:launch_at_startup/launch_at_startup.dart";
import "package:package_info_plus/package_info_plus.dart";

class StartupService {
  static LaunchAtLogin? _login;

  static Future<void> init() async {
    final packageInfo = await PackageInfo.fromPlatform();
    _login?.dispose();
    // The id doubles as the autostart entry name, matching the old
    // setup(appName: ...) behavior; the display name is the app name.
    _login = LaunchAtLogin.createWithIdAndDisplayName(
      packageInfo.appName,
      packageInfo.appName,
    );
    _login?.setProgram(Platform.resolvedExecutable, const []);
  }

  static Future<void> setLaunchAtStartup(bool value) async {
    final login = _login;
    if (login == null) {
      throw UnsupportedError(value ? "enable" : "disable");
    }
    if (value) {
      login.enable();
    } else {
      login.disable();
    }
  }
}
