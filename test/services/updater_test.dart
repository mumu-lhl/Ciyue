import "dart:ffi" show Abi;

import "package:ciyue/services/updater.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("signed desktop updates are for Windows x64 and Linux", () {
    expect(Updater.supportsDesktopUpdatesOn(Abi.windowsX64), isTrue);
    expect(Updater.supportsDesktopUpdatesOn(Abi.linuxX64), isTrue);
    expect(Updater.supportsDesktopUpdatesOn(Abi.linuxArm64), isTrue);
    // The feed would replace the Arm64 app with the x64 one.
    expect(Updater.supportsDesktopUpdatesOn(Abi.windowsArm64), isFalse);
    expect(Updater.supportsDesktopUpdatesOn(Abi.macosArm64), isFalse);
  });

  group("Updater.isNewerVersion", () {
    bool isNewer(String latest, {required String than}) =>
        Updater.isNewerVersion(installedVersion: than, latestVersion: latest);

    test("reports newer releases only", () {
      expect(isNewer("2.10.0", than: "2.9.0"), isTrue);
      expect(isNewer("2.4.0", than: "2.4.0"), isFalse);
      expect(isNewer("2.3.0", than: "2.4.0"), isFalse);
    });

    test("orders preview releases", () {
      expect(isNewer("2.5.0-beta.1", than: "2.4.0"), isTrue);
      expect(isNewer("2.5.0-beta.10", than: "2.5.0-beta.9"), isTrue);
      expect(isNewer("2.5.0", than: "2.5.0-beta.1"), isTrue);
      // Regression: after switching from preview to stable, the older stable
      // release was reported as an update.
      expect(isNewer("2.4.0", than: "2.5.0-beta.1"), isFalse);
    });

    test("falls back to inequality for macOS preview versions", () {
      expect(isNewer("2.5.0-beta.2", than: "2.5.0.1"), isTrue);
    });
  });

  group("Updater.displayVersion", () {
    test("strips a leading v from stable and preview tags", () {
      expect(Updater.displayVersion("v2.2.0"), "2.2.0");
      expect(Updater.displayVersion("v2.0.0-beta.1"), "2.0.0-beta.1");
    });

    test("keeps the rolling nightly tag intact", () {
      // Regression: substring(1) turned the tag "nightly" into "ightly".
      expect(Updater.displayVersion("nightly"), "nightly");
    });
  });

  group("Updater.nightlyUpdateAvailable", () {
    const body =
        "Latest commit: Merge pull request #845 from yx-wh/docs/word-forms-wording\n"
        "Commit hash: 7fe88820\n"
        "Build date: 2026-11-10T21:38:18Z";

    test("up to date when the installed commit matches the release body", () {
      expect(
        Updater.nightlyUpdateAvailable(
          installedCommit: "7fe88820",
          releaseBody: body,
        ),
        isFalse,
      );
    });

    test("update available when the release was built from a newer commit", () {
      expect(
        Updater.nightlyUpdateAvailable(
          installedCommit: "7fe88820",
          releaseBody: body.replaceAll("7fe88820", "cc44a723"),
        ),
        isTrue,
      );
    });

    test("falls back to reporting an update without a baked commit", () {
      expect(
        Updater.nightlyUpdateAvailable(installedCommit: "", releaseBody: body),
        isTrue,
      );
    });

    test("falls back to reporting an update when the body has no commit", () {
      expect(
        Updater.nightlyUpdateAvailable(
          installedCommit: "7fe88820",
          releaseBody: "No hash here",
        ),
        isTrue,
      );
    });

    test("up to date when the installed hash is a shorter prefix", () {
      // Regression: the APK bakes the hash from a shallow clone (7
      // chars) while the release body is written from a full clone (8
      // chars), so the same commit compares unequal under `!=`.
      expect(
        Updater.nightlyUpdateAvailable(
          installedCommit: "7fe8882",
          releaseBody: body,
        ),
        isFalse,
      );
    });

    test("up to date when the body hash is a shorter prefix", () {
      expect(
        Updater.nightlyUpdateAvailable(
          installedCommit: "7fe88820",
          releaseBody: body.replaceAll("7fe88820", "7fe8882"),
        ),
        isFalse,
      );
    });
  });
}
