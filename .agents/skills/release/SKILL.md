---
name: release
description: 发布新版本的更新日志流程。在用户要求发布新版本时使用
---

# Release 流程

发布新版本 `<version>`时，按以下步骤操作：

1. 从 git 获取上个正式版本 tag 至 `HEAD` 的 commit。
2. 筛选出仅对用户有影响的功能、bug 修复、性能提升和样式改变的更改。
3. 将筛选出的内容按对应语言写入 `changelogs/` 下的每个更新日志中。
4. 迭代 `pubspec.yaml` 中的版本
5. 在项目根目录执行以下命令生成 `CHANGELOG.md`：
   ```bash
   git cliff --tag <version> --ignore-tags ".*-.*|^nightly$" -o
   ```
6. 提交，打 tag
