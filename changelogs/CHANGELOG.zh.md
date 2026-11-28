---
## [2.4.0](https://github.com/mumu-lhl/Ciyue/compare/v2.3.0..v2.4.0) - 2026-11-28

### 新功能

- **个人词典** - 支持在应用内创建自定义词典，提供 Markdown 词条编辑与实时预览、词头别名，以及 DSL（`.dsl` / `.dsl.dz`）导入与导出
- **应用内资源商店** - 可在应用内浏览并下载词典、Hunspell 词表与音频包，支持多语言元数据、多目录源与断点续传等稳健下载
- **桌面端系统级查词** - 支持通过可自定义的全局快捷键（Ctrl+Alt+C，macOS 为 Cmd+Option+C）或可选的划词气泡在任意应用中查词与翻译，并支持应用排除列表
- **分屏实时词头面板** - 分屏左侧面板现在会列出匹配的词头，支持方向键导航、兼容输入法组合的搜索框，以及在 WebView 内使用 Ctrl+B
- **词条工具栏预设** - 新增单行与双行词条工具栏布局预设
- **展开模式面板标题** - 展开模式下的词典标题支持主题色着色，并可配置标题样式与对齐方式，展开面板时标题保持固定不跳动
- **AI 释义增强** - 新增手动触发模式、按模型配置门控解释入口，并在释义中加入源语言提示与罗马音注音
- **Hunspell 词表分组** - Hunspell 词表现在可以按词典分组限定生效范围
- **存储管理重设计** - 采用 Telegram 风格重新设计存储管理页面
- **浏览器扩展与 Web UI** - 焕新浏览器扩展与内置 Web UI，支持自定义主题色、深色模式、中英文统一本地化与原生风格划词按钮
- **翻译** - 补全繁体中文翻译，新增小篆（`zh_Seal`）界面语言

### 修复

- **（Linux）** 恢复 WPE WebView 中的鼠标与触摸文本选择，修复右键菜单弹出与关闭逻辑，右键不再丢失选区，并避免调整触摸选区时误触发滚动
- **（Android）** 悬浮弹窗现在会避开系统栏区域
- **（标签页）** 仅匹配到一本词典时也会正常显示词典名称
- **（StarDict）** 修复展开模式下短词条未左对齐的问题
- **（Hunspell）** 改为对单个词表分别限制预算，不再因超限丢弃全部建议
- **（数据库）** 修复未启用 Hunspell 源时 v27 升 v28 迁移崩溃的问题
- **（设置）** 将进阶开关移至外观设置页，设置变更时同步刷新音频控件，并避免在偏好加载完成前读取设置
- **（桌面端）** 修复 Windows、macOS 与 Linux 下的原生取词提供器

---
## [2.3.0](https://github.com/mumu-lhl/Ciyue/compare/v2.2.0..v2.3.0) - 2026-11-19

### 新功能

- **存储管理** - 总用量卡片加分类占用（词典、全文索引、缓存、数据库、音频包、聊天图片），缓存可单独清除或一键全清，旧文件管理器保留为 Android 子页面
- **墨水屏模式** - 无动效的墨水屏模式，支持翻页，历史记录也可翻页
- **Android 悬浮窗** - 悬浮窗位置与卡片大小现在可配置，样式自动选择，弹窗不超过卡片大小，横屏下查词弹窗位置自适应
- **搜索面板可调宽** - 分屏搜索面板现在可以拖动边缘调整宽度
- **导航滑动动画** - 切换导航目标时页面横向滑动
- **长按切换搜索模式** - 长按搜索模式按钮，在前缀、后缀、多词与全文搜索之间切换
- **音标字符回退字体** - ə、ɪ 等音标字符现在正常显示，不再是方框
- **全局快捷键改为可选** - Ctrl+Shift+M 全局快捷键现在默认关闭，在设置里开启
- **StarDict 与 ZIM 性能** - 冷启动、逐键建议与全文搜索更快，StarDict 词典改用二进制索引
- **Android 鼠标手势** - 鼠标手势现在转发到 WebView，中键返回
- **词典按标准模式渲染** - MDict 与 StarDict 词条现在按标准模式渲染
- **ZIM 索引进度** - 建索引时显示词典名与词条数，词条加载动画会说明在等什么
- **Linux 软件渲染回退** - 硬件渲染失败后，下次启动自动改用软件渲染
- **翻译** - 西班牙语翻译补全，新增撒丁语（Weblate）

### 修复

- **（更新器）** nightly 更新检查改为比较 commit hash，nightly 通道不再误报有更新
- **（平板）** 顶部导航栏不再遮挡平板状态栏
- **（搜索框）** AI 解释开启时不再出现第二个搜索框
- **（下拉菜单）** 下拉菜单现在有可见描边
- **（StarDict）** 词条图片跟随词条缩放，词条重建时图片不再消失
- **（快捷键）** 未找到页面上按 Esc 现在能正确交回焦点
- **（词形）** 双词短语现在能查到动词建议
- **（macOS）** window_manager 迁移后的构建失败已修复
- **（Windows）** 安装包现在显示正确版本号
- **（大屏）** 大屏词条页选中词保持同步，竖屏大平板上显示主页搜索框
- **（查词页）** 词典标签页与标签控制器保持同步
- **（Linux）** 修复 WebProcess 崩溃后的 WebView 崩溃与画面残留
- **（ZIM）** 建索引更稳：提前显示词条数，导入不再丢失索引，已删除的词典不再导致词条页异常
- **（悬浮窗）** 每次查词前刷新词典列表与设置

---

## [2.2.0](https://github.com/mumu-lhl/Ciyue/compare/v2.1.0..v2.2.0) - 2026-11-11

### 新功能

- **搜索模式切换** - 前缀、后缀、多词与全文四种搜索模式自由切换，全文索引总览页可以查看、重建或删除词典索引；搜索框里有清除与模式按钮，前缀/后缀用首页/末页图标区分
- **可折叠搜索面板** - 大屏上搜索面板可以折叠，竖屏平板改用手机布局
- **宽屏导航调整** - 宽屏导航与搜索框的角色重新调整，空白新标签页保留搜索框
- **桌面端鼠标手势** - 摇杆手势现在可以在 Linux（WPE）与 Windows 上切换词典与单词标签页，滚轮手势用左键触发，手势动作在设置的其他页配置
- **自定义右键菜单** - Windows 与 Linux 上改用词悦自己的右键菜单
- **新标签页查选中文字** - 桌面端选中文字后按 Ctrl+Enter，在新标签页里查这个词
- **词典标签页步进** - Alt+PgUp/PgDn 可以逐个切换词典标签页
- **中日韩异体字查词** - 查词时会组合单字异体字，异体写法也能找到词
- **StarDict 同名样式表** - 与词典同名的样式表文件现在自动加载
- **翻译** - 界面里硬编码的文案已本地化，繁体中文（香港/台湾）与德语翻译补全

### 修复

- **（快捷键）** 桌面快捷键在原生控件获得焦点时也能用了，历史记录导航统一用 Alt+↑/↓
- **（桌面端）** 前进/后退导航与建议视图已修复
- **（词表）** 桌面端词表现在可以翻页
- **（查词页）** 切换主题后词条内容立即跟随，包括维基百科这类 MediaWiki 皮肤的词典
- **（词典）** 开关词典后词条不再一直空白
- **（词典）** 非 ASCII 文件名的词典资源现在能以正确的字符集加载
- **（ZIM）** ZIM 词典内的文章链接现在打开为词条查询
- **（Linux）** 任务栏（如 XFCE）现在显示词悦图标
- **（Linux）** 关闭窗口或释放词条视图时不再偶发崩溃
- **（Linux）** 无 GPU 软件渲染的系统上查词不再崩溃
- **（Linux）** 安装包改用系统 OpenSSL，Debian 13 这类新发行版上的代理相关功能恢复正常
- **（Linux）** WebView 改按逻辑像素排版，高分屏上词条显示尺寸正确

---

## [2.1.0](https://github.com/mumu-lhl/Ciyue/compare/v2.0.1..v2.1.0) - 2026-11-03

### 新功能

- **全文搜索** - 在释义中查找单词，词典索引在后台建立，在词典属性页管理（状态、大小、重建、删除）
- **ZIM 词典** - 现在可以添加和阅读 Kiwix/ZIM 词典，词条标题解析正确
- **在线发音** - 发音可以来自 Wiktionary 和 Forvo，默认关闭，在音频设置里开启；结果会缓存，Forvo 请求有配额保护
- **Linux 原生语音** - Linux 现在通过 speech-dispatcher 或 espeak-ng 使用原生语音，在音频设置里可选语音、查看后端状态
- **本地网页服务与浏览器扩展** - 本地网页查询服务和浏览器扩展可以在浏览器里查 Ciyue 的词，支持词典分组、折叠、深色模式，以及网页里的 AI 解释/翻译
- **桌面端命令行与 ciyue:// 链接** - 桌面版接受命令行参数和 `ciyue://` 链接，包括编辑器集成，附带诊断信息和可读的文件日志
- **键盘快捷键与内容缩放** - 桌面键盘快捷键覆盖查词、标签页、词典分组和词条缩放；搜索框焦点保持正确，词条文字缩放的设置在 Android 重新加载后仍然保留
- **查词页词典分组切换器** - 查词页新增词典分组切换器，切换时保留上一个词条，展开栏里有 AI 对话按钮
- **多个 TTS 语音** - 可以保留多个 TTS 语音、排序和切换，当前语音显示清晰，长语音名不再溢出
- **长按发音控制** - 长按查词页的喇叭打开读音设置，触屏也可操作，面板不会被导航栏遮住
- **词条内锚点** - 指向词条内某一节的链接会落到正确的词典并滚动到正确位置，`##` 可转义字面井号
- **全角/半角查词变体** - 查词会尝试全角和半角拼法，搜索建议里折叠宽度差异，读取 StarDict 词条前先解析词头
- **日语长音建议** - 查不到词时，日语查词还会给出长音拼法的建议
- **云同步支持 StarDict** - StarDict 词典现在会像其他词典一样通过云同步携带
- **发音包支持 .zip/.zips** - 发音包可以用 .zip 和 .zips 文件添加，以前索引失败的包现在也能用了
- **TTS 试听文本可编辑** - 设置里的 TTS 试听文本现在可以编辑
- **词典分组可排序** - 在词典管理页可以调整词典分组的顺序
- **语言名以本族文字显示** - 设置里的语言列表用每种语言自己的文字显示语言名
- **侧边栏词典分组图标** - 侧边栏开关改用词典分组（书本）图标
- **full-dev 版专属名称与图标** - full-dev 版 Android 构建有了自己的应用名和紫色启动图标，同时安装时可以和正式版区分开
- **文档与翻译** - 新增词典格式、词典链接、键盘快捷键、命令行等指南；德语翻译已补全

### 修复

- **(android)** 现在可以从 SD 卡文件夹添加词典，路径无法解析时回退到复制方式
- **(词典)** 同时进行的 StarDict 查询可能返回错误结果，现在串行处理并发读取
- **(词典)** 关闭一个从未完成加载的词典不再卡住
- **(词典)** 文件检查时不再删除健康的 StarDict 词典
- **(词典)** 在分组加载过程中开关词典的设置现在会保留
- **(查词)** 查词不再在 Hunspell 加载完成前就返回结果，分组加载完成后会丢弃缓存的旧结果
- **(查词)** 查句子时能更可靠地找到其中的动词短语，德语长复合词也能正确拆分了
- **(stardict)** StarDict 词条里的声音链接可以播放了，词典转换工具嵌入的音频和视频也能播放了
- **(linux)** 应用现在在任务栏和托盘里显示图标，并关联到桌面文件
- **(linux)** 使用 VirGL 软件渲染的系统上词典词条可以正确渲染了
- **(linux)** Linux 打包改用宿主系统的 Wayland、GLib/GStreamer 和 GTK，桌面输入法可以工作了，宿主库冲突也消除了
- **(windows)** 点击词典词条和声音链接现在通过 JS 桥接正常工作了
- **(windows)** 没有 WebView2 运行时的 Windows 上，启动时会提示安装，而不是直接失败
- **(查词页)** 切换词典分组时"未找到"页面会刷新
- **(设置)** 设置里的分段按钮不再挤压列表标题，空间不足时回退到能放下的样式
- **(设置)** 哥特语翻译不再在返回按钮和导航栏位置显示空框，标签不再溢出控件，"Gothic" 在语言列表里用哥特语书写
- **(设置)** 很长的翻译不再破坏主页导航栏
- **(查词页)** 查词页改用普通的返回按钮

---

## [2.0.1](https://github.com/mumu-lhl/Ciyue/compare/v2.0.0..v2.0.1) - 2026-10-29

### 新功能

- **未找到时的建议** - 查不到词时，页面现在会给出拼写建议、把长词拆成几个词头的读法、以及一句话里可能藏着的动词短语
- **词典资源支持 zip 包** - StarDict 的图片可以放在词典旁边的 `res.zip` 里，音频包也可以用 `.zip` 文件放在 `.mdd` 旁边，不用手动解压
- **查词变体** - 查词时会尝试词典里实际可能存的拼法，包括大小写和假名变体，大小写或写法不同也能找到
- **WebDAV 支持纯 HTTP** - 云同步现在接受纯 HTTP 的 WebDAV 服务器，局域网内的本地服务器也能用了
- **文档与翻译** - 关于页新增文档站链接，新增词形查询、外观与发音指南；中文翻译已补全

### 修复

- **(android)** 修复在 Mali 设备上回到前台后窗口一直黑屏的问题；在上游引擎修复之前，已禁用导致问题的 Impeller 渲染
- **(悬浮窗)** 修复第二次取词查词时黑屏、以及显示上一个词不更新的问题
- **(查词页)** 修复词典链接、资源路径与音频播放：链接打开正确的词、放在词典旁边的文件能找到、无法播放的发音会说明原因、死链会落到未找到页面
- **(查词)** 看起来相同但存储方式不同的词（比如带重音符号的字母）在历史、生词本与 Hunspell 里现在能一致匹配，不再为同一个词产生重复记录
- **(词典)** 导入词典失败时现在会说明原因，包括用了 LZO 压缩的文件（需要先转格式）；带压缩索引的 StarDict 词典现在可以导入；Hunspell 页面会显示哪些词表加载失败及原因
- **(词典)** 添加词典分组不再误报失败
- **(设置)** 设置页的最后一行不再被系统导航栏遮住
- **(云同步)** 重新绑定并同步后生词本界面会刷新，重新绑定按钮的文字已翻译
- **(windows)** 浅色模式下标题栏按钮可见，查词页内容会原地更新
- **(f-droid)** 修复可复现构建，F-Droid 可以正常发布更新

---

## [2.0.0](https://github.com/mumu-lhl/Ciyue/compare/v1.23.2..v2.0.0) - 2026-10-24

### 新功能

- **多源翻译** - 一次翻译同时查看多个来源的结果：免费在线服务、需要密钥的服务、以及你配置的任意 AI 服务，每个来源一张结果卡，可自由启用、禁用和排序
- **AI 对话升级** - 支持多个对话会话与流式回复，可附带图片提问、也能生成图片；新增专门的提示词管理页；AI 未配置时会明确提示缺少什么，不再静默无响应；新增 Agnes AI 服务商
- **学习复习闭环** - 测验答错的词自动收入错题本，可离线重练；新增选择、拼写、完形填空题型；加入情景练习，测验和对话都支持朗读
- **StarDict 词典** - 可像 MDict 一样添加 StarDict 词典（.ifo/.idx/.dict/.dz）；词条按应用主题原生渲染，HTML 词条仍用 WebView 打开
- **发音设置重做** - 可选发音包优先、仅发音包或仅 TTS；TTS 可调语速、音调并试听；发音包会显示条目数；键为 .mp3/.wav 的发音包现在也能播放
- **更新渠道** - 可在设置中切换正式版、测试版与 Nightly
- **桌面端查词页** - 新增前进、后退导航按钮
- **设置界面刷新** - 设置页与词典管理页改用更清爽的卡片布局
- **结构化单词释义** - AI 单词释义现在按固定结构展示并按应用主题原生渲染，模型不按结构输出时回退为普通文本

### 修复

- **(linux)** 修复 WebView 闪烁、黑屏、硬件 GPU 渲染损坏与 WebProcess 崩溃，内置 WebKit 运行时已升级
- **(词典)** 修复分组计数不刷新、删除词典后残留空行、开关词典时没有错误反馈
- **(翻译)** 修复重复点击导致付费翻译源重复计费、切换语言后结果不刷新
- **(查词页)** 修复从查词页继续搜索时页面无限堆叠、标签页历史不同步
- **(设置)** 修复一批设置、查词页与生词本的状态不更新和数据问题；修复 Hunspell 查询竞态
- **(f-droid)** 恢复 F-Droid 构建
- **（查词页）** 修复词典条目在 WebView 里不跟随应用深色主题；放在词典旁边的外部 .css/.js 文件现在会覆盖词典内置的同名文件
- **（悬浮窗）** 悬浮窗不再空闲 30 秒后消失，查词引擎常驻，仅在内存紧张时释放

### 性能

- **查词** - 多词典并行查询，搜索建议加入防抖，结果更快且不闪烁
- **启动与历史** - 启动更快，历史记录改用索引与增量更新
- **查词页** - 大幅减少 WebView 重排，滚动与缩放更流畅
- **词典导入** - 词典索引改用紧凑的二进制文件存储，不再用 JSON，大词典打开已缓存的词典快数倍；StarDict 查词不再把全部词表载入内存

---
## [1.23.2](https://github.com/mumu-lhl/Ciyue/compare/v1.23.1..1.23.2) - 2026-09-19

### 修复

- **(android)** 提升悬浮窗稳定性，优化连续查词 - ([48dd2f4](https://github.com/mumu-lhl/Ciyue/commit/48dd2f43f2ffc1de0318808b367bc1868b1b2319)) - Mumulhl
- **(android)** 强化悬浮查词流程与引擎生命周期管理 - ([08d7954](https://github.com/mumu-lhl/Ciyue/commit/08d7954e33399772a5a77a3e1a92b7119f9263d5)) - Mumulhl
- **(android)** 优化重复悬浮查词时的页面渲染与生命周期 - ([ecbde06](https://github.com/mumu-lhl/Ciyue/commit/ecbde0645b06389686c6bc0f088f35f94423e829)) - Mumulhl
- **(android)** 悬浮窗中按返回键优先退出嵌套查词路由 - ([dc244ab](https://github.com/mumu-lhl/Ciyue/commit/dc244ab0b4d9787f30e0fddde3ddbd7ce0631bae)) - Mumulhl
- **(android)** 悬浮窗位于根页面时按返回键直接关闭悬浮窗 - ([de2a5b3](https://github.com/mumu-lhl/Ciyue/commit/de2a5b30a1bb328ee22e5801f1338d625aa50468)) - Mumulhl
- **(android)** 悬浮窗支持侧边返回手势 - ([619d87c](https://github.com/mumu-lhl/Ciyue/commit/619d87c06cbb86feb356858c1d5fc7c81d8b9586)) - Mumulhl
- **(android)** 对齐悬浮窗中 WebView 的深浅色主题 - ([2452e45](https://github.com/mumu-lhl/Ciyue/commit/2452e454fa9bb993a4f155610798fd503f9aa0d7)) - Mumulhl
- **(android)** 修复多窗口环境下悬浮窗出现黑边及 ANR 无响应问题 - ([7e88cea](https://github.com/mumu-lhl/Ciyue/commit/7e88cead708b213bb7fd80726f5eab3a9dae5176)) - Mumulhl
- **(hunspell)** 静态链接 Android C++ 运行库以确保原生库正常加载 - ([164ec4c](https://github.com/mumu-lhl/Ciyue/commit/164ec4cbc8f26f264a6d269a484e196b38d98068)) - Mumulhl
- **(hunspell)** 支持解析多个词干并保留同音同形词 (#729) - ([e4c117d](https://github.com/mumu-lhl/Ciyue/commit/e4c117d2dfbb3fea9bb1060d74215725e8fdfce9)) - Mumulhl
- **(i18n)** 本地化 Hunspell 设置界面 - ([941637b](https://github.com/mumu-lhl/Ciyue/commit/941637bc48e373ca9fa996b04bb6e18a8c6dac15)) - Mumulhl
- **(linux)** 使用绝对路径解析 WPE 运行时路径以避免沙箱崩溃 - ([784ac48](https://github.com/mumu-lhl/Ciyue/commit/784ac488bbce157cb74b1183b28cd00f53a900a8)) - Mumulhl
- **(linux)** 解决 bubblewrap 沙箱路径问题并支持在 Debian 上安全降级 (#733) - ([8ef58ed](https://github.com/mumu-lhl/Ciyue/commit/8ef58edfbbaf2fee2fb6b7543f39ede80fd25fa5)) - Mumulhl
- **(linux)** 排除宿主图形库以正确加载 Debian 驱动并在 DRM 不可用时降级至软件渲染 (#734) - ([064ce69](https://github.com/mumu-lhl/Ciyue/commit/064ce699185b4a507bd098c025992ad34c5f9540)) - Mumulhl
- **(lookup)** 正确处理查词重定向与拼写建议 - ([c16c068](https://github.com/mumu-lhl/Ciyue/commit/c16c068199d703d23c8afa2d19987ff96ca3961b)) - Mumulhl
- **(mdict)** 正确解析词典中的 @@@LINK 跳转记录 - ([97cf247](https://github.com/mumu-lhl/Ciyue/commit/97cf247a3d5db250472622e9691e21cf91189933)) - Mumulhl
- **(webview)** 对词条链接中的 Unicode 字符进行编码以防截断 - ([a28263f](https://github.com/mumu-lhl/Ciyue/commit/a28263f6cd9b8e557b392f593fff9f95231fe667)) - Mumulhl
- **(word-display)** 改进查词页面的返回导航并新增复制按钮 - ([70970da](https://github.com/mumu-lhl/Ciyue/commit/70970da8a48ea9a0d3b53e1f02cfe4acfb8e041e)) - Mumulhl
- **(word-display)** 限制桌面端展开面板中的 WebView 高度约束 - ([0d4b404](https://github.com/mumu-lhl/Ciyue/commit/0d4b40424ee8090298a4628d7179d9fe57457cab)) - Mumulhl

### 新功能

- **(desktop)** 桌面端支持扫描词典文件夹 - ([c89b35b](https://github.com/mumu-lhl/Ciyue/commit/c89b35b26abe0bd45644bf39fec61c571efab392)) - Mumulhl
- **(hunspell)** 为每个词典添加两轮查询选项 (#729) - ([e9094ff](https://github.com/mumu-lhl/Ciyue/commit/e9094fffec42f15d01183cf117344d1318b9019b)) - Mumulhl
- **(hunspell)** 支持将短语拆分为单词并组合词干 (#732) - ([3ea6387](https://github.com/mumu-lhl/Ciyue/commit/3ea638767045a19da501d2dcd91f5d831a883dce)) - Mumulhl
- **(macos)** 新增 macOS 平台支持 - ([660f930](https://github.com/mumu-lhl/Ciyue/commit/660f93070e5fec3df4704ff7deeb213e2697d3c4)) - Mumulhl
- **(search)** 搜索栏标注拼写建议 - ([3bd6348](https://github.com/mumu-lhl/Ciyue/commit/3bd6348bbb7ae5c94ee921c9820f08e3f4a82f30)) - Mumulhl
- **(settings)** 将 Hunspell 设置入口移至主设置页面 - ([966b252](https://github.com/mumu-lhl/Ciyue/commit/966b2521a65480fe219e9333ab56955d86938488)) - Mumulhl
- **(translation)** 通过 Weblate 新增俄语翻译 - ([404a4fa](https://github.com/mumu-lhl/Ciyue/commit/404a4fa91d16cd8aad300504158f7d773f667981)) - Xapitonov

---
## [1.23.1](https://github.com/mumu-lhl/Ciyue/compare/v1.23.1-beta.2..v1.23.1) - 2026-08-31

### 修复

- **(linux)** 将自定义 URL 协议路由到正确的 WebView - ([bdff522](https://github.com/mumu-lhl/Ciyue/commit/bdff5229bbdda45d47c4e72433cf83377b140047)) - Mumulhl
- **(settings)** 显示历史记录页面标题 - ([d797cd9](https://github.com/mumu-lhl/Ciyue/commit/d797cd98a3626e4514d68c4d2976f850d07a90b5)) - Mumulhl
- **(translation)** 补全简体中文和繁体中文翻译 - ([ee55edd](https://github.com/mumu-lhl/Ciyue/commit/ee55edd1b277afb7fad7827fd970ad3ecd95c192)) - Mumulhl

### 新功能

- **(hunspell)** 新增可选的词形分析查询功能 - ([cbea448](https://github.com/mumu-lhl/Ciyue/commit/cbea448bb4a454663ba8d7d4b3d3d21c71e32bde)) - Mumulhl

---
## [1.23.0](https://github.com/mumu-lhl/Ciyue/compare/v1.22.2..v1.23.0) - 2026-08-28

### 修复

- **(android)** 更新 compile SDK - ([641379f](https://github.com/mumu-lhl/Ciyue/commit/641379fc09e0582b69f736f8b5864ae5fd8045cf)) - Mumulhl
- **(dictionary)** 在后台加载词典索引 - ([a2d8758](https://github.com/mumu-lhl/Ciyue/commit/a2d87582f4befc30595400dc5534d85babcac6cc)) - Mumulhl
- **(linux)** 恢复 WebView 渲染 (#715) - ([fec7ed8](https://github.com/mumu-lhl/Ciyue/commit/fec7ed81be066e1e92acae43fd4e495698123544)) - Mumulhl
- **(linux)** 保留 AppImage 数据路径 - ([81b9ca9](https://github.com/mumu-lhl/Ciyue/commit/81b9ca93cffc7902c047d9ba8a443a30643e5783)) - Mumulhl
- 降低 Linux 发布版 glibc 基线 (#700) - ([96690a6](https://github.com/mumu-lhl/Ciyue/commit/96690a6e2e5bfc05cb8473380f659641a7bd6076)) - Mumulhl
- 添加 keybinder deb 依赖 (#701) - ([7449737](https://github.com/mumu-lhl/Ciyue/commit/7449737d723b49246f4cee3d3a0122209cbbf00)) - Mumulhl
- 支持 Flutter 3.47.2 构建 - ([467d316](https://github.com/mumu-lhl/Ciyue/commit/467d316fb9a98fd03df8e172c09a1d1545371ffa)) - Mumulhl

### 新功能

- **(flashcards)** 新增间隔重复学习功能 (#714) - ([b087271](https://github.com/mumu-lhl/Ciyue/commit/b087271f5d81c702d92e0c0d6810042917bdfb9f)) - Mumulhl
- **(translation)** 通过 Weblate 新增繁体中文翻译 (#698) - ([e08f401](https://github.com/mumu-lhl/Ciyue/commit/e08f40168589fff9a3220b15d4244bd76bdcb386)) - Weblate (bot)
