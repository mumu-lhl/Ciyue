# ColorDict 协议与选区避让

当你在[静读天下](https://www.moondownload.com/)、[FBReader](https://github.com/geometer/FBReaderJ) 等阅读器里选中一个词、点「词典」，阅读器会把词和一小段**弹窗几何**一起发给[词悦](https://github.com/mumu-lhl/Ciyue)，词悦据此把半屏窗口放到不遮挡选中词的位置——这是双方的预期行为，但是否真能避开选中词取决于阅读器上报的几何是否正确。这条通路走的不是 Android 标准的
[`ACTION_PROCESS_TEXT`](https://developer.android.com/reference/android/content/Intent#ACTION_PROCESS_TEXT)，
而是一个更老、没有正式文档、却在阅读器圈沿用至今的约定：**ColorDict Intent 协议**。

[悬浮窗常见问题](../guide/faq)说明了怎么设置和使用；本页解释这套协议*为什么*长这样、几何参数*从哪来*，以及实现一个兼容的阅读器或辞典端*必须*（和*不必*）做什么。

## 协议长什么样

2011 年 1 月 24 日，ColorDict 的开发商 Social & Mobile 在官方博客发布了
[ColorDict Intent API for 3rd party developers](https://blog.socialnmobile.com/2011/01/colordict-api-for-3rd-party-developers.html)，
定义了两个 action：

- `colordict.intent.action.SEARCH`：发词查词，结果以弹窗样式显示（本页重点）；
- `colordict.intent.action.PICK_RESULT`：通过 `startActivityForResult` 取回用户选中的释义。

`SEARCH` 的 extras 一共九个：

| Extra | 含义 |
| --- | --- |
| `EXTRA_QUERY` | 查询词 |
| `EXTRA_FULLSCREEN` | 是否全屏 |
| `EXTRA_HEIGHT` | 弹窗高度（像素） |
| `EXTRA_WIDTH` | 建议宽度（像素） |
| `EXTRA_GRAVITY` | 弹窗贴屏幕哪一侧（`Gravity.TOP` / `Gravity.BOTTOM`） |
| `EXTRA_MARGIN_LEFT` / `TOP` / `RIGHT` / `BOTTOM` | 四边距（像素） |

博客给的示例是写死的：`EXTRA_HEIGHT = 400`、`EXTRA_GRAVITY = Gravity.BOTTOM`、`EXTRA_MARGIN_LEFT = 100`，
并说明「可以在你的应用里显示 PopUp dialog 样式的 ColorDict 结果」「可以为 dialog 指定 FrameLayout LayoutParams」。
它还附了一个 `isIntentAvailable()` 探测方法——今天词悦和阅读器里的「查询支持该协议的应用」就是这套思路。

**关键点：这篇原始文档里没有任何「按选区位置计算几何」的说明，也没有规定 margin 该报几。** 它只规定了「弹窗可以带几何」，没规定「几何怎么算」。

## 几何是怎么来的：一条没有文档的事实标准

「按选中词的位置，把弹窗自动放到不遮挡它的那一半屏」——这个今天看起来理所当然的行为，
其实**不是 ColorDict 协议发明时就有的**，而是阅读器后来自己演化出来、再反过来要求辞典端配合的。

### 阅读器端各自发明动态计算

选区在屏幕上的位置只有阅读器自己的文本布局知道，辞典 App 无从得知。于是阅读器开始把选区位置换算成
`EXTRA_GRAVITY` / `EXTRA_HEIGHT` 填进 intent，由辞典照着摆窗口。两家代表性实现：

- **[静读天下（Moon+ Reader）](https://www.moondownload.com/)**：取选中行的 y 坐标与半屏高度比较；选区在上半屏时给 `Gravity.TOP`(48)、
  高度取选区到屏幕底部的距离，在下半屏时给 `Gravity.BOTTOM`(80)、高度取选区到顶部的距离；高度会**扣掉一个行高**
  以留出选中行本身；四边 margin 一律报 `4`。
- **[FBReader（开源版 FBReaderJ）](https://github.com/geometer/FBReaderJ)**：用 `PopupFrameMetric(metrics, selectionTop, selectionBottom)` 比较选区上下余量，
  取较大一侧、减去一点边距，再夹在 `minHeight` 和 `maxHeight`（不超过屏高 2/3）之间。

耐人寻味的是，这两家对 `EXTRA_GRAVITY` 的理解**并不一致**：FBReader 里「窗口放底部」写 `Gravity.BOTTOM`，
而据外部资料静读天下在选区位于上半屏时写 `Gravity.TOP`（该映射未在本仓库中验证）。辞典端不会针对阅读器做反转：
词悦对 `Gravity.TOP` 只是把请求的可用带贴顶、对 `Gravity.BOTTOM` 贴底，再按用户设置的弹窗位置在带内对齐。
因此按上面描述的 `TOP` 映射并不能保证避让——贴顶的带若足够高、延伸到选区所在位置，仍会盖住选中词。
这正是**没有正式规范、靠实现之间松散收敛**的事实标准的典型样子。

### 辞典端如何接住

辞典端要做的，是识别「这次调用带没带几何」，以及按几何把窗口摆好：

- **[GoldenDict Mobile](http://goldendict.mobi/)**：`PopupActivity` 解析全套九个参数，且**仅当 `EXTRA_HEIGHT` 与 `EXTRA_GRAVITY` 同时存在时**
  才按几何模式布局——用这两个键判断调用方是否携带了弹窗位置。它用的是普通 Dialog 系 Activity
  （透明主题），不需要悬浮窗权限，也不是靠监听触摸来定位。
- **[词悦](https://github.com/mumu-lhl/Ciyue)**：`ProcessTextActivity` 接收 ColorDict / GoldenDict 的 action，
  `ColorDict.hasGeometry()` 检查是否带有 `EXTRA_HEIGHT` / `EXTRA_WIDTH` / `EXTRA_GRAVITY` 或任一 margin；
  有几何则进 `HALF` 半屏模式，没有则退化成 `TRANSPARENT` 居中卡片。
  `ColorDict.geometry()` 把 `EXTRA_GRAVITY` 按垂直方向归一到 `TOP`/`BOTTOM`，并读取正数宽高与四边距；
  `FloatingWindowActivity.applyWindowLayout()` 在窗口**创建时**就用 `Window.setLayout/setGravity` 定好尺寸，
  再按 `readPanelFraction` 把尺寸限制到用户配置的宽高比例（该比例最高可调到 1.0，因此并不保证弹窗一定非全屏）。
  转发给浮窗 Activity 时，`forwardGeometry()` 只拷贝几何相关的键，避免无关 extra 影响布局。

词悦有意**不使用**阅读器报来的四边 margin：主流阅读器（如静读天下）固定四边报 `4`，
那是兼容性的约定值而非位置信息，真正决定窗口位置的是 `EXTRA_GRAVITY` 与 `EXTRA_HEIGHT`。

## 与 `ACTION_PROCESS_TEXT` 的区别

Android 6.0 引入的 `ACTION_PROCESS_TEXT` 是系统级的「把选中文本交给第三方处理」入口，
但它的 extras 只有 `EXTRA_PROCESS_TEXT` 和 `EXTRA_PROCESS_TEXT_READONLY`，**不带任何位置信息**。
辞典拿到的是一个孤立的词，只能按自己固定的形态展示（全屏页或居中卡片），无法知道该往哪边躲。

所以两者是**互补**而非替代：

| | `ACTION_PROCESS_TEXT` | ColorDict 协议 |
| --- | --- | --- |
| 携带内容 | 文本 | 文本 + 弹窗几何 |
| 位置信息 | 无 | `EXTRA_GRAVITY` / `EXTRA_HEIGHT` / `EXTRA_WIDTH` / margin |
| 辞典表现 | 固定（全屏 / 居中卡片） | 可按选区半屏避让 |
| 标准化程度 | Android 官方标准 | 无文档事实标准 |

这也是为什么一个 2011 年的闭源 App 定义的约定，至今仍被[词悦](https://github.com/mumu-lhl/Ciyue)、[GoldenDict Mobile](http://goldendict.mobi/)、[DictTango](https://github.com/Jimex/DictTango-Android)、[欧路](https://www.eudic.net/)等现代辞典，
以及[静读天下](https://www.moondownload.com/)、[FBReader](https://github.com/geometer/FBReaderJ)、[Legado](https://github.com/LegadoTeam/legado)、[Legado with MD3](https://github.com/HapeLee/legado-with-MD3)等阅读器共同维护：`PROCESS_TEXT` 解决「把词送过去」，
ColorDict 协议额外解决「结果别挡住正在读的那一行」。

## 生态现状速览

各开源阅读器对这套协议的支持程度并不一致，值得实现者留意：

| 阅读器 | 外部辞典通路 | 是否传动态几何 |
| --- | --- | --- |
| [静读天下](https://www.moondownload.com/)、[FBReader](https://github.com/geometer/FBReaderJ) | ColorDict 协议 | 是（事实标准的源头） |
| [Librera](https://github.com/foobnix/LibreraReader) | 同时探测 ColorDict / `PROCESS_TEXT` / `ACTION_SEARCH` / `ACTION_SEND` | 否，几何写死 3/4 屏贴底 |
| [KOReader](https://github.com/koreader/koreader) | 大多走 `ACTION_SEND`；其 `colordictAction` 实际发 `aard2.lookup` | 否 |
| [Readest](https://github.com/readest/readest) | `ACTION_PROCESS_TEXT` | 否（内置 StarDict/MDict 等解析） |
| [Legado](https://github.com/LegadoTeam/legado)（LegadoTeam分支） | ColorDict 协议 | 是（按选区动态计算） |
| [Legado with MD3](https://github.com/HapeLee/legado-with-MD3)（HapeLee分支） | ColorDict 协议 | 是（按选区动态计算） |

注意「名字里有 ColorDict」不代表真的按这套协议通信：例如 [KOReader](https://github.com/koreader/koreader) 的辞典表里虽有 ColorDict 条目，
实际发出的是 `ACTION_SEND`；而 [Readest](https://github.com/readest/readest) 的注释提到 ColorDict，指的是把它当作 `PROCESS_TEXT` 的接收方。

## 给实现者的建议

- **阅读器端**：想让辞典结果避开选中词，就发 `colordict.intent.action.SEARCH`（也可兼容
  `goldendict.intent.action.SEARCH`），带上 `EXTRA_QUERY`、非全屏的 `EXTRA_FULLSCREEN`，
  以及按选区算出的 `EXTRA_GRAVITY` / `EXTRA_HEIGHT`；四边 margin 报 `4` 即可，不必逐字推敲。
  另外在 `AndroidManifest.xml` 的 `<queries>` 里声明这两个 action，否则 Android 11+ 的应用可见性限制会让探测失效。
- **辞典端**：以 `EXTRA_HEIGHT` 与 `EXTRA_GRAVITY` 同时存在作为「带几何」的判据，与 GoldenDict 对齐；
  没有几何时退化为居中或全屏卡片，不要假设调用方一定传全九个参数。
- **两边都该支持 `ACTION_PROCESS_TEXT`**：它覆盖那些没有实现 ColorDict 协议的辞典或阅读器，
  是这套老约定的现代补充。

## 参考

- [ColorDict Intent API for 3rd party developers](https://blog.socialnmobile.com/2011/01/colordict-api-for-3rd-party-developers.html)（Social & Mobile，2011-01-24）
- [Android `ACTION_PROCESS_TEXT`](https://developer.android.com/reference/android/content/Intent#ACTION_PROCESS_TEXT)
- 词悦实现：`android/app/src/main/kotlin/org/eu/mumulhl/ciyue/` 下的 `FloatingWindowSettings.kt`、`FloatingWindowActivity.kt`、`ProcessTextActivity.kt`、`TextIntentUtils.kt`
