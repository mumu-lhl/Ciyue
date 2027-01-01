# Download

Ciyue runs on Android, Windows, Linux, and macOS.

## Stable

Download the [latest release](https://github.com/mumu-lhl/Ciyue/releases/latest) — recommended for most users.

### Android

<p>
  <a href="https://github.com/mumu-lhl/Ciyue/releases/latest">
    <img src="https://github.com/NeoApplications/Neo-Backup/raw/034b226cea5c1b30eb4f6a6f313e4dadcbb0ece4/badge_github.png" alt="Get it on GitHub" height="80" />
  </a>
  <a href="https://f-droid.org/packages/org.eu.mumulhl.ciyue/">
    <img src="https://f-droid.org/badge/get-it-on.png" alt="Get it on F-Droid" height="80" />
  </a>
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/mumu-lhl/Ciyue">
    <img src="https://raw.githubusercontent.com/ImranR98/Obtainium/main/assets/graphics/badge_obtainium.png" alt="Get it on Obtainium" height="80" />
  </a>
</p>

Tip: [Obtainium](https://obtainium.imranr.dev/) tracks GitHub releases directly, so you get updates faster than F-Droid, whose builds can lag behind.

### Windows

Download the installer (`ciyue-installer.exe`) or portable ZIP from the [latest release](https://github.com/mumu-lhl/Ciyue/releases/latest). On an Arm64 PC, choose the files ending in `-arm64`.

### Linux

- **Flatpak**: download `ciyue-x86_64.flatpak` from a release and install it with:

  ```bash
  flatpak install --user ./ciyue-x86_64.flatpak
  ```

- **Arch Linux**: install from the [AUR](https://aur.archlinux.org/packages/ciyue) or [archlinuxcn](https://github.com/archlinuxcn/repo/tree/master/archlinuxcn/ciyue) repository:

  ```bash
  yay -S ciyue
  ```

- **AppImage**:
  - via [AppMan](https://github.com/ivan-hc/AppMan) (rootless): `appman -i ciyue`
  - via [AM](https://github.com/ivan-hc/AM): `am -i ciyue`

### macOS

Download the DMG (`ciyue-macos.dmg`) from the [latest release](https://github.com/mumu-lhl/Ciyue/releases/latest).

Ciyue needs macOS 12 (Monterey) or later. The DMG is a universal build, so it runs on both Apple Silicon and Intel Macs. Launch at login needs macOS 13 (Ventura) or later; on macOS 12 the setting has no effect.

## Nightly

Nightly builds are published every night from the latest main branch. They include the newest features, but may be unstable. Download the [latest nightly build](https://github.com/mumu-lhl/Ciyue/releases/tag/nightly).

## After installing

Ciyue does not ship with dictionaries. See [Download dictionaries](./guide/getting-started#download-dictionaries) to add your first dictionary.
