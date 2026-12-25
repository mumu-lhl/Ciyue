# 指南

欢迎来到词悦文档。从这里安装应用、添加词典，充分使用它的各项功能。

## 目录

- [快速上手](./getting-started) —— 在设备上安装词悦、下载词典、完成基础设置。
- [阅读模式](./reading-mode) —— 把词典当书按自身顺序读下去：跳号条、词典内查找、位置记忆。
- [词典格式](./dictionary-formats) —— `.mdx`/`.mdd` 与 StarDict 内部是什么、`res.zip` 怎么用、两种格式之间如何转换。
- [文字识别（OCR）](./ocr) —— 从图片与屏幕中取词查词典，并把识别出的文字填入翻译（Android）。
- [翻译](./translation) —— 并行查询 20 多个免费源、官方 API 源与 AI 翻译源，并排对比结果。
- [云同步](./cloud-sync) —— 通过 WebDAV、SFTP 或 S3 在多设备间同步单词本、标签、抽认卡和历史记录。
- [词形还原](./word-forms) —— 用 Hunspell 把变形词追溯到原形，并说明「兜底」与「补充」两种模式的差别。
- [词典外观](./appearance) —— 让词典页跟随 App 主题、修复深色模式下看不清的词条、注入自定义 CSS，并调整面板标题的样式与对齐。
- [发音与发音包](./pronunciation) —— 哪些音频格式能播、点了没声音怎么排查、把不支持的格式批量转换。
- [命令行与 ciyue://](./command-line) —— 从终端或链接直接查词，重复启动复用已运行窗口。
- [键盘快捷键](./keyboard-shortcuts) —— 沿用 GoldenDict-ng 与 EBWin 习惯的快捷键，覆盖查词、标签、分组、缩放与阅读模式；接外接键盘的 Android 设备同样适用。
- [词条内链接](./dictionary-links) —— 词条可用的 `entry://`、`bword://` 写法，以及词条名含 `#` 时如何转义。
- [常见问题](./faq) —— 常见问题的解答。

## 实现与原理

词悦内部如何工作——写给词典制作者与贡献者。

- [词典链接 Scheme 原理](../internals/dictionary-link-schemes) —— GoldenDict-ng、MDict、Babylon 各自如何处理每种 scheme，词悦在何处更进一步。
- [词形还原的实现](../internals/word-forms) —— 词悦内置的 Hunspell 补丁、中文异体字表的设计、NFC 归一化，以及直接测试词典。
