# 词悦

[![GitHub Release](https://img.shields.io/github/v/release/mumu-lhl/Ciyue)](https://github.com/mumu-lhl/Ciyue/releases/latest)
[![GitHub Downloads (all assets, all releases)](https://img.shields.io/github/downloads/mumu-lhl/Ciyue/total)](https://github.com/mumu-lhl/Ciyue/releases/latest)
[![F-Droid 版本](https://img.shields.io/f-droid/v/org.eu.mumulhl.ciyue)](https://f-droid.org/packages/org.eu.mumulhl.ciyue/)
[![翻译状态](https://hosted.weblate.org/widget/ciyue/svg-badge.svg)](https://hosted.weblate.org/engage/ciyue/)

[English](./README.md) | 中文 | [Türkçe](./README.tr.md)

支持 Android、Windows、Linux、macOS，支持 MDX/MDD、StarDict 与 ZIM 词典。

## 特点
* 支持 MDX/MDD、StarDict 与 ZIM 词典
* 多词典同时搜索和显示
* 全文搜索，检索词典全文内容
* 多源翻译，包括免费服务与 AI 服务（OpenAI、Gemini、DeepSeek 等）
* AI 对话，支持自定义提示词
* AI 结构化单词解释
* 单词本与错题本，支持复习测验
* 抽认卡（FSRS 间隔重复）
* AI 写作检查
* 朗读，支持发音包、在线发音（Wiktionary、Forvo）与语音合成
* 云同步，同步设置、单词本与历史记录（WebDAV、S3、SFTP）
* 悬浮窗，随时查词
* Material You 设计

## 截图

| <img src="./metadata/en-US/images/phoneScreenshots/1.png"> | <img src="./metadata/en-US/images/phoneScreenshots/2.png"> | <img src="./metadata/en-US/images/phoneScreenshots/3.png"> | <img src="./metadata/en-US/images/phoneScreenshots/4.png"> | <img src="./metadata/en-US/images/phoneScreenshots/5.png"> |
|-|-|-|-|-|

## 安装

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

您可以从 [AUR](https://aur.archlinux.org/packages/ciyue) 或 [archlinuxcn](https://github.com/archlinuxcn/repo/tree/master/archlinuxcn/ciyue) 仓库安装词悦。

```bash
# yay
yay -S ciyue

# paru
paru -S ciyue
```

### Flatpak

从 release 下载 `ciyue-x86_64.flatpak`，然后安装：

```bash
flatpak install --user ./ciyue-x86_64.flatpak
```

## 推荐词典

见 [Wiki](https://github.com/mumu-lhl/Ciyue/wiki#recommended-dictionaries)。

## 权限

### INTERNET（互联网）

词悦使用 WebView 显示单词，WebView 即使显示本地数据也需要 INTERNET 权限才能正常工作。

检查更新或请求第三方服务（如 AI Provider）时，词悦会使用该权限。词悦不会自主发起请求。

## Discord

[加入我们的 Discord 服务器](https://discord.gg/BazBZuvKZG) 来与社区联系！

QQ 群：`1057888678`

## 翻译

您可以到 [Weblate](https://hosted.weblate.org/engage/ciyue/) 添加语言或补齐翻译。

[![翻译状态](https://hosted.weblate.org/widget/ciyue/multi-auto.svg)](https://hosted.weblate.org/engage/ciyue/)

## 赞助者

感谢他们的赞助支持了词悦的开发！

您可以在 [爱发电](https://afdian.com/a/mumulhl)，[引力圈](https://app.unifans.io/c/mumulhl) (全球) 赞助，或者微信赞助码：

<img height="300" src="./assets/wechat_pay.webp">

||
|-|
|The Blank Peiming|
|爱发电用户_c3f76|
|爱发电用户_8267c|
|蕬縌玢沰|
|爱发电用户_1b0db|
|爱发电用户_nW9j|

## 贡献指南

请参阅 [CONTRIBUTING.md](./CONTRIBUTING.md) 以了解如何为本项目做出贡献。

## 贡献者

<a href="https://github.com/mumu-lhl/Ciyue/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=mumu-lhl/Ciyue" />
</a>

## 服务条款

[Terms of Services](./TERMS_OF_SERVICE.md)

## 隐私协议

[Privacy Policy](./PRIVACY_POLICY.md)

## 免责声明

使用词悦意味着您承认并同意词悦的维护者和贡献者不对因使用词悦而造成的任何直接或间接的损失、问题或不良后果承担任何责任。 本软件按“原样”提供，用户承担与其使用相关的所有风险。

## 代码签名政策

免费代码签名由 [SignPath.io](https://signpath.io/) 提供，证书由 [SignPath Foundation](https://signpath.org/) 颁发。

- **范围**：仅对本仓库通过官方 GitHub Actions 发布的 Windows 产物（主程序 `ciyue.exe` 与安装包 `ciyue-installer.exe`）进行签名。第三方二进制文件（如 `flutter_windows.dll`、`WebView2Loader.dll` 等）按原样分发，不会重新签名。
- **角色**：
  - 提交者与审核者：仓库维护者（`@mumu-lhl`）
  - 批准者：`@mumu-lhl`（正式发布的每次签名请求都需要人工审批；CI 账号仅具有提交者（Submitter）权限）
- **隐私**：词悦在本地离线处理词典文件，仅在用户主动启用需要联网的功能（如 WebView 渲染、检查更新、云同步或 AI 服务）时才会向外部服务发起请求。

## 开源许可证

[MIT](./LICENSE)
