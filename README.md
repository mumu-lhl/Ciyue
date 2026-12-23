# Ciyue

[![GitHub Release](https://img.shields.io/github/v/release/mumu-lhl/Ciyue)](https://github.com/mumu-lhl/Ciyue/releases/latest)
[![GitHub Downloads (all assets, all releases)](https://img.shields.io/github/downloads/mumu-lhl/Ciyue/total)](https://github.com/mumu-lhl/Ciyue/releases/latest)
[![F-Droid Version](https://img.shields.io/f-droid/v/org.eu.mumulhl.ciyue)](https://f-droid.org/packages/org.eu.mumulhl.ciyue/)
[![Translation status](https://hosted.weblate.org/widget/ciyue/svg-badge.svg)](https://hosted.weblate.org/engage/ciyue/)

English | [中文](./README_CN.md) | [Türkçe](./README.tr.md)

A dictionary for Android, Windows, Linux, and macOS, supporting MDX/MDD, StarDict, Babylon (.bgl), and ZIM dictionaries.

## Features

* Support MDX/MDD, StarDict, Babylon (.bgl), and ZIM dictionaries
* Search across multiple dictionaries at once
* Full-text search across dictionary content
* Multi-source translation, including free services and AI providers (OpenAI, Gemini, DeepSeek, and more)
* AI chat with custom prompts
* Structured AI word explanations
* Word book and mistake book with review quizzes
* Flashcards with FSRS spaced repetition
* AI writing check
* Read aloud with pronunciation packs, online pronunciation (Wiktionary, Forvo), and text-to-speech
* Cloud sync for settings, word book, and history (WebDAV, S3, SFTP)
* Floating window for looking up words anywhere
* Material You design

## Screenshots

| <img src="./metadata/en-US/images/phoneScreenshots/1.png"> | <img src="./metadata/en-US/images/phoneScreenshots/2.png"> | <img src="./metadata/en-US/images/phoneScreenshots/3.png"> | <img src="./metadata/en-US/images/phoneScreenshots/4.png"> | <img src="./metadata/en-US/images/phoneScreenshots/5.png"> |
|-|-|-|-|-|

## Install

[![Packaging status](https://repology.org/badge/vertical-allrepos/ciyue.svg)](https://repology.org/project/ciyue/versions)

[<img src="https://github.com/NeoApplications/Neo-Backup/raw/034b226cea5c1b30eb4f6a6f313e4dadcbb0ece4/badge_github.png"
    alt="Get it on GitHub"
    height="80">](https://github.com/mumu-lhl/Ciyue/releases/latest)
[<img src="https://f-droid.org/badge/get-it-on.png"
     alt="Get it on F-Droid"
     height="80">](https://f-droid.org/packages/org.eu.mumulhl.ciyue/)
[<img src="https://raw.githubusercontent.com/ImranR98/Obtainium/main/assets/graphics/badge_obtainium.png"
     alt="Get it on Obtainium"
     height="80">](https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/mumu-lhl/Ciyue)

### Arch Linux

You can install Ciyue from the [AUR](https://aur.archlinux.org/packages/ciyue) or [archlinuxcn](https://github.com/archlinuxcn/repo/tree/master/archlinuxcn/ciyue) repository via your choice of [AUR helpers](https://wiki.archlinux.org/title/AUR_helpers).

```bash
yay -S ciyue
```

### AppImage

- Install via [AppMan](https://github.com/ivan-hc/AppMan) (rootless)

  ```bash
  appman -i ciyue
  ```
- Install via [AM](https://github.com/ivan-hc/AM)

  ```bash
  am -i ciyue
  ```

### Flatpak

Download `ciyue-x86_64.flatpak` from a release and install it with:

```bash
flatpak install --user ./ciyue-x86_64.flatpak
```

## Recommended Dictionaries

See [Wiki](https://github.com/mumu-lhl/Ciyue/wiki#recommended-dictionaries).

## Permissions

### INTERNET (Internet)

Ciyue uses WebView to display words in a dictionary, and WebView needs INTERNET permission to work, even if when displaying local data.

When checking for updates or requesting third-party services (such as AI Provider), Ciyue will use this permission. Ciyue will not independently initiate requests. 

## Discord

[Join our Discord server](https://discord.gg/BazBZuvKZG) to connect with the community!

QQ Group: `1057888678`

## Translation

You can visit [Weblate](https://hosted.weblate.org/engage/ciyue/) to add languages or fill in translations.

[![Translation status](https://hosted.weblate.org/widget/ciyue/multi-auto.svg)](https://hosted.weblate.org/engage/ciyue/)

## Sponsors

Thanks to their sponsorship for supporting the development of Ciyue!

You can donate at [Afdian](https://afdian.com/a/mumulhl), [Unifans](https://app.unifans.io/c/mumulhl) (Global), or wechat qr code:

<img height="300" src="./assets/wechat_pay.webp">

||
|-|
|The Blank Peiming|
|爱发电用户_c3f76|
|爱发电用户_8267c|
|蕬縌玢沰|
|爱发电用户_1b0db|
|爱发电用户_nW9j|

## Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md) for guidelines on how to contribute to this project.

## Contributors

[![Contributor](https://contrib.rocks/image?repo=mumu-lhl/Ciyue)](https://github.com/mumu-lhl/Ciyue/graphs/contributors)

## Terms of Services

[Terms of Services](./TERMS_OF_SERVICE.md)

## Privacy Policy

[Privacy Policy](./PRIVACY_POLICY.md)

## Disclaimer

Using Ciyue means you acknowledge and agree that the maintainers and contributors of Ciyue are not responsible for any direct or indirect losses, problems, or adverse consequences arising from the use of Ciyue. This software is provided "as is," and users assume all risks associated with its use. 

## Code Signing Policy

Free code signing provided by [SignPath.io](https://signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).

- **Scope**: Official Windows releases (`ciyue.exe` and `ciyue-installer.exe`) built on GitHub Actions from tagged releases in this repository. Third-party binaries (such as `flutter_windows.dll` and `WebView2Loader.dll`) are shipped unmodified and are not re-signed.
- **Roles**:
  - Committers and Reviewers: repository maintainers (`@mumu-lhl`)
  - Approvers: `@mumu-lhl` (every release signing request requires manual approval; CI accounts only have submitter permissions)
- **Privacy**: Ciyue processes local dictionary files offline and does not transmit user data to external servers unless explicitly triggered by user-configured features (such as WebView rendering, update checks, cloud sync, or AI providers).


## License

[MIT](./LICENSE)

### Babylon glossary import

Select a .bgl file on desktop or import its folder on Android. Ciyue converts
headwords, aliases and HTML definitions to a local StarDict copy. Keep the
original file for reimport. Conversion needs temporary space for the inflated
glossary and space for the resulting dictionary.

Rescanning the folder or selecting the same file again checks the source
path, modification time, size, SHA-256 digest and converter version against
private metadata. A changed source is converted before replacing the old
copy. Invalid input leaves the last successful copy in place. The dictionary
keeps its ID and group assignments. A move to a new path is a separate import.
No background file watcher runs.

Supports UTF-8, Windows-1250 through 1257, Windows-874, GBK and Shift JIS.
Embedded media, inline charset changes and Babylon-specific annotation fields
are not converted. Limits are 1 GiB inflated, 16 MiB per parsed block and
two million index entries.
