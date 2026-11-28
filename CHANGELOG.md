# Changelog

All notable changes to this project will be documented in this file. See [conventional commits](https://www.conventionalcommits.org/) for commit guidelines.

---
## [2.4.0](https://github.com/mumu-lhl/Ciyue/compare/v2.3.0..v2.4.0) - 2026-11-28

### Bug Fixes

- **(android)** keep floating popups clear of system bars - ([1b30dfc](https://github.com/mumu-lhl/Ciyue/commit/1b30dfc02a8074b65890933262c6e5f4d22d9db8)) - yx
- **(browser_extension)** replace raw text trigger with BookOpen icon, remove default badge, and silence rollup sourcemap warning - ([4ff131d](https://github.com/mumu-lhl/Ciyue/commit/4ff131db672d7221a0591eb515512f8ee3ce53d6)) - Mumulhl
- **(database)** v27 to v28 migration must not crash with no hunspell source enabled - ([89b4816](https://github.com/mumu-lhl/Ciyue/commit/89b48167857964444ab360fc89f5633f6c395ab9)) - Mumulhl
- **(deps)** resolve all open Dependabot alerts across frontend and docs - ([eb2527c](https://github.com/mumu-lhl/Ciyue/commit/eb2527c36bcb929a63da368a7e9ebb115e5b2d76)) - Mumulhl
- **(desktop)** repair the native selection providers - ([25ffa1a](https://github.com/mumu-lhl/Ciyue/commit/25ffa1a9a5d83e2161922d33dfdc9b6fa3ae2891)) - YX
- **(expansion)** keep panel headers in place when a panel expands - ([3522c14](https://github.com/mumu-lhl/Ciyue/commit/3522c14fddbe6e1bc5504456c0caa66d5e7ab554)) - YX
- **(expansion)** soften the tinted header background - ([864b8df](https://github.com/mumu-lhl/Ciyue/commit/864b8df87e1abfda93de0ba3d80785d76eaa6996)) - YX
- **(expansion)** let the AI header follow the alignment setting - ([671802a](https://github.com/mumu-lhl/Ciyue/commit/671802a8cb84957f335471ee3b25ecc2de9e33f7)) - YX
- **(frontend)** resolve theme color switching, solid selection button, and CI pnpm latest setup - ([2fed449](https://github.com/mumu-lhl/Ciyue/commit/2fed44967547dfd3284985ad939604e76929a824)) - Mumulhl
- **(frontend)** support dark mode switching via custom-variant and add extension themeMode settings - ([f84e756](https://github.com/mumu-lhl/Ciyue/commit/f84e756e1ac99a9026b2d10819d60e431df8abd2)) - Mumulhl
- **(home)** keep the pane's search box out of the IME's way - ([8530f7d](https://github.com/mumu-lhl/Ciyue/commit/8530f7d4333117dafa4874e88f3ab05139f66636)) - yx
- **(home)** make Ctrl+B work inside the WebView - ([8db0831](https://github.com/mumu-lhl/Ciyue/commit/8db0831d6b733b70ad23cad8063dd67d1f3e086a)) - yx
- **(hunspell)** bound word lists individually instead of dropping all suggestions - ([119f8d9](https://github.com/mumu-lhl/Ciyue/commit/119f8d9f507a4c9067f426c17b2bb8bf0306ef1b)) - yx
- **(l10n)** remove stale store keys from app_zh_Seal.arb - ([a0f8233](https://github.com/mumu-lhl/Ciyue/commit/a0f8233238aa23275a5d1f638e920fa33bdec8e8)) - Mumulhl
- **(linux-webview)** open the context menu on mouse release - ([f1339d3](https://github.com/mumu-lhl/Ciyue/commit/f1339d36c25909f797bb7ba8efc3b828d677acb4)) - yx
- **(linux-webview)** restore mouse text selection - ([cbad64e](https://github.com/mumu-lhl/Ciyue/commit/cbad64e56b2f7a6c07abcc77e511ab7b6e2207e8)) - yx
- **(linux-webview)** open the context menu outside WebKit message callbacks - ([4582180](https://github.com/mumu-lhl/Ciyue/commit/45821809ee2bf867e9739f1abf3dc1f29249d7cc)) - yx
- **(linux-webview)** keep WPE focused when a Flutter route takes focus - ([d205f9d](https://github.com/mumu-lhl/Ciyue/commit/d205f9dbf7f70dc8bcc39b0a7655335bda37d07e)) - yx
- **(linux-webview)** clear stale pointer state when a menu is dismissed - ([b19460a](https://github.com/mumu-lhl/Ciyue/commit/b19460aef22c3643559a8c772188e863a8a6f2e4)) - yx
- **(linux-webview)** keep a selection that survives a right click - ([5e1b2e7](https://github.com/mumu-lhl/Ciyue/commit/5e1b2e792395c33f0c33d69df77b3a2e763efacc)) - yx
- **(linux-webview)** restore text selection without losing tab swipes - ([3264329](https://github.com/mumu-lhl/Ciyue/commit/32643293cbca52cadd8dc87bddfb36c01901e880)) - yx
- **(linux-webview)** extend touch selection and open context menu - ([80bb22d](https://github.com/mumu-lhl/Ciyue/commit/80bb22d16589ff6edfb15ab86309885d86a67d34)) - yx
- **(linux-webview)** stop scrolling while adjusting a touch selection - ([039bffb](https://github.com/mumu-lhl/Ciyue/commit/039bffbcf640b1af0d7bdfea3ca47a847b18bfb9)) - yx
- **(linux-webview)** keep WPE from scrolling touch selection adjustments - ([4eafc35](https://github.com/mumu-lhl/Ciyue/commit/4eafc35cda9060eef3417a594b831a9189083ed0)) - yx
- **(linux-webview)** rearm touch selection after a lookup in another tab - ([ef6b726](https://github.com/mumu-lhl/Ciyue/commit/ef6b726a27eeaa6c1d4ffbaa30f8c0d736e62f28)) - yx
- **(linux-webview)** end a touch selection with a normal touch up - ([cd0ed21](https://github.com/mumu-lhl/Ciyue/commit/cd0ed21376ac70d40977162430005752d27362b2)) - yx
- **(linux-webview)** release held buttons when a menu takes pointer focus - ([033fade](https://github.com/mumu-lhl/Ciyue/commit/033fade287897a830f9c4e84eb4e56388fe49c3a)) - yx
- **(lookup)** don't read settings before prefs load - ([7c5b90f](https://github.com/mumu-lhl/Ciyue/commit/7c5b90fd372b439f89a1a7c042c3f65f35d511db)) - YX
- **(macos)** avoid CF type downcasts in the selection channel - ([ca9c211](https://github.com/mumu-lhl/Ciyue/commit/ca9c2115065f208ad3f776cf7bf02924e02e90d7)) - YX
- **(settings)** refresh audio settings controls when settings change - ([c8d5ba5](https://github.com/mumu-lhl/Ciyue/commit/c8d5ba5552306bbec46961ebd7e39d77943dad5a)) - Mumulhl
- **(settings)** move the advance switch to the appearance page - ([0de5580](https://github.com/mumu-lhl/Ciyue/commit/0de5580f70bab6a5c15972e423b5ed5a4150fb24)) - yx
- **(stardict)** left-align short entries in expansion mode - ([31046a5](https://github.com/mumu-lhl/Ciyue/commit/31046a5e418a00f41f4fb2b4a2368c44b51c2a82)) - YX
- **(tabs)** show the dictionary name when only one dictionary matches - ([48ef14d](https://github.com/mumu-lhl/Ciyue/commit/48ef14d4231c7b4e1c4ea07fbf1bdd54af2a5100)) - YX
- **(ui)** use one- and two-line icons for the toolbar presets - ([4690c0e](https://github.com/mumu-lhl/Ciyue/commit/4690c0e639620ba3bf3c8d1513c4e7b63b112936)) - YX

### Documentation

- **(agents)** define task completion and verification - ([111d7d8](https://github.com/mumu-lhl/Ciyue/commit/111d7d8562399d2a0bcac8d55230248f270be869)) - Mumulhl
- **(agents)** add release skill - ([a9746d9](https://github.com/mumu-lhl/Ciyue/commit/a9746d9286ccdf8d30af36b5b665b19166ed63ea)) - Mumulhl
- **(appearance)** document panel header style and alignment - ([0110523](https://github.com/mumu-lhl/Ciyue/commit/0110523513939720b012c5ff55ec1422a32f5a10)) - YX
- **(tr)** add/update README.tr.md for Turkish README - ([fb2820d](https://github.com/mumu-lhl/Ciyue/commit/fb2820d7e2832b7c759cab35c64c7022bffdb8e3)) - Burakceliks
- **(tr)** add/update README.md for Turkish README - ([1fcb45e](https://github.com/mumu-lhl/Ciyue/commit/1fcb45e976c0b09f955a4dd24aa4b408b64816b6)) - Burakceliks
- **(tr)** add/update README_CN.md for Turkish README - ([8e43b5e](https://github.com/mumu-lhl/Ciyue/commit/8e43b5ea5175f01a51394ada3b08afb2beccc61f)) - Burakceliks
- move development guide from AGENTS.md to DEVELOPMENT.md - ([13e1663](https://github.com/mumu-lhl/Ciyue/commit/13e1663ef08db2f529cbc538f55f2b0d03173166)) - Mumulhl
- drop stale content from DEVELOPMENT.md - ([08f6e2c](https://github.com/mumu-lhl/Ciyue/commit/08f6e2cf75e6324063442f8d6e52355a96fa4b15)) - Mumulhl
- add Code Comment Policy to AGENTS.md - ([a9f30a4](https://github.com/mumu-lhl/Ciyue/commit/a9f30a427a9e921c0c1470d24c3188dc902eb6ec)) - Mumulhl
- streamline agent maintainability and comment guidance - ([eb308b3](https://github.com/mumu-lhl/Ciyue/commit/eb308b371b45af3d72fbe95471dc2ec04e9a1ce7)) - Mumulhl
- document the Japanese ICONV path and drop the isolate jargon - ([d4f4afc](https://github.com/mumu-lhl/Ciyue/commit/d4f4afc0ab54197d7f0f9b0e1d6e9d8587cb9923)) - yx
- add testing to AGENTS.md - ([a16e079](https://github.com/mumu-lhl/Ciyue/commit/a16e079020843996eade8347aca18ddd3e270685)) - Mumulhl
- cover the split view's headword pane and Ctrl+B - ([70db938](https://github.com/mumu-lhl/Ciyue/commit/70db9385257cbddfe71c3442d2f8c9dcb6b6060c)) - yx
- add download page with hero button and nav entry - ([3f92a48](https://github.com/mumu-lhl/Ciyue/commit/3f92a48941bda0df749c1eab5ef695e08af33b1c)) - Mumulhl
- document UTF-8 requirement for Hunspell files - ([0a3156c](https://github.com/mumu-lhl/Ciyue/commit/0a3156c65ea132bf3739a70af749810199b62ed1)) - yx
- fix Windows installer filename on download page - ([c4eb6f7](https://github.com/mumu-lhl/Ciyue/commit/c4eb6f7b9aa9c52f31dc8c52756ad2fe4fb0b39c)) - Mumulhl
- add Turkish translation (README.tr.md) (#927) - ([7fef30d](https://github.com/mumu-lhl/Ciyue/commit/7fef30da1880ba8d8f135b247d7b18fc92b4e45b)) - Mumulhl

### Features

- **(ai)** gate word explanation by provider config and add manual mode - ([7930938](https://github.com/mumu-lhl/Ciyue/commit/79309389d168f8eeae42c43891a5eb8390b7012d)) - YX
- **(ai)** add source-language hints and romanization to word explanations - ([2085dd8](https://github.com/mumu-lhl/Ciyue/commit/2085dd86e242f1680b386875acdccd864c7fe32d)) - YX
- **(browser_extension)** support configurable theme colors with blue as default - ([afa49cf](https://github.com/mumu-lhl/Ciyue/commit/afa49cf706d6b8ebfad2c66c8df1715202c21972)) - Mumulhl
- **(desktop)** system-level lookup with global hotkey, selection bubble and native providers (#909) - ([0a0094e](https://github.com/mumu-lhl/Ciyue/commit/0a0094ed89375e45d8fe770cce6a572348094ac2)) - Mumulhl
- **(expansion)** colour dictionary headers with the primary colour - ([edea592](https://github.com/mumu-lhl/Ciyue/commit/edea5927d0927a892d40425a0c9d6b7f0e15681c)) - YX
- **(expansion)** add panel header style setting - ([e0e3275](https://github.com/mumu-lhl/Ciyue/commit/e0e3275e570eb032deff578ab50c6c3341022881)) - YX
- **(expansion)** add panel header alignment - ([13d33cb](https://github.com/mumu-lhl/Ciyue/commit/13d33cb795651a8f78807b314dc48e51993322ee)) - YX
- **(frontend)** consolidate browser_extension and web_ui into pnpm workspace with @ciyue/shared - ([76170b0](https://github.com/mumu-lhl/Ciyue/commit/76170b06fe50d8d8c725b3c940b012474e032b56)) - Mumulhl
- **(frontend)** add unified i18n support for zh and en across web_ui and browser_extension - ([a13490b](https://github.com/mumu-lhl/Ciyue/commit/a13490bd6c7ea01cbe5d85d35856d2c01b36eadd)) - Mumulhl
- **(home)** show the matched headwords in the split view's left pane - ([e814237](https://github.com/mumu-lhl/Ciyue/commit/e8142377a18efd28fdf93d2e77affd6341c245ff)) - yx
- **(home)** walk the pane's headword list with the arrow keys - ([c1eaf3e](https://github.com/mumu-lhl/Ciyue/commit/c1eaf3ec968d3fe41c2a94256cc92b9bb0ccf879)) - yx
- **(hunspell)** scope word lists to dictionary groups - ([b1d30b8](https://github.com/mumu-lhl/Ciyue/commit/b1d30b82f3b2b9eda6e83857c4ed95638053cece)) - yx
- **(l10n)** complete Traditional Chinese translations - ([c6ead4d](https://github.com/mumu-lhl/Ciyue/commit/c6ead4d3cdf2339ca9e784614d441b1698180fbc)) - yx
- **(l10n)** add Small Seal (zh_Seal) interface language - ([2376549](https://github.com/mumu-lhl/Ciyue/commit/237654949f3e6d5080b3840f07bc7c98c6fe0c1c)) - yx
- **(settings)** redesign storage management page Telegram-style - ([1ee2497](https://github.com/mumu-lhl/Ciyue/commit/1ee2497b461bddcb3cbbc4397d9b3afcad4d97c0)) - Mumulhl
- **(store)** add multilingual metadata and robust downloads - ([538ff0b](https://github.com/mumu-lhl/Ciyue/commit/538ff0b20c75de64186de3b3b163558770e13b6f)) - yx
- **(store)** support multiple catalog sources and catalog name - ([16a44b9](https://github.com/mumu-lhl/Ciyue/commit/16a44b98f0817771ca8e2d464dde750c031bb3bd)) - Mumulhl
- **(ui)** add entry toolbar layout presets - ([fae8428](https://github.com/mumu-lhl/Ciyue/commit/fae84283c25f35fd1e9b046ae0c90a327d123af6)) - YX
- **(web_ui)** extract built-in web UI into dedicated project with Svelte 5 and Tailwind CSS v4 - ([c19a1c2](https://github.com/mumu-lhl/Ciyue/commit/c19a1c265ebff605be9904986802cc0268490fe7)) - Mumulhl
- personal dictionary (#244) (#882) - ([0fa25ea](https://github.com/mumu-lhl/Ciyue/commit/0fa25ea770a26c0283afbaf8e5764f6e9f54b336)) - Mumulhl
- add in-app resource store for dictionaries, Hunspell, and audio packs (#921) - ([3aea309](https://github.com/mumu-lhl/Ciyue/commit/3aea30901691ae33f9149560e5e7a218d053bfc5)) - Mumulhl

### Miscellaneous Chores

- **(ci)** remove download links from nightly release note - ([1b25853](https://github.com/mumu-lhl/Ciyue/commit/1b258536056c1ce27d5687b4ef18a1a4adfe7c73)) - Mumulhl
- **(deps)** bump the actions group with 7 updates - ([5e7ca66](https://github.com/mumu-lhl/Ciyue/commit/5e7ca6677d1a81e5ca8984f1e348bc36abef4ea4)) - dependabot[bot]
- **(deps)** bump the actions group with 7 updates (#894) - ([61bd13d](https://github.com/mumu-lhl/Ciyue/commit/61bd13db83ab68411155f256901be5836731b4c7)) - Mumulhl
- **(deps)** bump the all-dependencies group with 6 updates - ([2ba5ce7](https://github.com/mumu-lhl/Ciyue/commit/2ba5ce7c606de5c6960b2556d84812c4e64c2529)) - dependabot[bot]
- **(deps)** bump the all-dependencies group across 1 directory with 7 updates (#903) - ([3a5dd25](https://github.com/mumu-lhl/Ciyue/commit/3a5dd251022f0b0d5b8144e7cb5e2cbf31fbe577)) - dependabot[bot]
- **(deps)** bump the all-dependencies group with 10 updates (#922) - ([c8385f2](https://github.com/mumu-lhl/Ciyue/commit/c8385f2d5e97041a17efc5e4f1bc9aa680989c2b)) - dependabot[bot]
- **(frontend)** migrate deprecated lucide-svelte to @lucide/svelte - ([4d2ec12](https://github.com/mumu-lhl/Ciyue/commit/4d2ec121bfb0e8bea95895081ec4239aa9bdae8d)) - Mumulhl
- **(frontend)** update dependencies - ([b17f366](https://github.com/mumu-lhl/Ciyue/commit/b17f3664b802de9df52cc7f63eeb1b1649b651f0)) - Mumulhl
- **(lint)** enable seven new lints and clean up comments per policy - ([33484a1](https://github.com/mumu-lhl/Ciyue/commit/33484a1c73a7d680caad4794e520bfaf1bb019be)) - Mumulhl
- **(linux)** pin WPE runtime 2.54.2-2 - ([069446e](https://github.com/mumu-lhl/Ciyue/commit/069446ea2df72d18f9e4de7999094d356a958b15)) - yx
- **(web_ui)** use bun to run copy-to-assets script - ([dce08ef](https://github.com/mumu-lhl/Ciyue/commit/dce08ef69ce238327fe7c417986d0c9a2665d131)) - Mumulhl
- ignore the vendored secure-storage lockfile - ([1d1f090](https://github.com/mumu-lhl/Ciyue/commit/1d1f0908c7d99b1d60fe6b344ed8843512dd1b95)) - yx
- remove .vscode/ - ([bb213a6](https://github.com/mumu-lhl/Ciyue/commit/bb213a62675d4ed7f8e5249bfc9e041a3d574940)) - Mumulhl
- add github-actions to dependabot - ([6f5e7b6](https://github.com/mumu-lhl/Ciyue/commit/6f5e7b6499a26ebc8e18650270769bccfc83812e)) - Mumulhl
- remove the useless agent rule - ([3de29d3](https://github.com/mumu-lhl/Ciyue/commit/3de29d33bcaad40443be7bb817dc26961488e26f)) - Mumulhl

### Refactoring

- **(browser_extension)** modernize extension with WXT, Svelte 5 and TypeScript - ([25c3000](https://github.com/mumu-lhl/Ciyue/commit/25c3000f968d57e204ddf6d3c785bb28e3801c01)) - Mumulhl
- **(frontend)** migrate package manager to bun, fmt to bun fmt, check to bun check, and update CI - ([a478f93](https://github.com/mumu-lhl/Ciyue/commit/a478f937328a04a8f18c4889ca7e715ff0394ada)) - Mumulhl
- **(lookup)** make the per-dictionary prefix limit a parameter - ([8030ab9](https://github.com/mumu-lhl/Ciyue/commit/8030ab99d3b6fb8d38503d97ae7929da13ecaab9)) - yx

### Style

- **(browser_extension)** modernize UI with Tailwind CSS v4 and Lucide icons - ([f9a0365](https://github.com/mumu-lhl/Ciyue/commit/f9a03652dba924c12f39ef01c06772e3f919617a)) - Mumulhl
- **(browser_extension)** replace flashy gradient with solid native design for floating trigger - ([818cc49](https://github.com/mumu-lhl/Ciyue/commit/818cc4970f215d6f890bbfffc53c3696aa0d7464)) - Mumulhl
- format - ([bc75ba4](https://github.com/mumu-lhl/Ciyue/commit/bc75ba4e913c03ef8a5bc981fe168b440b5b5b13)) - Mumulhl

### Tests

- **(browser_extension)** expand unit test suite to 45 tests and fix CI setup - ([3cfaed1](https://github.com/mumu-lhl/Ciyue/commit/3cfaed1d004106b0c68095ee69410d4b04b4356a)) - Mumulhl
- **(fts)** stabilize parallel reader pool assertion - ([653bfa8](https://github.com/mumu-lhl/Ciyue/commit/653bfa8587eed1f691fa70d8084aba30ddb7aabf)) - yx
- **(linux-webview)** match the touch-selection hooks - ([515f172](https://github.com/mumu-lhl/Ciyue/commit/515f172726e4afd6946803b5f2877f3e447d2e99)) - yx
- **(shared)** add regression tests for theme application and CSS token sync - ([c057cff](https://github.com/mumu-lhl/Ciyue/commit/c057cff471f4e2a2ebee63a8056bd61dfa732951)) - Mumulhl

### Ci

- **(browser_extension)** add dedicated CI with oxlint, oxfmt, and vitest - ([ce45098](https://github.com/mumu-lhl/Ciyue/commit/ce45098d5f78e6ad5a505dc1d37554998ce6989e)) - Mumulhl
- **(dependabot)** group dependency updates into single PRs - ([e88f2ec](https://github.com/mumu-lhl/Ciyue/commit/e88f2ec68a3ee2d6e738717542427d6bb2dbc7b0)) - Mumulhl
- add browser_extension to dependabot config - ([b7b7d9f](https://github.com/mumu-lhl/Ciyue/commit/b7b7d9fa3be9917b0f2dc5ad64cd98f4b1e589ba)) - Mumulhl
- ignore web_ui and assets/web in flutter workflow and monitor entry.ts in browser-tests - ([e60036f](https://github.com/mumu-lhl/Ciyue/commit/e60036fe428a1c0dccc8173c8fdee176e33bdadf)) - Mumulhl
- add browser extension build and release support for Chrome and Firefox - ([dc508e1](https://github.com/mumu-lhl/Ciyue/commit/dc508e158acde19cf0f4396a61df00010c79ce4b)) - Mumulhl

---
## [2.3.0](https://github.com/mumu-lhl/Ciyue/compare/v2.2.0..v2.3.0) - 2026-11-19

### Bug Fixes

- **(android)** landscape-aware and reader-positioned lookup popup - ([f9cb73b](https://github.com/mumu-lhl/Ciyue/commit/f9cb73b83b5ba2f4d6528c72103f513eab4b6e4c)) - YX
- **(android)** refresh settings before each floating-window lookup - ([a933258](https://github.com/mumu-lhl/Ciyue/commit/a933258a2ca1d278ec40fcb13ad5cd040393fa60)) - YX
- **(android)** refresh the dictionary group list for the floating window - ([4a36965](https://github.com/mumu-lhl/Ciyue/commit/4a369657371eb5f3ece7176cd4ee17cd9ca608a4)) - YX
- **(description)** use the desktop WebView and tolerate a removed dictionary - ([608dcbd](https://github.com/mumu-lhl/Ciyue/commit/608dcbd0a45bd15c19d54f65e5d69803b65ef3c7)) - YX
- **(hunspell)** let two-word phrases reach verb suggestions - ([70d2314](https://github.com/mumu-lhl/Ciyue/commit/70d231490ff03db44aba2a31ff4dbf6adaf4f237)) - yx
- **(linux)** derive the WebView frame transport from a single render mode - ([2c45c51](https://github.com/mumu-lhl/Ciyue/commit/2c45c517f8befedf5ba78c15302f166513d0b80a)) - YX
- **(linux)** keep a single DRM probe in the plugin - ([e574fc2](https://github.com/mumu-lhl/Ciyue/commit/e574fc2c53f31205d800e6a13c6eab35575628f0)) - YX
- **(linux-webview)** keep a DMA-BUF alive one extra present - ([2757558](https://github.com/mumu-lhl/Ciyue/commit/2757558d9b62a5f0ff9c8f80cb2ee76c8bd7f80e)) - YX
- **(linux-webview)** drop stale frames after WebProcess crash - ([3c2db4a](https://github.com/mumu-lhl/Ciyue/commit/3c2db4a35dd44a4bbc585c720f35be51cb26d8bb)) - yx
- **(macos)** drop window_manager Swift import removed in 0.6.0 - ([b474b7d](https://github.com/mumu-lhl/Ciyue/commit/b474b7dade20175492539380b14a1025e7dd0ac5)) - Mumulhl
- **(shortcuts)** restore Esc focus hand-off on the not-found page - ([203d4c8](https://github.com/mumu-lhl/Ciyue/commit/203d4c8458d1d5327f452ad7e89ef054c457cccc)) - yx
- **(stardict)** scale the XDXF headword and the image cap with the entry zoom - ([cb038dc](https://github.com/mumu-lhl/Ciyue/commit/cb038dc9243d4f1b3695bab0a74348c87b50f283)) - YX
- **(stardict)** magnify embedded images with the entry zoom - ([8eb2321](https://github.com/mumu-lhl/Ciyue/commit/8eb2321b2fefdcb3545c3c1d89e75df69d173e86)) - YX
- **(stardict)** keep the entry picture while a rebuild or a zoom lands - ([f198387](https://github.com/mumu-lhl/Ciyue/commit/f19838735c59d61b6081f023de1ba222f9ba174d)) - YX
- **(ui)** add vertical padding to changelog version headers - ([859c914](https://github.com/mumu-lhl/Ciyue/commit/859c91459a2518acf2a66ae5d4e2a206edda1d07)) - Mumulhl
- **(ui)** don't show a second search bar when AI explain is on - ([51201c3](https://github.com/mumu-lhl/Ciyue/commit/51201c35ab0ffa5815e4eefe51db8d127e048e1e)) - Mumulhl
- **(ui)** keep top navigation clear of status bar on tablets - ([22c4c1a](https://github.com/mumu-lhl/Ciyue/commit/22c4c1a15d1e8406a8faf2479ff46b20c39a65e0)) - YX
- **(updater)** nightly channel compares commit hash, not tag - ([cadb817](https://github.com/mumu-lhl/Ciyue/commit/cadb817f296e1bb7a5c1c56a526f01b55a55d8a0)) - Mumulhl
- **(updater)** tolerate nightly commit-hash length differences - ([81db654](https://github.com/mumu-lhl/Ciyue/commit/81db65465cd7ee44653b59a265abe4e1bd124ae6)) - Mumulhl
- **(windows)** derive installer version from pubspec.yaml - ([eb40996](https://github.com/mumu-lhl/Ciyue/commit/eb4099676780178ca031c804039aa297607f7504)) - yx
- **(word-display)** keep TabBar tabs in sync with the tab controller - ([7889b7e](https://github.com/mumu-lhl/Ciyue/commit/7889b7e43bc8512470cb96735cc4ef72e8c045cc)) - YX
- **(zim)** persist the index snapshot before the import closes the reader - ([dab0fa7](https://github.com/mumu-lhl/Ciyue/commit/dab0fa78f2ccf944ec98218e2547a1dbc07b9e98)) - YX
- **(zim)** register the dictionary before naming its index cache - ([26c4e34](https://github.com/mumu-lhl/Ciyue/commit/26c4e34fc383a8f8cd93e8043e00a455ac7d7f1e)) - YX
- **(zim)** report the archive entry count before the index is built - ([90f5f9e](https://github.com/mumu-lhl/Ciyue/commit/90f5f9eef17f7e78fe55326abc460d7ae4a5dd23)) - YX
- show home search bar on large portrait tablets - ([1d6797f](https://github.com/mumu-lhl/Ciyue/commit/1d6797f71d716be96719904013ea95c840ed4012)) - YX
- sync selected word on large-screen entry page - ([bd7bd35](https://github.com/mumu-lhl/Ciyue/commit/bd7bd350d9e9933b7ef0a111eb1aebb04d981ee4)) - YX
- remove an unnecessary import - ([bb4b34a](https://github.com/mumu-lhl/Ciyue/commit/bb4b34a941dae8548d1e3414e84ecd7338ada38c)) - Mumulhl

### Documentation

- refresh README and store descriptions - ([cc44a72](https://github.com/mumu-lhl/Ciyue/commit/cc44a723f351963e39fc676a928c2c7156c05cec)) - Mumulhl
- describe middle-button rocker and Android support in gesture docs - ([823ec29](https://github.com/mumu-lhl/Ciyue/commit/823ec2906c83e910adf0857fdf22bf2c0809d4be)) - YX
- sync keyboard-shortcuts help (en) with the updated Chinese text - ([cde34fa](https://github.com/mumu-lhl/Ciyue/commit/cde34faed1878f11d90037c87e86ff9e9e827f7a)) - YX
- include macOS in platform and build documentation - ([27b2c22](https://github.com/mumu-lhl/Ciyue/commit/27b2c223f96d06e14586352ffdf0ba415972bdb3)) - YX
- document the floating window position setting - ([ab437de](https://github.com/mumu-lhl/Ciyue/commit/ab437defc5e2280097e36b2c41d2b017ed37e53a)) - YX
- split the guide into user guide and internals - ([c0a6ae4](https://github.com/mumu-lhl/Ciyue/commit/c0a6ae4bec6efa46d433ff7559c8ed8d42dba466)) - Mumulhl
- remove guide/dictionary-link-schemes.md (moved to internals/) - ([2268b88](https://github.com/mumu-lhl/Ciyue/commit/2268b887397c46c3d3730ca4a0208d423adfa8a2)) - Mumulhl
- remove zh/guide/dictionary-link-schemes.md (moved to internals/) - ([41feae3](https://github.com/mumu-lhl/Ciyue/commit/41feae37783dab2358ddd67cd53fc9176bb80b4c)) - Mumulhl
- update word-form lookup internals for hunspell 1.7.6 - ([c7e86f6](https://github.com/mumu-lhl/Ciyue/commit/c7e86f64403f3ca3ec21d192fe692a66e2e2316d)) - Mumulhl

### Features

- **(android)** pick the floating window style automatically - ([7521131](https://github.com/mumu-lhl/Ciyue/commit/75211318c2ae4e9aec2b53b95a52aaa560303040)) - YX
- **(android)** let users size the floating window card - ([36f1f90](https://github.com/mumu-lhl/Ciyue/commit/36f1f90787b4e09223a1af642c3e1840a29d8294)) - YX
- **(android)** forward mouse gestures to WebView and add middle-button back - ([ea7975a](https://github.com/mumu-lhl/Ciyue/commit/ea7975a9e437c120437c1e86f2d97e75ff0cca67)) - YX
- **(android)** cap reader popups at the configured card size - ([f4cd16a](https://github.com/mumu-lhl/Ciyue/commit/f4cd16a845f692cecb7351891677987a68653033)) - yx
- **(android)** let the floating window position be configured - ([c81933e](https://github.com/mumu-lhl/Ciyue/commit/c81933e1d77f0806b08ddaec7b40e6eabfada7a7)) - YX
- **(dictionaries)** render MDict and StarDict entries in standards mode - ([cd45773](https://github.com/mumu-lhl/Ciyue/commit/cd4577351cdfdf416e519f9a841e07ff74ea724d)) - YX
- **(eink)** add an e-ink mode with screen paging - ([190d946](https://github.com/mumu-lhl/Ciyue/commit/190d94627c8622c88d4f6b6db79671ba2f5758e7)) - yx
- **(eink)** finish the motionless surfaces and add history paging - ([a2e757e](https://github.com/mumu-lhl/Ciyue/commit/a2e757e1bcb2989f5ef15e29d5532c6b5da247bb)) - yx
- **(l10n)** complete the Spanish translation - ([7fe6f85](https://github.com/mumu-lhl/Ciyue/commit/7fe6f85865e59621dabb4b69e1a0d86faf6278e3)) - Pedro Flores
- **(linux)** fall back to software on the next start after a hardware failure - ([2d77978](https://github.com/mumu-lhl/Ciyue/commit/2d779788f83fdb8de24f0b8b9902a180caeb75eb)) - YX
- **(linux-webview)** add opt-in tracing for the DMA-BUF frame path - ([d7a9861](https://github.com/mumu-lhl/Ciyue/commit/d7a9861e0fdd8285831a717fb141d13fdd65dbf7)) - YX
- **(settings)** make the Ctrl+Shift+M global hotkey opt-in - ([685c2ad](https://github.com/mumu-lhl/Ciyue/commit/685c2ad721febd5e1b4dc21dee72b897dd25eb81)) - yx
- **(settings)** Telegram-style storage management page - ([d662199](https://github.com/mumu-lhl/Ciyue/commit/d6621992516664829e5a681eb4b3c7c12a896627)) - Mumulhl
- **(translation)** translated using Weblate (Sardinian) - ([3319c33](https://github.com/mumu-lhl/Ciyue/commit/3319c339aa7df9cbf8b971c9fa52c0bf1afcee49)) - Ajeje Brazorf
- **(ui)** explain what the entry spinner is waiting for - ([0172244](https://github.com/mumu-lhl/Ciyue/commit/01722445b6c90438818ff434d1fc4b8e76a81735)) - YX
- **(ui)** name the dictionary and entry count while its ZIM index builds - ([15db443](https://github.com/mumu-lhl/Ciyue/commit/15db443eec8f4520748f2ee4ee5f8cff7486b1b5)) - YX
- **(ui)** slide pages horizontally when switching navigation destinations - ([98b79d1](https://github.com/mumu-lhl/Ciyue/commit/98b79d1a461aff43317ebeb50b2f6b8a57373e00)) - Mumulhl
- **(ui)** switch search mode by long-pressing the mode button - ([1a9a6f7](https://github.com/mumu-lhl/Ciyue/commit/1a9a6f780838dde723f983d773f82e493c45b4d9)) - Mumulhl
- **(ui)** make the split-view search pane resizable - ([2e28609](https://github.com/mumu-lhl/Ciyue/commit/2e28609e690278bc038c39da5d63f5b0c0eb4bdf)) - YX
- **(ui)** add font fallback for phonetic characters - ([0778aec](https://github.com/mumu-lhl/Ciyue/commit/0778aec16e411c4ec7aaeff23ce329637210c1ef)) - yx

### Miscellaneous Chores

- **(deps)** upgrade all packages to latest on Flutter 3.50, migrate window_manager to native API - ([51e6df5](https://github.com/mumu-lhl/Ciyue/commit/51e6df5c5118c2671339f1b536d59cfdb590c0f7)) - Mumulhl
- **(deps)** upgrade hunspell 1.7.3 to 1.7.6 - ([55d5a64](https://github.com/mumu-lhl/Ciyue/commit/55d5a6486ec52100aea52e3fe21fc1b76e95626c)) - Mumulhl
- update flutter version to 3.50.0 - ([fa81d35](https://github.com/mumu-lhl/Ciyue/commit/fa81d35d64dda3b5c865361c74f39e69a7f337df)) - Mumulhl
- remove stale StorageManagementViewModel after rename to FileManagerViewModel - ([01f3bd8](https://github.com/mumu-lhl/Ciyue/commit/01f3bd8bdeecd69e0478e62316b2f6adb21d8e1f)) - Mumulhl

### Performance

- **(stardict/zim)** pin dict_reader fe70838, wire StarDict .cidx, use entryTitleAt - ([b4a2476](https://github.com/mumu-lhl/Ciyue/commit/b4a2476c3a9c9e38f4d224b503e2749917297bf4)) - Mumulhl
- **(stardict/zim)** app-side P0+P1 batch from perf review - ([25987f9](https://github.com/mumu-lhl/Ciyue/commit/25987f9838f49b50f593fe5a238f72bf966864ca)) - Mumulhl

### Refactoring

- **(android)** apply the entry zoom once per page commit - ([79a1e72](https://github.com/mumu-lhl/Ciyue/commit/79a1e727dff418fc2436afe93d2d9282f20ead52)) - YX
- **(android)** reload the floating window config through one function - ([27ee141](https://github.com/mumu-lhl/Ciyue/commit/27ee1418bd1bcaa4a8d919386d2a102e9daca867)) - YX

### Revert

- **(linux)** drop the automatic rendering fallback - ([09d385e](https://github.com/mumu-lhl/Ciyue/commit/09d385ea4c85d7fa8265bf74383974d1172d73f2)) - YX

### Style

- **(ui)** outline the dropdown menu card - ([03f6fec](https://github.com/mumu-lhl/Ciyue/commit/03f6fec2b3fff392352ed6940ef74f9327b67b22)) - Mumulhl
- apply dart format to word_display initial dict test - ([a3b49bc](https://github.com/mumu-lhl/Ciyue/commit/a3b49bcc1e92d425218d3844425e46a48f6997b1)) - YX
- format - ([4714b75](https://github.com/mumu-lhl/Ciyue/commit/4714b754ae8098d866397692e734c386f3a68494)) - Mumulhl

### Tests

- **(android)** align gesture script assertions with the direction-aware rocker - ([f5b1a0c](https://github.com/mumu-lhl/Ciyue/commit/f5b1a0c9efef546f4f72d3e4392e75ae246cf078)) - YX
- **(stardict)** pin the rendered image size across the entry zoom - ([123038d](https://github.com/mumu-lhl/Ciyue/commit/123038d55afbd81b40e2a2bd72920bd570cc95d6)) - YX
- update user script counts for font fallback - ([53360a1](https://github.com/mumu-lhl/Ciyue/commit/53360a1ff88ff936868a2b9dd57bebb62ede188f)) - yx

### Ci

- **(flatpak)** build without runtime update that fails with EXDEV - ([5d10b66](https://github.com/mumu-lhl/Ciyue/commit/5d10b66b062220d77a1bb953d30d026ae8785858)) - yx
- **(windows)** pin the JDK and key the build cache on it - ([7088e49](https://github.com/mumu-lhl/Ciyue/commit/7088e497b7e3b216d10e6b9e36fdd1f5e7d97f4e)) - YX
- rerun build jobs after Actions artifact outage - ([37b609f](https://github.com/mumu-lhl/Ciyue/commit/37b609f2f2322df8a61f3208071b378361aa2355)) - YX

---
## [2.2.0](https://github.com/mumu-lhl/Ciyue/compare/v2.1.0..v2.2.0) - 2026-11-11

### Bug Fixes

- **(desktop)** repair back/forward and the suggestion view - ([ffbbadd](https://github.com/mumu-lhl/Ciyue/commit/ffbbadd7ec2273ecef9e51930fd70b25853bc786)) - YX
- **(desktop)** make rocker gestures work on WPE and use the left button for wheel - ([2683b23](https://github.com/mumu-lhl/Ciyue/commit/2683b236a2f54d17a77fd0f3fc038c1360e3ef1c)) - YX
- **(desktop)** keep the rocker bitmask fallback off Windows - ([f95a554](https://github.com/mumu-lhl/Ciyue/commit/f95a554755795dfbb1b2d38a465b14af723757df)) - YX
- **(dictionaries)** keep entries visible after toggling a dictionary - ([7e60eb1](https://github.com/mumu-lhl/Ciyue/commit/7e60eb10ec2f4fcbaa06e2b643e4ccf18551fa2b)) - YX
- **(dictionaries)** rebuild entry views when the theme flips - ([4f76bf6](https://github.com/mumu-lhl/Ciyue/commit/4f76bf6cf8c857f54e3403a86b78b5c5962ee763)) - YX
- **(home)** keep a search box on the empty new-tab page - ([118b0c7](https://github.com/mumu-lhl/Ciyue/commit/118b0c766e8528692349c4ec1ceb3fa808ff0baa)) - YX
- **(hunspell)** bound the character count of a variant expansion - ([2f0ec56](https://github.com/mumu-lhl/Ciyue/commit/2f0ec5668e7799893d56cb13178e83622650781a)) - YX
- **(l10n)** localize hardcoded UI strings and complete zh-HK/zh-TW/de catalogs - ([ef9c9eb](https://github.com/mumu-lhl/Ciyue/commit/ef9c9ebb39b554a2f5a73acf6eb0a5db9a81fbfe)) - YX
- **(l10n)** use 正序 for the prefix search-mode label to pair with 倒序 - ([0bc0ba1](https://github.com/mumu-lhl/Ciyue/commit/0bc0ba1274ba67deaa04681127d7271523702282)) - YX
- **(linux)** take OpenSSL from the host instead of the bundle - ([67c0657](https://github.com/mumu-lhl/Ciyue/commit/67c0657eb265bc88fd9f033f4b90f5c9ccc03fe9)) - YX
- **(linux)** keep DMA-BUF frames out of the software readback path - ([cdca394](https://github.com/mumu-lhl/Ciyue/commit/cdca3946cd71c5b361ead3508c79181284db4881)) - YX
- **(linux)** hold the window and view pointers weakly while a webview lives - ([f830118](https://github.com/mumu-lhl/Ciyue/commit/f830118ea0e87ef5441e0dc8ac44e5ef2b4c99bc)) - YX
- **(linux)** tear webviews down when the window closes, not after the engine - ([57b0c6f](https://github.com/mumu-lhl/Ciyue/commit/57b0c6fd668fd5f805e8324b058ffd4cc8eef601)) - YX
- **(linux)** fill _NET_WM_ICON from an icon list so the panel shows the icon - ([19792c7](https://github.com/mumu-lhl/Ciyue/commit/19792c7b5c1367d005900bca33b9aabb0bf87f15)) - YX
- **(linux-webview)** skip async callbacks after the platform view is disposed - ([a33dd90](https://github.com/mumu-lhl/Ciyue/commit/a33dd90812d1c544b4a821f7b96dd86cc16cb534)) - YX
- **(linux-webview)** forward a second mouse button from move events - ([116be5a](https://github.com/mumu-lhl/Ciyue/commit/116be5a31e7a59a8cd5d694e34f772182313d8c6)) - YX
- **(linux-webview)** size the WPE view in logical pixels - ([8d7fd8a](https://github.com/mumu-lhl/Ciyue/commit/8d7fd8aad98b0dd0b8905ce7265986e870ea9a88)) - YX
- **(main)** wrap startup splash in ProviderScope - ([a18ca57](https://github.com/mumu-lhl/Ciyue/commit/a18ca5700491ad1a9d62e7d2c29f3387dec622cb)) - YX
- **(search)** rebuild stale FTS indexes and fix suffix recall - ([8fc0eb3](https://github.com/mumu-lhl/Ciyue/commit/8fc0eb3b873ac7ef2577c591a94ac58d17f61765)) - Mumulhl
- **(search)** first_page/last_page icons; 正序/倒序 for 前缀/后缀 - ([842f17c](https://github.com/mumu-lhl/Ciyue/commit/842f17cf65ec52820093d2ee6aa7ce9ef464a169)) - YX
- **(search)** show clear and mode buttons in the open search view - ([6fa146c](https://github.com/mumu-lhl/Ciyue/commit/6fa146c92004515e8519bdcc9ad438561f02cf62)) - YX
- **(shortcuts)** global fallback for native focus and platform-safe history keys - ([e51e2f1](https://github.com/mumu-lhl/Ciyue/commit/e51e2f1857841435fea3c7ee4d72a88847f65df2)) - YX
- **(windows)** detect the chorded right button outside WebView2 - ([b4b3b89](https://github.com/mumu-lhl/Ciyue/commit/b4b3b89a88ab21883901a02d39e6dcc511897e68)) - YX
- **(wordbook)** page through the word list on desktop - ([d1c2eb3](https://github.com/mumu-lhl/Ciyue/commit/d1c2eb3646e45bf9218a417f8e5a9d03bfc7ce5a)) - YX
- **(zim)** open in-archive article links as entry lookups - ([08b71b3](https://github.com/mumu-lhl/Ciyue/commit/08b71b3127d57cdeb8b2967bbe4d576a3ecf5a51)) - YX
- serve dictionary resources with non-ASCII names and correct charset - ([b002cd0](https://github.com/mumu-lhl/Ciyue/commit/b002cd037de70dde586ea306aba55da4bee5ab95)) - YX

### Documentation

- **(word-forms)** point at the published Chinese table - ([667aba2](https://github.com/mumu-lhl/Ciyue/commit/667aba25c11f8bc68fb42f64540484a0689ecb0e)) - YX
- **(word-forms)** fix the Chinese table link - ([4175c50](https://github.com/mumu-lhl/Ciyue/commit/4175c50b907ac0ee94b5b75c1a498e44ae5f85c7)) - YX
- **(word-forms)** link the Chinese table from the section itself - ([691857f](https://github.com/mumu-lhl/Ciyue/commit/691857f4e9335231d41c3a2d0d1fefdf7beeaa63)) - YX
- **(word-forms)** document Ciyue's patched Hunspell and duplicate st: entries - ([6bba0e0](https://github.com/mumu-lhl/Ciyue/commit/6bba0e0ae55bb16088d73b6097eaef9de99bf97c)) - YX
- **(word-forms)** use 兜底 consistently and drop Chinese terms from the English guide - ([dd69624](https://github.com/mumu-lhl/Ciyue/commit/dd696243b4b7acec8f54588ed2e72ffa0860bd6d)) - YX
- list Alt+Left/Right for the entry history - ([b7d14ff](https://github.com/mumu-lhl/Ciyue/commit/b7d14ff649e6604a20835af926f5aaf3852b1797)) - YX
- document the four search modes - ([f643b14](https://github.com/mumu-lhl/Ciyue/commit/f643b1476b7c8e966fcbcafd1c77b2941f98099c)) - YX
- align Chinese guide wording and sync the English examples - ([65d7375](https://github.com/mumu-lhl/Ciyue/commit/65d7375481c14846e15d3feebf7b6f8287ab0648)) - YX

### Features

- **(desktop)** look up a selection in a new tab with Ctrl+Enter - ([326d536](https://github.com/mumu-lhl/Ciyue/commit/326d53603c010d31d782f7debd6373276525cd22)) - YX
- **(desktop)** mouse gestures for switching dictionary and word tabs - ([109281c](https://github.com/mumu-lhl/Ciyue/commit/109281c7d811658bb7c7bcf48a5736856fa6c175)) - YX
- **(desktop)** custom right-click menu on Windows and Linux - ([35178db](https://github.com/mumu-lhl/Ciyue/commit/35178dbab0fd0fc857d200af3607f173193358e2)) - YX
- **(home)** rework wide-screen navigation and search box roles - ([43b5680](https://github.com/mumu-lhl/Ciyue/commit/43b568055d13be58fc1fd87e14519b1bb3a99ab1)) - YX
- **(hunspell)** combine single-character variants for CJK lookups - ([a53be16](https://github.com/mumu-lhl/Ciyue/commit/a53be16e2524e8576a574119e468e7213eb2520e)) - YX
- **(index)** add full-text index overview page - ([2baff86](https://github.com/mumu-lhl/Ciyue/commit/2baff869b782f0bb428998c780f7ea5fe8c6165a)) - YX
- **(search)** search-mode selector with suffix and multi-word AND modes - ([72f8ef7](https://github.com/mumu-lhl/Ciyue/commit/72f8ef790ea55cc0871a9f65ae9804fb91c4af68)) - Mumulhl
- **(shortcuts)** step through dictionary tabs with Alt+PgUp/PgDn - ([b1996a4](https://github.com/mumu-lhl/Ciyue/commit/b1996a49a307ce6388852fc0e8ff332a6a3d8090)) - YX
- **(stardict)** link a stylesheet named after the dictionary - ([41ce52b](https://github.com/mumu-lhl/Ciyue/commit/41ce52bc237134a0ba9d9facab5327581af65e16)) - YX
- collapsible search pane on large screens; portrait tablets use mobile layout (#817) - ([dbddd7d](https://github.com/mumu-lhl/Ciyue/commit/dbddd7df00b6b344d3cadb9231d225d6c258b0a9)) - Mumulhl

### Miscellaneous Chores

- remove comments that merely restate the code - ([719c36b](https://github.com/mumu-lhl/Ciyue/commit/719c36b9bfc8944288d5643a6df6cf7b9d6f145a)) - Mumulhl

### Refactoring

- **(settings)** move mouse gesture actions to the Other page - ([95e4e79](https://github.com/mumu-lhl/Ciyue/commit/95e4e791513983b745a9eb7adc5359b6cd75f563)) - YX
- **(shortcuts)** use only Alt+Up/Down for history navigation - ([91a9474](https://github.com/mumu-lhl/Ciyue/commit/91a94741d82a17760963f4d62d0089315da0802a)) - YX

### Style

- format full_text_index_overview.dart - ([6dd0765](https://github.com/mumu-lhl/Ciyue/commit/6dd076587b1e6f62ecaec97fff4f23d5ddd5d1ca)) - YX

### Tests

- **(search)** expect first_page icon for the prefix mode button - ([a52170d](https://github.com/mumu-lhl/Ciyue/commit/a52170d02789abc73464233628bdc021db5ec4c8)) - YX
- **(stardict)** cover a non-ASCII stylesheet name - ([1178d1c](https://github.com/mumu-lhl/Ciyue/commit/1178d1cb9b5ca7a4bdc74af1f68d990f7292e0e7)) - YX

### Build

- **(deps)** bump source-map-js - ([ab0f062](https://github.com/mumu-lhl/Ciyue/commit/ab0f0622495951c1b1b365453cd5e5e1d6bd06fc)) - dependabot[bot]

---
## [2.1.0](https://github.com/mumu-lhl/Ciyue/compare/v2.0.1..v2.1.0) - 2026-11-03

### Bug Fixes

- **(android)** resolve SD-card dictionary folders to paths (fallback to SAF copy) (#800) - ([5ddbf9c](https://github.com/mumu-lhl/Ciyue/commit/5ddbf9c126b259646802a427a1631a5b2fb6d270)) - Mumulhl
- **(audio)** make pronunciation packs usable - ([c37a0b5](https://github.com/mumu-lhl/Ciyue/commit/c37a0b589c57c750632efa590b94627185d153ec)) - YX
- **(dictionaries)** keep enables made while a group is loading - ([fb6ad4d](https://github.com/mumu-lhl/Ciyue/commit/fb6ad4d9c4a3c6ecfcd95bd60d110bd46a981408)) - YX
- **(dictionaries)** drop cached lookups once the group has loaded - ([cd64045](https://github.com/mumu-lhl/Ciyue/commit/cd6404523b3fad5f279853d6b8f10e2d23a001a5)) - YX
- **(dictionaries)** don't hang close() on a never-initialized dictionary - ([f396b01](https://github.com/mumu-lhl/Ciyue/commit/f396b01ca90c4fe98d12863dd034fad7dc906e8b)) - Mumulhl
- **(hunspell)** wait for the first load before answering queries - ([978aa3e](https://github.com/mumu-lhl/Ciyue/commit/978aa3e4a52bc3b0e8554510fb649cfd7315c681)) - YX
- **(l10n)** shorten the Gothic labels that overflowed their controls - ([fb34791](https://github.com/mumu-lhl/Ciyue/commit/fb347919bf41f4331082d34f2f04f12f4799e4c4)) - YX
- **(l10n)** give the languages Flutter does not translate a fallback - ([b4d6954](https://github.com/mumu-lhl/Ciyue/commit/b4d6954be69052cbce2b79be0fcc8da9a068826c)) - YX
- **(linux)** declare assets/icon.png so the desktop tray icon loads - ([7b3f8ce](https://github.com/mumu-lhl/Ciyue/commit/7b3f8ce3fa2b92a99e9c496e13999d86639e38b6)) - YX
- **(linux)** publish a taskbar icon and map the app to its desktop file - ([18f98e8](https://github.com/mumu-lhl/Ciyue/commit/18f98e803cb34af36248f689d97e652d7ee24870)) - YX
- **(linux)** use the software WebView texture on VirGL - ([cb708d1](https://github.com/mumu-lhl/Ciyue/commit/cb708d1574508d3007252cedaadada4aa4ab15c0)) - YX
- **(linux)** keep the keyboard focus on the entry after a click - ([f73f1b7](https://github.com/mumu-lhl/Ciyue/commit/f73f1b7de680e2753ce266711ed07a651810ba2f)) - YX
- **(linux)** scale the entry again after a reload on Android - ([a07a17a](https://github.com/mumu-lhl/Ciyue/commit/a07a17a9b73aabc06775061694f7cb80f53e91cc)) - YX
- **(linux)** stop bundling host-coupled Wayland libraries - ([a7b3968](https://github.com/mumu-lhl/Ciyue/commit/a7b3968056c0f9e570b6e1b1ebf3677abb99d931)) - YX
- **(linux)** take the GLib and GStreamer stacks from the host - ([7af6f77](https://github.com/mumu-lhl/Ciyue/commit/7af6f77368527e267267546a2fac1c670a958313)) - YX
- **(linux)** take GTK from the host so desktop input methods work - ([16c3b07](https://github.com/mumu-lhl/Ciyue/commit/16c3b079901697af144cee4e83a64bbe25121c3e)) - YX
- **(lookup)** fold width in search suggestions - ([a674f45](https://github.com/mumu-lhl/Ciyue/commit/a674f453e6756f244822a491f2c2d94bfa4d1792)) - YX
- **(settings)** stop deleting StarDict dictionaries that are healthy - ([6c58fbd](https://github.com/mumu-lhl/Ciyue/commit/6c58fbda780b766753cddec5f4071bdccba113f0)) - YX
- **(settings)** expand the dropdowns so long voice names do not overflow - ([7fd6e42](https://github.com/mumu-lhl/Ciyue/commit/7fd6e4239bfe50674eacf52a77400b0a5749d8e2)) - YX
- **(settings)** refresh the TTS language list after adding a voice - ([2da25dd](https://github.com/mumu-lhl/Ciyue/commit/2da25dda422dc0dfb216aa691bdf602dd3508a57)) - YX
- **(settings)** keep the segmented buttons from squeezing the list tile titles - ([8b531aa](https://github.com/mumu-lhl/Ciyue/commit/8b531aa1d9f18b0f59891bc1e27eddc56702398e)) - YX
- **(settings)** keep a long translation from breaking the navigation bar - ([1a869de](https://github.com/mumu-lhl/Ciyue/commit/1a869deeb6613d7ae5a3e430aad347054cc35498)) - YX
- **(settings)** name Gothic in Gothic - ([77f8d6c](https://github.com/mumu-lhl/Ciyue/commit/77f8d6cda615b4c53c8167cacfbfc4f34d0b9d2b)) - YX
- **(settings)** fall back to what fits when the segmented button runs out of room - ([5cdf7f2](https://github.com/mumu-lhl/Ciyue/commit/5cdf7f2ac4bcb59f6616d49ef1484601e1b0820c)) - YX
- **(shortcuts)** give Ctrl+F the same focus hand-off as Esc - ([891e98c](https://github.com/mumu-lhl/Ciyue/commit/891e98c35e3b3a7e0c34266e5edbda571e3ba447)) - YX
- **(shortcuts)** land the focus on the search box the reader last used - ([9ab747d](https://github.com/mumu-lhl/Ciyue/commit/9ab747d682359d88c971877dc944219a9ba2318b)) - YX
- **(shortcuts)** forward the plain PageUp and PageDown keys - ([7405808](https://github.com/mumu-lhl/Ciyue/commit/740580896411a9a0a89164cac35d9f9f19fdb42b)) - YX
- **(stardict)** restore audio and video from converter media tags - ([cad2563](https://github.com/mumu-lhl/Ciyue/commit/cad2563227b1b00ea3b17b841b5c8fae5a846e14)) - YX
- **(stardict)** resolve the headword before reading an entry - ([7eb9cfb](https://github.com/mumu-lhl/Ciyue/commit/7eb9cfb79714c88ce69f268f37f74042a2d71f82)) - YX
- **(windows)** route dictionary entry/sound link clicks through the JS bridge - ([336490b](https://github.com/mumu-lhl/Ciyue/commit/336490b413ed9beefb43d365b5c8fc8e25fb3b66)) - YX
- **(windows)** prompt to install WebView2 when the runtime is missing - ([66bfe93](https://github.com/mumu-lhl/Ciyue/commit/66bfe934c39a1a7fce5d35711128b1b9a04d0f0a)) - YX
- **(word)** make the long press reachable on touch screens - ([8ed5389](https://github.com/mumu-lhl/Ciyue/commit/8ed53895801afa0fc91bb5b35de88b19c650aef8)) - YX
- **(word)** keep the pronunciation sheet clear of the navigation bar - ([9a6580e](https://github.com/mumu-lhl/Ciyue/commit/9a6580e7e163916cd9c30376808f995e1e5340eb)) - YX
- **(word)** use a plain back button on the word page - ([86d9fa2](https://github.com/mumu-lhl/Ciyue/commit/86d9fa2bd509f42277ad15c25dc5cb41a41c3ffc)) - YX
- **(word display)** refresh the not found page when the group changes - ([44c74f0](https://github.com/mumu-lhl/Ciyue/commit/44c74f01f4984a6e99a5a2e132f58848218f9c46)) - YX
- **(word-display)** read a phrasal verb out of a sentence limitation changed to suit German better - ([40f8158](https://github.com/mumu-lhl/Ciyue/commit/40f815812f211fe371abe4fe471577dc98534f55)) - YX
- **(word-display)** play sound:// links from StarDict dictionaries - ([5242051](https://github.com/mumu-lhl/Ciyue/commit/524205153877c57b50ea7209ce71d41f124fd2a6)) - YX
- **(word-display)** keep an entry anchor inside the dictionary that owns it - ([5170bb1](https://github.com/mumu-lhl/Ciyue/commit/5170bb1e7967bca3735dc67151abadad6396049b)) - YX
- **(word-page)** rebuild entry views after a dictionary-group switch - ([8709ec2](https://github.com/mumu-lhl/Ciyue/commit/8709ec2731431d98a1e7961ee55fa74ab289c5d5)) - YX
- **(word-page)** wait for the group switch before caching empty content - ([df96b96](https://github.com/mumu-lhl/Ciyue/commit/df96b96fc37d7d90c9d638d6dd96646afbf3ac19)) - YX
- **(word-page)** reset tab controller and cached lookups on group switch - ([33a1d1e](https://github.com/mumu-lhl/Ciyue/commit/33a1d1e46534be977e6e9387fa74b37d6f2e4d27)) - YX
- **(word-page)** keep the previous entry while the new group loads - ([a645a0d](https://github.com/mumu-lhl/Ciyue/commit/a645a0d2ae40046845c6f5070e8647064fa465ad)) - YX
- **(word-page)** restore the group-switch fixes and wait for entries - ([205a839](https://github.com/mumu-lhl/Ciyue/commit/205a8397004d0d703d11907c0fd842a9ff099d57)) - YX
- **(word-page)** use the book icon for every group switcher - ([db464f3](https://github.com/mumu-lhl/Ciyue/commit/db464f3750ed4ddf56e3f9414d9de8fd55867d35)) - YX
- **(word-page)** add the AI chat button to the expansion app bar - ([e092e22](https://github.com/mumu-lhl/Ciyue/commit/e092e22c21c7fa83e833aa4315625dda347b6136)) - YX
- **(word-split)** raise the bounds so long German compounds split again - ([74f6cbf](https://github.com/mumu-lhl/Ciyue/commit/74f6cbf05fdc4b4cdb70fcb8a3c0ebc5dc8f0beb)) - YX
- ZIM resolveKeys titles via entry titles, bump dict_reader to 1198a8f (file lock, redirect reads, XHTML indexing, version gate) - ([8afd233](https://github.com/mumu-lhl/Ciyue/commit/8afd2336dc485eb20b9b6ab0d905f7db312339b5)) - Mumulhl
- full-text search review fixes (ready-state counts, broken-store recovery, rune-safe truncation, status-row overflow) - ([74f62ff](https://github.com/mumu-lhl/Ciyue/commit/74f62ff5972f10664cf39e4634b3fa153500d2a8)) - Mumulhl
- send a lookup to the entry page that is on screen - ([ddadb9f](https://github.com/mumu-lhl/Ciyue/commit/ddadb9fe136ea350449e8e41f241c03f6d610d2d)) - YX

### Documentation

- **(desktop)** document command line, ciyue:// links and editor integration - ([434ae79](https://github.com/mumu-lhl/Ciyue/commit/434ae7946d53fb0d91baf6aafd1fde8f13ec710c)) - YX
- **(en)** follow the revised Chinese keyboard-shortcuts note on Android - ([5f8f74f](https://github.com/mumu-lhl/Ciyue/commit/5f8f74f68125a4d3304613ddc3bb6e9ed7de8483)) - YX
- **(guide)** publish the keyboard shortcuts page again - ([0081923](https://github.com/mumu-lhl/Ciyue/commit/00819230a5c9897a27ea080e0c2c579f91126463)) - YX
- **(macos)** state the macOS 12 floor and the launch-at-login caveat - ([0615bb3](https://github.com/mumu-lhl/Ciyue/commit/0615bb38e82402c04dd619534eda1bc1ae6466db)) - YX
- **(pronunciation)** mention StarDict entry audio - ([a17a99c](https://github.com/mumu-lhl/Ciyue/commit/a17a99cbc0a9db2740e9c7bc64644bfbc7000e66)) - YX
- **(release)** list the minimum Windows and Linux requirements - ([724359b](https://github.com/mumu-lhl/Ciyue/commit/724359bc9d66f8648e2c0016c0fc9e70346c56ba)) - YX
- **(zh)** tighten the keyboard-shortcut notes for Android and selection - ([989a932](https://github.com/mumu-lhl/Ciyue/commit/989a9320faf2eff70e1413ac4eb9d91a5486ded4)) - YX
- add a guide to the MDict and StarDict formats - ([d0dc4bc](https://github.com/mumu-lhl/Ciyue/commit/d0dc4bc4ab6d7c99968bdc6274c760032b9aff90)) - YX
- add dictionary formats guide and link schemes deep dive - ([75988a1](https://github.com/mumu-lhl/Ciyue/commit/75988a107ca0ed9782d3e4b1c2e04744a39679ee)) - YX
- sync the Chinese guide with the search box behaviour - ([2ca264e](https://github.com/mumu-lhl/Ciyue/commit/2ca264e58cb12bad3f8a372650cdf7b2f5c800ee)) - YX
- record the Linux bundle's host-library boundary - ([756b85c](https://github.com/mumu-lhl/Ciyue/commit/756b85cd8e16e35da263f73fe2f3ac6c494206c6)) - YX
- document long-press pronunciation controls and Kiwix ZIM sources - ([96b43c7](https://github.com/mumu-lhl/Ciyue/commit/96b43c7f96110578a1f20aef56317743ea0ae111)) - YX
- align English keyboard-shortcuts 'Looking up a selection' with the revised Chinese version - ([800ef51](https://github.com/mumu-lhl/Ciyue/commit/800ef5194710fffd5bdd705fd2903a9759a54df5)) - YX

### Features

- **(android)** give the full-dev build its own name and icon - ([2034622](https://github.com/mumu-lhl/Ciyue/commit/2034622acecd37cbf9e2996c1ab9d0f4c96fd1f2)) - YX
- **(audio)** accept .zip and .zips pronunciation packs - ([5a1ada7](https://github.com/mumu-lhl/Ciyue/commit/5a1ada71e8c7ce0dd2c5635c068404afd08664e3)) - YX
- **(cloud-sync)** carry StarDict dictionaries through cloud sync - ([c153c2a](https://github.com/mumu-lhl/Ciyue/commit/c153c2a7c52f6d78c03e7564487f06f41e4bb4dc)) - YX
- **(desktop)** add command line arguments and ciyue:// URL scheme - ([ea95a72](https://github.com/mumu-lhl/Ciyue/commit/ea95a724425b21e02ae5d95be15a0cf874132647)) - YX
- **(desktop)** add command line diagnostics and readable file logs - ([ed2689c](https://github.com/mumu-lhl/Ciyue/commit/ed2689c89dcf9f5a00468f68e34a035f0a85c096)) - YX
- **(dictionaries)** add support for ZIM dictionary format - ([b56b19c](https://github.com/mumu-lhl/Ciyue/commit/b56b19c7b0f057aca669b9f4a6bef702cf051f4c)) - Mumulhl
- **(l10n)** complete the German translation - ([6b81a18](https://github.com/mumu-lhl/Ciyue/commit/6b81a18fe5389c83817afdc38a90d62e1dbad820)) - YX
- **(linux)** native TTS backends - SSIP client (speech-dispatcher) and espeak-ng runner with fake-transport tests - ([9d8e7bf](https://github.com/mumu-lhl/Ciyue/commit/9d8e7bf8e702964ba762056d9bed1b45c3830109)) - Mumulhl
- **(linux)** wire native TTS into word pronunciation, TtsHelper, and audio settings (voice picker + backend status) - ([de3914b](https://github.com/mumu-lhl/Ciyue/commit/de3914bb2e3d7668d56b96c053a20bcb5f08da25)) - Mumulhl
- **(lookup)** enumerate full-width and half-width spellings on lookup - ([77f8fdc](https://github.com/mumu-lhl/Ciyue/commit/77f8fdc2a8670aa2222b2e40654194444a249643)) - YX
- **(settings)** rename the sidebar icon setting and use the group icon - ([d59c2b9](https://github.com/mumu-lhl/Ciyue/commit/d59c2b941dcd0a3c7e6fe3d010dd4fd2918d3598)) - YX
- **(settings)** update the sidebar group icon label in every locale - ([8c13791](https://github.com/mumu-lhl/Ciyue/commit/8c1379167de8963c67ab491a2c92b6ae1422b9d8)) - YX
- **(settings)** keep several TTS voices and pick the active one - ([928e03d](https://github.com/mumu-lhl/Ciyue/commit/928e03d11bc25cfd59a8ae80ba194f6562e9e4a3)) - YX
- **(settings)** let the TTS voices be reordered and show the current one clearly - ([f7c7098](https://github.com/mumu-lhl/Ciyue/commit/f7c70984e37c562bfeed2af67acac97eafa8c755)) - YX
- **(settings)** make the TTS preview text editable - ([7dd7243](https://github.com/mumu-lhl/Ciyue/commit/7dd7243c57dde937e7b936e1e6292739ad9c9140)) - YX
- **(settings)** let the reader reorder the dictionary groups - ([80a72a2](https://github.com/mumu-lhl/Ciyue/commit/80a72a2026db46f35441681d40b7fa3c1c6bd7c7)) - YX
- **(shortcuts)** keyboard shortcuts for lookup, tabs, groups and zoom - ([b5fb619](https://github.com/mumu-lhl/Ciyue/commit/b5fb619dd0b61e7bc08aa4e3a3ec68f6c8b41597)) - YX
- **(web)** add local web query service and browser extension - ([b2da17c](https://github.com/mumu-lhl/Ciyue/commit/b2da17c3e354781baff4e8af96ccf527f6d2f157)) - Mumulhl
- **(web)** support dictionary groups, folding, dark mode, and AI explain/translate - ([421221e](https://github.com/mumu-lhl/Ciyue/commit/421221eef3ae7c0e6cb97fd5fd24019cab53c823)) - Mumulhl
- **(word)** open pronunciation settings by long-pressing the speaker - ([3c847b3](https://github.com/mumu-lhl/Ciyue/commit/3c847b3f105e02aaee8f3ed96b90edd24308d37e)) - YX
- **(word-display)** resolve entry anchors with a ## escape for literal hashes - ([8c650a6](https://github.com/mumu-lhl/Ciyue/commit/8c650a6fe6673892c8cbef251bd3d15393e9121d)) - YX
- **(word-display)** offer hiragana long-vowel spellings when nothing matches - ([39fd26e](https://github.com/mumu-lhl/Ciyue/commit/39fd26e0bfe1e0a837d2862ebd3f75d61d3c6994)) - YX
- **(word-page)** show the dictionary-group switcher on word pages - ([328d666](https://github.com/mumu-lhl/Ciyue/commit/328d666948e7e4f205b72b7f77e6e1be490e9aec)) - YX
- full-text search over definitions (FTS5 indexes built lazily per dictionary, with UI) - ([da80d7e](https://github.com/mumu-lhl/Ciyue/commit/da80d7e9a322187000694358b8a343a67706f599)) - Mumulhl
- per-dictionary full-text index management in the properties page (status, size, rebuild, delete) - ([e38a516](https://github.com/mumu-lhl/Ciyue/commit/e38a5160061de0ee1c769f8f42dcdc9c7312963b)) - Mumulhl
- online pronunciation via Wiktionary and Forvo (cached, quota-guarded, pack-first chain) - ([e1fa117](https://github.com/mumu-lhl/Ciyue/commit/e1fa117470b4a0a62525a8b2ee92c711a6c414ab)) - Mumulhl
- online pronunciation settings UI (Wiktionary/Forvo toggles, languages, Forvo API key field) - ([4fef648](https://github.com/mumu-lhl/Ciyue/commit/4fef6483e18236a973be518cb75c4527e3b19a00)) - Mumulhl

### Miscellaneous Chores

- **(ci)** run gen-l10n before the ARB structure check - ([c01a9c8](https://github.com/mumu-lhl/Ciyue/commit/c01a9c85c57d94ff9d44892eead5595e6eee7252)) - YX
- **(deps)** update - ([920b575](https://github.com/mumu-lhl/Ciyue/commit/920b57584e9d93e93f99b8918983942c84588a8f)) - Mumulhl
- **(deps-dev)** bump esbuild - ([e64f031](https://github.com/mumu-lhl/Ciyue/commit/e64f0314605210536e21d42a6c4d31fb95230ae3)) - dependabot[bot]
- **(i18n)** translate the WebView2 prompt into Chinese - ([32f333e](https://github.com/mumu-lhl/Ciyue/commit/32f333e53c26aa75123e00b158beaa1c4b873d9d)) - YX
- **(l10n)** drop dead keys and add an ARB structure check - ([7b7da0a](https://github.com/mumu-lhl/Ciyue/commit/7b7da0ad5cb47096f7ba707e0f4cdbef712aa2de)) - YX
- **(l10n)** call every prompt a "Prompt" in German - ([1559400](https://github.com/mumu-lhl/Ciyue/commit/1559400ce0e0110dbad731b95864b71add90e2cf)) - YX
- **(linux)** drop the unused runner template - ([13dd368](https://github.com/mumu-lhl/Ciyue/commit/13dd368c7c15c3bb9b8aa27f42c3c6cb28436f08)) - YX
- **(macos)** update cnativeapi to 0.5.7 for macOS 12 support - ([b1aa92f](https://github.com/mumu-lhl/Ciyue/commit/b1aa92f4c9e0a482db1e0f5a5a972ad12cfa00ec)) - YX
- **(ui)** show every language name in its own script - ([36cda65](https://github.com/mumu-lhl/Ciyue/commit/36cda658620344fc1b7e24b67a97480173b316c5)) - YX
- bump dict_reader pin to e6854b1 (serialize StarDict concurrent reads) - ([b7bc1f2](https://github.com/mumu-lhl/Ciyue/commit/b7bc1f25f54207820a099a713df4451e1df87c30)) - Mumulhl
- use upstream hotkey_manager at 5a409ac (drop deleted-branch fork; nativeapi/cnativeapi 0.5.6) - ([f21a866](https://github.com/mumu-lhl/Ciyue/commit/f21a866dedcc009f544b2fe30e3bcc8f94e815d1)) - Mumulhl

### Refactoring

- **(dictionaries)** extract BaseLoadedDictionary and unify resource loading - ([e4437ae](https://github.com/mumu-lhl/Ciyue/commit/e4437ae01c10fe1ba08ec40692054aa7f255ed5d)) - Mumulhl
- **(shortcuts)** keep the desktop focus path lean - ([979d213](https://github.com/mumu-lhl/Ciyue/commit/979d213b831ae567e87fdd0f575cde6659bbbc9a)) - YX

### Tests

- **(browser)** cover entry anchors and in-place scrolling - ([5207cfe](https://github.com/mumu-lhl/Ciyue/commit/5207cfefea8459ec2628329b5813d0b66e3e32aa)) - YX
- **(dictionaries)** add MDict and StarDict entry-anchor fixtures - ([60e3106](https://github.com/mumu-lhl/Ciyue/commit/60e31062dfcc10058139486d44027084a205581c)) - YX
- **(dictionaries)** give the anchor fixtures distinct stems - ([1c88ac4](https://github.com/mumu-lhl/Ciyue/commit/1c88ac47d9742db5d20924742547be4e9f090b15)) - YX
- **(dictionaries)** space the anchor targets a screenful apart - ([81cf08c](https://github.com/mumu-lhl/Ciyue/commit/81cf08cd97396c0eca50ee7d0a0a9a5f0023f902)) - YX
- **(l10n)** check that every locale the app ships has Material localizations - ([9745607](https://github.com/mumu-lhl/Ciyue/commit/9745607aa18c506b7a4019a5a3fb0edeadabcd83)) - YX
- **(lookup)** cover width folding and case×width crossing - ([25f6401](https://github.com/mumu-lhl/Ciyue/commit/25f6401c0c5aa0dba506b1ee1e53f55b8b647e9e)) - YX
- **(word-display)** cover anchors on bword links - ([03a50ff](https://github.com/mumu-lhl/Ciyue/commit/03a50ffb036b3f4a1db1d675f9ed9ddacefbab89)) - YX
- rename the duplicated kana test in dictionary_lookup_test.dart - ([d0986c5](https://github.com/mumu-lhl/Ciyue/commit/d0986c57effa0e1d33d7ab4646c18250aecefa3f)) - Mumulhl
- cover the content scale script - ([78a5e49](https://github.com/mumu-lhl/Ciyue/commit/78a5e493f98372546d7a68215c57144dea057ef1)) - YX

### Build

- **(macos)** lower deployment target to 12.0 to support macOS 12 - ([0b4d726](https://github.com/mumu-lhl/Ciyue/commit/0b4d7260e18470862802687256fb22d0cbe1fa2e)) - YX

### Ci

- **(check)** install Linux dependencies for native assets - ([b2bce1c](https://github.com/mumu-lhl/Ciyue/commit/b2bce1c82f03ac1a6e70513248732c5c7587e1bb)) - Mumulhl
- **(release)** derive the macOS requirement from the Xcode project - ([77bf4ac](https://github.com/mumu-lhl/Ciyue/commit/77bf4ac44a1beadded59138c972f9df1dfcd312f)) - YX

---
## [2.0.1](https://github.com/mumu-lhl/Ciyue/compare/v2.0.0..v2.0.1) - 2026-10-28

### Bug Fixes

- **(android)** disable build-id for cnativeapi reproducible build - ([04df273](https://github.com/mumu-lhl/Ciyue/commit/04df2735fdc22c03b315cff5823148c2cd62e5dd)) - Mumulhl
- **(android)** move manifest comment out of the application tag - ([e94be01](https://github.com/mumu-lhl/Ciyue/commit/e94be01a7c94c26d46c5065abe13277629c3186e)) - Mumulhl
- **(android)** disable Impeller to work around black screen on Mali GPUs - ([7a1ef84](https://github.com/mumu-lhl/Ciyue/commit/7a1ef84da4631fbf5133b000462685f3f19a6277)) - Mumulhl
- **(cloud-sync)** refresh wordbook UI after rebind-and-sync - ([8f9aa09](https://github.com/mumu-lhl/Ciyue/commit/8f9aa091c85dba3fc4db4abe64d08229e5a0bb01)) - Mumulhl
- **(cloud-sync)** localize the rebind button label - ([50805c9](https://github.com/mumu-lhl/Ciyue/commit/50805c91aea6c5e25c4e0eb81ca6583aeed33b47)) - Mumulhl
- **(dictionaries)** say why an import failed - ([0e86948](https://github.com/mumu-lhl/Ciyue/commit/0e86948dc22923c913e7df3125c2474dc5e0a806)) - YX
- **(dictionaries)** report the LZO failure that only appears after importing - ([561963b](https://github.com/mumu-lhl/Ciyue/commit/561963b2fe94aed15ed477b64c3977622b7b237d)) - YX
- **(dictionaries)** name the dictionary the LZO message is about - ([1273d6b](https://github.com/mumu-lhl/Ciyue/commit/1273d6b2ee00071fde8b4061272de78971c4cc0d)) - YX
- **(dictionaries)** classify import failures by type, now that the reader has one - ([6f98bba](https://github.com/mumu-lhl/Ciyue/commit/6f98bba4da2071f486c180eb414bdf511ee0005f)) - YX
- **(dictionary-groups)** keep the group dialog's ref out of the add flow - ([db01799](https://github.com/mumu-lhl/Ciyue/commit/db017993047f91f3264ccaa0268374e2f614d805)) - YX
- **(floating-window)** never release the engine under a live activity - ([7d93e07](https://github.com/mumu-lhl/Ciyue/commit/7d93e07c60fe3da978439e2a687aea2770b9e63b)) - YX
- **(history)** store the spelling the list is deduplicated on - ([6d4a136](https://github.com/mumu-lhl/Ciyue/commit/6d4a136c4ab3fd1e2696d8e3e6b6259f3c159fe6)) - YX
- **(hunspell)** normalise the query before the word list sees it - ([3fd4864](https://github.com/mumu-lhl/Ciyue/commit/3fd486404c5e0bef5dfb37956274b06e1a4f217a)) - YX
- **(hunspell)** show which word lists failed to load, and why - ([9fc9b05](https://github.com/mumu-lhl/Ciyue/commit/9fc9b054daa1c6a8b91a4ffdf4d8c65928e71ed6)) - YX
- **(hunspell)** translate the one failure reason the app writes itself - ([eee2d13](https://github.com/mumu-lhl/Ciyue/commit/eee2d134159ef0ce7e5417e6da28230ce80aaad9)) - YX
- **(settings)** keep the last list row clear of the navigation bar - ([1114c2a](https://github.com/mumu-lhl/Ciyue/commit/1114c2ab1817b4d6a626b6927dfdbea84159af74)) - YX
- **(settings)** keep the last log row clear of the navigation bar - ([d0c5330](https://github.com/mumu-lhl/Ciyue/commit/d0c53304eec5bc3dddd5cfe0202df6b7a453fa5d)) - YX
- **(settings)** clear the navigation bar on the remaining settings pages - ([0cd6909](https://github.com/mumu-lhl/Ciyue/commit/0cd690977fd4c5caefd41d75d7bfabcc2583b27b)) - YX
- **(windows)** sync app brightness to the native title bar - ([9cfbaaf](https://github.com/mumu-lhl/Ciyue/commit/9cfbaaf2098f5d6b7ce02b7ea8e3910cad99b931)) - Mumulhl
- **(windows)** reload WebView content on widget updates - ([4efddd1](https://github.com/mumu-lhl/Ciyue/commit/4efddd1e7e9324afec9627cbd961e982e1a945d8)) - Mumulhl
- **(word-display)** follow route word changes when the state is reused - ([202197a](https://github.com/mumu-lhl/Ciyue/commit/202197ad48fb0ffbdfb841e28d95e94114c9c1c4)) - YX
- **(word-display)** stop parsing entry:// links as URIs - ([66e5d5d](https://github.com/mumu-lhl/Ciyue/commit/66e5d5d236e9b1a20886478e33c836bf25c11a51)) - YX
- **(word-display)** resolve file:// resource links inside dictionaries - ([bad8330](https://github.com/mumu-lhl/Ciyue/commit/bad833079dbad2fe94ed1c60a5023b398784f85b)) - YX
- **(word-display)** keep the linked word out of the URL host - ([5d9d2ac](https://github.com/mumu-lhl/Ciyue/commit/5d9d2aca84d9a13d0678627f97ba4c6daa3de7a7)) - YX
- **(word-display)** keep sound file names out of the URL host - ([ef4aa9f](https://github.com/mumu-lhl/Ciyue/commit/ef4aa9fb407009045d6cf4c26ca0657df529f37a)) - YX
- **(word-display)** show the "not found" page for a dead dictionary link - ([2b50dc0](https://github.com/mumu-lhl/Ciyue/commit/2b50dc06a0365567e5e73a176c2f2c51f59878ad)) - YX
- point dict_reader pin back at mumu-lhl @ f5dee64 - ([8a3c7f5](https://github.com/mumu-lhl/Ciyue/commit/8a3c7f5911f78c654314de0c56687c5d21c636d9)) - Mumulhl

### Documentation

- add word-form lookup and appearance guides - ([54722d0](https://github.com/mumu-lhl/Ciyue/commit/54722d0282cbb85b021343766568bf3a2aa3f342)) - YX
- allow direct .arb edits in pull requests - ([08a5711](https://github.com/mumu-lhl/Ciyue/commit/08a5711ed63b3f73787e6e96adcddd50ad3783aa)) - Mumulhl
- add a pronunciation guide and complete the Chinese locale - ([75a30b2](https://github.com/mumu-lhl/Ciyue/commit/75a30b247a8d68ab8ce2f35c1df7e4cea30706a1)) - YX

### Features

- **(about)** link to the documentation site - ([5604d4e](https://github.com/mumu-lhl/Ciyue/commit/5604d4ea63ddc31dacbb4b4148355ddcf145beb2)) - YX
- **(cloud-sync)** allow WebDAV over plain HTTP for local servers - ([e09850b](https://github.com/mumu-lhl/Ciyue/commit/e09850bdd8ba063a9e21c9803346deb753205ac5)) - Mumulhl
- **(db)** keep one history and wordbook row per visible word - ([6831fd7](https://github.com/mumu-lhl/Ciyue/commit/6831fd7a9a0360fe5eecefc9c261d1d493ff5815)) - YX
- **(lookup)** try the spellings a dictionary might actually store - ([78d1608](https://github.com/mumu-lhl/Ciyue/commit/78d16088931bec31f0b9b193368145ab32f2e11c)) - YX
- **(mdict)** accept zip audio packs alongside .mdd - ([a307002](https://github.com/mumu-lhl/Ciyue/commit/a307002d74bf4243d9fd214d7974f7eb7a5b3528)) - Mumulhl
- **(stardict)** read entry resources from res.zip archives - ([7cb584e](https://github.com/mumu-lhl/Ciyue/commit/7cb584e9eaf37b28c1581ebf62a3ea4d05fab74e)) - Mumulhl
- **(word-display)** explain a pronunciation that cannot be played - ([433ebd4](https://github.com/mumu-lhl/Ciyue/commit/433ebd4c1cb049c8d92e453c179b43b1e76cf67c)) - YX
- **(word-display)** suggest spellings and word splits when nothing matches - ([887f58d](https://github.com/mumu-lhl/Ciyue/commit/887f58df121569855dba1498976c988f7252f396)) - YX
- **(word-display)** read a phrasal verb out of a sentence - ([6b742d7](https://github.com/mumu-lhl/Ciyue/commit/6b742d7dc5b39c777ebb01e83e759e349280da94)) - YX

### Miscellaneous Chores

- bump dict_reader pin to 2bc1429f for .idx.gz/.syn.gz support - ([483e2ea](https://github.com/mumu-lhl/Ciyue/commit/483e2ea8dc9fdd027adb74611156dcab2e90d6c6)) - Mumulhl
- ignore the flutter widget preview scaffold - ([1ad0ecd](https://github.com/mumu-lhl/Ciyue/commit/1ad0ecddbaabeca555b1488086cd3067098f8665)) - YX

### Tests

- **(browser)** assert the looked-up word instead of the URL shape - ([b7201ef](https://github.com/mumu-lhl/Ciyue/commit/b7201efff61f8a7a2ca6a2be7692390731309c44)) - YX
- **(dictionary)** cover the cycle guard's harder cases - ([67163ce](https://github.com/mumu-lhl/Ciyue/commit/67163cef9a47eb571f592b608f2f8987ab31df92)) - YX
- derive bundled changelog version expectation from pubspec - ([1f3caed](https://github.com/mumu-lhl/Ciyue/commit/1f3caed8ab417ca6d21206780a02f37fb0fd50ae)) - Mumulhl
- cover zip resource reading for StarDict and MDict - ([9a9322b](https://github.com/mumu-lhl/Ciyue/commit/9a9322bab9cf0bde5cadf26ffec3cdef8191a8e7)) - Mumulhl

### Ci

- **(browser)** run the link rewriter regression on every change to it - ([a1d311c](https://github.com/mumu-lhl/Ciyue/commit/a1d311cd4858d804ff45c2b9466bebdd50b9acf1)) - YX

---
## [2.0.0](https://github.com/mumu-lhl/Ciyue/compare/v1.23.2..v2.0.0) - 2026-10-24

### Bug Fixes

- **(android)** hide gesture navigation bar - ([a3f5c76](https://github.com/mumu-lhl/Ciyue/commit/a3f5c76f3d002afc4c84dcc4e7d100b701f04ace)) - Mumulhl
- **(android)** extend content behind navigation bar - ([abe6f08](https://github.com/mumu-lhl/Ciyue/commit/abe6f086bb4ec9c9899140670e1b34715eae96a8)) - Mumulhl
- **(android)** restore flutter default-flavor so flavorless builds (F-Droid) work - ([2f1037f](https://github.com/mumu-lhl/Ciyue/commit/2f1037f75ffb5467420e62c8b1187d435984021d)) - Mumulhl
- **(appimage)** keep a single root desktop entry - ([42a81f4](https://github.com/mumu-lhl/Ciyue/commit/42a81f42460cf5be5572b1ab4f166e758c063945)) - Mumulhl
- **(build)** remove integration_test to fix Android release build failure - ([3ebf2dc](https://github.com/mumu-lhl/Ciyue/commit/3ebf2dcf649b7bed47946e83b350e356d3cb432f)) - Mumulhl
- **(changelog)** language fallback, 2.0 notes, real F-Droid changelog - ([dd68699](https://github.com/mumu-lhl/Ciyue/commit/dd686996c6b74df410d8e24bdca48dab5be92101)) - Mumulhl
- **(chat)** keep word context as system turn for prefix-cache stability - ([8fd6f19](https://github.com/mumu-lhl/Ciyue/commit/8fd6f1901261a44ba61885d411d7907a37ab41c9)) - Mumulhl
- **(ci)** install libinput for Linux bundle step - ([5cbb47a](https://github.com/mumu-lhl/Ciyue/commit/5cbb47ad4e700369986086152e7de4d67f9c0d9a)) - Mumulhl
- **(ci)** install enchant, libtasn1 and hyphen for Linux bundle step - ([c76c7f0](https://github.com/mumu-lhl/Ciyue/commit/c76c7f0bd3f845f0b286ec388c938af58ebf8e37)) - Mumulhl
- **(ci)** locate macOS app bundle dynamically instead of assuming Products/Release - ([db30092](https://github.com/mumu-lhl/Ciyue/commit/db300929c0cdf9c36a6aa1457eeb78b8be148035)) - Muse
- **(cloud_sync)** resolve conflict deadlocks, surface granular errors, and add one-tap sync - ([b597fea](https://github.com/mumu-lhl/Ciyue/commit/b597fea530f494a865a2dea044537767d9619190)) - Mumulhl
- **(desktop)** fix stats calendar material error, remove audio back button and optimize desktop ui - ([bcad8ca](https://github.com/mumu-lhl/Ciyue/commit/bcad8cadf009b687dbe5ba8919a1f7182c691fda)) - Mumulhl
- **(docs)** approve esbuild builds for pnpm 12 - ([1830e7e](https://github.com/mumu-lhl/Ciyue/commit/1830e7ea298d43ae2af3a6b2a8f31ab55b1729c2)) - Mumulhl
- **(learn)** harden chat/quiz against crashes and AI format drift (1/3) - ([384c991](https://github.com/mumu-lhl/Ciyue/commit/384c99159560403c5e4cd01bfeb2e0ab6ae22b65)) - Mumulhl
- **(learn)** harden chat/quiz against crashes and AI format drift (2/3) - ([4b1eda5](https://github.com/mumu-lhl/Ciyue/commit/4b1eda513eed3b078076a212d543159fa7a0fbd6)) - Mumulhl
- **(learn)** harden chat/quiz against crashes and AI format drift (3/3) - ([1230e92](https://github.com/mumu-lhl/Ciyue/commit/1230e92206b5056775c77f3ebe854f04e1cd602c)) - Mumulhl
- **(linux)** resolve WebView black screen, flickering, and WPE WebProcess crash - ([b81d507](https://github.com/mumu-lhl/Ciyue/commit/b81d507cd2a9c32584e82362be8ae78941e29cf5)) - Mumulhl
- **(linux)** resolve WPE display flicker, black screen, and WebProcess lifecycle crash - ([2076d68](https://github.com/mumu-lhl/Ciyue/commit/2076d68d144845308b5fe0377d2f7a57a26352bf)) - Mumulhl
- **(linux)** make is_disposing_ public for WPE FDO C callbacks - ([06b84d6](https://github.com/mumu-lhl/Ciyue/commit/06b84d6a4959a4a1600dcde09a6baf4acb1cf114)) - Mumulhl
- **(linux)** retain WebView across word lookups - ([fbac8b5](https://github.com/mumu-lhl/Ciyue/commit/fbac8b5f46df542f6d727e2b7eed07aaab17c442)) - Mumulhl
- **(linux)** harden webview callback lifetimes - ([76e25ca](https://github.com/mumu-lhl/Ciyue/commit/76e25ca10920aea821de4de67fee5b2d42857edf)) - Mumulhl
- **(linux)** handle WPE frames and pointer cancels - ([b585690](https://github.com/mumu-lhl/Ciyue/commit/b58569040f7d4c81634d4631fb92e9782c4200f3)) - Mumulhl
- **(linux)** WebView rendering corruption and scroll jitter - ([9c15b65](https://github.com/mumu-lhl/Ciyue/commit/9c15b65c1f70d0ecb64b456b2c7014c61e4a0377)) - Mumulhl
- **(linux)** debounce resize and add SHM fallback env var - ([3a68ea7](https://github.com/mumu-lhl/Ciyue/commit/3a68ea70e3f80ebef80cf35778f9ad95678063e8)) - Mumulhl
- **(linux)** debounce WPE resize (fixed ifdef placement) - ([b1deecc](https://github.com/mumu-lhl/Ciyue/commit/b1deecc3818b8873f119b668f4148a0d21f153b1)) - Mumulhl
- **(linux)** derive pixel stride from buffer size - ([744f193](https://github.com/mumu-lhl/Ciyue/commit/744f19339a261ccd92f8e4572ec0c1ce7e4f08e4)) - Mumulhl
- **(linux)** don't drop pointer UP/CANCEL events - ([9ad7b07](https://github.com/mumu-lhl/Ciyue/commit/9ad7b07635d95a1373adbcaab8d08cfefa3b457e)) - Mumulhl
- **(linux)** defer WPE resize during active drag - ([8b46d5a](https://github.com/mumu-lhl/Ciyue/commit/8b46d5a91814668331b051096d04dfbc71db4715)) - Mumulhl
- **(linux)** clear all button state on pointer release - ([aa65c0f](https://github.com/mumu-lhl/Ciyue/commit/aa65c0fa0fcb0f48f40a95b4903a8433e77e82af)) - Mumulhl
- **(linux)** cancel pending drag on WebView dispose - ([63dfe7d](https://github.com/mumu-lhl/Ciyue/commit/63dfe7daa9775e6b3c8a34e6d71682613aee8743)) - Mumulhl
- **(linux)** reset button state on page navigation - ([ebc95ab](https://github.com/mumu-lhl/Ciyue/commit/ebc95ab08dd1095fc06c2a7044694e540d076fa8)) - Mumulhl
- **(linux)** reset button state on page navigation - ([b7dd667](https://github.com/mumu-lhl/Ciyue/commit/b7dd667f08ccf4effd473fe38b1d32aa03ea1d6a)) - Mumulhl
- **(linux)** reset modifiers on page navigation - ([f6f0cca](https://github.com/mumu-lhl/Ciyue/commit/f6f0cca340a19d78ea104fe4fbe99d5ed5d4fcb3)) - Mumulhl
- **(linux)** revert defer-resize-during-drag (caused WPE/Flutter size mismatch) - ([8999c57](https://github.com/mumu-lhl/Ciyue/commit/8999c5721e0e0e62861e93d91cd8155a0bc5d325)) - Muse
- **(linux)** resolve text selection misalignment and sticky selection in WebView - ([70c29f9](https://github.com/mumu-lhl/Ciyue/commit/70c29f9b23490a73b04856413fbf8ca1498ca54a)) - Mumulhl
- **(linux)** fix WebView buffer synchronization and selection stickiness - ([5fcd21f](https://github.com/mumu-lhl/Ciyue/commit/5fcd21f48be2da80b3b31ddd07f27eabc8caeeed)) - Mumulhl
- **(linux)** add GPU sync before releasing EGL buffers (fix hardware rendering corruption) - ([4335db4](https://github.com/mumu-lhl/Ciyue/commit/4335db46504819c2ac66aee76cf03a8eeb028b97)) - Mumulhl
- **(linux)** add GPU sync before releasing EGL buffers - ([2b59299](https://github.com/mumu-lhl/Ciyue/commit/2b59299b396ca42356c77f727ac57991de7657c1)) - Mumulhl
- **(linux)** add GPU sync before releasing EGL buffers (fix hardware rendering corruption) - ([465a7fc](https://github.com/mumu-lhl/Ciyue/commit/465a7fcff30872e9994992a4d3e45be998292e9b)) - Mumulhl
- **(macos)** add 'common' Xcode scheme so default-flavor builds work - ([5ec9d6f](https://github.com/mumu-lhl/Ciyue/commit/5ec9d6f39c32220f09d925ab0283550e4d3ea649)) - Mumulhl
- **(macos)** add -common build configurations for the default flavor - ([1b85a25](https://github.com/mumu-lhl/Ciyue/commit/1b85a2518fe723c5ecfc6ac382946574f6acdb96)) - Mumulhl
- **(mobile)** isolate search controllers and clear mobile tabs on exit to home - ([2babd24](https://github.com/mumu-lhl/Ciyue/commit/2babd24849f310f657fe227d00959f6651319cb2)) - Mumulhl
- **(search)** prevent cleared text refill on rebuild and auto-select on open - ([5644599](https://github.com/mumu-lhl/Ciyue/commit/56445991ff97ed0cc5e4036e7128172f3a554406)) - Mumulhl
- **(settings)** wrap mobile settings page in SafeArea - ([99acf7b](https://github.com/mumu-lhl/Ciyue/commit/99acf7be37d8cee619c9146026d0da2c11aae764)) - Mumulhl
- **(settings)** learning settings layout/limits and flashcards page consistency - ([70d1864](https://github.com/mumu-lhl/Ciyue/commit/70d18646596840eaec5055cdc6b26933482af9b8)) - Mumulhl
- **(startup)** eliminate home screen dictionary flicker and improve initial load experience - ([6a133b4](https://github.com/mumu-lhl/Ciyue/commit/6a133b4305b059bacd4d91411885810f97805f3b)) - Mumulhl
- **(stats)** group wordbook/open-record counts by local day - ([6dee0a9](https://github.com/mumu-lhl/Ciyue/commit/6dee0a9cd54550104c854206f1dc7ab4c90e71e4)) - Mumulhl
- **(translate)** use translation placeholder instead of prompt label when output is empty - ([60f3e9c](https://github.com/mumu-lhl/Ciyue/commit/60f3e9c575b26fdadb4d0d3e4918f2160189ace5)) - Mumulhl
- **(translate)** fix review findings in multi-source translation - ([71371e2](https://github.com/mumu-lhl/Ciyue/commit/71371e29b35e5a759801eeb55adaccd03df67fff)) - Mumulhl
- **(translate)** second review round — run control, staleness, CJK joins - ([2a6c98a](https://github.com/mumu-lhl/Ciyue/commit/2a6c98aa138e9130d08234c95908fffa5f4a2aa0)) - Mumulhl
- **(webview)** retain desktop view across word changes - ([f553421](https://github.com/mumu-lhl/Ciyue/commit/f5534212216dd7938c968cf577a9d8497f248e60)) - Mumulhl
- **(word-display)** dictionary pages follow the app theme; external .css/.js override .mdd copies (#756) - ([21dbd04](https://github.com/mumu-lhl/Ciyue/commit/21dbd04a8c9c4eb1113dc36f470f3b7b13db4ae2)) - Mumulhl
- prevent IME popup when returning from settings sub-pages - ([7d9babc](https://github.com/mumu-lhl/Ciyue/commit/7d9babcfaec9398636aaab9696785c3b5187abac)) - Mumulhl
- support gdlookup entry links (fixes #738) - ([7199a14](https://github.com/mumu-lhl/Ciyue/commit/7199a1428c52fb9d5792cc27ab954ba3b2c279ac)) - Mumulhl
- allow cloud sync preferences - ([3afc6df](https://github.com/mumu-lhl/Ciyue/commit/3afc6df215c2fde230e2c94eaf97ef98dafdbcb3)) - Mumulhl
- refresh custom dictionary background color - ([861e7b6](https://github.com/mumu-lhl/Ciyue/commit/861e7b6d7a4683a733202add77e3bd00c8d7c22c)) - Mumulhl
- improve Windows dark-mode dictionary readability - ([b578b3d](https://github.com/mumu-lhl/Ciyue/commit/b578b3dc9cd32ae9780ec0c3a60732711d904d32)) - Mumulhl
- migrate tray manager to native API - ([b955735](https://github.com/mumu-lhl/Ciyue/commit/b9557358bef718dd9d9fdede21f25cee70c0a8b1)) - Mumulhl
- resolve dictionary management bugs and upgrade Linux WPE runtime to 2.54.1 - ([2636799](https://github.com/mumu-lhl/Ciyue/commit/26367991eb7d6cabf7214eec9605f88f226b2000)) - Mumulhl
- refresh dictionary group enabled-count after toggle - ([6db7edf](https://github.com/mumu-lhl/Ciyue/commit/6db7edf107834dd1960991b1638a36af26e90716)) - Muse
- batch of UI state and data bugs (Riverpod, WebView, sync, DB) - ([b083e02](https://github.com/mumu-lhl/Ciyue/commit/b083e02fba916d955fe17727bbf9b3e2e970959c)) - Muse
- medium/low bugs and dictionary page GroupDialog refresh - ([3b27441](https://github.com/mumu-lhl/Ciyue/commit/3b27441640a39442d97d0abdcb2a77335eb505d6)) - Muse
- dictionary page toggle error feedback and ghost row on delete - ([979bca0](https://github.com/mumu-lhl/Ciyue/commit/979bca019142c6a3186243edea0ed928d3bf5df9)) - Muse
- settings reactive, hunspell races, tag dangling - ([6617644](https://github.com/mumu-lhl/Ciyue/commit/661764403d4ce69ebf33be0c1623ff9d71bd0f28)) - Muse
- avoid deep word page stack when searching from word page - ([e9155e8](https://github.com/mumu-lhl/Ciyue/commit/e9155e8776be00bf8633d6889f44eb2c87286958)) - Muse
- sync tab history on search-bar and context-menu navigation - ([d4bd7de](https://github.com/mumu-lhl/Ciyue/commit/d4bd7de9f1967a71a611f697e8bcd07ba9b1239d)) - Muse
- remove unnecessary flutter/foundation import in settings.dart - ([6ca9ae6](https://github.com/mumu-lhl/Ciyue/commit/6ca9ae648d920beb33fbabc7687285eed545d1a4)) - Muse
- repair CI test regressions from settings refactor and desktop nav buttons - ([cd40e9a](https://github.com/mumu-lhl/Ciyue/commit/cd40e9a11e636a6d36fbe03b8cd2dcea9bf6a10b)) - Mumulhl
- refresh manage-dictionaries state when background dictionary load finishes - ([1bab85e](https://github.com/mumu-lhl/Ciyue/commit/1bab85efa2cb72c0e0081bab3a990543f2eb656d)) - Muse

### Documentation

- **(metadata)** keep F-Droid en-US changelog within the 500-char limit - ([70539c4](https://github.com/mumu-lhl/Ciyue/commit/70539c47cc38b377e1cc8620311135dea7bad304)) - Mumulhl
- add Obtainium badge, update F-Droid badge URL and expand features list - ([5c86638](https://github.com/mumu-lhl/Ciyue/commit/5c86638799ea23e00d9e68bafbc0fbab665745bf)) - Mumulhl
- overhaul GitHub Pages site and use pnpm 12 - ([2355be8](https://github.com/mumu-lhl/Ciyue/commit/2355be84377ce29b8fe11a096f89ac6569bd0e77)) - Mumulhl
- translation sources guide with disclaimer (EN/ZH) - ([34ff3bd](https://github.com/mumu-lhl/Ciyue/commit/34ff3bdecf522bcadf0137acc8613fe66282ee36)) - Mumulhl
- remove meta references to the disclaimer from FAQ entries - ([ad19bfd](https://github.com/mumu-lhl/Ciyue/commit/ad19bfdb0575514a2faf2255a60ffa5ec42f9479)) - Mumulhl
- reframe translation-sources page as Translation feature page - ([45eeb62](https://github.com/mumu-lhl/Ciyue/commit/45eeb626e080181aa782503acfb324d3da9091a8)) - Mumulhl
- remove old translation-sources page (renamed to translation) - ([e6c0fab](https://github.com/mumu-lhl/Ciyue/commit/e6c0fab1076803583ec337ed2ad40664edf7381c)) - Mumulhl
- remove old zh translation-sources page (renamed to translation) - ([e67f7ee](https://github.com/mumu-lhl/Ciyue/commit/e67f7ee47f906f79bc7ec4479e55f5ccbe964d40)) - Mumulhl
- refresh feature lists, drop emoji prefixes - ([5c25d83](https://github.com/mumu-lhl/Ciyue/commit/5c25d832fe8104d7ce01f8ff9a48a2c7fa64cd8b)) - Mumulhl
- mention StarDict dictionary support - ([d3ae432](https://github.com/mumu-lhl/Ciyue/commit/d3ae432e6a7253cfb6753f0707acdd7cb56b2185)) - Muse
- add Ciyue favicon to the docs site - ([f149180](https://github.com/mumu-lhl/Ciyue/commit/f149180672757dbbc771d2dd855c9371cdf52afd)) - Muse
- add post-beta.1 user-facing changes to the in-app changelog - ([a6246f4](https://github.com/mumu-lhl/Ciyue/commit/a6246f4d745854d3198f93b8e9f232c0f42578c2)) - Mumulhl
- refresh phone screenshots with new mobile captures - ([d9cd8c0](https://github.com/mumu-lhl/Ciyue/commit/d9cd8c09749698b036d8566a60ce7c6ed2771706)) - Muse

### Features

- **(ai)** support fetching models via API and update model catalogs - ([77ff934](https://github.com/mumu-lhl/Ciyue/commit/77ff9349282e6268772cd0d925d042e0f271abf9)) - Mumulhl
- **(ai)** stream AI responses token-by-token - ([c42cfa6](https://github.com/mumu-lhl/Ciyue/commit/c42cfa6ffd1ae9e950d89e956619a5f3b2398d6f)) - Mumulhl
- **(ai)** improve prompts, add chat history and stream cancellation - ([7d2baf7](https://github.com/mumu-lhl/Ciyue/commit/7d2baf701c7455d4c740a3f7c7a267718e800a7d)) - Mumulhl
- **(ai)** add Agnes AI provider - ([aabfda9](https://github.com/mumu-lhl/Ciyue/commit/aabfda995860008d631032d2fb01f3ec368b00e6)) - Mumulhl
- **(ai)** structured word explanations rendered natively (default on) - ([8f58419](https://github.com/mumu-lhl/Ciyue/commit/8f58419a9dc716063aec2705a36f3ff63fa4723e)) - Mumulhl
- **(ai)** structured word explanations rendered natively (default on) - ([14eb1d1](https://github.com/mumu-lhl/Ciyue/commit/14eb1d178b3081c29e785945976b48d269a2765c)) - Mumulhl
- **(ai)** structured word explanations rendered natively (default on) - ([25cbb96](https://github.com/mumu-lhl/Ciyue/commit/25cbb96a665a572709546771eb792bf37122ab99)) - Mumulhl
- **(ai-settings)** dedicated prompt management page - ([51d6652](https://github.com/mumu-lhl/Ciyue/commit/51d66520d655639699eab9232e193e5a134103e6)) - Mumulhl
- **(ai-settings)** dedicated prompt management page - ([9c34e1c](https://github.com/mumu-lhl/Ciyue/commit/9c34e1c7f228dc245fe2038f0876ec1932b4b26f)) - Mumulhl
- **(android)** add home screen search widget - ([2753f61](https://github.com/mumu-lhl/Ciyue/commit/2753f61a216b337a8d49b0e0507145c242c134d6)) - Mumulhl
- **(audio)** add visual feedback while playing audio pronunciation (#198) - ([d2e79f4](https://github.com/mumu-lhl/Ciyue/commit/d2e79f4965071584867222b91865e8eb5bfd2dbc)) - Mumulhl
- **(audio)** pronunciation modes, real TTS controls, labeled pack management - ([308f969](https://github.com/mumu-lhl/Ciyue/commit/308f9690a29d00659d308653e33ee1530a3c2912)) - Mumulhl
- **(audio)** pronunciation modes, real TTS controls, labeled pack management - ([a11064c](https://github.com/mumu-lhl/Ciyue/commit/a11064c70ff2b96f4cbf870b718f41e63828b98b)) - Mumulhl
- **(audio)** settings page rebuild and tests - ([258ece9](https://github.com/mumu-lhl/Ciyue/commit/258ece91350d3cb34327fad7da2e1afff3aeba38)) - Mumulhl
- **(changelog)** structured dialog — latest version popup, grouped history - ([548a531](https://github.com/mumu-lhl/Ciyue/commit/548a5311b53aafae22dda5221f743ba2c8212658)) - Mumulhl
- **(chat)** rebuild chat UI and wire up entry points - ([0ace1b3](https://github.com/mumu-lhl/Ciyue/commit/0ace1b3589954eefb948bb62feb56c3a654bd187)) - Mumulhl
- **(chat)** multiple sessions; loud errors when AI is unconfigured - ([65533f3](https://github.com/mumu-lhl/Ciyue/commit/65533f3924d3255408b12e21ae6b4b2a02106ee6)) - Mumulhl
- **(chat)** multiple sessions; loud errors when AI is unconfigured - ([3cb371e](https://github.com/mumu-lhl/Ciyue/commit/3cb371e0deb6e246fd777969a546043096e2fbce)) - Mumulhl
- **(chat)** image input (vision) and image generation - ([7a1c3d4](https://github.com/mumu-lhl/Ciyue/commit/7a1c3d433e5db971c32d6af32e979287424cf239)) - Mumulhl
- **(chat)** image input (vision) and image generation - ([dd0307e](https://github.com/mumu-lhl/Ciyue/commit/dd0307e7373299cf8d3cacdd17c2d7bff11e57b5)) - Mumulhl
- **(chat)** image input (vision) and image generation - ([865b397](https://github.com/mumu-lhl/Ciyue/commit/865b397c14496e77f3aede4293c10bb7ae9b0451)) - Mumulhl
- **(desktop)** add master-detail split view and integrate toolbar actions - ([81b216a](https://github.com/mumu-lhl/Ciyue/commit/81b216a8af6f6997201bd91c89a63aefe2398b1f)) - Mumulhl
- **(desktop)** add keyboard shortcuts for search, list navigation, and pronunciation - ([0235102](https://github.com/mumu-lhl/Ciyue/commit/0235102503b3fa9dc4a308509d674b2f255eaa78)) - Mumulhl
- **(desktop)** optimize translation, wordbook split view, and settings layout - ([616bf22](https://github.com/mumu-lhl/Ciyue/commit/616bf22f0b91830efb0499ee5856278780c8510a)) - Mumulhl
- **(desktop)** implement nav-detail split view for settings screen - ([e4a2a44](https://github.com/mumu-lhl/Ciyue/commit/e4a2a440ff777807152eaade4589d92e1662aae7)) - Mumulhl
- **(desktop)** add GoldenDict-style tabbed word browsing and middle-click open - ([246a9f8](https://github.com/mumu-lhl/Ciyue/commit/246a9f8020c86c879c0523722a4caa5ea10c1435)) - Mumulhl
- **(desktop)** support drag-and-drop reordering for word tabs - ([1cd4353](https://github.com/mumu-lhl/Ciyue/commit/1cd43537a9c8198d9cd073e8a906db025f2713ef)) - Mumulhl
- **(dict)** default to source dictionary on entry jump and lookup (#727) - ([cb56876](https://github.com/mumu-lhl/Ciyue/commit/cb56876c50c12bb18e74ef93ec7f0a09c238c7f0)) - Mumulhl
- **(dict)** switch the index cache to binary .cidx, StarDict single-entry lookup (Ciyue #755) - ([87bb12f](https://github.com/mumu-lhl/Ciyue/commit/87bb12f84188825bbfbd839e1ab348543757e780)) - Mumulhl
- **(i18n)** localize flashcards pages - ([1ff7913](https://github.com/mumu-lhl/Ciyue/commit/1ff79132ea17bdb98bad6880e7d8379d25a0b965)) - Mumulhl
- **(i18n)** add flashcard translations for all 15 locales - ([24b847e](https://github.com/mumu-lhl/Ciyue/commit/24b847e47fcd35b58c33216ccb55d6ba407ec27c)) - Mumulhl
- **(l10n)** add missing Chinese translations for zh, zh_HK, and zh_TW - ([20eda47](https://github.com/mumu-lhl/Ciyue/commit/20eda47d76a554f8b036599cf0e072af1dab35c2)) - Mumulhl
- **(learn)** turn chat into a language learning tool - ([3859ef6](https://github.com/mumu-lhl/Ciyue/commit/3859ef60a6dd0ea70fe7c53aee8275c98096d35e)) - Mumulhl
- **(learn)** make language learning features customizable - ([4138f42](https://github.com/mumu-lhl/Ciyue/commit/4138f429f9af1dc88ce02a761ed014de11723a9e)) - Mumulhl
- **(learn)** mistake review, more question types, TTS, chat persistence - ([07e174c](https://github.com/mumu-lhl/Ciyue/commit/07e174cb5aacfd88430dab6202d4784f52e7e591)) - Muse
- **(learn)** mistake review reuses stored questions, works offline - ([3f82516](https://github.com/mumu-lhl/Ciyue/commit/3f8251620080d31b0e82ba714a77e21a82166301)) - Muse
- **(mobile)** add Chrome-style bottom bar and tab browsing for small screens - ([abd532d](https://github.com/mumu-lhl/Ciyue/commit/abd532d34326abfd5687fa8748df2d3cd2ceeca0)) - Mumulhl
- **(stardict)** pin dict_reader with StarDictReader, add LoadedDictionary surface and field-to-HTML conversion - ([ea7ffad](https://github.com/mumu-lhl/Ciyue/commit/ea7ffad20ecb33c8b34237f99b88b6ad9ffa5b2c)) - Mumulhl
- **(stardict)** Stardict dictionary class and format dispatch in the manager and add pipelines - ([63d5384](https://github.com/mumu-lhl/Ciyue/commit/63d53844f2fea83ece324fcd79bd5ee479a33836)) - Mumulhl
- **(stardict)** format-aware word display and dictionary management UI, plus tests - ([86f298e](https://github.com/mumu-lhl/Ciyue/commit/86f298e2eff89a58e93d3a1cca242b5519660229)) - Mumulhl
- **(stardict)** native entry rendering with WebView fallback for HTML entries - ([462aff3](https://github.com/mumu-lhl/Ciyue/commit/462aff3fa12c29b854ac2ff23e24c02441278fb3)) - Mumulhl
- **(wordbook)** swipe through words in wordbook - ([6a588f1](https://github.com/mumu-lhl/Ciyue/commit/6a588f141397dbd139af2787a077832ac31800b8)) - Mumulhl
- improve search and dictionary group switching UX - ([35e936e](https://github.com/mumu-lhl/Ciyue/commit/35e936ece0a214c6a31529a654caa40acdcdcbf3)) - Mumulhl
- sync selected dictionaries over WebDAV - ([34cbfb9](https://github.com/mumu-lhl/Ciyue/commit/34cbfb9ea0ca074d82d6d6b2c1d17c5072c7fbd1)) - Mumulhl
- sync selected dictionaries over WebDAV - ([164efb9](https://github.com/mumu-lhl/Ciyue/commit/164efb93b241845250197158dd425247f1f24807)) - Mumulhl
- add Google Drive and OneDrive cloud sync - ([11ec964](https://github.com/mumu-lhl/Ciyue/commit/11ec964330548824303f086481843476742ebd12)) - Mumulhl
- support SFTP and S3 cloud sync - ([dc305fb](https://github.com/mumu-lhl/Ciyue/commit/dc305fb33d43a6cc297e137246b0b6b4de6fa101)) - Mumulhl
- customize dictionary background and CSS (fixes #737) - ([3c2cd60](https://github.com/mumu-lhl/Ciyue/commit/3c2cd6097ccd4cf9732899816e87dfbad2431718)) - Mumulhl
- add optional Dark Reader support - ([2cb7ab2](https://github.com/mumu-lhl/Ciyue/commit/2cb7ab2df3d75f197a8d3cfb81eed18399e723f4)) - Mumulhl
- enable Dark Reader on Linux - ([60c75b7](https://github.com/mumu-lhl/Ciyue/commit/60c75b75de5029bdf7640ac169c54460d3cdb84e)) - Mumulhl
- add back/forward buttons to desktop word page AppBar - ([10407bb](https://github.com/mumu-lhl/Ciyue/commit/10407bb70e1e9c1108c01389875d430c4ccb1862)) - Muse
- update channel selector (Stable / Beta-Alpha / Nightly) - ([35e4e42](https://github.com/mumu-lhl/Ciyue/commit/35e4e42f1f0bd90907e09e878bd25136626de458)) - Muse
- multi-source translation with 13 sources (1/2: sources, UI, view models) - ([d7eba7b](https://github.com/mumu-lhl/Ciyue/commit/d7eba7be0ece98d74e94cffd4dcbf26a3a43af1a)) - Mumulhl
- multi-source translation with 13 sources (2/2: settings, l10n, prefs, tests) - ([bbf74e0](https://github.com/mumu-lhl/Ciyue/commit/bbf74e0024ce307f432a84d52dda3e877360eaa3)) - Mumulhl
- AI providers as individual translation sources - ([ce246da](https://github.com/mumu-lhl/Ciyue/commit/ce246dae3c70b62fd4819ba83af74f8ce351c7d0)) - Mumulhl
- free translation sources first; drop mobile group switcher - ([ea08474](https://github.com/mumu-lhl/Ciyue/commit/ea0847421b384f2144cc61f5903bae6d48996cd9)) - Mumulhl

### Miscellaneous Chores

- **(ci)** clean up redundant steps and unused inputs in workflows - ([a7850e4](https://github.com/mumu-lhl/Ciyue/commit/a7850e49f5d61544726b359dbcc773ca83c83b0c)) - Mumulhl
- **(ci)** install pnpm via npm instead of corepack - ([5ff5e5d](https://github.com/mumu-lhl/Ciyue/commit/5ff5e5d9f3055d18f4d568cb61fc260725f840e3)) - Muse
- **(deps)** update - ([58eb70e](https://github.com/mumu-lhl/Ciyue/commit/58eb70e1abf4c1c79ecda79309b9de01cb0784e0)) - Mumulhl
- **(deps)** pubspec.lock for the dict_reader a6416b5 pin (#755) - ([5fc1814](https://github.com/mumu-lhl/Ciyue/commit/5fc18147577352c67260c22a73e74984079232e2)) - Mumulhl
- **(dict)** lockfile for the dict_reader .cidx pin (Ciyue #755) - ([9792fb6](https://github.com/mumu-lhl/Ciyue/commit/9792fb61ce789b75fbe89cf3e33878c8b07a9bf0)) - Mumulhl
- **(docs)** drop packageManager field - ([79df022](https://github.com/mumu-lhl/Ciyue/commit/79df022431cfb7a48f7a1cddb05a25efecb33019)) - Mumulhl
- update flutter version to 3.47.5 - ([c0e4aa4](https://github.com/mumu-lhl/Ciyue/commit/c0e4aa44aed013fcab3d803ec4e55bfe852c6b8c)) - Mumulhl
- update flutter version to 3.47.7 - ([9025f32](https://github.com/mumu-lhl/Ciyue/commit/9025f329f3a4f5865c0a6f4e6ceef201c48f3c98)) - Mumulhl
- update flutter version to 3.47.8 - ([5d1fef6](https://github.com/mumu-lhl/Ciyue/commit/5d1fef6304dc2e70aa605b874b7268dbeec980ba)) - Mumulhl

### Performance

- **(dictionaries)** index cache lives in the support directory now (#755) - ([8f3c15b](https://github.com/mumu-lhl/Ciyue/commit/8f3c15ba015e7ff56b064e0e392eeb2f99d1d78a)) - Mumulhl
- **(floating-window)** keep the engine warm for the process lifetime (#755) - ([f7f8b00](https://github.com/mumu-lhl/Ciyue/commit/f7f8b005135e9cc644058454338b86d5b9886a14)) - Mumulhl
- **(history)** add schema v20 migration step for history word index - ([7d6f642](https://github.com/mumu-lhl/Ciyue/commit/7d6f642591649b9ca2616592aae2c674aa008fa1)) - Mumulhl
- **(history)** upsert with word index and in-memory list update - ([5ac99ed](https://github.com/mumu-lhl/Ciyue/commit/5ac99ed269c0d6a021317e872099dd8de2ffb699)) - Mumulhl
- **(history)** regenerate app.g.dart with idx_history_word (schema v20) - ([7bb2e42](https://github.com/mumu-lhl/Ciyue/commit/7bb2e420b1b6177d70809ce833ad6f49c3a7139a)) - Mumulhl
- **(search)** reduce suggestion debounce from 250ms to 100ms - ([ad554ba](https://github.com/mumu-lhl/Ciyue/commit/ad554baa52d020536714186eb67eeb6b7fdf4a63)) - Mumulhl
- **(search)** reduce suggestion debounce from 250ms to 100ms - ([481160b](https://github.com/mumu-lhl/Ciyue/commit/481160b7a49c9fe673401beda8c8ecca3aefd463)) - Mumulhl
- debounce search suggestions and parallelize dictionary lookup - ([4c63e59](https://github.com/mumu-lhl/Ciyue/commit/4c63e59515ae48179d5db08ad7b041f3a524383b)) - Mumulhl
- fix WebView height update storms and narrow provider subscriptions - ([b93601d](https://github.com/mumu-lhl/Ciyue/commit/b93601d96ea0f63f5cd73a13948f37b5f344a90a)) - Mumulhl
- second batch of optimizations (lookup, startup, history import, schema v21 indexes) - ([05860db](https://github.com/mumu-lhl/Ciyue/commit/05860dbf96a56b4281fe934252dbc05d18c748f3)) - Mumulhl
- third batch of performance optimizations (18 items, schema v21→v22) - ([5bae2f2](https://github.com/mumu-lhl/Ciyue/commit/5bae2f27413d71a6e279a04a71af5c7317b3379e)) - Muse

### Refactoring

- **(ai)** migrate LLM providers to Genkit Dart 1.0 - ([967da59](https://github.com/mumu-lhl/Ciyue/commit/967da59fa4101545ad53a2abf62cbdfe147729b1)) - Mumulhl
- **(dictionaries)** drop the interim support-dir cache fallback (#755) - ([1a8a65d](https://github.com/mumu-lhl/Ciyue/commit/1a8a65d85b9be9362999708dd8797acad1275bce)) - Mumulhl
- **(linux)** remove dead SetTextureOffset code - ([75548ee](https://github.com/mumu-lhl/Ciyue/commit/75548eeb7c6c1287d174c72e871f1efdfc1d2a8e)) - Mumulhl
- **(state)** completely unify state management to riverpod and remove provider - ([f8173b7](https://github.com/mumu-lhl/Ciyue/commit/f8173b7a1046960c20c9b1a9d4054e6eb8d86f4e)) - Mumulhl
- remove duplicate home group switcher - ([9e9473f](https://github.com/mumu-lhl/Ciyue/commit/9e9473f41c60fd45bf191f41ac942b3d5ed3f247)) - Mumulhl
- migrate Home and Search to Riverpod (Phase 1) - ([874b398](https://github.com/mumu-lhl/Ciyue/commit/874b39822af7f10c4b73eae3b874572c63c5e170)) - Mumulhl
- migrate Wordbook, Dictionaries, and Audio to Riverpod (Phase 2) - ([57948d8](https://github.com/mumu-lhl/Ciyue/commit/57948d84ff0db76c5b01e955082b7ebc821cd518)) - Mumulhl

### Revert

- **(dictionaries)** index cache back in the cache directory (#755) - ([6a3ecbb](https://github.com/mumu-lhl/Ciyue/commit/6a3ecbbe26efb20e89ac742ef5bb7f7c7378efb9)) - Mumulhl

### Style

- **(dict)** modernize manage dictionaries page UI and action sheet - ([6c933d2](https://github.com/mumu-lhl/Ciyue/commit/6c933d289501065282542152202fe96ec982deab)) - Mumulhl
- **(settings)** beautify settings subpages with shared M3 card components (1/2) - ([683c74b](https://github.com/mumu-lhl/Ciyue/commit/683c74b4bf6a484898a631f18ef573852f9ca9ee)) - Mumulhl
- **(settings)** beautify settings subpages with shared M3 card components (2/2) - ([a6068a7](https://github.com/mumu-lhl/Ciyue/commit/a6068a787aeb81e89cd50c29d9cfbafbb1423ca0)) - Mumulhl
- **(ui)** modernize Material 3 themes, layouts, and components - ([6bc427c](https://github.com/mumu-lhl/Ciyue/commit/6bc427c6a553236405dcfa251d743e906d90c559)) - Mumulhl

### Tests

- **(stardict)** native view, structured-fields cache, binary-only and fragment cases - ([0eb2d0c](https://github.com/mumu-lhl/Ciyue/commit/0eb2d0cdd7779cd5b024da581a46fec714d0a429)) - Mumulhl
- **(word-display)** update user-script expectations for the #756 theme marker - ([7976c6b](https://github.com/mumu-lhl/Ciyue/commit/7976c6b4cb34dc994bb815889aa9b8fdfe3edcba)) - Mumulhl
- prune redundant and tautological test suites - ([51c56b0](https://github.com/mumu-lhl/Ciyue/commit/51c56b0e6016e77abe4a97119961e583475eb005)) - Mumulhl
- add schema v20 fixture for history word index migration - ([0f34ca0](https://github.com/mumu-lhl/Ciyue/commit/0f34ca0fe3f54f6bf22b335f8babc51e28ab5e53)) - Mumulhl
- refresh mocks after history model change - ([0412eab](https://github.com/mumu-lhl/Ciyue/commit/0412eabff1f869049b32a9255be591eaddda845f)) - Mumulhl
- register schema v20 in migration test helper - ([1c75a6b](https://github.com/mumu-lhl/Ciyue/commit/1c75a6be6282ab72be2281ea7901904190956465)) - Mumulhl

### I18n

- complete all missing translations for 15 locales - ([f920687](https://github.com/mumu-lhl/Ciyue/commit/f92068786c043f357132b6ee704aef7f1ad262a5)) - Mumulhl
- complete all missing translations for 15 locales - ([eaca768](https://github.com/mumu-lhl/Ciyue/commit/eaca7681b15c55212e780bbd1780fb9555f792c0)) - Mumulhl
- complete all missing translations for 15 locales - ([ab9e2a7](https://github.com/mumu-lhl/Ciyue/commit/ab9e2a78ccffdcd668df5562bfe3e5b4ed599467)) - Mumulhl
- complete all missing translations for 15 locales (remaining files) - ([481447d](https://github.com/mumu-lhl/Ciyue/commit/481447de7f6ef6e4da00286524bd38929935d629)) - Muse

### Tools

- rewrite find_missing_translations for humans and agents - ([970d928](https://github.com/mumu-lhl/Ciyue/commit/970d928d6748d7f3795dccabc6c889dbd531587c)) - Muse

---
## [1.23.2](https://github.com/mumu-lhl/Ciyue/compare/v1.23.1..v1.23.2) - 2026-09-19

### Bug Fixes

- **(android)** stabilize floating window - ([48dd2f4](https://github.com/mumu-lhl/Ciyue/commit/48dd2f43f2ffc1de0318808b367bc1868b1b2319)) - Mumulhl
- **(android)** harden floating lookup - ([08d7954](https://github.com/mumu-lhl/Ciyue/commit/08d7954e33399772a5a77a3e1a92b7119f9263d5)) - Mumulhl
- **(android)** stabilize repeated floating lookups - ([ecbde06](https://github.com/mumu-lhl/Ciyue/commit/ecbde0645b06389686c6bc0f088f35f94423e829)) - Mumulhl
- **(android)** pop floating lookup routes - ([dc244ab](https://github.com/mumu-lhl/Ciyue/commit/dc244ab0b4d9787f30e0fddde3ddbd7ce0631bae)) - Mumulhl
- **(android)** close floating window at root - ([de2a5b3](https://github.com/mumu-lhl/Ciyue/commit/de2a5b30a1bb328ee22e5801f1338d625aa50468)) - Mumulhl
- **(android)** support floating edge back - ([619d87c](https://github.com/mumu-lhl/Ciyue/commit/619d87c06cbb86feb356858c1d5fc7c81d8b9586)) - Mumulhl
- **(android)** align floating WebView theme - ([2452e45](https://github.com/mumu-lhl/Ciyue/commit/2452e454fa9bb993a4f155610798fd503f9aa0d7)) - Mumulhl
- **(android)** fix floating window letterboxing and ANR in multi-window environments - ([7e88cea](https://github.com/mumu-lhl/Ciyue/commit/7e88cead708b213bb7fd80726f5eab3a9dae5176)) - Mumulhl
- **(ci)** repair Linux and macOS builds - ([75c5fcf](https://github.com/mumu-lhl/Ciyue/commit/75c5fcf43b527ee230e7a90a9d2d88a4f6522c7b)) - Mumulhl
- **(hunspell)** link Android C++ runtime - ([164ec4c](https://github.com/mumu-lhl/Ciyue/commit/164ec4cbc8f26f264a6d269a484e196b38d98068)) - Mumulhl
- **(hunspell)** guard code asset hook - ([c5c8151](https://github.com/mumu-lhl/Ciyue/commit/c5c81514deae07197a6347be4b0c7c4f78f34181)) - Mumulhl
- **(hunspell)** support multiple st: stems and preserve homonyms (#729) - ([e4c117d](https://github.com/mumu-lhl/Ciyue/commit/e4c117d2dfbb3fea9bb1060d74215725e8fdfce9)) - Mumulhl
- **(i18n)** localize Hunspell settings - ([941637b](https://github.com/mumu-lhl/Ciyue/commit/941637bc48e373ca9fa996b04bb6e18a8c6dac15)) - Mumulhl
- **(linux)** resolve WPE runtime paths absolutely - ([784ac48](https://github.com/mumu-lhl/Ciyue/commit/784ac488bbce157cb74b1183b28cd00f53a900a8)) - Mumulhl
- **(linux)** resolve bubblewrap sandbox paths and fallback on Debian (#733) - ([8ef58ed](https://github.com/mumu-lhl/Ciyue/commit/8ef58edfbbaf2fee2fb6b7543f39ede80fd25fa5)) - Mumulhl
- **(linux)** exclude host graphics stack to resolve Debian driver paths (#734) - ([064ce69](https://github.com/mumu-lhl/Ciyue/commit/064ce699185b4a507bd098c025992ad34c5f9540)) - Mumulhl
- **(lookup)** handle redirects and spell suggestions - ([c16c068](https://github.com/mumu-lhl/Ciyue/commit/c16c068199d703d23c8afa2d19987ff96ca3961b)) - Mumulhl
- **(mdict)** resolve @@@LINK records - ([97cf247](https://github.com/mumu-lhl/Ciyue/commit/97cf247a3d5db250472622e9691e21cf91189933)) - Mumulhl
- **(webview)** encode Unicode entry links - ([a28263f](https://github.com/mumu-lhl/Ciyue/commit/a28263f6cd9b8e557b392f593fff9f95231fe667)) - Mumulhl
- **(word-display)** improve lookup navigation - ([70970da](https://github.com/mumu-lhl/Ciyue/commit/70970da8a48ea9a0d3b53e1f02cfe4acfb8e041e)) - Mumulhl
- **(word-display)** bound desktop webviews - ([0d4b404](https://github.com/mumu-lhl/Ciyue/commit/0d4b40424ee8090298a4628d7179d9fe57457cab)) - Mumulhl

### Features

- **(desktop)** scan dictionary folders - ([c89b35b](https://github.com/mumu-lhl/Ciyue/commit/c89b35b26abe0bd45644bf39fec61c571efab392)) - Mumulhl
- **(hunspell)** add two-pass lookup option per dictionary (#729) - ([e9094ff](https://github.com/mumu-lhl/Ciyue/commit/e9094fffec42f15d01183cf117344d1318b9019b)) - Mumulhl
- **(hunspell)** support splitting phrases into words and combining stems (#732) - ([3ea6387](https://github.com/mumu-lhl/Ciyue/commit/3ea638767045a19da501d2dcd91f5d831a883dce)) - Mumulhl
- **(macos)** add macOS platform support - ([660f930](https://github.com/mumu-lhl/Ciyue/commit/660f93070e5fec3df4704ff7deeb213e2697d3c4)) - Mumulhl
- **(search)** label spelling suggestions - ([3bd6348](https://github.com/mumu-lhl/Ciyue/commit/3bd6348bbb7ae5c94ee921c9820f08e3f4a82f30)) - Mumulhl
- **(settings)** move hunspell entry to root settings page below flashcards - ([966b252](https://github.com/mumu-lhl/Ciyue/commit/966b2521a65480fe219e9333ab56955d86938488)) - Mumulhl
- **(translation)** translated using Weblate (Russian) - ([afee29b](https://github.com/mumu-lhl/Ciyue/commit/afee29b36f05ff141873372f4d0d3d988c9ce412)) - Xapitonov
- **(translation)** translated using Weblate (Russian) - ([404a4fa](https://github.com/mumu-lhl/Ciyue/commit/404a4fa91d16cd8aad300504158f7d773f667981)) - Xapitonov

### Miscellaneous Chores

- **(deps)** update - ([8b6e971](https://github.com/mumu-lhl/Ciyue/commit/8b6e971d9c9b67f079ec84bd3d8a69cababce924)) - Mumulhl
- **(deps)** update - ([f3ddf88](https://github.com/mumu-lhl/Ciyue/commit/f3ddf8805ab33d7b73bd75635bcb34f9031df5b0)) - Mumulhl
- update flutter version to 3.47.2 - ([50be0cd](https://github.com/mumu-lhl/Ciyue/commit/50be0cd64f734a2ba35c2f7e0a2a033f4ec93ca1)) - Mumulhl
- add rtk rules for antigravity - ([04852ff](https://github.com/mumu-lhl/Ciyue/commit/04852ff4f3b5b5147ae0fe55b8f21b32a4490186)) - Mumulhl

### Ci

- **(build)** optimize builds and actions - ([2871425](https://github.com/mumu-lhl/Ciyue/commit/2871425b3d9f0e2c27a76a24b77f847abff44712)) - Mumulhl
- **(linux)** consume prebuilt WPEWebKit runtime - ([2ec6881](https://github.com/mumu-lhl/Ciyue/commit/2ec688154fec7c88db4e495fd50dc15d57969b32)) - Mumulhl
- **(release)** generate linked release notes - ([2f0100c](https://github.com/mumu-lhl/Ciyue/commit/2f0100c7850578395fe12df7d057ba73671422e6)) - Mumulhl
- **(release)** filter git-cliff release tags - ([ec840f6](https://github.com/mumu-lhl/Ciyue/commit/ec840f6341feaa2fd09f2e4f8d72b675e0be9a10)) - Mumulhl

---
## [1.23.1](https://github.com/mumu-lhl/Ciyue/compare/v1.23.0..v1.23.1) - 2026-08-31

### Bug Fixes

- **(android)** remove dartjni build ID - ([c07f8c8](https://github.com/mumu-lhl/Ciyue/commit/c07f8c8cc1cd4eac41dd8af5b248567d9117fe9a)) - Mumulhl
- **(hunspell)** bypass ccache wrappers - ([1430e67](https://github.com/mumu-lhl/Ciyue/commit/1430e6765bd10e610bf3773d2e41d725fee601ef)) - Mumulhl
- **(linux)** route custom schemes per view - ([bdff522](https://github.com/mumu-lhl/Ciyue/commit/bdff5229bbdda45d47c4e72433cf83377b140047)) - Mumulhl
- **(settings)** show history page title - ([d797cd9](https://github.com/mumu-lhl/Ciyue/commit/d797cd98a3626e4514d68c4d2976f850d07a90b5)) - Mumulhl
- **(translation)** complete Chinese locales - ([ee55edd](https://github.com/mumu-lhl/Ciyue/commit/ee55edd1b277afb7fad7827fd970ad3ecd95c192)) - Mumulhl

### Features

- **(hunspell)** add optional morphology lookup - ([cbea448](https://github.com/mumu-lhl/Ciyue/commit/cbea448bb4a454663ba8d7d4b3d3d21c71e32bde)) - Mumulhl
- **(translation)** translations update from Hosted Weblate (#713) - ([cf0c831](https://github.com/mumu-lhl/Ciyue/commit/cf0c8312a6f6fffd3cd9e6494f02f14713510461)) - Weblate (bot)
- **(translation)** translated using Weblate (Tamil) (#712) - ([6db5ff9](https://github.com/mumu-lhl/Ciyue/commit/6db5ff914a9a42e65e3fa3c5bf93feadecb2283e)) - Weblate (bot)
- **(updater)** add signed desktop updates - ([09d5f33](https://github.com/mumu-lhl/Ciyue/commit/09d5f339bdde255c1c088dd132d01edce9e42307)) - Mumulhl

### Performance

- improve dict reading performance - ([1e95397](https://github.com/mumu-lhl/Ciyue/commit/1e9539788b8426e28f58b0f8fc183cd50fffffb8)) - Mumulhl

### Ci

- **(flatpak)** add release artifacts - ([a5798fe](https://github.com/mumu-lhl/Ciyue/commit/a5798fe7ef834fb4a0bac44cd15844d192d43066)) - Mumulhl
- **(linux)** pin glibc 2.39 - ([095b562](https://github.com/mumu-lhl/Ciyue/commit/095b56206225cb4c3ef85c3a5997402c31aeacea)) - Mumulhl
- fix Linux checkout with submodules - ([afc7d49](https://github.com/mumu-lhl/Ciyue/commit/afc7d4925750a2bebf334a44478f55027da5ac79)) - Mumulhl

### Merge

- add Flatpak release support - ([a733b2d](https://github.com/mumu-lhl/Ciyue/commit/a733b2d678de9c896787be2e91814bddfa0abaad)) - Mumulhl
- add signed desktop updates - ([b61ef1f](https://github.com/mumu-lhl/Ciyue/commit/b61ef1fc692fadb6916ecdc2d4d4198a07e4f66f)) - Mumulhl

---
## [1.23.0](https://github.com/mumu-lhl/Ciyue/compare/v1.22.2..v1.23.0) - 2026-08-28

### Bug Fixes

- **(android)** update compile sdk - ([641379f](https://github.com/mumu-lhl/Ciyue/commit/641379fc09e0582b69f736f8b5864ae5fd8045cf)) - Mumulhl
- **(dictionary)** load indexes in background - ([a2d8758](https://github.com/mumu-lhl/Ciyue/commit/a2d87582f4befc30595400dc5534d85babcac6cc)) - Mumulhl
- **(docs)** resolve vite and postcss vulnerabilities - ([6d4d56a](https://github.com/mumu-lhl/Ciyue/commit/6d4d56aab1346f1869836db7046d4810eeeaaaf4)) - Mumulhl
- **(linux)** restore WebView rendering (#715) - ([fec7ed8](https://github.com/mumu-lhl/Ciyue/commit/fec7ed81be066e1e92acae43fd4e495698123544)) - Mumulhl
- **(linux)** preserve AppImage data paths - ([81b9ca9](https://github.com/mumu-lhl/Ciyue/commit/81b9ca93cffc7902c047d9ba8a443a30643e5783)) - Mumulhl
- lower Linux release glibc baseline (#700) - ([96690a6](https://github.com/mumu-lhl/Ciyue/commit/96690a6e2e5bfc05cb8473380f659641a7bd6076)) - Mumulhl
- add keybinder deb dependency (#701) - ([7449737](https://github.com/mumu-lhl/Ciyue/commit/74497376d723b49246f4cee3d3a0122209cbbf00)) - Mumulhl
- support Flutter 3.47.2 builds - ([467d316](https://github.com/mumu-lhl/Ciyue/commit/467d316fb9a98fd03df8e172c09a1d1545371ffa)) - Mumulhl

### Documentation

- clarify formatter scope - ([f65cb82](https://github.com/mumu-lhl/Ciyue/commit/f65cb82f72e4b29767109017d943b9647d222e96)) - Mumulhl

### Features

- **(flashcards)** add spaced repetition (#714) - ([b087271](https://github.com/mumu-lhl/Ciyue/commit/b087271f5d81c702d92e0c0d6810042917bdfb9f)) - Mumulhl
- **(translation)** translated using Weblate (Chinese (Traditional Han script)) (#698) - ([e08f401](https://github.com/mumu-lhl/Ciyue/commit/e08f40168589fff9a3220b15d4244bd76bdcb386)) - Weblate (bot)

### Miscellaneous Chores

- **(build)** fix android - ([d6f65c7](https://github.com/mumu-lhl/Ciyue/commit/d6f65c757f3375b67ef957abe5eec6163ad9295d)) - Mumulhl
- **(ci)** update flutter version to 3.41.3 - ([9b6fd85](https://github.com/mumu-lhl/Ciyue/commit/9b6fd858d7672140fe5e7813ebd7309edcbe8b3c)) - Mumulhl
- **(ci)** update flutter version to 3.41.4 - ([1770ec8](https://github.com/mumu-lhl/Ciyue/commit/1770ec86e209406b615f2e70b7006d12d328b058)) - Mumulhl
- **(ci)** update flutter version to 3.41.6 - ([513b2f4](https://github.com/mumu-lhl/Ciyue/commit/513b2f4dbe81660d72391e182c80cfe06d242820)) - Mumulhl
- **(ci)** fix linux build - ([f15b213](https://github.com/mumu-lhl/Ciyue/commit/f15b213dcb1edd063f20d92150ebe68b67a7facb)) - Mumulhl
- **(deps)** update - ([efafb58](https://github.com/mumu-lhl/Ciyue/commit/efafb588bcc8fdf0af6a3acf54e4562dc00b8fb9)) - Mumulhl
- update flutter version - ([fff2b38](https://github.com/mumu-lhl/Ciyue/commit/fff2b38b3b5469d3e6c997f9a00bd6b10c5f6f4a)) - Mumulhl
- migrate to material_ui - ([fe1e0a0](https://github.com/mumu-lhl/Ciyue/commit/fe1e0a002f62b9d62a42869e3289e6d1181150f1)) - Mumulhl

### Style

- format dictionary reader changes - ([7ac3934](https://github.com/mumu-lhl/Ciyue/commit/7ac39346547e7533d0cac43f748d62e85d4c62cb)) - Mumulhl
- format - ([e51c60e](https://github.com/mumu-lhl/Ciyue/commit/e51c60edb81a585771d69ed3a9672702b0511ddc)) - Mumulhl

### Build

- **(deps)** bump talker from 5.1.13 to 5.1.14 - ([031d66b](https://github.com/mumu-lhl/Ciyue/commit/031d66b0a4e310e6274c5258aa27cb23dcc9637b)) - dependabot[bot]
- **(deps)** bump talker_dio_logger from 5.1.13 to 5.1.14 - ([52dc434](https://github.com/mumu-lhl/Ciyue/commit/52dc43408a772ea70e3faa705882c26c0d6b89e5)) - dependabot[bot]
- **(deps)** bump dio from 5.9.1 to 5.9.2 - ([0066589](https://github.com/mumu-lhl/Ciyue/commit/00665895c6beda157d3fdfe89058c1c1de18e520)) - dependabot[bot]
- **(deps)** bump drift_flutter from 0.2.8 to 0.3.0 - ([a93a061](https://github.com/mumu-lhl/Ciyue/commit/a93a061945cef8077284f77f2515627c1f2f99dc)) - dependabot[bot]
- **(deps)** bump talker_flutter from 5.1.13 to 5.1.14 - ([e5d7941](https://github.com/mumu-lhl/Ciyue/commit/e5d79418f544282f0307c9dd3d5d1ab105430838)) - dependabot[bot]
- **(deps)** bump flutter_smart_dialog from 4.9.8+9 to 5.0.1 - ([e9ff834](https://github.com/mumu-lhl/Ciyue/commit/e9ff834de8ee8dd4f84e8007a0ccf46cf6e849ae)) - dependabot[bot]
- **(deps)** bump flutter_local_notifications from 20.1.0 to 21.0.0 - ([e5b4619](https://github.com/mumu-lhl/Ciyue/commit/e5b461907c5140b1fb10e6cdc626d613bd22f3c5)) - dependabot[bot]
- **(deps)** bump flutter_riverpod from 3.2.1 to 3.3.1 - ([4008d60](https://github.com/mumu-lhl/Ciyue/commit/4008d60e9fccff9cbcc04ae2ea0456d85d57345f)) - dependabot[bot]
- **(deps)** bump audioplayers from 6.5.1 to 6.6.0 - ([1c0512e](https://github.com/mumu-lhl/Ciyue/commit/1c0512ebd90e3a790117814609212757e929d6cf)) - dependabot[bot]
- **(deps)** bump talker_dio_logger from 5.1.14 to 5.1.15 (#665) - ([f9a559f](https://github.com/mumu-lhl/Ciyue/commit/f9a559f2ba96bdd9b565c339667cdd9070478b1b)) - dependabot[bot]
- **(deps)** bump build_runner from 2.11.1 to 2.12.2 (#668) - ([edc80f6](https://github.com/mumu-lhl/Ciyue/commit/edc80f63e5e70060f503c480981e11f095a565c4)) - dependabot[bot]
- **(deps)** bump flutter_smart_dialog from 5.0.1 to 5.1.0 (#667) - ([cb2d199](https://github.com/mumu-lhl/Ciyue/commit/cb2d199c0d1e0e44da1958b8e5d07cc690dfdb92)) - dependabot[bot]
- **(deps)** bump logger from 2.6.2 to 2.7.0 (#669) - ([5204d03](https://github.com/mumu-lhl/Ciyue/commit/5204d03179afefb050291e65329f8f4ab6a27111)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.32.0 to 2.32.1 (#670) - ([c319740](https://github.com/mumu-lhl/Ciyue/commit/c319740a6fb4a39af06f612f51a64d1c79a6eda2)) - dependabot[bot]
- **(deps)** bump build_runner from 2.12.2 to 2.13.1 (#671) - ([0e0135d](https://github.com/mumu-lhl/Ciyue/commit/0e0135d6121ded7c7740110b1a4dc1b711a846da)) - dependabot[bot]
- **(deps)** bump drift from 2.32.0 to 2.32.1 (#672) - ([b0eca3d](https://github.com/mumu-lhl/Ciyue/commit/b0eca3d6dbd4beabee5b93858758bc58cad9c04b)) - dependabot[bot]
- **(deps)** bump talker from 5.1.15 to 5.1.16 (#673) - ([347cb8e](https://github.com/mumu-lhl/Ciyue/commit/347cb8e4f04b823454308c843bf827b432e8df5e)) - dependabot[bot]
- **(deps)** bump shared_preferences from 2.5.4 to 2.5.5 (#674) - ([fec052a](https://github.com/mumu-lhl/Ciyue/commit/fec052af288f2c715cef17ff225e89483143965f)) - dependabot[bot]
- **(deps)** bump device_info_plus from 12.3.0 to 12.4.0 (#675) - ([f55fc36](https://github.com/mumu-lhl/Ciyue/commit/f55fc368822003bbf34787e679deb99a20e9b344)) - dependabot[bot]
- **(deps)** bump mockito from 5.6.3 to 5.6.4 (#677) - ([8795907](https://github.com/mumu-lhl/Ciyue/commit/8795907c33b4ceacf6748d2fff37465734297623)) - dependabot[bot]
- **(deps)** bump talker_flutter from 5.1.15 to 5.1.16 (#676) - ([294c394](https://github.com/mumu-lhl/Ciyue/commit/294c3947fbc1ee8c4617f2093500037600601b48)) - dependabot[bot]
- **(deps)** bump talker_dio_logger from 5.1.15 to 5.1.16 (#678) - ([250dafb](https://github.com/mumu-lhl/Ciyue/commit/250dafbe87959d54ecb80fb80ccab95a928332a7)) - dependabot[bot]
- **(deps)** bump gpt_markdown from 1.1.5 to 1.1.6 (#679) - ([a42d469](https://github.com/mumu-lhl/Ciyue/commit/a42d46942052d5947d6ce81a97d10986d31243ca)) - dependabot[bot]
- **(deps)** bump go_router from 17.1.0 to 17.2.0 (#681) - ([59cd2a5](https://github.com/mumu-lhl/Ciyue/commit/59cd2a5670ca84c80aa2cecc3a299a91c83870d2)) - dependabot[bot]
- **(deps)** bump package_info_plus from 9.0.0 to 9.0.1 (#682) - ([a27c686](https://github.com/mumu-lhl/Ciyue/commit/a27c6862c17ca63ede559a62b6583d9ebf9cf02a)) - dependabot[bot]
- **(deps)** bump go_router from 17.2.0 to 17.2.2 (#685) - ([801fbf3](https://github.com/mumu-lhl/Ciyue/commit/801fbf3ca7315d646e5eb73f65649ed18774f972)) - dependabot[bot]
- **(deps)** bump talker_dio_logger from 5.1.16 to 5.1.17 (#687) - ([10d4747](https://github.com/mumu-lhl/Ciyue/commit/10d474790183e503bc30d5cc3c47db2fa38b6559)) - dependabot[bot]
- **(deps)** bump talker from 5.1.16 to 5.1.17 (#688) - ([34adff8](https://github.com/mumu-lhl/Ciyue/commit/34adff8b7ce35c59a348442a37033e001181f756)) - dependabot[bot]
- **(deps)** bump build_runner from 2.13.1 to 2.14.1 (#689) - ([6bf6538](https://github.com/mumu-lhl/Ciyue/commit/6bf6538e50836cab192b1e4411b1f8efe7f58bd8)) - dependabot[bot]
- **(deps)** merge PR #691 - ([32fc411](https://github.com/mumu-lhl/Ciyue/commit/32fc411a9e981f50803d1e08917396ef42f15a14)) - dependabot[bot]
- **(deps)** merge PR #692 - ([2c32604](https://github.com/mumu-lhl/Ciyue/commit/2c326049672fa3b8c87ed95a4b920ded2c2940c4)) - dependabot[bot]
- **(deps)** merge PR #694 - ([7654c22](https://github.com/mumu-lhl/Ciyue/commit/7654c2226c9326ad1676456cd3d455b2be5037b2)) - dependabot[bot]
- **(deps)** merge PR #696 - ([c03c419](https://github.com/mumu-lhl/Ciyue/commit/c03c41922491703cbb9df97cb280d3f7eeda1eb8)) - dependabot[bot]
- **(deps)** bump permission_handler from 12.0.1 to 12.0.3 (#702) - ([c3b884b](https://github.com/mumu-lhl/Ciyue/commit/c3b884be24c08490e4001c5962a24542b06953dd)) - dependabot[bot]
- **(deps)** bump go_router from 17.2.3 to 17.3.0 (#703) - ([f0cbec1](https://github.com/mumu-lhl/Ciyue/commit/f0cbec19127320009dc4ebe9f87395579d31ebc2)) - dependabot[bot]
- **(deps)** bump flutter_local_notifications from 21.0.0 to 22.0.0 (#705) - ([d77b5b6](https://github.com/mumu-lhl/Ciyue/commit/d77b5b61455563ea19e4c1ed654309791ab821d8)) - dependabot[bot]
- **(deps)** bump audioplayers from 6.6.0 to 6.7.1 (#704) - ([04b874d](https://github.com/mumu-lhl/Ciyue/commit/04b874dbf965bd2f265f07ad74e56fdec4759845)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.27.3 to 0.27.4 in /docs (#666) - ([4ce81a6](https://github.com/mumu-lhl/Ciyue/commit/4ce81a6b85b14bfc5718bd22221f680ccbb0b965)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.27.4 to 0.28.0 in /docs (#680) - ([81e4699](https://github.com/mumu-lhl/Ciyue/commit/81e4699a7b4573186df8b12483779775d8a51347)) - dependabot[bot]

### Ci

- **(linux)** pin Arch build environment - ([48670ad](https://github.com/mumu-lhl/Ciyue/commit/48670ad11faab902b2cf3ebec4b1f84c292481c4)) - Mumulhl
- make Linux WebKit patch resilient - ([fc2aa4d](https://github.com/mumu-lhl/Ciyue/commit/fc2aa4d0e2ee1cbb80d066cd41d25c4a34f8badd)) - Mumulhl
- clean stale Windows CMake cache - ([288d730](https://github.com/mumu-lhl/Ciyue/commit/288d7305d2f69168c8ec0a4a76be2358fb15d68e)) - Mumulhl
- suppress VS 2026 coroutine deprecation error - ([f3746b0](https://github.com/mumu-lhl/Ciyue/commit/f3746b0fa0590f0afe44bb9bbffdb6926b267001)) - Mumulhl
- find Windows MSVC redistributables dynamically - ([5c8b835](https://github.com/mumu-lhl/Ciyue/commit/5c8b8353066dd57efe89ca76921e18b41f215c80)) - Mumulhl
- fall back to runner CRT DLLs on Windows - ([3decaef](https://github.com/mumu-lhl/Ciyue/commit/3decaef76330696305d2ffa6bc47968113542279)) - Mumulhl
- fix lock threads - ([5e67f55](https://github.com/mumu-lhl/Ciyue/commit/5e67f55b6bfb3a023fcf3942f6be15c77e8d780b)) - Mumulhl
- pin Flutter 3.44.6 - ([9f460d0](https://github.com/mumu-lhl/Ciyue/commit/9f460d07814114d4b82f58b3559952424b94fe4c)) - Mumulhl

### Merge

- integrate dictionary reader loading - ([885b214](https://github.com/mumu-lhl/Ciyue/commit/885b214caeaef650c53950aa7fe994ca08be6c55)) - Mumulhl

---
## [1.22.2](https://github.com/mumu-lhl/Ciyue/compare/v1.22.1..v1.22.2) - 2026-03-02

### Bug Fixes

- **(dict)** restore MDX sound resource lookup for slash/backslash key variants - ([4d2bf28](https://github.com/mumu-lhl/Ciyue/commit/4d2bf2834c39333fc9b89ee86f1ef05cf1947483)) - Mumulhl

### Features

- **(translation)** translated using Weblate (Russian) - ([f0d6b8f](https://github.com/mumu-lhl/Ciyue/commit/f0d6b8fb3bb95fccf45b3dcbd15bcea5f3fe16f0)) - Xapitonov
- **(translation)** translated using Weblate (Russian) - ([c3b8a91](https://github.com/mumu-lhl/Ciyue/commit/c3b8a91523f3316ef8837c4457073ce5dbaec52a)) - Xapitonov

### Miscellaneous Chores

- **(ci)** update flutter version to 3.41.2 - ([d0fe55f](https://github.com/mumu-lhl/Ciyue/commit/d0fe55f235492e7e620d953f650a9bb73f74029c)) - Mumulhl
- **(version)** release v1.22.2 - ([3db7060](https://github.com/mumu-lhl/Ciyue/commit/3db7060b665d353146dab920ea07591ad287f0ad)) - Mumulhl

### Build

- **(deps)** bump rollup - ([1c027db](https://github.com/mumu-lhl/Ciyue/commit/1c027db72e577a636e19ab8a7d3e1fa5a7672b5a)) - dependabot[bot]

---
## [1.22.1](https://github.com/mumu-lhl/Ciyue/compare/v1.22.0..v1.22.1) - 2026-02-23

### Miscellaneous Chores

- **(version)** release v1.22.1 to fix build number - ([9fbf822](https://github.com/mumu-lhl/Ciyue/commit/9fbf8225d51c1fe586ad24240d4461a7c2dac21b)) - Mumulhl

---
## [1.22.0](https://github.com/mumu-lhl/Ciyue/compare/v1.21.0..v1.22.0) - 2026-02-23

### Bug Fixes

- **(Android)** fix TTS error during initialization - ([cbfeb7b](https://github.com/mumu-lhl/Ciyue/commit/cbfeb7b261d5b7a931e8aba01869aad6839eba32)) - Mumulhl
- **(android)** close dictionary import loading dialog when no mdx files are found - ([f2cb2c2](https://github.com/mumu-lhl/Ciyue/commit/f2cb2c2b2cbb20f9105bd07d8b672dae5f74a291)) - Mumulhl
- **(android)** webview on floating window - ([0009604](https://github.com/mumu-lhl/Ciyue/commit/00096041db4a8abd530e8049c2317a5c7a9d1551)) - Mumulhl
- **(ci)** fix analyse error - ([d8f7df0](https://github.com/mumu-lhl/Ciyue/commit/d8f7df0db03347cce61b7877ee9d43bb74ec91fd)) - Mumulhl
- **(ci)** fix linux - ([5abf14f](https://github.com/mumu-lhl/Ciyue/commit/5abf14fa7c18f553e53e17b47ee8e85e83dbae18)) - Mumulhl
- CI - ([60aff9f](https://github.com/mumu-lhl/Ciyue/commit/60aff9f151f3566e5616319674e11325b095f973)) - Mumulhl
- prevent multiple app instances when receiving text lookup intents - ([20195a7](https://github.com/mumu-lhl/Ciyue/commit/20195a73e1c72f7cb3c83ac3e6b23321744f3595)) - Donald H.
- resolve search hang and Linux WebView issues - ([050010b](https://github.com/mumu-lhl/Ciyue/commit/050010b285f6cb0673b64da1dabc1c46ef6d8a0d)) - Mumulhl
- resolve PROCESS_TEXT issue where repeated searches failed to update - ([d507f5c](https://github.com/mumu-lhl/Ciyue/commit/d507f5c24653f2901c97cb4a387d6d38a8910e42)) - Mumulhl

### Features

- **(settings)** add dynamic color toggle and advanced theme color picker - ([ed3b8a8](https://github.com/mumu-lhl/Ciyue/commit/ed3b8a84882c6155189e1d96faaed3def8b889fa)) - Mumulhl
- **(theme)** add pure black AMOLED dark mode toggle - ([65ecb53](https://github.com/mumu-lhl/Ciyue/commit/65ecb531ff0ed6d15e52570f704cace4c2277b91)) - Mumulhl
- **(translation)** translated using Weblate (French) - ([09b7645](https://github.com/mumu-lhl/Ciyue/commit/09b7645718c5b550d4ca44298762d701f9925311)) - SBS1313
- internationalize tray menu labels - ([88d1b23](https://github.com/mumu-lhl/Ciyue/commit/88d1b238916be64c5ea7491dfd7aedd0de2930e7)) - Mumulhl
- notice users when no dictionaries are found - ([7de85a4](https://github.com/mumu-lhl/Ciyue/commit/7de85a4b05613948f1997524bd037d13efd3e34f)) - Mumulhl

### Miscellaneous Chores

- **(build)** update appimage packaging - ([4259fb1](https://github.com/mumu-lhl/Ciyue/commit/4259fb10ecaa336235570881f540680af1c5c6c9)) - Mumulhl
- **(ci)** update flutter version - ([6b09c6a](https://github.com/mumu-lhl/Ciyue/commit/6b09c6ad7cdd029cdb5e0ffe06f768cad2a1b242)) - Mumulhl
- **(ci)** update actions - ([7eefef1](https://github.com/mumu-lhl/Ciyue/commit/7eefef140923c465c830dec3d647380f27d3bc51)) - Mumulhl
- **(ci)** refactor linux build - ([e872a09](https://github.com/mumu-lhl/Ciyue/commit/e872a094a3a0b32e2be3d18414a39625c2533241)) - Mumulhl
- **(ci)** refactor android and windows build - ([14d9cb9](https://github.com/mumu-lhl/Ciyue/commit/14d9cb98393b75c37bf38929de908c482ca4f156)) - Mumulhl
- **(ci)** create WPE symlinks on Linux - ([9f42b97](https://github.com/mumu-lhl/Ciyue/commit/9f42b970d5409f9489a7dd7f100c200295ef3c7f)) - Mumulhl
- **(ci)** fix executable - ([dbb0eee](https://github.com/mumu-lhl/Ciyue/commit/dbb0eee57bb850542fdbf79dd32a6396feb120df)) - Mumulhl
- **(ci)** fix deb packaging - ([99897dd](https://github.com/mumu-lhl/Ciyue/commit/99897dd268d1ed9b7eb5339237652cd0b07d4c16)) - Mumulhl
- **(ci)** fix installing rpmdevtools - ([5a080fc](https://github.com/mumu-lhl/Ciyue/commit/5a080fc540bfbb924600a5dca459861e83f1669f)) - Mumulhl
- **(ci)** fix installing yay - ([61b073e](https://github.com/mumu-lhl/Ciyue/commit/61b073e2a267901d3724203cb504a1a77e251dea)) - Mumulhl
- **(ci)** fix installing yay - ([7786784](https://github.com/mumu-lhl/Ciyue/commit/77867846440eaa30f7cf79b185ff6c5991092c34)) - Mumulhl
- **(ci)** fix installing yay - ([c0e6cf8](https://github.com/mumu-lhl/Ciyue/commit/c0e6cf870898d730cd81753ccfe9056f7527749c)) - Mumulhl
- **(ci)** fix installing rpmdevtools - ([5c8ef5f](https://github.com/mumu-lhl/Ciyue/commit/5c8ef5f65bdd221c211154e0aae138cb289f704b)) - Mumulhl
- **(ci)** deb packaging - ([491c7c6](https://github.com/mumu-lhl/Ciyue/commit/491c7c619d0fdf4d40514d8a7853bd38b6d93748)) - Mumulhl
- **(deps)** update - ([cc2bcbe](https://github.com/mumu-lhl/Ciyue/commit/cc2bcbef03451786a63d9d95264d480459d283df)) - Mumulhl
- **(docs)** update package manager - ([8ce1aaa](https://github.com/mumu-lhl/Ciyue/commit/8ce1aaa9c40f0e7cd0e3b2257df741702dcd39af)) - Mumulhl
- **(version)** release v1.22.0-beta.1 - ([22f2b65](https://github.com/mumu-lhl/Ciyue/commit/22f2b65bfa1788e06f62184f3038237e6ea54711)) - Mumulhl
- **(version)** release v1.22.0-beta.2 - ([a2f1eb5](https://github.com/mumu-lhl/Ciyue/commit/a2f1eb51f617ae439630f535fc61574dd57257f2)) - Mumulhl
- **(version)** release v1.22.0-beta.3 - ([f2e2ef3](https://github.com/mumu-lhl/Ciyue/commit/f2e2ef305c3de889383cf55695f85f655b191727)) - Mumulhl
- **(version)** release v1.22.0 - ([e4ae2a7](https://github.com/mumu-lhl/Ciyue/commit/e4ae2a7ac160031d6c02ee3a938dc3708c6a7a84)) - Mumulhl
- add git cliff - ([d6f9354](https://github.com/mumu-lhl/Ciyue/commit/d6f93548c26b6577a26c746910e7665c6444698c)) - Mumulhl
- add AGENTS.md - ([e351f4b](https://github.com/mumu-lhl/Ciyue/commit/e351f4bf0b1c3585be2c2ce9929bb5aca3d55f9c)) - Mumulhl
- remove pnpm-lock.yaml - ([ce16363](https://github.com/mumu-lhl/Ciyue/commit/ce16363732018113b235115f51472f22274f3fd3)) - Mumulhl
- add dist/ to .gitignore - ([766e6ab](https://github.com/mumu-lhl/Ciyue/commit/766e6abcd5f8ec365ca0843faa6d339ef732ae44)) - Mumulhl
- remove fastforge - ([4c58120](https://github.com/mumu-lhl/Ciyue/commit/4c58120f5b7aeb4ea90f3e9ce3c0225480489793)) - Mumulhl

### Refactoring

- **(ci)** centralize Flutter version via vars.FLUTTER_VERSION - ([aa9e2d3](https://github.com/mumu-lhl/Ciyue/commit/aa9e2d3b2a39437e94700e320fa9843a5d59b31d)) - Mumulhl
- **(settings)** streamline theme seed presets and annotate color names - ([9de79cc](https://github.com/mumu-lhl/Ciyue/commit/9de79ccf9c43baf9fb02a1e27c3e06298ff3746e)) - Mumulhl
- **(settings)** audio settings are not new - ([fc5b896](https://github.com/mumu-lhl/Ciyue/commit/fc5b89683e1088c27066992e520e434dd3f91528)) - Mumulhl
- **(ui)** refactor appearance settings ui - ([b56118d](https://github.com/mumu-lhl/Ciyue/commit/b56118d43164d66a6c9108e357d7225062d90d3d)) - Mumulhl
- **(ui)** manage storage should be shown when is non-full flavor - ([4ebd62a](https://github.com/mumu-lhl/Ciyue/commit/4ebd62a39dad2675231f4cb308ff35b0e0425d4b)) - Mumulhl
- refactor webview - ([4db32ee](https://github.com/mumu-lhl/Ciyue/commit/4db32eea8c539f38f42f673354411fe5a8fc1f30)) - Mumulhl

### Build

- **(deps)** bump talker from 5.1.12 to 5.1.13 - ([d8c2dd2](https://github.com/mumu-lhl/Ciyue/commit/d8c2dd2fd95432ce788b2778caca3bb248067dad)) - dependabot[bot]
- **(deps)** bump talker_dio_logger from 5.1.12 to 5.1.13 - ([24b9618](https://github.com/mumu-lhl/Ciyue/commit/24b9618f4c6e994aafd943deee285929e7ccde63)) - dependabot[bot]
- **(deps)** bump talker_flutter from 5.1.12 to 5.1.13 - ([c0358de](https://github.com/mumu-lhl/Ciyue/commit/c0358de4b091e9d6d25a453e30562de6fb84de31)) - dependabot[bot]
- **(deps)** bump dio from 5.9.0 to 5.9.1 - ([d630ed0](https://github.com/mumu-lhl/Ciyue/commit/d630ed083575e1486dc727217b214b64359bb33f)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.27.2 to 0.27.3 in /docs - ([5201349](https://github.com/mumu-lhl/Ciyue/commit/5201349c79423723cbcd93872579a8fcef47986b)) - dependabot[bot]

---
## [1.21.0](https://github.com/mumu-lhl/Ciyue/compare/v1.20.1..v1.21.0) - 2026-01-24

### CI

- Upgrade flutter to 3.35.3 - ([c5c0c64](https://github.com/mumu-lhl/Ciyue/commit/c5c0c643bbc0ed59218f0a478674bc625a084ce5)) - Mumulhl

### Features

- **(translation)** translated using Weblate (French) - ([85500db](https://github.com/mumu-lhl/Ciyue/commit/85500dbaff10a0ee0ece688140e034dbfa09d039)) - SBS1313
- **(translation)** translated using Weblate (French) - ([f7c5709](https://github.com/mumu-lhl/Ciyue/commit/f7c570936401b27bdb2e7789f5f8865e7fcefc33)) - SBS1313
- **(translation)** translated using Weblate (French) - ([127737b](https://github.com/mumu-lhl/Ciyue/commit/127737b1ef3213803e2588f8f7ce8561ee6e5dbb)) - SBS1313
- **(translation)** translated using Weblate (French) - ([06fd729](https://github.com/mumu-lhl/Ciyue/commit/06fd7292674cba74a8e852642969f260d2bd2a7e)) - SBS1313
- **(translation)** added translation using Weblate (Ukrainian) - ([cbc9957](https://github.com/mumu-lhl/Ciyue/commit/cbc99578f1164dee6ff66382dcd9f4b64a9b54f9)) - Максим Горпиніч

### Build

- **(deps)** bump talker_dio_logger from 5.0.1 to 5.0.2 - ([bfb8149](https://github.com/mumu-lhl/Ciyue/commit/bfb8149c39ca8c875a44644cdd9321327536ea30)) - dependabot[bot]
- **(deps)** bump flutter_local_notifications from 19.4.2 to 19.5.0 - ([7b3a5f8](https://github.com/mumu-lhl/Ciyue/commit/7b3a5f85f27434011ba3b7139cb8640a86a1a574)) - dependabot[bot]
- **(deps)** bump go_router from 16.2.4 to 16.3.0 - ([347ee9c](https://github.com/mumu-lhl/Ciyue/commit/347ee9c0e825516dbd86e2938bca863e9f5b285f)) - dependabot[bot]
- **(deps)** bump tray_manager from 0.5.1 to 0.5.2 - ([12c754e](https://github.com/mumu-lhl/Ciyue/commit/12c754e623ce4044fd658467fc6692ebe10fd468)) - dependabot[bot]
- **(deps)** bump go_router from 16.3.0 to 17.0.0 - ([6aa7269](https://github.com/mumu-lhl/Ciyue/commit/6aa7269d546f8bd4414cb99857d792e7f170a821)) - dependabot[bot]
- **(deps)** bump mdast-util-to-hast - ([85686a8](https://github.com/mumu-lhl/Ciyue/commit/85686a8ef0172c577cd98174443c88d5b9809219)) - dependabot[bot]
- **(deps)** bump talker from 5.0.2 to 5.1.0 - ([a4be208](https://github.com/mumu-lhl/Ciyue/commit/a4be2089fb37926b283f050da15df469b9f023fa)) - dependabot[bot]
- **(deps)** bump file_selector from 1.0.4 to 1.1.0 - ([a67621b](https://github.com/mumu-lhl/Ciyue/commit/a67621bbceda04e9940546a0a6dbae181d6447b1)) - dependabot[bot]
- **(deps)** bump talker_dio_logger from 5.0.2 to 5.1.0 - ([d963e82](https://github.com/mumu-lhl/Ciyue/commit/d963e828b4c17c3e3de7eab705527ee71d44855c)) - dependabot[bot]
- **(deps)** bump talker_flutter from 5.0.2 to 5.1.0 - ([7922ccd](https://github.com/mumu-lhl/Ciyue/commit/7922ccd1f9b0f057a6e24043129c1c17af58d3b5)) - dependabot[bot]
- **(deps)** bump go_router from 17.0.0 to 17.0.1 - ([8c0543c](https://github.com/mumu-lhl/Ciyue/commit/8c0543c4e77c142a0d08bc74baf2abf6f289fcf7)) - dependabot[bot]
- **(deps)** bump talker_dio_logger from 5.1.0 to 5.1.8 - ([29e9f99](https://github.com/mumu-lhl/Ciyue/commit/29e9f996c3b30455d3d0cfa180574917fa123390)) - dependabot[bot]
- **(deps)** bump drift_flutter from 0.2.7 to 0.2.8 - ([753b7e5](https://github.com/mumu-lhl/Ciyue/commit/753b7e5fc1b7c613f9ac79199b85b5009c47de95)) - dependabot[bot]
- **(deps)** bump preact - ([9dde24e](https://github.com/mumu-lhl/Ciyue/commit/9dde24e4cad094aad9bc598064232589e40a86e1)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.25.11 to 0.27.0 in /docs - ([65a0db5](https://github.com/mumu-lhl/Ciyue/commit/65a0db5f2b10b9438345a796bd59422f834945d6)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.27.0 to 0.27.1 in /docs - ([a76b6b8](https://github.com/mumu-lhl/Ciyue/commit/a76b6b897f81fcf93f20954da8c8ac1b0714382c)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.27.1 to 0.27.2 in /docs - ([c501aec](https://github.com/mumu-lhl/Ciyue/commit/c501aec78bef03db8535a79bde8d9d149bea5967)) - dependabot[bot]

---
## [1.20.1](https://github.com/mumu-lhl/Ciyue/compare/v1.20.0..v1.20.1) - 2025-08-25

### Features

- **(translation)** added translation using Weblate (French) - ([6b53cad](https://github.com/mumu-lhl/Ciyue/commit/6b53cad30a2241d55076dce81ca7177558e4bab1)) - SBS1313
- **(translation)** translated using Weblate (French) - ([2876c0a](https://github.com/mumu-lhl/Ciyue/commit/2876c0af5f9ef6c04f5b68c682e834f446c9066c)) - SBS1313

---
## [1.20.0](https://github.com/mumu-lhl/Ciyue/compare/v1.19.1..v1.20.0) - 2025-08-23

### Android

- Fix ndk version - ([a606ab4](https://github.com/mumu-lhl/Ciyue/commit/a606ab480e761bbe17b93bf2d816a99e7021caee)) - Mumulhl

### CI

- Nightly Release - ([2068593](https://github.com/mumu-lhl/Ciyue/commit/2068593cf455490a34b92bb30fdadfd0d4758543)) - Mumulhl
- If there is no new commit, do not release - ([7c191fe](https://github.com/mumu-lhl/Ciyue/commit/7c191fe94321f54f4f28ae020a3e671ff73de42d)) - Mumulhl
- Fix nightly release cron - ([00637b8](https://github.com/mumu-lhl/Ciyue/commit/00637b885874f5383a53048f2d1981d72833ce0e)) - Mumulhl
- Speed building up - ([cdc01ce](https://github.com/mumu-lhl/Ciyue/commit/cdc01ce8eaed8da6a1f86083ab351070ec43a976)) - Mumulhl
- Fix linux build - ([b8c9e43](https://github.com/mumu-lhl/Ciyue/commit/b8c9e43a964c4d748f0ad08e7934226efac52a8d)) - Mumulhl
- Add gradle cache - ([c8906e7](https://github.com/mumu-lhl/Ciyue/commit/c8906e7eb81b305c1508bd8dac2d2d64552bbfc3)) - Mumulhl
- Fix nightly release - ([11a5469](https://github.com/mumu-lhl/Ciyue/commit/11a5469b1327c9146c8051cfb95c45c6a311886a)) - Mumulhl
- Fix android build - ([76f3631](https://github.com/mumu-lhl/Ciyue/commit/76f3631f7467973af948f271baaad38eb102dcff)) - Mumulhl
- Fix windows build - ([91b4f74](https://github.com/mumu-lhl/Ciyue/commit/91b4f7462a8658fafcdd8f9a81aeede997fdd38a)) - Mumulhl

### Features

- **(translation)** translated using Weblate (Spanish) - ([0a582d0](https://github.com/mumu-lhl/Ciyue/commit/0a582d02041e3e7dc84638bed45a674b1240ae4e)) - Elías Fuentes
- **(translation)** translated using Weblate (Bengali) - ([1d2a211](https://github.com/mumu-lhl/Ciyue/commit/1d2a211979908b7e3eec2c3fe24b0da652723c02)) - Ekramul Reza

### Full

- Fix request storage permission on below Android 13 - ([4665d67](https://github.com/mumu-lhl/Ciyue/commit/4665d67fcc3484f53c440c0556e9383ba02f75f5)) - Mumulhl

### Perf

- Reduce initialization time - ([5665f37](https://github.com/mumu-lhl/Ciyue/commit/5665f376da7dbf3481233a3fb2e100cca0f052f3)) - Mumulhl
- Reduce initialization time - ([919d6cc](https://github.com/mumu-lhl/Ciyue/commit/919d6cc2c068c0f37db7ded858827f1b6670791c)) - Mumulhl
- Reduce initialization time - ([1588203](https://github.com/mumu-lhl/Ciyue/commit/1588203461e481929d3e8c7c8bd95b12140e3f4d)) - Mumulhl
- Speed up word display - ([6a28287](https://github.com/mumu-lhl/Ciyue/commit/6a28287f9aa13341127c8b23a29d4085d0b8a5da)) - Mumulhl
- Faster word displaying - ([308c669](https://github.com/mumu-lhl/Ciyue/commit/308c669e3509144d479b288dc49e5535e46c82c4)) - Mumulhl

### UI

- Fix home search bar - ([ce78662](https://github.com/mumu-lhl/Ciyue/commit/ce78662fd786f1722b3253eebbb84320e356d19b)) - Mumulhl
- Fix title display - ([4c9ab53](https://github.com/mumu-lhl/Ciyue/commit/4c9ab538c7681beeea8fb3e16a8de216e38dc33e)) - Mumulhl
- Fix home page display - ([686a3e4](https://github.com/mumu-lhl/Ciyue/commit/686a3e43b222b035c6f9d99301f267f7edb88936)) - Mumulhl
- Fix dictionary name - ([09495a2](https://github.com/mumu-lhl/Ciyue/commit/09495a23575766c32744454867d55f6e69aec904)) - Mumulhl

---
## [1.19.1](https://github.com/mumu-lhl/Ciyue/compare/v1.19.0..v1.19.1) - 2025-08-07

### Android

- Remove unused import - ([86bec37](https://github.com/mumu-lhl/Ciyue/commit/86bec3729dd741a5cdd24f910a42bbf347343c14)) - Mumulhl

### CI

- Generate release notes and set prerelease - ([01b735b](https://github.com/mumu-lhl/Ciyue/commit/01b735bae475f0550d291ec6509d8bcc8839e3c4)) - Mumulhl
- Fix uploading asset - ([eb930d7](https://github.com/mumu-lhl/Ciyue/commit/eb930d79c0fb48303466b6b55c8897cabc822485)) - Mumulhl
- Remove common build from flutter.yml - ([c5a3475](https://github.com/mumu-lhl/Ciyue/commit/c5a3475b033644e346ee0e18c15d8739eba2e91a)) - Mumulhl

### Features

- **(translation)** added translation using Weblate (Gothic) - ([5d25ddb](https://github.com/mumu-lhl/Ciyue/commit/5d25ddb0d9ef5395afe5ba7cbcff6e3df401c951)) - Roel v
- **(translation)** translated using Weblate (Gothic) - ([bd4c12d](https://github.com/mumu-lhl/Ciyue/commit/bd4c12d8f4135964d7e96f9289b90a3aa5d3be91)) - Roel v
- **(translation)** translated using Weblate (Gothic) - ([722a768](https://github.com/mumu-lhl/Ciyue/commit/722a7689aeb9f3fff571f23d30ceda6eb457f4bc)) - Roel v

### Perf

- Reduce initialization time - ([f9d48a6](https://github.com/mumu-lhl/Ciyue/commit/f9d48a6131572a8f0f6adb5db4bc4f65972bccd7)) - Mumulhl
- Speed loading word display page up - ([1cee3be](https://github.com/mumu-lhl/Ciyue/commit/1cee3be0af120bb3fa0c65ef054deb85543c3266)) - Mumulhl
- Improve reading resource speed - ([f0dd515](https://github.com/mumu-lhl/Ciyue/commit/f0dd515cdb59737aed3b4417eb4025cd36a9f247)) - Mumulhl

### UI

- Use flutter_smart_dialog to provide toast - ([7b14eea](https://github.com/mumu-lhl/Ciyue/commit/7b14eea02ae75039cefaff82b9ea1df84c7ede40)) - Mumulhl
- Refactor DictionaryCard interaction and layout - ([728db31](https://github.com/mumu-lhl/Ciyue/commit/728db312959cf480205da79fa874f705572a0744)) - Mumulhl

---
## [1.19.0](https://github.com/mumu-lhl/Ciyue/compare/v1.18.0..v1.19.0) - 2025-08-02

### CI

- Support msix - ([206450d](https://github.com/mumu-lhl/Ciyue/commit/206450d254af075c91b734f24e8a57b6c41c3fd8)) - Mumulhl
- Fix no msix - ([0ee658b](https://github.com/mumu-lhl/Ciyue/commit/0ee658bcdce726b6b526b9c759c904a691b8d4ac)) - Mumulhl
- Fix installing fastforge - ([90274a1](https://github.com/mumu-lhl/Ciyue/commit/90274a1f1dfbb6a4f0996623e99c513b5ceafb07)) - Mumulhl
- Build full apk - ([24398d0](https://github.com/mumu-lhl/Ciyue/commit/24398d08d85b557508fcc1608651c22c6dc185b0)) - Mumulhl

### Features

- **(translation)** translated using Weblate (Norwegian Bokmål) - ([937a29c](https://github.com/mumu-lhl/Ciyue/commit/937a29c7a18101f0594758ca98ea4b3d3f0b179d)) - Anonymous
- **(translation)** translated using Weblate (Russian) - ([7d3471e](https://github.com/mumu-lhl/Ciyue/commit/7d3471e5226378d483bb85209391b86efb545b30)) - Anonymous
- **(translation)** translated using Weblate (Persian) - ([8419aa8](https://github.com/mumu-lhl/Ciyue/commit/8419aa8613c9f4e8c49339617326a17118dbd0c9)) - Anonymous
- **(translation)** translated using Weblate (German) - ([c521db9](https://github.com/mumu-lhl/Ciyue/commit/c521db9259d20d47c339615bbb80043af86f56fb)) - Anonymous
- **(translation)** translated using Weblate (Spanish) - ([7328117](https://github.com/mumu-lhl/Ciyue/commit/732811724d5e720e4466cf8056234cc146ab797e)) - Anonymous
- **(translation)** translated using Weblate (Catalan) - ([3ff4285](https://github.com/mumu-lhl/Ciyue/commit/3ff428522ce7ce4cd957451df6b832b50419051e)) - Anonymous

### Miscellaneous Chores

- **(deps)** bump freezed from 3.1.0 to 3.2.0 - ([6dd5b9d](https://github.com/mumu-lhl/Ciyue/commit/6dd5b9d71c63a606a0654b1fff1bf61db00e6e1f)) - dependabot[bot]
- **(deps)** bump logger from 2.6.0 to 2.6.1 - ([8358bc4](https://github.com/mumu-lhl/Ciyue/commit/8358bc449531dd9ec5fa9ecf32c4255d4daaab58)) - dependabot[bot]
- **(deps)** bump flutter_local_notifications from 19.3.0 to 19.3.1 - ([508caab](https://github.com/mumu-lhl/Ciyue/commit/508caabf696c3a0479a794466f68eb212aef8ea4)) - dependabot[bot]
- **(deps)** bump drift_flutter from 0.2.4 to 0.2.5 - ([49159aa](https://github.com/mumu-lhl/Ciyue/commit/49159aabc02139acd8171bc4e1b4ced0c95ba581)) - dependabot[bot]
- **(deps)** bump flutter_local_notifications from 19.3.1 to 19.4.0 - ([a184d73](https://github.com/mumu-lhl/Ciyue/commit/a184d733a024f14fd87dc9840b0815c58602044c)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.25.6 to 0.25.8 in /docs - ([3b6081c](https://github.com/mumu-lhl/Ciyue/commit/3b6081c8ba8d3ca299eeb274031288ac98ff815e)) - dependabot[bot]

### UI

- refactor AI settings page - ([bb8a84d](https://github.com/mumu-lhl/Ciyue/commit/bb8a84de0bbb22e36bdf3ee9eab05837a669c003)) - Mumulhl
- Fix API Key and AI Model input form - ([0cfe276](https://github.com/mumu-lhl/Ciyue/commit/0cfe276cbc51e7a44a06414e9e35143b963abea0)) - Mumulhl

---
## [1.18.0](https://github.com/mumu-lhl/Ciyue/compare/v1.17.0..v1.18.0) - 2025-07-20

### CI

- need build-android-full for release - ([bcfb5c6](https://github.com/mumu-lhl/Ciyue/commit/bcfb5c69b11ea1caa70fbb6880fa93411f8ae666)) - Mumulhl

### Features

- **(translation)** translated using Weblate (Bengali) - ([5721910](https://github.com/mumu-lhl/Ciyue/commit/572191035354839248b0f7f796f3dc8344c7793a)) - Ekramul Reza
- **(translation)** translated using Weblate (Bengali) - ([ca1b5a1](https://github.com/mumu-lhl/Ciyue/commit/ca1b5a1bbaf826f8c732c5de46c817493c4f9377)) - Ekramul Reza
- **(translation)** translated using Weblate (Bengali) - ([8be092c](https://github.com/mumu-lhl/Ciyue/commit/8be092cb055937d3058bb62d23e6f13283fb4152)) - Ekramul Reza

### Miscellaneous Chores

- **(deps)** bump freezed and freezed_annotation - ([87cfca3](https://github.com/mumu-lhl/Ciyue/commit/87cfca3baacebff9097b1eeb9f2cdc0324db8253)) - dependabot[bot]
- **(deps)** bump go_router from 15.2.4 to 16.0.0 - ([8471baf](https://github.com/mumu-lhl/Ciyue/commit/8471baf69e1e0ef1b2a4a54646471371604efd6c)) - dependabot[bot]
- **(deps)** bump permission_handler from 12.0.0+1 to 12.0.1 - ([66b009a](https://github.com/mumu-lhl/Ciyue/commit/66b009ac0f3bf12624a8f1072cfa53e2bfb90477)) - dependabot[bot]
- **(deps)** bump gpt_markdown from 1.1.1 to 1.1.2 - ([e70cca3](https://github.com/mumu-lhl/Ciyue/commit/e70cca3fb1f76ac63c303010b27034b45030592e)) - dependabot[bot]
- **(deps)** bump url_launcher from 6.3.1 to 6.3.2 - ([885605b](https://github.com/mumu-lhl/Ciyue/commit/885605bd88a1c39a596f66666ea74f8416fe5d07)) - dependabot[bot]
- **(deps)** bump drift from 2.27.0 to 2.28.0 - ([e002479](https://github.com/mumu-lhl/Ciyue/commit/e0024791620764a7124f2cc1aecf6c25cb2171e3)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.27.0 to 2.28.0 - ([4549ceb](https://github.com/mumu-lhl/Ciyue/commit/4549ceb5f8a0b99fc138d30cb7576b441fcedd71)) - dependabot[bot]
- **(deps)** bump url_launcher from 6.3.1 to 6.3.2 - ([5f5a407](https://github.com/mumu-lhl/Ciyue/commit/5f5a407be888e9087a91123d50f5805f5c29b5a6)) - dependabot[bot]
- **(deps)** bump drift from 2.27.0 to 2.28.0 - ([80568b6](https://github.com/mumu-lhl/Ciyue/commit/80568b66b127e525906f96c05c1a03c1355014ee)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.27.0 to 2.28.0 - ([1b0a218](https://github.com/mumu-lhl/Ciyue/commit/1b0a218193f9e4b3cbdabf26cdb6a50ef2009b54)) - dependabot[bot]
- **(deps)** bump url_launcher from 6.3.1 to 6.3.2 - ([1aa8268](https://github.com/mumu-lhl/Ciyue/commit/1aa8268a967331dabc1b198d014a3fdf82d21cef)) - dependabot[bot]
- **(deps)** bump drift from 2.27.0 to 2.28.0 - ([53d6cdf](https://github.com/mumu-lhl/Ciyue/commit/53d6cdf8a21a91da225b7f5245f0c063a1cd7452)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.27.0 to 2.28.0 - ([d899bda](https://github.com/mumu-lhl/Ciyue/commit/d899bda0ebb32e268b609509d461146758ad217b)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.25.5 to 0.25.6 in /docs - ([72ee5e6](https://github.com/mumu-lhl/Ciyue/commit/72ee5e6c77ae0813126ce24255bff602accd079a)) - dependabot[bot]

---
## [1.17.0](https://github.com/mumu-lhl/Ciyue/compare/v1.16.0..v1.17.0) - 2025-07-06

### Bug Fixes

- fix typo - ([4a59bf9](https://github.com/mumu-lhl/Ciyue/commit/4a59bf9609b90d325ebbaf0ec05dc04b88412f65)) - Mumulhl

### Documentation

- add archlinux installation - ([2b7b322](https://github.com/mumu-lhl/Ciyue/commit/2b7b3222b75ed86827f2dca25ac376cfa8432aed)) - Mumulhl

### Features

- **(ai translate)** add Bulgarian - ([20da4fc](https://github.com/mumu-lhl/Ciyue/commit/20da4fcc0e24a47ec7c3391940f61d0a6878b9e9)) - Mumulhl
- **(model)** update gemini 2.5 pro preview to 06-05 - ([d0db088](https://github.com/mumu-lhl/Ciyue/commit/d0db0888146751e074a6b77f6a4608b49ee85ae1)) - Mumulhl
- **(model)** add new gemini models - ([42fce75](https://github.com/mumu-lhl/Ciyue/commit/42fce7563ff6b1adea8fc77879d7ed63c49cb2ee)) - Mumulhl
- **(settings)** allow to enable history - ([6e6da08](https://github.com/mumu-lhl/Ciyue/commit/6e6da087fae693a27e02a2a49e56cd334dc89aba)) - Mumulhl
- **(translation)** translated using Weblate (Bengali) - ([ea09e25](https://github.com/mumu-lhl/Ciyue/commit/ea09e255f2cb5598811f3698af92635a30aa6592)) - Ekramul Reza
- **(translation)** translated using Weblate (Bengali) - ([838edff](https://github.com/mumu-lhl/Ciyue/commit/838edffc1338ad40a2a9c0d00115ea8fd191a758)) - Ekramul Reza
- **(translation)** translated using Weblate (Bengali) - ([7f2018a](https://github.com/mumu-lhl/Ciyue/commit/7f2018a08b990c16401fc43362b338208a1c02b9)) - Ekramul Reza
- **(translation)** translated using Weblate (Chinese (Simplified Han script)) - ([8058d29](https://github.com/mumu-lhl/Ciyue/commit/8058d29d7e0f1a3c5bcf6953d8b523174298a81b)) - Integral
- add cline workflow for translating arb files - ([6f9d740](https://github.com/mumu-lhl/Ciyue/commit/6f9d74008d6fd84d0d1c6c4072c2b47f9fa71044)) - Mumulhl
- full flavor - ([70b0393](https://github.com/mumu-lhl/Ciyue/commit/70b0393aeaa9386a6ac2a360f5d00134331c2f0d)) - Mumulhl

### Miscellaneous Chores

- **(dependabot)** check updates for gradle - ([083ab64](https://github.com/mumu-lhl/Ciyue/commit/083ab6475179eefa2d8e57be39765ddad87046cc)) - Mumulhl
- **(dependabot)** fix typo - ([9413125](https://github.com/mumu-lhl/Ciyue/commit/9413125b5baf9a4e09dd0b9489e294b927d076aa)) - Mumulhl
- **(dependabot)** correct gradle schedule configuration - ([ca73616](https://github.com/mumu-lhl/Ciyue/commit/ca736169e99f2593fc7f887c6512ad4a9fafb585)) - Mumulhl
- **(deps)** bump flutter_lints from 5.0.0 to 6.0.0 - ([fe3c2f5](https://github.com/mumu-lhl/Ciyue/commit/fe3c2f5cbe523992fb110a307e5693fc3f687bed)) - dependabot[bot]
- **(deps)** update pubspec.lock - ([3e23446](https://github.com/mumu-lhl/Ciyue/commit/3e23446d3649100368b410eab71cbc8b415006dc)) - Mumulhl
- **(deps)** bump go_router from 15.1.2 to 15.1.3 - ([862093c](https://github.com/mumu-lhl/Ciyue/commit/862093c8b4c996d5f5d9ec1cb749dbbd205218d4)) - dependabot[bot]
- **(deps)** bump flutter_launcher_icons from 0.14.3 to 0.14.4 - ([e7ce29e](https://github.com/mumu-lhl/Ciyue/commit/e7ce29e2495ed291e87832220041c86f41b3cca5)) - dependabot[bot]
- **(deps)** bump gpt_markdown from 1.0.19 to 1.0.20 - ([a0c2f8d](https://github.com/mumu-lhl/Ciyue/commit/a0c2f8d0ee357a0ea40d281ba94005656dc1b5de)) - dependabot[bot]
- **(deps)** bump go_router from 15.1.3 to 15.2.0 - ([42a2e64](https://github.com/mumu-lhl/Ciyue/commit/42a2e64c5e1609987f43a73a0be9933e5dd8c1a8)) - dependabot[bot]
- **(deps)** bump drift from 2.26.1 to 2.27.0 - ([1fb85b9](https://github.com/mumu-lhl/Ciyue/commit/1fb85b9614ae8866ad41eac39690bdd34a86e8e7)) - dependabot[bot]
- **(deps)** bump build_runner from 2.4.15 to 2.5.0 - ([6298d2f](https://github.com/mumu-lhl/Ciyue/commit/6298d2f9d738952cbc17c6b7df7410943ffc0c95)) - dependabot[bot]
- **(deps)** bump audioplayers from 6.4.0 to 6.5.0 - ([efa3737](https://github.com/mumu-lhl/Ciyue/commit/efa37372b79e25b7453d3025924d722d32dba1ed)) - dependabot[bot]
- **(deps)** update - ([7e80b23](https://github.com/mumu-lhl/Ciyue/commit/7e80b237602104e97382f1e7fa5f32cde55a88ee)) - Mumulhl
- **(deps)** bump gpt_markdown from 1.1.0 to 1.1.1 - ([e85e660](https://github.com/mumu-lhl/Ciyue/commit/e85e6607b26bae11c41b6e99bd93c9d6f1901acf)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.25.4 to 0.25.5 in /docs - ([ecf8998](https://github.com/mumu-lhl/Ciyue/commit/ecf8998ae2ed9b005f38e2ef5cef0131aaeec7c3)) - dependabot[bot]
- **(justfile)** add count-codes recipe - ([45b0a2d](https://github.com/mumu-lhl/Ciyue/commit/45b0a2dcae31a1bdb266394be0c00f9472647aff)) - Mumulhl
- ignore .vscode/settings - ([028707a](https://github.com/mumu-lhl/Ciyue/commit/028707acfaddf93d83d3377a78f0807f802b9194)) - Mumulhl
- ignore AI config - ([39aa2f5](https://github.com/mumu-lhl/Ciyue/commit/39aa2f58f9d875873fefff740aefdf57cd165622)) - Mumulhl
- ignore clinerules - ([e831420](https://github.com/mumu-lhl/Ciyue/commit/e831420e6bc70a48c92c634a18d212c4369924d7)) - Mumulhl
- remove .clinerules/ - ([ec89097](https://github.com/mumu-lhl/Ciyue/commit/ec89097652481af4110a435dd1f12b1d459b303c)) - Mumulhl

### Refactoring

- **(architecture)** move files - ([87fd935](https://github.com/mumu-lhl/Ciyue/commit/87fd935115596346fe7ae535f01f706a0c02529a)) - Mumulhl
- **(backup)** change version type from String to int for BackupData and Backup class - ([e3898ed](https://github.com/mumu-lhl/Ciyue/commit/e3898edd68f16b6b26400c4638e13e2f8d586141)) - Mumulhl
- **(ui)** move backup options - ([a0d5daf](https://github.com/mumu-lhl/Ciyue/commit/a0d5daf5f92faeffa1c8df3465d76bdd8d8622b2)) - Mumulhl
- **(ui)** enhance settings page - ([0b16ada](https://github.com/mumu-lhl/Ciyue/commit/0b16ada6870f2c2abc7b15169f0b81d4fa41bbc1)) - Mumulhl
- **(ui)** move language and theme selector to appearance page - ([1d62d46](https://github.com/mumu-lhl/Ciyue/commit/1d62d4630208112654e2172a16567e449071d3af)) - Mumulhl
- refactor main.dart - ([7b909c3](https://github.com/mumu-lhl/Ciyue/commit/7b909c37699d42a35e1951f7ebd0dc0a7589b5de)) - Mumulhl
- move localization_delegates.dart - ([ab0ec26](https://github.com/mumu-lhl/Ciyue/commit/ab0ec266ef7567c4864aa001cde4deac24bf1d67)) - Mumulhl

### Fea

- **(ui)** add advance settings option to enable more options - ([5064b07](https://github.com/mumu-lhl/Ciyue/commit/5064b0737e71ac214a2f83de9c5e86e98521ab0b)) - Mumulhl

---
## [1.16.0](https://github.com/mumu-lhl/Ciyue/compare/v1.15.0..v1.16.0) - 2025-06-01

### Bug Fixes

- fix anthropic url - ([9239a54](https://github.com/mumu-lhl/Ciyue/commit/9239a546103a03d92dc8a96bd5c23524cd777cb4)) - Mumulhl
- not show not support notice on android - ([e093ad4](https://github.com/mumu-lhl/Ciyue/commit/e093ad49ced1507ec4e7dc0ba3331b3e1b2ecde9)) - Mumulhl

### Features

- **(audio)** support any audio format - ([aa088a9](https://github.com/mumu-lhl/Ciyue/commit/aa088a911a77e1799d700719609b616ef9223f09)) - Mumulhl
- **(translation)** translated using Weblate (Sardinian) - ([5a6e225](https://github.com/mumu-lhl/Ciyue/commit/5a6e225dc7cbf2cbc6065440251e577561fba770)) - Ajeje Brazorf
- add more languages on translate page - ([2bb2348](https://github.com/mumu-lhl/Ciyue/commit/2bb2348bb9f77bd55959c728ff0363ce4d4581fa)) - Mumulhl

### Miscellaneous Chores

- **(appimage)** add update information - ([0c83ae1](https://github.com/mumu-lhl/Ciyue/commit/0c83ae13741bf191bca8d421a5538662a5fa6518)) - Mumulhl
- **(appimage)** fix build - ([491562d](https://github.com/mumu-lhl/Ciyue/commit/491562d0b0214fbe2d87acbd9ae14c4bd87ee468)) - Mumulhl
- **(appimage)** fix build - ([0ed41d3](https://github.com/mumu-lhl/Ciyue/commit/0ed41d3fa8406ea8f33dff91a4f3febaffd117e2)) - Mumulhl
- **(build)** support AppImage - ([7689b8d](https://github.com/mumu-lhl/Ciyue/commit/7689b8dcf57825ee700bd88e30215e38615d418a)) - Mumulhl
- **(ci)** update APK naming conventions in workflows - ([5856c7b](https://github.com/mumu-lhl/Ciyue/commit/5856c7befcdfba02b246ad3a9ca0d9df084e7301)) - Mumulhl
- **(ci)** add AppImage build release workflow - ([a776c5c](https://github.com/mumu-lhl/Ciyue/commit/a776c5c975e63e4b12b0724eefd680c242d65e71)) - Mumulhl
- **(gradle)** upgrade AGP - ([7b7e334](https://github.com/mumu-lhl/Ciyue/commit/7b7e334e5c157e8dc8ce38d9f45158bf3ed94237)) - Mumulhl
- **(gradle)** upgrade kotlin to 2.1.0 - ([742c901](https://github.com/mumu-lhl/Ciyue/commit/742c901c0abb37bcafee578b746a9d0ef7c959ad)) - Mumulhl
- **(gradle)** enable flavour - ([dafe61f](https://github.com/mumu-lhl/Ciyue/commit/dafe61fb5ea4b4711b98d6af9841ad2b308b6e97)) - Mumulhl
- **(gradle)** update version code for different archs - ([bda15bc](https://github.com/mumu-lhl/Ciyue/commit/bda15bc540a01c4902e5b8fa092ac628bfb5d723)) - Mumulhl
- **(version)** release v1.16.0-beta.1 - ([206b20d](https://github.com/mumu-lhl/Ciyue/commit/206b20dbbffe5bb607809ca61b4939d843c47157)) - Mumulhl
- **(version)** release v1.16.0-beta.2 - ([d7a35b3](https://github.com/mumu-lhl/Ciyue/commit/d7a35b3c7a7b5f907e3a6752d765143655856dd6)) - Mumulhl
- **(version)** release v1.16.0-beta.3 - ([2710838](https://github.com/mumu-lhl/Ciyue/commit/27108381f50f3e1a4daac694a1a2ff3fb2c285cf)) - Mumulhl
- **(version)** release v1.16.0-beta.4 - ([3eec4ec](https://github.com/mumu-lhl/Ciyue/commit/3eec4ecb8cab0d6f10a4ebbcdf16375996e28aad)) - Mumulhl
- **(version)** release v1.16.0 - ([0a9bd92](https://github.com/mumu-lhl/Ciyue/commit/0a9bd927d6a5a292d2aeeb42e0da52aa40859aa0)) - Mumulhl
- update Flutter version to 3.32.1 in release workflow - ([0129818](https://github.com/mumu-lhl/Ciyue/commit/012981898918a6da51eacb292b67563b82f238e9)) - Mumulhl
- standardize app name string key to 'app_name' across all locales - ([cf97953](https://github.com/mumu-lhl/Ciyue/commit/cf97953165919715a958b2ce1d215f2e0f0bc344)) - Mumulhl

### Refactoring

- **(translation)** migrate i18n placeholders to named arguments - ([066a0c1](https://github.com/mumu-lhl/Ciyue/commit/066a0c189f91ac31663bec07bc3026262bddc22e)) - Mumulhl
- **(ui)** settings page - ([571fa38](https://github.com/mumu-lhl/Ciyue/commit/571fa3877eae1605053b8c39dbdb33dca9da82b5)) - Mumulhl

---
## [1.15.0](https://github.com/mumu-lhl/Ciyue/compare/v1.14.1..v1.15.0) - 2025-05-25

### Bug Fixes

- **(audio)** add audio bug on Android - ([148da34](https://github.com/mumu-lhl/Ciyue/commit/148da34251f981d51df2707b5fc0be5b6e4be74c)) - Mumulhl

### Features

- **(audio)** implement audio settings model - ([512c00a](https://github.com/mumu-lhl/Ciyue/commit/512c00ab5902802a7ca8d1f9e8d678236a3b01f1)) - Mumulhl
- **(audio)** add title field to MddAudioList and update related functionality - ([0b986ef](https://github.com/mumu-lhl/Ciyue/commit/0b986efcc5ff1be365cf3268682db20284d4fb8c)) - Mumulhl
- **(audio)** add order field to MddAudioList and implement reordering functionality - ([d03ea93](https://github.com/mumu-lhl/Ciyue/commit/d03ea9359052859af7196d2c217deecf7c5d26e1)) - Mumulhl
- **(audio)** add TTS to audio list - ([0c2fb0b](https://github.com/mumu-lhl/Ciyue/commit/0c2fb0ba5ef7599352f82772d69be378174f64ac)) - Mumulhl
- **(audio)** support add mdd audio on Android - ([cbc5495](https://github.com/mumu-lhl/Ciyue/commit/cbc54953fd1ab40a3da9063c3a6149be8fefff2e)) - Mumulhl
- **(audio)** support play sound in word display page - ([1529b17](https://github.com/mumu-lhl/Ciyue/commit/1529b1768e19c8a2c3777a19e337b23f2602d9e5)) - Mumulhl
- **(database)** add mdd audio table and migration - ([4ad4df9](https://github.com/mumu-lhl/Ciyue/commit/4ad4df943f4d349825e5c1d25276a369cbffeab6)) - Mumulhl
- **(model)** update Gemini 2.5 Flash Preview version - ([ad89c55](https://github.com/mumu-lhl/Ciyue/commit/ad89c5530ba6ce9d610e25bccee6e6815c49c4f2)) - Mumulhl
- **(model)** add Claude 4 - ([956f678](https://github.com/mumu-lhl/Ciyue/commit/956f6784cd6118187d95ea06f6a64315dd7af46a)) - Mumulhl
- add 'Alpha' tag to experimental settings features - ([f2bb70b](https://github.com/mumu-lhl/Ciyue/commit/f2bb70bdc2f834e683b75ab11b26b5d2fa0d65f9)) - Mumulhl
- fake webview for linux - ([434dbc0](https://github.com/mumu-lhl/Ciyue/commit/434dbc0499905d6886832b241877e430f04ff959)) - Mumulhl

### Miscellaneous Chores

- **(build)** fix linux build - ([6298550](https://github.com/mumu-lhl/Ciyue/commit/6298550cd805aafb11ac5a02ae8a7c04ef6a9f4e)) - Mumulhl
- **(deps)** bump gpt_markdown from 1.0.18 to 1.0.19 - ([e3a3bee](https://github.com/mumu-lhl/Ciyue/commit/e3a3beef0802ca6c58a096e7097ac3aa76d24727)) - dependabot[bot]
- **(deps)** bump flutter_local_notifications from 19.2.0 to 19.2.1 - ([2e801ed](https://github.com/mumu-lhl/Ciyue/commit/2e801edb2e6e1c580c0ebdd4b236f5f7febf6925)) - dependabot[bot]
- **(deps)** update intl to 0.20.2 - ([a31bb0e](https://github.com/mumu-lhl/Ciyue/commit/a31bb0e1830b18589d274d54af37aef810948ae9)) - Mumulhl
- **(deps)** update - ([8da8bcc](https://github.com/mumu-lhl/Ciyue/commit/8da8bccbc8f5d273c503dfb7cdcda102b37b7b01)) - Mumulhl
- **(version)** release v1.15.0 - ([32c3d82](https://github.com/mumu-lhl/Ciyue/commit/32c3d829cafeeaec2c89692dcb73c6645802f454)) - Mumulhl

### Refactoring

- **(ai)** refactor AI Explain Word - ([f6632b1](https://github.com/mumu-lhl/Ciyue/commit/f6632b153a37a9d3d5b51703afb499b7d2483f8a)) - Mumulhl
- **(audio)** refactor audio management and add AudioModel for better state handling - ([a721666](https://github.com/mumu-lhl/Ciyue/commit/a7216668c777485da70894a54d1f349c31ef20ec)) - Mumulhl
- refactor database - ([c7d24ed](https://github.com/mumu-lhl/Ciyue/commit/c7d24eddddaa7b6efd70684d2594359718d379f9)) - Mumulhl

### Style

- format code - ([9d97ea2](https://github.com/mumu-lhl/Ciyue/commit/9d97ea268a0627c9392585010b32a90bc61b9f03)) - Mumulhl
- format code - ([efb798f](https://github.com/mumu-lhl/Ciyue/commit/efb798f2fe9200bb38627d1d60cb2d3d0ca4f917)) - Mumulhl

---
## [1.14.1](https://github.com/mumu-lhl/Ciyue/compare/v1.14.0..v1.14.1) - 2025-05-18

### Bug Fixes

- add dictionary on Android - ([01e31d7](https://github.com/mumu-lhl/Ciyue/commit/01e31d791b8750a9cd618595c37c5811ad7d1971)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v1.14.1 - ([99ade41](https://github.com/mumu-lhl/Ciyue/commit/99ade416327110e9384a680b26192f4b1010d049)) - Mumulhl

---
## [1.14.0](https://github.com/mumu-lhl/Ciyue/compare/v1.13.0..v1.14.0) - 2025-05-18

### Bug Fixes

- **(floating_window)** disable drag - ([d1109c8](https://github.com/mumu-lhl/Ciyue/commit/d1109c82e3eb2fc60ee356729692a932a5680095)) - Mumulhl
- **(floating_window)** not focusable - ([353c793](https://github.com/mumu-lhl/Ciyue/commit/353c79393c345ab7729b90bec5594bc401b14c28)) - Mumulhl
- history - ([8f51d55](https://github.com/mumu-lhl/Ciyue/commit/8f51d55ce8c3885621811496488b00e985d205ee)) - Mumulhl
- add loading message for file copying process - ([234dace](https://github.com/mumu-lhl/Ciyue/commit/234dace9aca9317ed3546117df02fe6c72781176)) - Mumulhl
- set windows webview2 directory - ([ac62170](https://github.com/mumu-lhl/Ciyue/commit/ac621709a870879e22331008e4554502e6724baf)) - Mumulhl
- only show floating window when permission is enabled - ([8c166f1](https://github.com/mumu-lhl/Ciyue/commit/8c166f1cbd8ca08d5ec00184640f2502961bfb76)) - Mumulhl
- fix loading dialog in Android - ([42d75b4](https://github.com/mumu-lhl/Ciyue/commit/42d75b43069e31d3e7ce2a2ef3402f855e518da0)) - Mumulhl
- fix returned type of initHandler - ([74da32c](https://github.com/mumu-lhl/Ciyue/commit/74da32c94e95d9e032101a5c1953160ceb86c1b1)) - Mumulhl

### Features

- **(ai translate)** add Hindi language - ([ea32be3](https://github.com/mumu-lhl/Ciyue/commit/ea32be31869a67a7dfd0df436707d9aebc313e01)) - Mumulhl
- **(floating window)** implement close window when clicks outside the window - ([cc9d52a](https://github.com/mumu-lhl/Ciyue/commit/cc9d52ad6e7f9fc8d6c40f19b05b6980447a1c9d)) - Mumulhl
- **(floating window)** click back button to close window - ([f77e149](https://github.com/mumu-lhl/Ciyue/commit/f77e149ea405b70e40b1c729c7a2e9ba53685d7e)) - Mumulhl
- **(translation)** translated using Weblate (Sardinian) - ([df889ef](https://github.com/mumu-lhl/Ciyue/commit/df889efec68527fb7dc65eaddcf53821a684843b)) - Ajeje Brazorf
- **(translation)** translated using Weblate (Persian) - ([7ed176a](https://github.com/mumu-lhl/Ciyue/commit/7ed176a819065d0f5595db93ad40b1296022d73c)) - Mo
- **(translation)** finish translation - ([cb65a7a](https://github.com/mumu-lhl/Ciyue/commit/cb65a7a9fbf53e0d8fcf2ff444fad40092286be5)) - Mumulhl
- implement floating window service initially - ([26d6453](https://github.com/mumu-lhl/Ciyue/commit/26d64534b2685e77ad0777c541c81fac744f1078)) - Mumulhl
- support add mutiple dictionaries at once - ([27c2fd1](https://github.com/mumu-lhl/Ciyue/commit/27c2fd1bc29e3ceca5342457068d35c7d29c4aeb)) - Mumulhl
- new default explanation prompt - ([6952da0](https://github.com/mumu-lhl/Ciyue/commit/6952da0af059de8ab06cf0c0c24d8e916aaca261)) - Mumulhl
- Add slide transition to word page - ([439c6e2](https://github.com/mumu-lhl/Ciyue/commit/439c6e22f7b121914f9984f06d99cd5839f2c964)) - Mumulhl

### Miscellaneous Chores

- **(build)** add dev flavor for android - ([65e3ae5](https://github.com/mumu-lhl/Ciyue/commit/65e3ae5f8b8f55917a3b1bab4feac41b3a5b9a64)) - Mumulhl
- **(build)** add production flavor for android - ([c19ad56](https://github.com/mumu-lhl/Ciyue/commit/c19ad5609212e45dec7314f50469f0d1395024eb)) - Mumulhl
- **(build)** remove flavors - ([e2ee551](https://github.com/mumu-lhl/Ciyue/commit/e2ee55167eff2dd0ca07ea2e3451cd16bff3963b)) - Mumulhl
- **(deps)** bump flutter_local_notifications from 19.1.0 to 19.2.0 - ([a17f969](https://github.com/mumu-lhl/Ciyue/commit/a17f9692e1667b04afb025c5e6a6a915b1ef423c)) - dependabot[bot]
- **(deps)** bump go_router from 15.1.1 to 15.1.2 - ([6d7dd92](https://github.com/mumu-lhl/Ciyue/commit/6d7dd92db6eb93045ec47feb88cdab6d2263ac96)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.25.3 to 0.25.4 in /docs - ([c674ffd](https://github.com/mumu-lhl/Ciyue/commit/c674ffd06b61f3e4bc3b00c03512ffbf68bfeafb)) - dependabot[bot]
- **(version)** release v1.14.0-beta.1 - ([5d6751a](https://github.com/mumu-lhl/Ciyue/commit/5d6751a682c8a0ebbb3473927f4c6a8b11bb8fb0)) - Mumulhl
- **(version)** release v1.14.0-beta.2 - ([c876b1d](https://github.com/mumu-lhl/Ciyue/commit/c876b1dffdd2cecd8d34c4efa40c9025073cbaad)) - Mumulhl
- **(version)** release v1.14.0 - ([a736821](https://github.com/mumu-lhl/Ciyue/commit/a736821a17fff786ac350cb45f567db335685de9)) - Mumulhl
- **(vscode)** add launch configuration for Flutter Android development - ([274d5b4](https://github.com/mumu-lhl/Ciyue/commit/274d5b4be83e3df6a580569e0ce1ab789f40ece1)) - Mumulhl

### Refactoring

- **(animation)** refacotr page transition - ([e9675c0](https://github.com/mumu-lhl/Ciyue/commit/e9675c0c5414daf91bf0f35dbf76956b664a9cd9)) - Mumulhl
- **(manage dictionaries)** enhance dictionary management features and improve state handling - ([a6e9d50](https://github.com/mumu-lhl/Ciyue/commit/a6e9d50fca35d3be2422511c7c657feff0beeb3a)) - Mumulhl

---
## [1.13.0](https://github.com/mumu-lhl/Ciyue/compare/v1.12.1..v1.13.0) - 2025-05-11

### Bug Fixes

- **(ui)** fix focus - ([177644b](https://github.com/mumu-lhl/Ciyue/commit/177644befcbd443a1014b10a7fb62e2568e50751)) - Mumulhl
- search result - ([3d00a91](https://github.com/mumu-lhl/Ciyue/commit/3d00a918d59239fbe58c1808d7422636813ac950)) - Mumulhl

### Features

- **(ai)** add Ollama provider - ([a21651e](https://github.com/mumu-lhl/Ciyue/commit/a21651eedf70744c481d3333c1feda47c65d1f9a)) - Mumulhl
- **(model)** update Gemini 2.5 Pro to the latest - ([f44f5c1](https://github.com/mumu-lhl/Ciyue/commit/f44f5c1a1f992bc131abd68036b24a18128f0b2d)) - Mumulhl
- **(settings)** add support for custom AI API Url provider - ([1391415](https://github.com/mumu-lhl/Ciyue/commit/13914158be080dca06dac2600ead07b2944ef509)) - Mumulhl
- **(translation)** translate all languages - ([7687d31](https://github.com/mumu-lhl/Ciyue/commit/7687d315ceebab1ad18897e313f91fd790f445bf)) - Mumulhl
- add audio settings - ([b3f6e38](https://github.com/mumu-lhl/Ciyue/commit/b3f6e3864ff9e4f52b5c0f615d4550bc512914fd)) - Mumulhl
- add Catalan language option to language selector - ([0ba8a8a](https://github.com/mumu-lhl/Ciyue/commit/0ba8a8a211d8f8d4cf7ef1fc1fdefe5f1f773003)) - Mumulhl

### Miscellaneous Chores

- **(build)** update Java compatibility to version 21 - ([c17af99](https://github.com/mumu-lhl/Ciyue/commit/c17af9942af44ebe4ba88d53bd34c9e596ede9a9)) - Mumulhl
- **(build)** adjust version code - ([08ecba3](https://github.com/mumu-lhl/Ciyue/commit/08ecba3124f2d2921f09c3a58dcce05299259b99)) - Mumulhl
- **(deps)** bump provider from 6.1.4 to 6.1.5 - ([7b1c46a](https://github.com/mumu-lhl/Ciyue/commit/7b1c46abda8474bb05d215de5196177b72ef9a9b)) - dependabot[bot]
- **(deps)** bump drift from 2.26.0 to 2.26.1 - ([8b78012](https://github.com/mumu-lhl/Ciyue/commit/8b780127fc1df213386555ffbff9d1816dedb01a)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.26.0 to 2.26.1 - ([e7dd221](https://github.com/mumu-lhl/Ciyue/commit/e7dd2219ab6d1df7df62de1a79b251db45c57fac)) - dependabot[bot]
- **(plugins)** upgrade Android Gradle plugin to version 8.10.0 - ([c98c4fd](https://github.com/mumu-lhl/Ciyue/commit/c98c4fda0835b7de90831adc6c508a1ced541854)) - Mumulhl
- **(version)** release v1.13.0 - ([bc181d7](https://github.com/mumu-lhl/Ciyue/commit/bc181d76df44e0398afc0f38c01c748c3262651a)) - Mumulhl
- adjust version code - ([420efcc](https://github.com/mumu-lhl/Ciyue/commit/420efcc4134cee8bdc7d1ed010918e75cdbc5c9a)) - Mumulhl
- linux runner - ([2ccb038](https://github.com/mumu-lhl/Ciyue/commit/2ccb0380a25c45cc18f5575dc3047d1528d058ef)) - Mumulhl

### Refactoring

- **(search)** replace autofocus with focusNode in search bar implementation - ([0fde1d9](https://github.com/mumu-lhl/Ciyue/commit/0fde1d906050b3f80015939c1ead874c2bd7afba)) - Mumulhl
- **(ui)** improve search ui - ([f8ddcc6](https://github.com/mumu-lhl/Ciyue/commit/f8ddcc68a5d18138a49c02b5d005dcd1fe587446)) - Mumulhl

### Style

- format code - ([7469d78](https://github.com/mumu-lhl/Ciyue/commit/7469d78bcde03bb242e12e6177412ea4b4d0e20d)) - Mumulhl

---
## [1.12.1](https://github.com/mumu-lhl/Ciyue/compare/v1.12.0..v1.12.1) - 2025-05-05

### Miscellaneous Chores

- **(build)** fix version code - ([674e5fc](https://github.com/mumu-lhl/Ciyue/commit/674e5fccbde659eefffbc74571207fa4bac7616f)) - Mumulhl
- **(version)** release v1.12.1 - ([24a9085](https://github.com/mumu-lhl/Ciyue/commit/24a90856c8fb6a4a908c60e09cda1e5ed78f4bc9)) - Mumulhl

---
## [1.12.0](https://github.com/mumu-lhl/Ciyue/compare/v1.11.0..v1.12.0) - 2025-05-05

### Bug Fixes

- enable auto-update based on user settings - ([4af008c](https://github.com/mumu-lhl/Ciyue/commit/4af008c642fccd40b0e37f555fb8c25aac34aca6)) - Mumulhl

### Features

- **(icon)** add Windows icon - ([c52dd3c](https://github.com/mumu-lhl/Ciyue/commit/c52dd3c08c86f96fc7c3562859ee471e6d3c7844)) - Mumulhl
- **(translation)** translated using Weblate (Russian) - ([c46c476](https://github.com/mumu-lhl/Ciyue/commit/c46c4766be79d1bd7a16578023b0c2b270346206)) - Xapitonov
- **(translation)** translated using Weblate (Tamil) - ([7e46baa](https://github.com/mumu-lhl/Ciyue/commit/7e46baac37f7d8be695fe28eb9185388a549f9d4)) - தமிழ்நேரம்
- **(translation)** translated using Weblate (Spanish) - ([cc9b38b](https://github.com/mumu-lhl/Ciyue/commit/cc9b38b9afa923fe0e4c2f396a78406636af18fa)) - Adolfo Jayme Barrientos
- **(translation)** added translation using Weblate (Catalan) - ([ed00458](https://github.com/mumu-lhl/Ciyue/commit/ed00458706503d803a4e9c7cb81cdc82a28dd4f8)) - Adolfo Jayme Barrientos
- **(translation)** translated using Weblate (Catalan) - ([f5c49d7](https://github.com/mumu-lhl/Ciyue/commit/f5c49d7ef20d46033e390c12c17fbff52b672325)) - Adolfo Jayme Barrientos
- implement auto update - ([43b1968](https://github.com/mumu-lhl/Ciyue/commit/43b19682d45ca1cb85d1c3d5b3f72716a3b81224)) - Mumulhl

### Miscellaneous Chores

- **(build)** migrate to kts - ([264a1a6](https://github.com/mumu-lhl/Ciyue/commit/264a1a6abfcd333395e74b9012318c2200958a7f)) - Mumulhl
- **(ci)** ensure paths are correctly specified for VitePress deploy - ([ec9816a](https://github.com/mumu-lhl/Ciyue/commit/ec9816af70c1746fc6d34713f1dc119181472b48)) - Mumulhl
- **(ci)** update flutter - ([f9e46c9](https://github.com/mumu-lhl/Ciyue/commit/f9e46c93b18309ec4d0a884ca79448a9be83703e)) - Mumulhl
- **(ci)** fix release - ([581e342](https://github.com/mumu-lhl/Ciyue/commit/581e3420bcf4bd0f34e85f02e71c1e583d408c88)) - Mumulhl
- **(deps)** update - ([ad03c73](https://github.com/mumu-lhl/Ciyue/commit/ad03c7340cac1058a6b5789b2f9df94aeb473a0c)) - Mumulhl
- **(deps)** bump gpt_markdown from 1.0.17 to 1.0.18 - ([0bdff2a](https://github.com/mumu-lhl/Ciyue/commit/0bdff2a7ff18dc86d1a681589db7f19871c6e190)) - dependabot[bot]
- **(deps)** bump vite in /docs in the npm_and_yarn group - ([82221e7](https://github.com/mumu-lhl/Ciyue/commit/82221e78180337dab8c1767c3a1ede7cb40789ff)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.25.2 to 0.25.3 in /docs - ([c34d741](https://github.com/mumu-lhl/Ciyue/commit/c34d7410414283cc7d260123a3b1193a2f8fa176)) - dependabot[bot]
- **(version)** release v1.12.0 - ([db7d8b2](https://github.com/mumu-lhl/Ciyue/commit/db7d8b2d1fc08baa9b49fe203dc7b3838aafec77)) - Mumulhl
- prefer double quotes - ([26dcc4c](https://github.com/mumu-lhl/Ciyue/commit/26dcc4c1843bc831db732c19e168c3776a88284d)) - Mumulhl

### Refactoring

- **(dictionary)** refactor dictionary management - ([aff2377](https://github.com/mumu-lhl/Ciyue/commit/aff23775ebba86a4aa93e78cfa5274e9f5859442)) - Mumulhl
- **(dictionary)** improve state management and simplify dictionary checks - ([a61b5c5](https://github.com/mumu-lhl/Ciyue/commit/a61b5c5a27c13b572c2783086afbea82579c0b85)) - Mumulhl
- **(history)** add HistoryModel - ([e329349](https://github.com/mumu-lhl/Ciyue/commit/e329349e6bd2afc983a5e0990ca780b1c944cfaa)) - Mumulhl
- **(home)** restructure HomeScreen and related components for improved readability and functionality - ([aa8e786](https://github.com/mumu-lhl/Ciyue/commit/aa8e786c42e31075d55390acb5a320a4d440f5c0)) - Mumulhl
- refactor update - ([9713d06](https://github.com/mumu-lhl/Ciyue/commit/9713d06c9f1ecb50c1269bdb82cdbabb34b12e84)) - Mumulhl
- move files to services directory - ([a51ffe1](https://github.com/mumu-lhl/Ciyue/commit/a51ffe1211ca6ec2c719fc2b4c2a96729c570661)) - Mumulhl
- refactor ai.dart - ([5e30372](https://github.com/mumu-lhl/Ciyue/commit/5e303724bf5b4e04df40bad2fbac84b6360e2f94)) - Mumulhl
- move files to directories - ([6d58cf2](https://github.com/mumu-lhl/Ciyue/commit/6d58cf2794debece778820636f8105974d2d4a87)) - Mumulhl
- improve export - ([7278ab9](https://github.com/mumu-lhl/Ciyue/commit/7278ab9c0d9f0f1459bf477d0f7a0c5f3c727b7e)) - Mumulhl
- refactor HomeScreen components - ([d37c878](https://github.com/mumu-lhl/Ciyue/commit/d37c878f3272a5fab9318db0e2a74d052542f03b)) - Mumulhl
- streamline search functionality and improve state management - ([c7953b8](https://github.com/mumu-lhl/Ciyue/commit/c7953b812b333efc8426e4daa591798e1735ff3d)) - Mumulhl

### Style

- format code - ([5aebf76](https://github.com/mumu-lhl/Ciyue/commit/5aebf761d47339cb46e7e0ac101aaa59ba55b67e)) - Mumulhl

---
## [1.11.0](https://github.com/mumu-lhl/Ciyue/compare/v1.10.0..v1.11.0) - 2025-04-19

### Bug Fixes

- **(config)** correct base path in VitePress configuration - ([d0cd1f0](https://github.com/mumu-lhl/Ciyue/commit/d0cd1f051b1abd8050e7faabe246ac26bc28abd3)) - Mumulhl

### Documentation

- **(web)** add web docs - ([771eed7](https://github.com/mumu-lhl/Ciyue/commit/771eed7d0e9181e5227f9d8a1fbda4b59669a3ab)) - Mumulhl

### Features

- **(model)** add SiliconFlow and SiliconFlow China - ([0ee9fc0](https://github.com/mumu-lhl/Ciyue/commit/0ee9fc0b95fe429c2951b9456dac6e90a5704d0f)) - Mumulhl
- **(model)** add Zhipu - ([01be78e](https://github.com/mumu-lhl/Ciyue/commit/01be78e2f42528ede1a0f9788e0c4aaf31d14ea3)) - Mumulhl
- **(model)** add xAI - ([dcf9c60](https://github.com/mumu-lhl/Ciyue/commit/dcf9c6022445769c3847536af0134f48461430b7)) - Mumulhl
- **(translation)** translated using Weblate (Chinese (Simplified Han script)) - ([6c0b955](https://github.com/mumu-lhl/Ciyue/commit/6c0b955d395a491608f0724422e8534a9d3ceffb)) - 何意挽秋風
- **(translation)** translated using Weblate (Chinese (Traditional Han script)) - ([fcbe4a9](https://github.com/mumu-lhl/Ciyue/commit/fcbe4a9bb952ff2b08cc6a6c4e78aabf6f275055)) - 何意挽秋風
- **(ui)** set navigation rail to extended state in wide landscape - ([e043bc8](https://github.com/mumu-lhl/Ciyue/commit/e043bc81f17da238830240367fee00362531054b)) - Integral
- add new AI models to the settings configuration - ([10dcb6f](https://github.com/mumu-lhl/Ciyue/commit/10dcb6f642da4be6e64c0bd80418017607964dda)) - Mumulhl
- delete associated .mdx and .mdd files on dictionary removal for Android - ([2c1e275](https://github.com/mumu-lhl/Ciyue/commit/2c1e275952d1acdb4922d10794c033c30a956d45)) - Mumulhl
- enhance loading dialog with dynamic text updates and refactor state management - ([a95fba1](https://github.com/mumu-lhl/Ciyue/commit/a95fba107dbd15f262ae14f1c042c5a16a0d87c5)) - Mumulhl
- add search bar functionality in word display - ([b499ff8](https://github.com/mumu-lhl/Ciyue/commit/b499ff8584bb3c7af9e38f5740810f7e043c7e42)) - Mumulhl

### Miscellaneous Chores

- **(ci)** update workflows and ignore files for VitePress deployment - ([76432e4](https://github.com/mumu-lhl/Ciyue/commit/76432e44e14fdaf9ea02210e3ecf1087b930f410)) - Mumulhl
- **(ci)** install pnpm - ([4288967](https://github.com/mumu-lhl/Ciyue/commit/4288967a6736a6c93cb34ef0a45c8d9c1b4837d8)) - Mumulhl
- **(ci)** add permissions for workflow - ([760c264](https://github.com/mumu-lhl/Ciyue/commit/760c2643c01b05dd52523c815975fa87608b9413)) - Mumulhl
- **(dependabot)** update configuration for npm package ecosystem - ([7757007](https://github.com/mumu-lhl/Ciyue/commit/7757007869ff52735059e2a7fbee9f5bb26e33d3)) - Mumulhl
- **(deps)** bump flutter_local_notifications from 19.0.0 to 19.1.0 - ([4d13b42](https://github.com/mumu-lhl/Ciyue/commit/4d13b428079a9244aa135dc5901e741bc35f6ffc)) - dependabot[bot]
- **(deps)** bump go_router from 14.8.1 to 15.0.0 - ([576f717](https://github.com/mumu-lhl/Ciyue/commit/576f717984cd6c4d152db00ef570c63c3d36edd4)) - dependabot[bot]
- **(deps-dev)** bump esbuild - ([acba5b3](https://github.com/mumu-lhl/Ciyue/commit/acba5b3905a17af9fc83fa65977869ea5b5fd8ed)) - dependabot[bot]
- **(deps-dev)** bump esbuild from 0.25.0 to 0.25.2 in /docs - ([c32bb8d](https://github.com/mumu-lhl/Ciyue/commit/c32bb8d8ce339002a0c428cffc32cd5e07a441bf)) - dependabot[bot]
- **(version)** release v1.11.0 - ([afb51b8](https://github.com/mumu-lhl/Ciyue/commit/afb51b83f50ec8184e712bb255779d19fb8514e8)) - Mumulhl
- **(vitepress)** add esbuild as a devDependency in package.json - ([8689308](https://github.com/mumu-lhl/Ciyue/commit/868930801ce52fa545bb33da42b52afe18abda22)) - Mumulhl
- exclude directories from analyzer - ([09f055c](https://github.com/mumu-lhl/Ciyue/commit/09f055c52e2feaebaace89ee7ac74537c35089dc)) - Mumulhl
- add .gitignore to exclude node_modules and cache directories - ([b30ab8d](https://github.com/mumu-lhl/Ciyue/commit/b30ab8dc0c06812f4d2a2e21c41c9f44316157b8)) - Mumulhl

### Refactoring

- restructure model provider logic for better clarity and maintainability - ([ba8e6b4](https://github.com/mumu-lhl/Ciyue/commit/ba8e6b4dbf5dee9087e161f3f8a3cf5252c3d528)) - Mumulhl
- enhance AI model management with dynamic provider configuration - ([a9b1eb9](https://github.com/mumu-lhl/Ciyue/commit/a9b1eb9723accf4dc09881a12d5443c2845a1833)) - Mumulhl
- update GeminiProvider API URL handling and improve model selection logic in settings - ([a4352c8](https://github.com/mumu-lhl/Ciyue/commit/a4352c890d4ef4ad9e5c5532078c269874ddbeae)) - Mumulhl
- replace WebviewDisplay with WordDisplay for word detail view - ([12f108e](https://github.com/mumu-lhl/Ciyue/commit/12f108e2374217e01c5068d3c8fbae39052dfc71)) - Mumulhl

---
## [1.10.0](https://github.com/mumu-lhl/Ciyue/compare/v1.9.0..v1.10.0) - 2025-04-13

### Bug Fixes

- **(ui)** instantly update UI when deleting or auto-removing search terms - ([44f0275](https://github.com/mumu-lhl/Ciyue/commit/44f027574753486e6638eb52a1c039099c1a4c3d)) - Mumulhl

### Documentation

- **(README)** add contributing guidelines - ([ad785db](https://github.com/mumu-lhl/Ciyue/commit/ad785db144cfbdcc7541d10643bf67cd989fa706)) - Mumulhl

### Features

- **(translation)** translated using Weblate (Bengali) - ([a2f043b](https://github.com/mumu-lhl/Ciyue/commit/a2f043bb9a3133d72ff3f2aeb4ab0b68c133f357)) - Ekramul Reza
- add TabBar position setting - ([5b3936a](https://github.com/mumu-lhl/Ciyue/commit/5b3936a2b077e3834852cb89e11b9a795b4da80d)) - Mumulhl

### Miscellaneous Chores

- **(ci)** fix release - ([685ef82](https://github.com/mumu-lhl/Ciyue/commit/685ef820061b2368debdf5a9a7645f4bc4476e2e)) - Mumulhl
- **(version)** release v1.10.0 - ([60420ae](https://github.com/mumu-lhl/Ciyue/commit/60420ae8687fecf1c72ace730d9fe80380466927)) - Mumulhl

### Refactoring

- **(ui)** make TabBar horizontally scrollable to prevent tab overflow when there are many dictionaries - ([09ba69d](https://github.com/mumu-lhl/Ciyue/commit/09ba69dfa6198859f14c848b2bd046b936111620)) - Mumulhl
- **(ui)** center align tabs in WebviewDisplay TabBar - ([be6147d](https://github.com/mumu-lhl/Ciyue/commit/be6147d05f396199ffd47a36838f4433076a4655)) - Mumulhl
- **(ui)** reorder TabBarPositionSelector in SettingsScreen - ([9b63e42](https://github.com/mumu-lhl/Ciyue/commit/9b63e4267be7e17c651a685240c7b8f72fc48bbc)) - Mumulhl
- copy files to support path on Android - ([839042e](https://github.com/mumu-lhl/Ciyue/commit/839042e98613bd407cb2b0637f3a28eccd845265)) - Mumulhl

### Style

- format code - ([24cca87](https://github.com/mumu-lhl/Ciyue/commit/24cca874c74b868b85f091dee956869b1811570e)) - Mumulhl

---
## [1.9.0](https://github.com/mumu-lhl/Ciyue/compare/v1.8.0..v1.9.0) - 2025-04-05

### Bug Fixes

- **(focus)** wrap IndexedStack pages with FocusScope to fix restoration - ([67eb625](https://github.com/mumu-lhl/Ciyue/commit/67eb625560fda5fffc64c9ed05c2c55d93267686)) - Mumulhl
- clear history - ([21983fe](https://github.com/mumu-lhl/Ciyue/commit/21983fe785c8ce1fb73b63af25bf8a4735f56bbc)) - Mumulhl
- search bar location, sidebar icon and more options button - ([cb70fac](https://github.com/mumu-lhl/Ciyue/commit/cb70fac156e8fa1015e130eab980c461ca79e32b)) - Mumulhl
- TabBarView - ([76a07c4](https://github.com/mumu-lhl/Ciyue/commit/76a07c439e4095f1b7249c426cdb6ca5e19ca8f8)) - Mumulhl
- catch error before running - ([9989e0f](https://github.com/mumu-lhl/Ciyue/commit/9989e0f11bddde8d3f1d2c34b9adbfe346607fbf)) - Mumulhl
- cannot running app after removing cache - ([4fa7458](https://github.com/mumu-lhl/Ciyue/commit/4fa7458377f62d82fc631ce6909b6c7f46f671df)) - Mumulhl

### Documentation

- add sponsors section to README files - ([c705273](https://github.com/mumu-lhl/Ciyue/commit/c705273938557d2319f2371eb2926f6cb9cc979f)) - Mumulhl

### Features

- **(l10n)** add AI prompt-related localization entries - ([ca62b2e](https://github.com/mumu-lhl/Ciyue/commit/ca62b2e6b0c6b3357a6f92cc0445bf8ed04d982f)) - Mumulhl
- **(language)** support Bengali language (Thanks to Ekramul Reza) - ([5e6f783](https://github.com/mumu-lhl/Ciyue/commit/5e6f783d95fe64fae0ef36067911c0d3c8090064)) - Mumulhl
- **(translation)** translated using Weblate (Sardinian) - ([9793191](https://github.com/mumu-lhl/Ciyue/commit/9793191866bd25431474cb109f2964b041755f33)) - Ajeje Brazorf
- **(translation)** added translation using Weblate (Bengali) - ([41cfd16](https://github.com/mumu-lhl/Ciyue/commit/41cfd1689b863a2ba6143f86e51911fffed85315)) - Ekramul Reza
- **(translation)** translated using Weblate (Bengali) - ([de3311e](https://github.com/mumu-lhl/Ciyue/commit/de3311e942eddcfb633206262728d7b1a8d70bb1)) - Ekramul Reza
- **(translation)** translated using Weblate (Bengali) - ([4741f4e](https://github.com/mumu-lhl/Ciyue/commit/4741f4e403ee74392c50b0729fb95f8387696a86)) - Ekramul Reza
- **(translation)** translated using Weblate (Bengali) - ([3d5e080](https://github.com/mumu-lhl/Ciyue/commit/3d5e0808ded778c5eec8b84e09d26dae224759fa)) - Ekramul Reza
- support navigation rail - ([b2818bb](https://github.com/mumu-lhl/Ciyue/commit/b2818bb8ff0351f11fc6693de46a82aed92c8838)) - Mumulhl
- add error handling and reporting UI before running - ([6629664](https://github.com/mumu-lhl/Ciyue/commit/6629664495c5ea99a6d845ec060b490f83e7a338)) - Mumulhl
- support custom prompts - ([871bfca](https://github.com/mumu-lhl/Ciyue/commit/871bfcae3f6540a2eceec0427d642876cd9b3950)) - Mumulhl

### Miscellaneous Chores

- **(ci)** prevent double zipping of Windows build artifact - ([eaaaaac](https://github.com/mumu-lhl/Ciyue/commit/eaaaaac71e1d05869d46dbc8cec049698fc07011)) - Mumulhl
- **(ci)** prevent double zipping of Linux build artifact - ([e6d6b7a](https://github.com/mumu-lhl/Ciyue/commit/e6d6b7a57046f94cc3d25b6efb2ade017dd8d8f7)) - Mumulhl
- **(ci)** fix linux build - ([b8a3ac0](https://github.com/mumu-lhl/Ciyue/commit/b8a3ac0483d42b993b76b0b19f89831120d5369b)) - Mumulhl
- **(deps)** bump shared_preferences from 2.5.2 to 2.5.3 - ([aff9641](https://github.com/mumu-lhl/Ciyue/commit/aff96410ae50c4c3012d55a61ed997056c97c0ef)) - dependabot[bot]
- **(version)** release v1.9.0 - ([7b3d0aa](https://github.com/mumu-lhl/Ciyue/commit/7b3d0aa2707095859b245978bf2b7642dab0bfb5)) - Mumulhl

### Refactoring

- replace context.select with Consumer - ([5173ef5](https://github.com/mumu-lhl/Ciyue/commit/5173ef5bb91cca89c468fcb4c24f4007eb6a7c35)) - Mumulhl
- constrain maximum width in settings, auto export and dictionary management pages - ([e2ad4b3](https://github.com/mumu-lhl/Ciyue/commit/e2ad4b3e58b336ea3a8336341e3ce1b718eaba73)) - Mumulhl
- add DictManagerModel for managing dictionary groups and integrate with HomeModel - ([a00d707](https://github.com/mumu-lhl/Ciyue/commit/a00d707c78a3266e8c8728230ce4f352768ee4b3)) - Mumulhl
- refactor TextField - ([59aeff0](https://github.com/mumu-lhl/Ciyue/commit/59aeff0e6dc7d7f2e8bf07f35a3e16a5070ebe40)) - Mumulhl

---
## [1.8.0](https://github.com/mumu-lhl/Ciyue/compare/v1.7.0..v1.8.0) - 2025-03-30

### Bug Fixes

- fix remove single history twice - ([b69c342](https://github.com/mumu-lhl/Ciyue/commit/b69c3420120d2aa4e5d7feecfddfd5437409c098)) - Mumulhl

### Features

- **(model)** add Gemini 2.5 Pro - ([5a3638f](https://github.com/mumu-lhl/Ciyue/commit/5a3638f8bc1baf02e8d415482d981a8bcaef1090)) - Mumulhl
- **(translation)** added translation using Weblate (Spanish) - ([809dfca](https://github.com/mumu-lhl/Ciyue/commit/809dfcae38a93b598030f60d5bfe02889cabd897)) - Elías Fuentes
- **(translation)** translated using Weblate (Spanish) - ([b68b2b9](https://github.com/mumu-lhl/Ciyue/commit/b68b2b95d0de18048d4c7ca97fb5678e165dec3b)) - Elías Fuentes
- **(translation)** translated using Weblate (Russian) - ([57e5e43](https://github.com/mumu-lhl/Ciyue/commit/57e5e4366b7b2cf92a465e224d31de09f6914381)) - Xapitonov
- **(translation)** translated using Weblate (Russian) - ([4db47c5](https://github.com/mumu-lhl/Ciyue/commit/4db47c5c8cfb243ad903e37f161f0e33485ed830)) - Xapitonov
- **(translation)** update Spanish localization with new strings - ([379e3e2](https://github.com/mumu-lhl/Ciyue/commit/379e3e249ad45cd81034743510ef0839ec73fa15)) - Mumulhl
- support Spanish - ([aa16dbd](https://github.com/mumu-lhl/Ciyue/commit/aa16dbdb507e69790ee9d7d84836b6e55b5578e6)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v1.8.0 - ([18a4b2c](https://github.com/mumu-lhl/Ciyue/commit/18a4b2ca5b189792b282599cf2ad1c1a67b174e3)) - Mumulhl

### Refactoring

- refactor the code of home - ([eaeb141](https://github.com/mumu-lhl/Ciyue/commit/eaeb141c8cd4932380bea84482744e5ef710e7ad)) - Mumulhl
- refactor main page and history list - ([a332152](https://github.com/mumu-lhl/Ciyue/commit/a3321524b1bc52693604303e8f66bb321f9cd612)) - Mumulhl
- refactor wordbook state management - ([05327ec](https://github.com/mumu-lhl/Ciyue/commit/05327ec6177f983d168fb0dfc044a76458ec8f8e)) - Mumulhl
- streamline variable declarations in AiTranslatePage - ([fea31a7](https://github.com/mumu-lhl/Ciyue/commit/fea31a72d846875b8c311c7493179e6c29a2709b)) - Mumulhl
- improve performance - ([6dd2237](https://github.com/mumu-lhl/Ciyue/commit/6dd2237e350c5a88e0e0be2cefe9dd9ee02454f5)) - Mumulhl
- refactor home state management - ([cdf19d0](https://github.com/mumu-lhl/Ciyue/commit/cdf19d051531a7039c09db3386e1b93b290f1358)) - Mumulhl

### Style

- format code - ([76fdf44](https://github.com/mumu-lhl/Ciyue/commit/76fdf44ec11ace4e473a8b9e722110156dcef19c)) - Mumulhl
- format code - ([b880de1](https://github.com/mumu-lhl/Ciyue/commit/b880de161fc1f3a742eb0bffcc1941812aa83666)) - Mumulhl

---
## [1.7.0](https://github.com/mumu-lhl/Ciyue/compare/v1.6.0..v1.7.0) - 2025-03-23

### Bug Fixes

- open privacy policy - ([f8b488f](https://github.com/mumu-lhl/Ciyue/commit/f8b488f89827111f8dc2899ff8aa9674c2f8f77b)) - Mumulhl
- fix model name - ([0f0cc48](https://github.com/mumu-lhl/Ciyue/commit/0f0cc481477971ec8a00a4154d885113e92365a1)) - Mumulhl
- update translate label to use localization - ([09ee403](https://github.com/mumu-lhl/Ciyue/commit/09ee403dc3a497e27cb6dc22548bbd5f15255d9c)) - Mumulhl
- blank screen when editing title alias of a disabled dict - ([95f41b0](https://github.com/mumu-lhl/Ciyue/commit/95f41b01493d96e55211a9f459ceac65a1079543)) - Mumulhl
- fix importing - ([f002509](https://github.com/mumu-lhl/Ciyue/commit/f0025095466ec864a65bf452c5aae76300dbce4d)) - Mumulhl
- update language labels and adjust AI explain settings - ([324383b](https://github.com/mumu-lhl/Ciyue/commit/324383bdae2e2e3296c648079de77e10c605b965)) - Mumulhl

### Documentation

- update multi-platform support to README - ([89c6b38](https://github.com/mumu-lhl/Ciyue/commit/89c6b38ac23ee6ea2556200868a5931c0372f913)) - Mumulhl
- add GitHub badge to installation section in README files - ([5f713f7](https://github.com/mumu-lhl/Ciyue/commit/5f713f71a9d9dba6e609e0a0ab285837aebb7ee5)) - Mumulhl
- add AI translate feature to README - ([d833b18](https://github.com/mumu-lhl/Ciyue/commit/d833b1818088f535ed0553929ef231c55451aa27)) - Mumulhl
- update README to clarify MDX/MDD support on Linux - ([f91bf20](https://github.com/mumu-lhl/Ciyue/commit/f91bf20aba54661159fc0dc076c2c483bd3cb14e)) - Mumulhl
- add Privacy Policy, Terms and Disclaimer of Service to documentation - ([520b896](https://github.com/mumu-lhl/Ciyue/commit/520b8963a502d9c9883b91db7303758c93b94bf9)) - Mumulhl
- update screenshots - ([3940bcb](https://github.com/mumu-lhl/Ciyue/commit/3940bcb469d08405bde9f355f435c5187edc7a98)) - Mumulhl

### Features

- **(AIExplain)** dynamically set output language based on user settings - ([af088e5](https://github.com/mumu-lhl/Ciyue/commit/af088e5c61b8559cc479881adbb61c4bae424711)) - Mumulhl
- **(l10n)** add auto detect - ([a015c4c](https://github.com/mumu-lhl/Ciyue/commit/a015c4c73aa98fc44e1ce1462fbd1d28d6bb03c1)) - Mumulhl
- **(l10n)** add new translation - ([26bfa79](https://github.com/mumu-lhl/Ciyue/commit/26bfa796384fb3f90d4d39c6032b3dff739ec69b)) - Mumulhl
- **(l10n)** add update-related translations for multiple languages - ([bc1c281](https://github.com/mumu-lhl/Ciyue/commit/bc1c281ba8288e06bc5489747f3432d8acb2c87e)) - Mumulhl
- **(translation)** translated using Weblate (Chinese (Traditional Han script)) - ([5a51678](https://github.com/mumu-lhl/Ciyue/commit/5a51678e51757bfc1396bd7d495c257a60d0ed6d)) - plum7x
- **(translation)** translated using Weblate (English) - ([d93a5f0](https://github.com/mumu-lhl/Ciyue/commit/d93a5f0bc90dc8c01398162ebd88f1f355047080)) - Integral
- **(translation)** translated using Weblate (Chinese (Simplified Han script)) - ([b3e7706](https://github.com/mumu-lhl/Ciyue/commit/b3e770675d3f508dd57a0737728fbb5d2cd2a312)) - Integral
- **(translation)** translated using Weblate (Chinese (Traditional Han script, Hong Kong)) - ([d0f5042](https://github.com/mumu-lhl/Ciyue/commit/d0f50420adf8fb1aa448157f91baf42290c38818)) - Integral
- **(translation)** translated using Weblate (Norwegian Bokmål) - ([6b3044f](https://github.com/mumu-lhl/Ciyue/commit/6b3044fd1ff4f3dc26bc403b974d407154467c8a)) - Integral
- **(translation)** translated using Weblate (Russian) - ([7bdfde2](https://github.com/mumu-lhl/Ciyue/commit/7bdfde2819f2c362b2bf6dccfc54e9cf722e689d)) - Integral
- **(translation)** translated using Weblate (Sardinian) - ([835dbca](https://github.com/mumu-lhl/Ciyue/commit/835dbcab468527280b53ecba9fba6c99d9afd5c1)) - Integral
- **(translation)** translated using Weblate (Tamil) - ([741f7ea](https://github.com/mumu-lhl/Ciyue/commit/741f7ea0dceb5389372b5ce8041fe4e1360aafbf)) - Integral
- **(translation)** translated using Weblate (Persian) - ([2ddabc4](https://github.com/mumu-lhl/Ciyue/commit/2ddabc4c11a8b4e44f366d0ada8da5a48ba1d533)) - Integral
- **(translation)** translated using Weblate (German) - ([48eb51d](https://github.com/mumu-lhl/Ciyue/commit/48eb51d86215ca9c1b259672dbdde58a90c48968)) - Integral
- **(translation)** translated using Weblate (English) - ([cc79d77](https://github.com/mumu-lhl/Ciyue/commit/cc79d773b3117fc6fd2bbe09fb50eb75ce371047)) - Allan Nordhøy
- add AI Settings page - ([971c6ea](https://github.com/mumu-lhl/Ciyue/commit/971c6ea375e4d6fa56ef1736b8d7d09ceb5885af)) - Mumulhl
- implement AI configuration - ([2d00106](https://github.com/mumu-lhl/Ciyue/commit/2d0010653417d777a482e9916a05c758ee498544)) - Mumulhl
- enhance AI model selection with detailed model information - ([e74f3ac](https://github.com/mumu-lhl/Ciyue/commit/e74f3ac4b72cb40e253ac67df708348b80f5c356)) - Mumulhl
- add AI Explain Word settings - ([605497a](https://github.com/mumu-lhl/Ciyue/commit/605497a5f0701140cdafe1f305ab6d8650d170df)) - Mumulhl
- implement AI provider classes for OpenAI and Gemini APIs - ([ff31cf5](https://github.com/mumu-lhl/Ciyue/commit/ff31cf529889e7b538e9feead2cd3b43b1d2efe1)) - Mumulhl
- update OpenAI provider to support compatible API URL and rename class - ([36ddcc3](https://github.com/mumu-lhl/Ciyue/commit/36ddcc32a8ca7636e170c072653d10d413e54353)) - Mumulhl
- add AI translate feature - ([908b767](https://github.com/mumu-lhl/Ciyue/commit/908b767b4b7d2b1a72ff2dcb80df6287dbc13d54)) - Mumulhl
- add Privacy Policy - ([6e7e3fa](https://github.com/mumu-lhl/Ciyue/commit/6e7e3fa9cddb69caec1842944ef442881b3784b9)) - Mumulhl
- add synthetic-package configuration to l10n.yaml - ([5c5dd50](https://github.com/mumu-lhl/Ciyue/commit/5c5dd50f2440059e1ec454d5a5cd11669bcc1c80)) - Mumulhl
- add Terms of Service - ([5e4b282](https://github.com/mumu-lhl/Ciyue/commit/5e4b28217fcf5827318f4f000c71864d1de7ec49)) - Mumulhl
- add more languages in Translate - ([35189a1](https://github.com/mumu-lhl/Ciyue/commit/35189a19b7443f408cb4a6e6bdd616df405ae049)) - Mumulhl
- support Deepseek - ([52984b2](https://github.com/mumu-lhl/Ciyue/commit/52984b280a2d072d9fd740d791f970b9369979c2)) - Mumulhl
- support Authropic - ([c3f5419](https://github.com/mumu-lhl/Ciyue/commit/c3f5419dc5326490794ef5eadb255d4559caaea0)) - Mumulhl
- allow multi-line input for text translation - ([d561011](https://github.com/mumu-lhl/Ciyue/commit/d5610113a1e9513d9a5d0d50f97e062a4216a875)) - Mumulhl
- make markdown widget scrollable - ([45e3184](https://github.com/mumu-lhl/Ciyue/commit/45e31846e5b23f8cd4125c330950ebc6596330dd)) - Mumulhl
- add titles to Privacy Policy and Terms of Service pages - ([0c5bcae](https://github.com/mumu-lhl/Ciyue/commit/0c5bcaebb37289a311c7aaea0acda761a2d92b55)) - Mumulhl
- enable explain word - ([8e455bd](https://github.com/mumu-lhl/Ciyue/commit/8e455bdf1e0005bce96846f7ffe6c58b96b4c30c)) - Mumulhl
- hide the tab when only one dictionary is available - ([e4cd0e0](https://github.com/mumu-lhl/Ciyue/commit/e4cd0e0602c8d4298f22d3ef3320669b0e545a1f)) - Mumulhl
- add AI Explain Word feature - ([90d9416](https://github.com/mumu-lhl/Ciyue/commit/90d9416bc1296714333fbb40e61bb9c5605c4609)) - Mumulhl
- add check for updates functionality in settings - ([f0a0183](https://github.com/mumu-lhl/Ciyue/commit/f0a0183975e85f6648efa8d52320ce6b06648b85)) - Mumulhl
- add option to include prerelease updates in settings - ([2c25149](https://github.com/mumu-lhl/Ciyue/commit/2c25149ee577af574371339902bc82c289334dc7)) - Mumulhl

### Miscellaneous Chores

- **(ci)** add Linux build to workflow - ([a7754e6](https://github.com/mumu-lhl/Ciyue/commit/a7754e69f4cc075c27db4632a768b8ec9677028d)) - Integral
- **(ci)** update flutter version - ([b51d946](https://github.com/mumu-lhl/Ciyue/commit/b51d946ef5ffb77f20958e555a6df99ed7bfc9d3)) - Mumulhl
- **(ci)** fix ci - ([b9bff36](https://github.com/mumu-lhl/Ciyue/commit/b9bff36790ab6b416fe8afa44f4e6df8c15ef54e)) - Mumulhl
- **(ci)** remove redundant localization generation steps from workflows - ([cad997d](https://github.com/mumu-lhl/Ciyue/commit/cad997dc7bd0b461f0a428348de4f0cba8e601bf)) - Mumulhl
- **(ci)** fix ci - ([e7bf648](https://github.com/mumu-lhl/Ciyue/commit/e7bf648a0e74f5c62e115a8af636219c7bdc6c65)) - Mumulhl
- **(deps)** bump drift from 2.25.1 to 2.26.0 - ([0616e0d](https://github.com/mumu-lhl/Ciyue/commit/0616e0d537b9b7b6d90ccb74db89ce5c4b0b12d5)) - dependabot[bot]
- **(deps)** bump flutter_local_notifications from 18.0.1 to 19.0.0 - ([e6a9364](https://github.com/mumu-lhl/Ciyue/commit/e6a936466d95f01cbb3e9b1a8ffd9ededa191ca0)) - dependabot[bot]
- **(deps)** replace flutter_markdown with gpt_markdown - ([717feef](https://github.com/mumu-lhl/Ciyue/commit/717feef68e970994a7473910fe556141814acdf2)) - Mumulhl
- **(version)** release v1.7.0-beta.1 - ([58ef274](https://github.com/mumu-lhl/Ciyue/commit/58ef27417fd32ab06a9858f6080ab6a45d5cfd0c)) - Mumulhl
- **(version)** release v1.7.0 - ([2571f4d](https://github.com/mumu-lhl/Ciyue/commit/2571f4d05fbc6119670fc1942d59f0abf778e022)) - Mumulhl
- update package versions and sha256 checksums in pubspec.lock - ([5f7b305](https://github.com/mumu-lhl/Ciyue/commit/5f7b305f1da4e9e20a8f2b0d80d6499cc43283de)) - Mumulhl
- update pubspec.lock and l10n - ([d3a1c69](https://github.com/mumu-lhl/Ciyue/commit/d3a1c69d33d2cc1096f5e4cd568c3a2078e3de95)) - Mumulhl
- add generated files .gitignore - ([b67670b](https://github.com/mumu-lhl/Ciyue/commit/b67670b6e66c398f31bbfd958c7380c3df3efcc7)) - Mumulhl
- add flutter_local_notifications_windows to FFI plugin list - ([0a62e7c](https://github.com/mumu-lhl/Ciyue/commit/0a62e7c6674f28046a16a4186be34d3b95c11fe5)) - Mumulhl
- update package description to include Windows/Linux support - ([b0ecb0b](https://github.com/mumu-lhl/Ciyue/commit/b0ecb0b85cf102343ff423814e6a124db753e816)) - Mumulhl

### Refactoring

- **(ui)** improve layout of privacy policy page for better readability - ([ad1b4a9](https://github.com/mumu-lhl/Ciyue/commit/ad1b4a9ed71183df8b3ff4a14b0b2c37e0f1d90b)) - Mumulhl
- **(ui)** center and constrain layout of AI Translate page for improved presentation - ([02d40b0](https://github.com/mumu-lhl/Ciyue/commit/02d40b0478fe84a21418b7d855d88f88f2fc662c)) - Mumulhl
- move files to settings directory - ([c862c7d](https://github.com/mumu-lhl/Ciyue/commit/c862c7d66130daedb6b803ff4aa6770025cc9d2c)) - Mumulhl
- update default model in AI provider config - ([cb1eb04](https://github.com/mumu-lhl/Ciyue/commit/cb1eb045dfa0bfbe10caa6018a01b01ea8497ff4)) - Mumulhl
- refactor AI provider initialization and translate languages - ([c8d5216](https://github.com/mumu-lhl/Ciyue/commit/c8d5216a448a933bc44b8f544b66951838a6724b)) - Mumulhl
- disable ai explain word switch - ([b548366](https://github.com/mumu-lhl/Ciyue/commit/b54836622888411716c85176bba7f185ad99c31a)) - Mumulhl
- keep AiTranslatePage state - ([cfee517](https://github.com/mumu-lhl/Ciyue/commit/cfee517abedb193ebebfd881523ba7c757d0e43e)) - Mumulhl
- update input handling to use TextEditingController for translation - ([321ef49](https://github.com/mumu-lhl/Ciyue/commit/321ef49dcf472247e540058716b09cc477a48e4c)) - Mumulhl
- move _isRichOutput variable declaration to the top level - ([23b44b1](https://github.com/mumu-lhl/Ciyue/commit/23b44b1272153a44989c1a22b58d7398064d5069)) - Mumulhl

### Style

- format code - ([f672327](https://github.com/mumu-lhl/Ciyue/commit/f672327356f6130e31a7a30a36346872263ff2bc)) - Mumulhl
- format code - ([f0ef90e](https://github.com/mumu-lhl/Ciyue/commit/f0ef90ecd0340de70e454a6ece789d0fcd56a31f)) - Mumulhl
- format code - ([e16b801](https://github.com/mumu-lhl/Ciyue/commit/e16b801090e9a05813d62552b7660860957b2d07)) - Mumulhl
- format code - ([c1d93e0](https://github.com/mumu-lhl/Ciyue/commit/c1d93e0c2f1ad8f3befa1aea6a228ef1f8523688)) - Mumulhl

---
## [1.6.0](https://github.com/mumu-lhl/Ciyue/compare/v1.5.0..v1.6.0) - 2025-03-09

### Bug Fixes

- fix word's date in wordbook - ([382d01d](https://github.com/mumu-lhl/Ciyue/commit/382d01d3bf2192e7946a49e18f3af73b8dcf5a55)) - Mumulhl
- filter duplicate search results - ([dcb6a1c](https://github.com/mumu-lhl/Ciyue/commit/dcb6a1ceead81de7a012cab001df8b4ee70cf460)) - Mumulhl
- fix Sardinian - ([6595f51](https://github.com/mumu-lhl/Ciyue/commit/6595f51dbd490f9e89a45193c7e8c8ec00c47f48)) - Mumulhl

### Miscellaneous Chores

- **(deps)** bump path from 1.9.0 to 1.9.1 - ([2c63401](https://github.com/mumu-lhl/Ciyue/commit/2c63401124852ba1cd869e24238ebeaac14e1ff3)) - dependabot[bot]
- **(deps)** bump package_info_plus from 8.2.1 to 8.3.0 - ([367e739](https://github.com/mumu-lhl/Ciyue/commit/367e7390bfdf682740730a7f016caa51cdab46b3)) - dependabot[bot]
- **(deps)** bump go_router from 14.8.0 to 14.8.1 - ([b0aa59c](https://github.com/mumu-lhl/Ciyue/commit/b0aa59c5e7c064ba9837d760743664c64bfcdf62)) - dependabot[bot]
- **(deps)** downgrade path package - ([7e07a16](https://github.com/mumu-lhl/Ciyue/commit/7e07a16e52e52cf286700055ee2f3ddfbd1e95a7)) - Mumulhl
- **(version)** release v1.6.0 - ([6037740](https://github.com/mumu-lhl/Ciyue/commit/60377406a179b1eef1b606e6f9b8222eb5c40935)) - Mumulhl

### Refactoring

- **(ui)** refactor dynamic color - ([3f11fa8](https://github.com/mumu-lhl/Ciyue/commit/3f11fa88a7ced05dd0588054c6ae0b41f32cea19)) - Mumulhl
- update class name - ([1ec4d3a](https://github.com/mumu-lhl/Ciyue/commit/1ec4d3acae876a5efe8cb38cbaa71067c6ef67a7)) - Mumulhl
- show more recommended dictionaries - ([b2278da](https://github.com/mumu-lhl/Ciyue/commit/b2278daaf2db71241ce11978b0c59fbba9aac5f0)) - Mumulhl

### Tests

- fix schema test - ([ed7c681](https://github.com/mumu-lhl/Ciyue/commit/ed7c681bda08e30151a95cbd0fa5f103ba3cea2d)) - Mumulhl

---
## [1.5.0](https://github.com/mumu-lhl/Ciyue/compare/v1.4.0..v1.5.0) - 2025-03-02

### Bug Fixes

- context menu search doesn't work with capitalized word - ([bb8bb55](https://github.com/mumu-lhl/Ciyue/commit/bb8bb5569adbc27b167a07a701a35d1e820cd9ba)) - Mumulhl
- fix sort with date filtering - ([7b813c1](https://github.com/mumu-lhl/Ciyue/commit/7b813c149a7da4050868ae626ece76ddbf76314e)) - Mumulhl

### Features

- **(i10n)** finish i10n - ([d6562c0](https://github.com/mumu-lhl/Ciyue/commit/d6562c0ede691f46d03d60959226a76f20f2331b)) - Mumulhl
- **(ui)** group settings - ([d8e7399](https://github.com/mumu-lhl/Ciyue/commit/d8e7399696e4122c9eb15ef0b678dfacd1e3ceea)) - Mumulhl
- add words to the wordbook with the date - ([56bbd0b](https://github.com/mumu-lhl/Ciyue/commit/56bbd0bb025b322575088d9d9568ff303a3115f0)) - Mumulhl
- show date of words - ([732e277](https://github.com/mumu-lhl/Ciyue/commit/732e277f2eabf96e064a6273799ce46ef6deecba)) - Mumulhl
- allow selecting date for filtering words - ([d2d4679](https://github.com/mumu-lhl/Ciyue/commit/d2d46795757822d412cc90d75f70f02e30620cb3)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v1.5.0 - ([4e9a882](https://github.com/mumu-lhl/Ciyue/commit/4e9a88220ebbaffa5007003db9216797d008125a)) - Mumulhl
- add shared_preferences to devtools - ([3ea4827](https://github.com/mumu-lhl/Ciyue/commit/3ea4827501200caeb634634bf6f6f798895f708c)) - Mumulhl

### Refactoring

- **(ui)** improve ui - ([3ae0548](https://github.com/mumu-lhl/Ciyue/commit/3ae05483a936d894c32359c89d63a8a85099d772)) - Mumulhl
- rename file and class - ([becc956](https://github.com/mumu-lhl/Ciyue/commit/becc95692f49fcd880f54cd6b1982f7c6a8b337b)) - Mumulhl
- improve performance - ([c49bac8](https://github.com/mumu-lhl/Ciyue/commit/c49bac87a48088da8269a3951e84997865c9aea2)) - Mumulhl

### Style

- format code - ([432cdd4](https://github.com/mumu-lhl/Ciyue/commit/432cdd40452c16bc5c09f41230a07029d7a36b6e)) - Mumulhl

---
## [1.4.0](https://github.com/mumu-lhl/Ciyue/compare/v1.3.1..v1.4.0) - 2025-02-23

### Bug Fixes

- handle empty values in tagsOrder parsing - ([8ba2c8e](https://github.com/mumu-lhl/Ciyue/commit/8ba2c8ede1deb3ca16cfb04eabfcff7ef254e698)) - Mumulhl
- check for existing tags during initialization - ([d7d0af3](https://github.com/mumu-lhl/Ciyue/commit/d7d0af3488fa48b8343f91535c3fb22f387f434b)) - Mumulhl
- fix long press on dictionary card non-selected - ([b62c911](https://github.com/mumu-lhl/Ciyue/commit/b62c911cf75e726d0d82c4702148a8aacfc50e6a)) - Mumulhl
- fix escape string in dictionary title - ([abbd274](https://github.com/mumu-lhl/Ciyue/commit/abbd2745484a8d4a0e5cf2d53919092c7c067a0b)) - Mumulhl
- display title when title in header is empty string - ([18f6692](https://github.com/mumu-lhl/Ciyue/commit/18f6692adcf5891e1e3f8aa4e61c777cc22345c7)) - Mumulhl

### Documentation

- **(README)** add Discord server link to README - ([2013cdf](https://github.com/mumu-lhl/Ciyue/commit/2013cdfdc4aa2210c96cbf7459c02b9f876ccec8)) - Mumulhl
- **(README)** fix typo - ([7efa873](https://github.com/mumu-lhl/Ciyue/commit/7efa873e56ef29614f89e70481a5837acae8607b)) - Mumulhl

### Features

- support selecting tags for adding words to wordbook at home page - ([3af1a3b](https://github.com/mumu-lhl/Ciyue/commit/3af1a3b058ab85c45006080585fda5432f649b4c)) - Mumulhl
- add dictionary groups localization for multiple languages - ([e664960](https://github.com/mumu-lhl/Ciyue/commit/e6649606d18769eb0d510ab16f4e1ccfb635c9e8)) - Mumulhl
- add Discord link - ([91ed205](https://github.com/mumu-lhl/Ciyue/commit/91ed20531ac5cf036a02a5ead03bf386ad078676)) - Mumulhl

### Miscellaneous Chores

- **(deps)** bump path from 1.9.0 to 1.9.1 - ([c6beb76](https://github.com/mumu-lhl/Ciyue/commit/c6beb7602606e3fef87c6558d839f60f7703a648)) - dependabot[bot]
- **(deps)** bump shared_preferences from 2.5.1 to 2.5.2 - ([b8c1ac6](https://github.com/mumu-lhl/Ciyue/commit/b8c1ac6ceb7e0a34b0e9d7de1998d910dc3aaf3e)) - dependabot[bot]
- **(deps)** bump test from 1.25.8 to 1.25.15 - ([097f481](https://github.com/mumu-lhl/Ciyue/commit/097f481ba5f28806d6708d52b4355cc65deba26b)) - dependabot[bot]
- **(deps)** bump drift from 2.25.0 to 2.25.1 - ([e58e811](https://github.com/mumu-lhl/Ciyue/commit/e58e8119ad55a07d40a8622a91fb98008bc8c6c0)) - dependabot[bot]
- **(deps)** bump build_runner from 2.4.14 to 2.4.15 - ([25a91ca](https://github.com/mumu-lhl/Ciyue/commit/25a91caee4c2a9c24d98b88a935cf666c858de70)) - dependabot[bot]
- **(deps)** downgrade dependencies in pubspec.lock and pubspec.yaml - ([32ceecf](https://github.com/mumu-lhl/Ciyue/commit/32ceecf9e4d92fd5a9a931fdb1ff3f929fa80378)) - Mumulhl
- **(version)** release v1.4.0 - ([9539133](https://github.com/mumu-lhl/Ciyue/commit/9539133e90daf3ce5164e6bcb311d1e69f517972)) - Mumulhl

### Refactoring

- **(ui)** Ink Well animation with rounded corners - ([3d11791](https://github.com/mumu-lhl/Ciyue/commit/3d11791e149ff96d5c10a705e688f37b1866f0e8)) - Mumulhl
- remove useless comment - ([fee2c57](https://github.com/mumu-lhl/Ciyue/commit/fee2c57ec414aa4f89605ebb6f163b5398d3b9dd)) - Mumulhl
- simplify code - ([d58a760](https://github.com/mumu-lhl/Ciyue/commit/d58a7604d8592195978b677d4aa31616dbeaa655)) - Mumulhl
- don't show not found dictionaries defaultly - ([9e3421e](https://github.com/mumu-lhl/Ciyue/commit/9e3421eabf406826030199577832bb615f77361b)) - Mumulhl

### Revert

- "Merge pull request #178 from mumu-lhl/fix-171" - ([cc4e4db](https://github.com/mumu-lhl/Ciyue/commit/cc4e4dbf1942dc8df8d170cceb1892da6d1378d5)) - Mumulhl

### Style

- format code - ([589161e](https://github.com/mumu-lhl/Ciyue/commit/589161e580908a492ff12bcccf95b457b684d46a)) - Mumulhl
- improve search bar padding and update home page list item layout - ([3482f5a](https://github.com/mumu-lhl/Ciyue/commit/3482f5a4a77e99a3c956bd592b7dce360bc989eb)) - Mirpri
- format code - ([86ff393](https://github.com/mumu-lhl/Ciyue/commit/86ff393a62a206781711357dc4e53f97afaa2f9f)) - Mumulhl
- format code - ([14cb465](https://github.com/mumu-lhl/Ciyue/commit/14cb465be4a1ff7ef225af196c167c1842a0e746)) - Mumulhl
- add comment - ([216332e](https://github.com/mumu-lhl/Ciyue/commit/216332e7b0e55169daa99e9df627c7d9ee7a3e58)) - Mumulhl

---
## [1.3.1](https://github.com/mumu-lhl/Ciyue/compare/v1.3.0..v1.3.1) - 2025-02-16

### Bug Fixes

- handle empty values in tags order parsing - ([78be19c](https://github.com/mumu-lhl/Ciyue/commit/78be19c3908d7fa9cc66566206997f943e96a33e)) - Mumulhl
- optimize word addition logic - ([6c6f035](https://github.com/mumu-lhl/Ciyue/commit/6c6f035eae7965e92551f4e080e4901e582197c4)) - Mumulhl

### Miscellaneous Chores

- **(deps)** update package_info_plus and timezone versions - ([fd2b7a2](https://github.com/mumu-lhl/Ciyue/commit/fd2b7a26a6d4d7f99ab60622abed5740ee862543)) - Mumulhl
- **(deps)** bump drift from 2.24.0 to 2.25.0 - ([430f69b](https://github.com/mumu-lhl/Ciyue/commit/430f69bd99e249bc06269a4700945e7694247ad8)) - dependabot[bot]
- **(deps)** bump package_info_plus from 8.2.0 to 8.2.1 - ([c17d963](https://github.com/mumu-lhl/Ciyue/commit/c17d96325b96f2b22c0bbb123cc5a117ed2b50aa)) - dependabot[bot]
- **(deps)** bump go_router from 14.7.2 to 14.8.0 - ([6187b96](https://github.com/mumu-lhl/Ciyue/commit/6187b96234a3c5c6b9c0a983e97eb202eb778bd1)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.25.0 to 2.25.2 - ([1bb0d5c](https://github.com/mumu-lhl/Ciyue/commit/1bb0d5c52147f9fd35dabfc56024b64a0ffd24dd)) - dependabot[bot]
- **(version)** bump version to 1.3.1 - ([e18ad36](https://github.com/mumu-lhl/Ciyue/commit/e18ad3687d708f4fca856535cc41e7a6b5df2a04)) - Mumulhl
- add memory-bank directory to .gitignore - ([9238c54](https://github.com/mumu-lhl/Ciyue/commit/9238c540df9454288104bc2332a6c4709af24cd6)) - Mumulhl

### Refactoring

- don't show empty text when tags is valid - ([fe8b904](https://github.com/mumu-lhl/Ciyue/commit/fe8b9042de82996e2292ef70306c8c896293ea3a)) - Mumulhl

---
## [1.3.0](https://github.com/mumu-lhl/Ciyue/compare/v1.2.0..v1.3.0) - 2025-02-07

### Bug Fixes

- fix deleting dictionary - ([ed277a0](https://github.com/mumu-lhl/Ciyue/commit/ed277a0e12d9b12e63f2e460738a0ee55c6fa22f)) - Mumulhl
- fix export feature on Windows - ([faef218](https://github.com/mumu-lhl/Ciyue/commit/faef218f58c879e19f631c30856f8bdd1f433138)) - Mumulhl
- fix auto export feature on Windows - ([424c968](https://github.com/mumu-lhl/Ciyue/commit/424c968a3928baab0d3ac8a022b667e653ff14f5)) - Mumulhl
- show bottom search bar on wrongly screens - ([900c8fd](https://github.com/mumu-lhl/Ciyue/commit/900c8fdcb6a0f10ed9f8e6c2c9cbc093c712a5c1)) - Mumulhl
- show more options button - ([4194f64](https://github.com/mumu-lhl/Ciyue/commit/4194f64491c2f653575fbf7302f76bd5bd66bbc0)) - Mumulhl

### Features

- disable SecureScreen on Windows - ([ce385bc](https://github.com/mumu-lhl/Ciyue/commit/ce385bc5d66f8bbdf548fe90cc0c6a74c06cca46)) - Mumulhl
- allow edit word when views word from process text - ([8e6c697](https://github.com/mumu-lhl/Ciyue/commit/8e6c69727ae65ae424316ae31cd6653517e0a847)) - Mumulhl
- enable autofocus on search field when a word is provided - ([81e67cd](https://github.com/mumu-lhl/Ciyue/commit/81e67cd671c941971a288f5f44cb66c4678d8292)) - Mumulhl
- add German and Sardinian language options to settings - ([5ce23d8](https://github.com/mumu-lhl/Ciyue/commit/5ce23d86fc2e66ae7cbc2891aa0f6f8d524aa2a0)) - Mumulhl
- add notification for searching fastly - ([717f2e4](https://github.com/mumu-lhl/Ciyue/commit/717f2e4d086ed2f2e1a893ab82e3e2faa7231d44)) - Mumulhl
- add more options button switch - ([d5e8c9a](https://github.com/mumu-lhl/Ciyue/commit/d5e8c9a9037157de00e9cb3326fea0e0d55a51ee)) - Mumulhl
- add title alias - ([214e01d](https://github.com/mumu-lhl/Ciyue/commit/214e01d94ed9f0ff5e26604e7ee8bb7acd222204)) - Mumulhl
- add option to skip tagged words in word book - ([cd0fd41](https://github.com/mumu-lhl/Ciyue/commit/cd0fd4157ebb0ddd2c934d1f13371858e0266c9d)) - Mumulhl
- add option to switch show not found words - ([75e33ca](https://github.com/mumu-lhl/Ciyue/commit/75e33ca81b9a21c8ed7db35c7fe92927da6ec5c7)) - Mumulhl

### Miscellaneous Chores

- **(ci)** update flutter version - ([fb47435](https://github.com/mumu-lhl/Ciyue/commit/fb4743532a130667fd706ed8cf9170dfd37f0b5d)) - Mumulhl
- **(version)** bump version to 1.3.0 - ([a5b5ab2](https://github.com/mumu-lhl/Ciyue/commit/a5b5ab285b7b90788c146856df535694b6f46094)) - Mumulhl

### Refactoring

- improve title alias handling - ([f6804cf](https://github.com/mumu-lhl/Ciyue/commit/f6804cf63c2c71f7e8eaf04204c81ebd23943b9c)) - Mumulhl

### Style

- format code - ([2540667](https://github.com/mumu-lhl/Ciyue/commit/25406679e16f1d62859e30ec35c932eb0fddf6e4)) - Mumulhl
- format code - ([bdeae82](https://github.com/mumu-lhl/Ciyue/commit/bdeae82d1e38347680f620ddee8af4a4e05ac871)) - Mumulhl
- format code - ([c2214a5](https://github.com/mumu-lhl/Ciyue/commit/c2214a59fd4f99ea9110b5219c3d5eb589db7d5a)) - Mumulhl
- format code - ([baccc83](https://github.com/mumu-lhl/Ciyue/commit/baccc83b5893d172c1bb26ba0d42facc77011db7)) - Mumulhl
- format code - ([f71d157](https://github.com/mumu-lhl/Ciyue/commit/f71d157a01a115c561dfc4d1b2074cc279f2c7fc)) - Mumulhl
- format code - ([acb84f5](https://github.com/mumu-lhl/Ciyue/commit/acb84f5b6ed01b685cb86b568d1a08befd33c0b2)) - Mumulhl
- format code - ([4624fa4](https://github.com/mumu-lhl/Ciyue/commit/4624fa49b4ad6bf0074b824229f98745dc4dfd35)) - Mumulhl

---
## [1.2.0](https://github.com/mumu-lhl/Ciyue/compare/v1.1.0..v1.2.0) - 2025-02-01

### Bug Fixes

- Anti-Screenshots become ineffective every time Ciyue is reopened - ([b138ac1](https://github.com/mumu-lhl/Ciyue/commit/b138ac1d9726741579612bdfe92c566ca18be781)) - Mumulhl
- fix name - ([977e3e4](https://github.com/mumu-lhl/Ciyue/commit/977e3e480e9df5dc4a9b9114db3b7d5fea10cd79)) - Mumulhl
- fix update button in manage dictionaries page - ([e2d8570](https://github.com/mumu-lhl/Ciyue/commit/e2d85705615c63a103ee70f2898dd42c067c3f29)) - Mumulhl
- disable scroll on TabBarView in WebviewDisplay - ([6787fa1](https://github.com/mumu-lhl/Ciyue/commit/6787fa1ba343b92a919994b1f51ee84afd74df22)) - Mumulhl

### Features

- **(localization)** update German localization strings and remove unused metadata - ([865cf93](https://github.com/mumu-lhl/Ciyue/commit/865cf93f64255914498d66e9c8abe48b2e158561)) - Mumulhl
- support windows - ([ba7a931](https://github.com/mumu-lhl/Ciyue/commit/ba7a93134081b985ab0076022504d337068c7f61)) - Mumulhl
- implement HTTP server for Windows and update webview handling - ([8ddae57](https://github.com/mumu-lhl/Ciyue/commit/8ddae57eecbc316bb4c1c1b7272324d787f9c5ac)) - Mumulhl
- update Flutter workflows for windows and remove deprecated PR workflow - ([b1b6526](https://github.com/mumu-lhl/Ciyue/commit/b1b6526eda37bfcf42f68cf084c75466b922cf3d)) - Mumulhl
- update flutter_tts dependency to use git source - ([f2aa173](https://github.com/mumu-lhl/Ciyue/commit/f2aa1735b5b29778f9d5f131202045814d760b42)) - Mumulhl
- add search bar location setting - ([a89da00](https://github.com/mumu-lhl/Ciyue/commit/a89da00602b9bf9f5c4b25eeab94e4d298d9ad60)) - Mumulhl
- add sidebar icon toggle - ([20930e3](https://github.com/mumu-lhl/Ciyue/commit/20930e3ed838b7950e679e65dbebe6e6c87af499)) - Mumulhl
- implement dismissible history items - ([05d2d16](https://github.com/mumu-lhl/Ciyue/commit/05d2d16287f3b20845f399e92ce1a96c1d26ac3d)) - Mumulhl

### Miscellaneous Chores

- **(ci)** upload windows zip - ([c466158](https://github.com/mumu-lhl/Ciyue/commit/c466158272070187f41fb0c9ef5f687d74a31888)) - Mumulhl
- **(ci)** add Windows build to release workflow - ([54bfba2](https://github.com/mumu-lhl/Ciyue/commit/54bfba26da5d118bbeac5ff9384e5642ec0d658e)) - Mumulhl
- **(ci)** include Ciyue.zip in release artifacts - ([95406fc](https://github.com/mumu-lhl/Ciyue/commit/95406fc826fa37aa1d3d58dfbbcf1949209d6f5e)) - Mumulhl
- **(ci)** fix release - ([a919852](https://github.com/mumu-lhl/Ciyue/commit/a9198528564fd8bcaed785ffd0c021f92f92feb6)) - Mumulhl
- **(ci)** add release permissions - ([cd9335d](https://github.com/mumu-lhl/Ciyue/commit/cd9335de0271730339275c45a9b42d5d1791f72a)) - Mumulhl
- **(ci)** update artifact paths in release workflow - ([f7e174f](https://github.com/mumu-lhl/Ciyue/commit/f7e174fbf5fb5da55c115927c74e2343151092ef)) - Mumulhl
- **(ci)** update artifact paths in release workflow - ([7dad755](https://github.com/mumu-lhl/Ciyue/commit/7dad755a80b0688dd78a5655ad173f137b8a647a)) - Mumulhl
- **(ci)** fix windows upload - ([5b3ecfb](https://github.com/mumu-lhl/Ciyue/commit/5b3ecfb8eafa616e764d13835142f0434e8af5f2)) - Mumulhl
- **(deps)** update - ([7b069cf](https://github.com/mumu-lhl/Ciyue/commit/7b069cfcf2fecf9d37e61b5eb6243595ab8041b4)) - Mumulhl
- **(version)** release v1.2.0-beta.1 - ([f9dd89c](https://github.com/mumu-lhl/Ciyue/commit/f9dd89c27cc387363b891d0df694f3212f8b0b8a)) - Mumulhl
- **(version)** release v1.2.0 - ([8fced32](https://github.com/mumu-lhl/Ciyue/commit/8fced32a859229583c92a94748441212b8e9bc43)) - Mumulhl

### Refactoring

- **(wordbook)** improve layout - ([63dc42f](https://github.com/mumu-lhl/Ciyue/commit/63dc42fd8627e868bc53482d1b3ce1eedbc3cd9c)) - Mumulhl
- remove useless code - ([189f5db](https://github.com/mumu-lhl/Ciyue/commit/189f5db1f7f2e03f59f7d3e8df769245576c65a8)) - Mumulhl
- update search bar location labels in multiple languages - ([3c4000a](https://github.com/mumu-lhl/Ciyue/commit/3c4000a2c5483ac2145929c81766d71e5077b2e9)) - Mumulhl
- change database directory on Desktop - ([a16b12b](https://github.com/mumu-lhl/Ciyue/commit/a16b12b9b4296835f5531ea9c818bd13c282d61c)) - Mumulhl

### Style

- format code - ([fe471af](https://github.com/mumu-lhl/Ciyue/commit/fe471af3f099a42ecc3cdc83388280fbad6dc1ed)) - Mumulhl
- format code - ([e954746](https://github.com/mumu-lhl/Ciyue/commit/e9547467125e279ec96d765419611496d511a56a)) - Mumulhl
- format code - ([ba90cd2](https://github.com/mumu-lhl/Ciyue/commit/ba90cd2cd467671ae67e9fe3cc67e780709e78ba)) - Mumulhl
- format code - ([8930dae](https://github.com/mumu-lhl/Ciyue/commit/8930dae0466d9e580bbfcf77e275a5569b375242)) - Mumulhl
- format code - ([1b3b4cd](https://github.com/mumu-lhl/Ciyue/commit/1b3b4cdd60e7278a74860a3e9d04b77e4a75c9e3)) - Mumulhl

---
## [1.1.0](https://github.com/mumu-lhl/Ciyue/compare/v1.0.0..v1.1.0) - 2025-01-29

### Features

- **(translation)** added translation using Weblate (German) - ([e96d306](https://github.com/mumu-lhl/Ciyue/commit/e96d306ec5bd1eed4cd1e2e022c209cc0c42db3f)) - Jean-Luc Tibaux
- **(translation)** translated using Weblate (German) - ([abed181](https://github.com/mumu-lhl/Ciyue/commit/abed181f93c8dd7c7d1cf3ca6e87b6a065504c32)) - Jean-Luc Tibaux
- add sponsor - ([be735bf](https://github.com/mumu-lhl/Ciyue/commit/be735bf5da1b0fab744f88b1217222a647f8969c)) - Mumulhl
- add auto remove search word feature - ([dd28da4](https://github.com/mumu-lhl/Ciyue/commit/dd28da442ed8dfc79c02f588960ee0e3ba7d67d0)) - Mumulhl
- handle removal of missing dictionary files - ([f2b91b1](https://github.com/mumu-lhl/Ciyue/commit/f2b91b165ec176218e63cca37cce2fcf42542629)) - Mumulhl
- implement tag ordering - ([67f9234](https://github.com/mumu-lhl/Ciyue/commit/67f923465e08d5882d8f300ebc72cbf53396b5bc)) - Mumulhl
- migrate SharedPreferences to SharedPreferencesWithCache - ([99380b0](https://github.com/mumu-lhl/Ciyue/commit/99380b0eff0a74b376497e1a4799f342819d23bb)) - Mumulhl
- add secure screen feature - ([9e171e7](https://github.com/mumu-lhl/Ciyue/commit/9e171e7c55ba7a7229d68b2a434b3e9448969128)) - Mumulhl

### Miscellaneous Chores

- **(deps)** update - ([0550afe](https://github.com/mumu-lhl/Ciyue/commit/0550afe7036a54c268d02ad459e1207d844b3d86)) - Mumulhl
- **(version)** bump version to 1.1.0-beta.1 - ([0152528](https://github.com/mumu-lhl/Ciyue/commit/01525286f566e0f831dfc327797384e929fad1ee)) - Mumulhl
- **(version)** release v1.1.0 - ([20ec396](https://github.com/mumu-lhl/Ciyue/commit/20ec39682afeb4ea5357a474d037128f9f186251)) - Mumulhl
- Add .aider* to gitignore - ([be77cd2](https://github.com/mumu-lhl/Ciyue/commit/be77cd2d9a8fa827d5ad611d6d2a249ddb797fd9)) - Mumulhl

### Refactoring

- refactor TagListDialog - ([8fff5fc](https://github.com/mumu-lhl/Ciyue/commit/8fff5fc5561bd93085146e266e435dd98a88da89)) - Mumulhl

### Style

- format code - ([b0bdb28](https://github.com/mumu-lhl/Ciyue/commit/b0bdb2894bcc169e373710747e2fc6727bdbde49)) - Mumulhl

---
## [1.0.0](https://github.com/mumu-lhl/Ciyue/compare/v0.16.0..v1.0.0) - 2025-01-23

### Bug Fixes

- fix unselect dictionary - ([f1a16ed](https://github.com/mumu-lhl/Ciyue/commit/f1a16ed86917f25de5a486a27b4e12ba0d7c4e39)) - Mumulhl
- fix wordbook - ([3fdd522](https://github.com/mumu-lhl/Ciyue/commit/3fdd52246ff0d41e07425cba5081c16c3c2a53fc)) - Mumulhl
- fix sort dictionaries - ([1d9be71](https://github.com/mumu-lhl/Ciyue/commit/1d9be71af19bf089677c6d061fc4e35466e0610f)) - Mumulhl
- fix sort dictionaries - ([fa1d2fa](https://github.com/mumu-lhl/Ciyue/commit/fa1d2fa5719cf817b9c0623429d2d9e8ea2f903b)) - Mumulhl
- fix drawer - ([35a55f5](https://github.com/mumu-lhl/Ciyue/commit/35a55f54325872a5c738a7eb531e568b68f708de)) - Mumulhl
- fix l10n - ([83ed02b](https://github.com/mumu-lhl/Ciyue/commit/83ed02b4c29745e94c15b2ff866dc5c4de554691)) - Mumulhl
- export workbook - ([2eeeb1b](https://github.com/mumu-lhl/Ciyue/commit/2eeeb1b48d8d3ecdc9655a038b21d42e2a4bd10c)) - Mumulhl
- import wordbook - ([5f0c0a7](https://github.com/mumu-lhl/Ciyue/commit/5f0c0a7e53e770b514cdc6fb786fc30ea6ea43f3)) - Mumulhl
- auto export feature - ([6d583ee](https://github.com/mumu-lhl/Ciyue/commit/6d583ee4eb40c091afb900f33c744b2b6508055b)) - Mumulhl

### Documentation

- update README.md and metadata - ([50316d1](https://github.com/mumu-lhl/Ciyue/commit/50316d1a70b1e99b50026ae7e0c87d453a6f7a11)) - Mumulhl

### Features

- **(localization)** add default and manage groups translations - ([e4bdc7a](https://github.com/mumu-lhl/Ciyue/commit/e4bdc7a88d71292860df6a4b34abc165e90ea727)) - Mumulhl
- **(translation)** translated using Weblate (Persian) - ([805de30](https://github.com/mumu-lhl/Ciyue/commit/805de3023db7c10b304e3e3827c90bd7ff88bdce)) - Mo
- support mutiple dictionaries bugly - ([4577245](https://github.com/mumu-lhl/Ciyue/commit/45772459a9d2d3a5038d5f688402c5ba77d237a9)) - Mumulhl
- support multiple dictionaries in searching and displaying - ([b99470c](https://github.com/mumu-lhl/Ciyue/commit/b99470cd61c4f6527065cd82cdf75012a671fbca)) - Mumulhl
- support settings for mutiple dictionaries - ([a12633d](https://github.com/mumu-lhl/Ciyue/commit/a12633dceb16faed090f1e10d4cf2e5b9980568b)) - Mumulhl
- look up history - ([fdaa3a8](https://github.com/mumu-lhl/Ciyue/commit/fdaa3a85c32f5478b5cb4a11faf8b3a5d961bb05)) - Mumulhl
- look up history (#101) - ([4affaec](https://github.com/mumu-lhl/Ciyue/commit/4affaecdcd03f035206bd29e5fa30a98f9a0abbd)) - Mumulhl
- group dictionaries - ([9944dd6](https://github.com/mumu-lhl/Ciyue/commit/9944dd6e45ec2fe25f69251453029d6d560c0e76)) - Mumulhl
- implement group bugly - ([7589015](https://github.com/mumu-lhl/Ciyue/commit/7589015c6a86848450f1b785b79fec4b4cd5726f)) - Mumulhl
- implement group fully - ([2ad1e42](https://github.com/mumu-lhl/Ciyue/commit/2ad1e422a7ecccd8bff47f5f1caa9390f4757358)) - Mumulhl
- finish group dictionaries - ([9502310](https://github.com/mumu-lhl/Ciyue/commit/9502310f48f0b50ac1c21e67a7a980426f323e28)) - Mumulhl
- remove external storage permission - ([ccdfec9](https://github.com/mumu-lhl/Ciyue/commit/ccdfec9cf6b727a634e955059ff1ec35c75d430c)) - Mumulhl
- add update button - ([7da3688](https://github.com/mumu-lhl/Ciyue/commit/7da36886c783db60bf5f4c8e6456bd4fd3f75e6e)) - Mumulhl
- remove announcement - ([794f920](https://github.com/mumu-lhl/Ciyue/commit/794f920e7c5a8f397d748487fbcbd43fcc0dd1c8)) - Mumulhl
- add loading dialog when adding dictionaries - ([a5b2110](https://github.com/mumu-lhl/Ciyue/commit/a5b211065dfdd8e6c8c264ddacf5066e5a891264)) - Mumulhl
- add properties page - ([b53ecf8](https://github.com/mumu-lhl/Ciyue/commit/b53ecf8248e0e496c8b4759a685fa9235bc02e71)) - Mumulhl
- add title and total number of entries to localization files - ([f3debf9](https://github.com/mumu-lhl/Ciyue/commit/f3debf9173e4c890ac347292238042cd73aa22e9)) - Mumulhl

### Miscellaneous Chores

- **(build)** reduce apk size - ([20e1ba9](https://github.com/mumu-lhl/Ciyue/commit/20e1ba903101ee3609c68f02b113321a926a6a28)) - Mumulhl
- **(ci)** fix ci - ([e1bb757](https://github.com/mumu-lhl/Ciyue/commit/e1bb757749820ed3e525a3325520dda246e27129)) - Mumulhl
- **(ci)** fix apt install - ([7785644](https://github.com/mumu-lhl/Ciyue/commit/77856442f5394591beabfda25c664be3cf7b1d9a)) - Mumulhl
- **(ci)** install libsqlite3-dev - ([525ad29](https://github.com/mumu-lhl/Ciyue/commit/525ad29ef818b911a83d5d01b35a0f283e963933)) - Mumulhl
- **(ci)** update flutter version - ([946018b](https://github.com/mumu-lhl/Ciyue/commit/946018b69d6499357223153f492eb7069d76e6d3)) - Mumulhl
- **(deps)** bump drift from 2.23.0 to 2.23.1 - ([128de43](https://github.com/mumu-lhl/Ciyue/commit/128de4353351e6cff306e07e1661996699f7c199)) - dependabot[bot]
- **(deps)** bump shared_preferences from 2.3.4 to 2.3.5 - ([1c5604a](https://github.com/mumu-lhl/Ciyue/commit/1c5604ae76f4a0cc4951a5632cfed72ff1536d08)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.23.0 to 2.23.1 - ([a4043a9](https://github.com/mumu-lhl/Ciyue/commit/a4043a9001932f2ab4cff4b5baa532d7ded0591c)) - dependabot[bot]
- **(deps)** bump go_router from 14.6.2 to 14.6.3 - ([6d4771c](https://github.com/mumu-lhl/Ciyue/commit/6d4771c99749eb7869519a792b380ab1a095bc01)) - dependabot[bot]
- **(deps)** update - ([3e921eb](https://github.com/mumu-lhl/Ciyue/commit/3e921eb1a2ac205f66b11ad31c49efa93b8a261d)) - Mumulhl
- **(deps)** bump flutter_launcher_icons from 0.14.2 to 0.14.3 - ([f3e8d8f](https://github.com/mumu-lhl/Ciyue/commit/f3e8d8f3b0e9b76b383de49caa65b8358b50e1e2)) - dependabot[bot]
- **(version)** release v1.0.0-alpha.1 - ([56861f5](https://github.com/mumu-lhl/Ciyue/commit/56861f539dcddd73667376ed00922ff78d90670e)) - Mumulhl
- **(version)** release v1.0.0-alpha.2 - ([0fded17](https://github.com/mumu-lhl/Ciyue/commit/0fded17694a65fe1936858df28364ecc2b79c147)) - Mumulhl
- **(version)** release v1.0.0-alpha.3 - ([214c1f9](https://github.com/mumu-lhl/Ciyue/commit/214c1f94da4ea6a23c87c59a193e8fa98131f7eb)) - Mumulhl
- **(version)** release v1.0.0-beta.1 - ([ce6b054](https://github.com/mumu-lhl/Ciyue/commit/ce6b054c615ad57fd7388d8ff9ba01914981808b)) - Mumulhl
- **(version)** release v1.0.0-beta.2 - ([70f783f](https://github.com/mumu-lhl/Ciyue/commit/70f783f965cd436fd20356a69ed806d89bf8b0ac)) - Mumulhl
- **(version)** release v1.0.0-beta.3 - ([5a4cee5](https://github.com/mumu-lhl/Ciyue/commit/5a4cee568a013ad731ba63249e2db72e4ee4656f)) - Mumulhl
- **(version)** release v1.0.0-beta.4 - ([44969f0](https://github.com/mumu-lhl/Ciyue/commit/44969f0c9bab2ab899fac57fe5cd10d2a3da90b0)) - Mumulhl
- **(version)** release v1.0.0 - ([48c7cab](https://github.com/mumu-lhl/Ciyue/commit/48c7cab238a21cfeafcbd53735e4e19e0fe2bf67)) - Mumulhl
- remove external storage permission - ([7833b14](https://github.com/mumu-lhl/Ciyue/commit/7833b145901340d3a54f0963653cd5f2bcbfcf83)) - Mumulhl
- update AGP - ([2da10e0](https://github.com/mumu-lhl/Ciyue/commit/2da10e0815246eab88fedc6d404ca3cc6cd17d08)) - Mumulhl
- bump copyright year - ([367a39b](https://github.com/mumu-lhl/Ciyue/commit/367a39ba29524605489bc2e5bd9563e9fba94213)) - Mumulhl
- update Flutter version to 3.27.3 in release workflow - ([0d25ccb](https://github.com/mumu-lhl/Ciyue/commit/0d25ccb42f62c658dea23063dcd54f2f768119fd)) - Mumulhl

### Refactoring

- **(database)** refactor database - ([e656ce7](https://github.com/mumu-lhl/Ciyue/commit/e656ce7dcf36cfc36b1ff1c7c5b2d14ac21cf357)) - Mumulhl
- refactor database - ([766f2fe](https://github.com/mumu-lhl/Ciyue/commit/766f2fef3a6e2722a9e5b82820503e35fe1a07c2)) - Mumulhl
- remove unused codes - ([15ea1f7](https://github.com/mumu-lhl/Ciyue/commit/15ea1f72dbaf79681a976a979398c282487eb449)) - Mumulhl

### Style

- format - ([b10eace](https://github.com/mumu-lhl/Ciyue/commit/b10eaceabdb3479f2350fffc03f3be812b4ca3d5)) - Mumulhl
- format code - ([1bc13bd](https://github.com/mumu-lhl/Ciyue/commit/1bc13bd918b2360bc2ce22d776cf92fa96f993ab)) - Mumulhl
- format code - ([93b2adf](https://github.com/mumu-lhl/Ciyue/commit/93b2adf0a0ab640dad82c16e1887e34882293f27)) - Mumulhl
- format code - ([ef003f0](https://github.com/mumu-lhl/Ciyue/commit/ef003f0b421a30161e880552cdc9c3b780b19299)) - Mumulhl
- format code - ([9d8c1f8](https://github.com/mumu-lhl/Ciyue/commit/9d8c1f8a191c5e8aea82ebd525ab1c3ab34747f7)) - Mumulhl
- format code - ([ecc56ec](https://github.com/mumu-lhl/Ciyue/commit/ecc56ece703cffb4a52ca1331bbb5885db2ce35a)) - Mumulhl

---
## [0.16.0](https://github.com/mumu-lhl/Ciyue/compare/v0.15.1..v0.16.0) - 2025-01-01

### Features

- **(language)** add Persian in language selector - ([37589be](https://github.com/mumu-lhl/Ciyue/commit/37589bec4a18254761efdec2bcb09e83184b5b01)) - Mumulhl
- **(translation)** translated using Weblate (Sardinian) - ([29aea63](https://github.com/mumu-lhl/Ciyue/commit/29aea63545527c1866a3dbf0580bade5421b43e9)) - Ajeje Brazorf
- **(translation)** added translation using Weblate (Persian) - ([f065cbb](https://github.com/mumu-lhl/Ciyue/commit/f065cbbe934b19e1c1ade885c1545656297f5c09)) - Mo
- **(translation)** translated using Weblate (Persian) - ([a1be096](https://github.com/mumu-lhl/Ciyue/commit/a1be09631bf4a90d2581e52b2b25a4d85bb56d2c)) - Mo
- **(translation)** translated using Weblate (Russian) - ([6e024a2](https://github.com/mumu-lhl/Ciyue/commit/6e024a294a7d64f273981a3b168b85005f88da3e)) - Xapitonov

### Miscellaneous Chores

- **(deps)** bump drift_dev from 2.22.1 to 2.23.0 (#97) - ([668a5d5](https://github.com/mumu-lhl/Ciyue/commit/668a5d513978622ba0ed8e3266ff93003ba83722)) - dependabot[bot]
- **(deps)** bump flutter_tts from 4.2.0 to 4.2.1 (#98) - ([fc6b4e9](https://github.com/mumu-lhl/Ciyue/commit/fc6b4e97ced9d2cfc04b69c1341aa081fa514655)) - dependabot[bot]
- **(deps)** bump drift_flutter from 0.2.3 to 0.2.4 (#100) - ([330a4b9](https://github.com/mumu-lhl/Ciyue/commit/330a4b92aa40ff1a338f269d29d36c6e0ebf880c)) - dependabot[bot]
- **(version)** release v0.16.0 - ([8ec59bf](https://github.com/mumu-lhl/Ciyue/commit/8ec59bfb16de3e0d926f77db6ed2160dd0881028)) - Mumulhl

---
## [0.15.1](https://github.com/mumu-lhl/Ciyue/compare/v0.15.0..v0.15.1) - 2024-12-22

### Miscellaneous Chores

- **(ci)** update flutter version - ([b93d6a3](https://github.com/mumu-lhl/Ciyue/commit/b93d6a3a49c128b7d1986a78da6979a8d1318450)) - Mumulhl
- **(deps)** bump build_runner from 2.4.13 to 2.4.14 (#91) - ([45e1290](https://github.com/mumu-lhl/Ciyue/commit/45e1290f125e5d3c26efa6b4e79e5f2375011b1c)) - dependabot[bot]
- **(deps)** bump shared_preferences from 2.3.3 to 2.3.4 (#92) - ([c79bb61](https://github.com/mumu-lhl/Ciyue/commit/c79bb618af8b1dae175e43e37667cab753956aad)) - dependabot[bot]
- **(deps)** bump drift_flutter from 0.2.2 to 0.2.3 (#93) - ([59c8ca5](https://github.com/mumu-lhl/Ciyue/commit/59c8ca5f966eb94ebe017a5c2ae00517fd56fe6d)) - dependabot[bot]
- **(version)** release v0.15.1 - ([cbaa41d](https://github.com/mumu-lhl/Ciyue/commit/cbaa41d7ed8be4cd4d38f3cb35b92415cfae8a62)) - Mumulhl

### Refactoring

- ignore space in the end in the search bar - ([03b8966](https://github.com/mumu-lhl/Ciyue/commit/03b896656e14af0efb1b072bf8473cc656fc3364)) - Mumulhl
- refactor manage dictionaries code - ([b812f7a](https://github.com/mumu-lhl/Ciyue/commit/b812f7af8a342a5aa134331c51f123a22fc46568)) - Mumulhl

---
## [0.15.0](https://github.com/mumu-lhl/Ciyue/compare/v0.14.0..v0.15.0) - 2024-12-15

### Features

- **(translation)** added translation using Weblate (Tamil) - ([ea6786b](https://github.com/mumu-lhl/Ciyue/commit/ea6786b820f1486f45804bff61c82aca98d3227c)) - தமிழ்நேரம்
- **(translation)** translated using Weblate (Tamil) - ([f2043ad](https://github.com/mumu-lhl/Ciyue/commit/f2043ad666ad7c78150ca2137d09d31c6b165fb3)) - தமிழ்நேரம்
- **(translation)** add Tamil language - ([f00ebce](https://github.com/mumu-lhl/Ciyue/commit/f00ebce056cde51b259f4ab804fd7869bbec10e6)) - Mumulhl

### Miscellaneous Chores

- **(ci)** update flutter version - ([a844d36](https://github.com/mumu-lhl/Ciyue/commit/a844d36e610bd68c181c55c87d05e8fb0893168c)) - Mumulhl
- **(ci)** update flutter version - ([c8fc5f6](https://github.com/mumu-lhl/Ciyue/commit/c8fc5f6619f1a877058331d95b1f2b3bd852eb78)) - Mumulhl
- **(deps)** bump test from 1.25.7 to 1.25.8 (#86) - ([a9a644c](https://github.com/mumu-lhl/Ciyue/commit/a9a644c222d348e0f58ecc6aa632e4dacf4129f2)) - dependabot[bot]
- **(deps)** bump device_info_plus from 11.1.1 to 11.2.0 (#85) - ([c2b9a5c](https://github.com/mumu-lhl/Ciyue/commit/c2b9a5c3d4a17089d8517c5d39610b949ba9736f)) - dependabot[bot]
- **(deps)** bump package_info_plus from 8.1.1 to 8.1.2 (#84) - ([1691ad2](https://github.com/mumu-lhl/Ciyue/commit/1691ad21dd37abcc862259c3ef4484fd35d27cbf)) - dependabot[bot]
- **(version)** release v0.15.0 - ([3e383ba](https://github.com/mumu-lhl/Ciyue/commit/3e383ba8c4b1908b213367cf1c2a48fa70bd7418)) - Mumulhl

---
## [0.14.0](https://github.com/mumu-lhl/Ciyue/compare/v0.13.1..v0.14.0) - 2024-12-08

### Features

- notice users the announcement of update - ([b235997](https://github.com/mumu-lhl/Ciyue/commit/b235997526f9c69f8b01c5c6b307119bc47fbc7f)) - Mumulhl

### Miscellaneous Chores

- **(ci)** modify the cron of the thread locker - ([c7858c7](https://github.com/mumu-lhl/Ciyue/commit/c7858c7f7decb12ae9ebb54e32f681a7497b4f8a)) - Mumulhl
- **(deps)** bump drift from 2.21.0 to 2.22.1 (#70) - ([6382f9d](https://github.com/mumu-lhl/Ciyue/commit/6382f9db68a215c8b3082900fa35e0c80ab65f6b)) - dependabot[bot]
- **(deps)** bump drift_flutter from 0.2.1 to 0.2.2 (#71) - ([7d93618](https://github.com/mumu-lhl/Ciyue/commit/7d93618c95721d296eea57898b57a9309b0a2c3b)) - dependabot[bot]
- **(deps)** bump flutter_launcher_icons from 0.14.1 to 0.14.2 (#75) - ([34c9484](https://github.com/mumu-lhl/Ciyue/commit/34c9484bd1bf73495e0b5526fee8d11e0d0fad3b)) - dependabot[bot]
- **(deps)** bump go_router from 14.6.1 to 14.6.2 (#76) - ([8956e09](https://github.com/mumu-lhl/Ciyue/commit/8956e0962ec1973b8794c878a85d2243bc9e2b3c)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.22.0 to 2.22.1 (#77) - ([f892345](https://github.com/mumu-lhl/Ciyue/commit/f892345c5703508c79cc7a1f7d38aea958d99a5a)) - dependabot[bot]
- **(deps)** update - ([da53695](https://github.com/mumu-lhl/Ciyue/commit/da53695c2fa06c269456a4b13bf95d08f0779fc7)) - Mumulhl
- **(version)** release v0.14.0 - ([068e4ab](https://github.com/mumu-lhl/Ciyue/commit/068e4ab32c8df6363ef447e216831f03ca09e490)) - Mumulhl

### Refactoring

- `Dict` class - ([90b0173](https://github.com/mumu-lhl/Ciyue/commit/90b0173ee8a01480961ae332e0fc9fc7c4ac5bb8)) - Mumulhl

### Tests

- fix import - ([e89418d](https://github.com/mumu-lhl/Ciyue/commit/e89418d988920cc395752ae3532f535ec91ba4d9)) - Mumulhl
- fix import package - ([cc4cb0c](https://github.com/mumu-lhl/Ciyue/commit/cc4cb0c47ed71fb70f4537ee04bb8ad70fdf7059)) - Mumulhl
- fix migration import - ([0ab306e](https://github.com/mumu-lhl/Ciyue/commit/0ab306e2a9f8b9b193df4cbfed08a51c422148b0)) - Mumulhl

---
## [0.13.1](https://github.com/mumu-lhl/Ciyue/compare/v0.13.0..v0.13.1) - 2024-12-01

### Miscellaneous Chores

- **(deps)** bump go_router from 14.6.0 to 14.6.1 (#63) - ([c420a74](https://github.com/mumu-lhl/Ciyue/commit/c420a74d15f5d8a7288101781d556aca7f915a1a)) - dependabot[bot]
- **(deps)** remove useless dependent - ([63c8f8c](https://github.com/mumu-lhl/Ciyue/commit/63c8f8cae9c54abf129ebf2ca18355cda419cbf5)) - Mumulhl
- **(translation)** translated using Weblate (Sardinian) (#62) - ([3afb036](https://github.com/mumu-lhl/Ciyue/commit/3afb03638a0ec872e3f0b008500136b919fa665d)) - Weblate (bot)
- **(version)** release v0.13.1 - ([a0512ca](https://github.com/mumu-lhl/Ciyue/commit/a0512caafe16a1a0d5450cbc10e0ab64850d5b39)) - Mumulhl
- configuring automatically generated release notes (#66) - ([316fe4a](https://github.com/mumu-lhl/Ciyue/commit/316fe4a6ec3c165ee778aa7419bb0ea5c026ff49)) - Mumulhl
- disable generating release changelog by git-cliff - ([f33d701](https://github.com/mumu-lhl/Ciyue/commit/f33d7012e8119a01e689d9789463bf0d500c28b7)) - Mumulhl

### Refactoring

- display no result when search word not in the dict (#65) - ([c49c224](https://github.com/mumu-lhl/Ciyue/commit/c49c22432c07de739413cb2a0443f3172102f187)) - Mumulhl
- refactor path - ([c215604](https://github.com/mumu-lhl/Ciyue/commit/c2156043dfd81c58aee4fd75467cb5c5972338a8)) - Mumulhl
- refactor settings - ([ba08d6d](https://github.com/mumu-lhl/Ciyue/commit/ba08d6d5cce1bc199975020c0b02c6350ccc7f3d)) - Mumulhl
- webview display - ([5adffbe](https://github.com/mumu-lhl/Ciyue/commit/5adffbeb18820925a8d4115aa7d9076dcee6fd76)) - Mumulhl

---
## [0.13.0](https://github.com/mumu-lhl/Ciyue/compare/v0.12.0..v0.13.0) - 2024-11-24

### Features

- support share text menu (#60) - ([a61f863](https://github.com/mumu-lhl/Ciyue/commit/a61f86345b31ed3c387cb84b2fcd4b9787102813)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.13.0 - ([2bc2157](https://github.com/mumu-lhl/Ciyue/commit/2bc2157b5ff0e1143897f603783424a858929abe)) - Mumulhl
- create FUNDING.yml - ([bb23ca1](https://github.com/mumu-lhl/Ciyue/commit/bb23ca1a386420739dc30a07c5778151c498e093)) - Mumulhl

---
## [0.12.0](https://github.com/mumu-lhl/Ciyue/compare/v0.11.2..v0.12.0) - 2024-11-16

### Features

- support context menu (#55) - ([043c8a3](https://github.com/mumu-lhl/Ciyue/commit/043c8a3dcc299f7ee22044b38a1002279f2f2c78)) - Mumulhl

### Miscellaneous Chores

- **(deps)** bump shared_preferences from 2.3.2 to 2.3.3 (#47) - ([4a43577](https://github.com/mumu-lhl/Ciyue/commit/4a43577cd3506b07921dc2ddc1865aa4091df398)) - dependabot[bot]
- **(deps)** bump package_info_plus from 8.1.0 to 8.1.1 (#48) - ([9ed4eae](https://github.com/mumu-lhl/Ciyue/commit/9ed4eae9223d797072591af74248540da94f3f2c)) - dependabot[bot]
- **(deps)** bump flutter_tts from 4.0.2 to 4.1.0 (#50) - ([9820df4](https://github.com/mumu-lhl/Ciyue/commit/9820df4bebb62062624b152b8b16a0deb53b96ee)) - dependabot[bot]
- **(deps)** bump go_router from 14.3.0 to 14.6.0 (#53) - ([c4dac51](https://github.com/mumu-lhl/Ciyue/commit/c4dac51bbdad39167233573d352c70d463079fbd)) - dependabot[bot]
- **(deps)** bump device_info_plus from 11.1.0 to 11.1.1 (#51) - ([a1935be](https://github.com/mumu-lhl/Ciyue/commit/a1935be5dff7c681796724761a069b674ecfadfa)) - dependabot[bot]
- **(deps)** bump flutter_tts from 4.1.0 to 4.2.0 (#54) - ([58d95d2](https://github.com/mumu-lhl/Ciyue/commit/58d95d2e307076cb473a7ea83dc0c6d508610ff8)) - dependabot[bot]
- **(deps)** update - ([c252820](https://github.com/mumu-lhl/Ciyue/commit/c2528202f09ffc67a74c09d5a82340dd867ad2ef)) - Mumulhl
- **(version)** release v0.12.0 - ([a4814df](https://github.com/mumu-lhl/Ciyue/commit/a4814df45c6b10eafb47a9b27c8d69f1b92cc194)) - Mumulhl

### Refactoring

- order wordbook (#56) - ([d9e6cf6](https://github.com/mumu-lhl/Ciyue/commit/d9e6cf672ef3ab0ff43dfa7d503807682c38e0fb)) - Mumulhl
- reduce code - ([047dd2c](https://github.com/mumu-lhl/Ciyue/commit/047dd2c8ae4656919a52db0d92f414110116a7cd)) - Mumulhl

### Style

- new icon and remove splash screen (#57) - ([28302b3](https://github.com/mumu-lhl/Ciyue/commit/28302b386628601f5dda57323f82ba9642569537)) - Mumulhl

---
## [0.11.2](https://github.com/mumu-lhl/Ciyue/compare/v0.11.1..v0.11.2) - 2024-11-10

### Bug Fixes

- **(ui)** refresh instantly after adding tag - ([e56e072](https://github.com/mumu-lhl/Ciyue/commit/e56e0722c72e4bdd4f5e97d405856e52c91d2b1a)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.11.2 - ([6d930f7](https://github.com/mumu-lhl/Ciyue/commit/6d930f73f6297fa660783d10318e2bd8b4f93694)) - Mumulhl

### Refactoring

- refactor dialog - ([a7f3aff](https://github.com/mumu-lhl/Ciyue/commit/a7f3aff19a6cdc140cc5ea23199e2fb03db6b370)) - Mumulhl

---
## [0.11.1](https://github.com/mumu-lhl/Ciyue/compare/v0.11.0..v0.11.1) - 2024-11-09

### Bug Fixes

- **(build)** remove `DependencyInfoBlock` - ([b191834](https://github.com/mumu-lhl/Ciyue/commit/b191834e33466de1c68e0f7da8ff3046b01918ed)) - Mumulhl

### Miscellaneous Chores

- **(translation)** translations update from Hosted Weblate (#44) - ([7b7eff9](https://github.com/mumu-lhl/Ciyue/commit/7b7eff98ffe413aebf97ce697e13f244848ebbb4)) - Weblate (bot)
- **(version)** update to v0.11.1 - ([527ff5e](https://github.com/mumu-lhl/Ciyue/commit/527ff5ec427b9cc494e252bfc3c22de455393a28)) - Mumulhl

---
## [0.11.0](https://github.com/mumu-lhl/Ciyue/compare/v0.10.1..v0.11.0) - 2024-11-01

### Features

- **(language)** support Русский - ([239ac59](https://github.com/mumu-lhl/Ciyue/commit/239ac597097d6bc944a720abbc396a760852f149)) - Mumulhl
- tag word in wordbook (#42) - ([d9f7242](https://github.com/mumu-lhl/Ciyue/commit/d9f72420c88e9c8b2c4d7ca41fa05b5936b44d4e)) - Mumulhl

### Miscellaneous Chores

- **(ci)** add test - ([cfba288](https://github.com/mumu-lhl/Ciyue/commit/cfba288782a80b9b1a06bad36c67633f2235039e)) - Mumulhl
- **(deps)** bump drift_dev from 2.21.1 to 2.21.2 (#39) - ([4e0d327](https://github.com/mumu-lhl/Ciyue/commit/4e0d3279fb242f334fd7cdac7f6076776730144d)) - dependabot[bot]
- **(deps)** update - ([54b9bd4](https://github.com/mumu-lhl/Ciyue/commit/54b9bd4f20347f731f7195b76d8524bc2bad797a)) - Mumulhl
- **(deps)** update - ([038b813](https://github.com/mumu-lhl/Ciyue/commit/038b813c27958477501746ff06c51a41f79a66b9)) - Mumulhl
- **(version)** update to v0.11.0 - ([8e5c6cc](https://github.com/mumu-lhl/Ciyue/commit/8e5c6ccb35e8a8d6d10b233a1cdc95391e4163ce)) - Mumulhl

### Refactoring

- **(database)** refactor migration - ([90ea7a3](https://github.com/mumu-lhl/Ciyue/commit/90ea7a336cdbdfb64ce5bb11c8c9a1409034b594)) - Mumulhl

---
## [0.10.1](https://github.com/mumu-lhl/Ciyue/compare/v0.10.0..v0.10.1) - 2024-10-27

### Miscellaneous Chores

- **(deps)** bump flutter_native_splash from 2.4.1 to 2.4.2 (#36) - ([3c19293](https://github.com/mumu-lhl/Ciyue/commit/3c19293089bb39e1aa9e45e0141d3d37bd07fba9)) - dependabot[bot]
- **(deps)** update - ([6940076](https://github.com/mumu-lhl/Ciyue/commit/6940076786178f77bc33757198adda46d01079a8)) - Mumulhl
- **(deps)** update - ([e358127](https://github.com/mumu-lhl/Ciyue/commit/e358127dce1bf78a0d7d180613013e021ec3b6d4)) - Mumulhl
- **(version)** update to v0.10.1 - ([00d584d](https://github.com/mumu-lhl/Ciyue/commit/00d584daa89524aad82d07e154b5dc7d271a69c6)) - Mumulhl
- modify abi codes - ([b959e62](https://github.com/mumu-lhl/Ciyue/commit/b959e62c28f279eba5e8b251efde09b50a062078)) - Mumulhl

---
## [0.10.0](https://github.com/mumu-lhl/Ciyue/compare/v0.9.0..v0.10.0) - 2024-10-20

### Bug Fixes

- fix adding dictionary - ([c553fda](https://github.com/mumu-lhl/Ciyue/commit/c553fdad4433b83dab2decc98c3732291730ae4a)) - Mumulhl
- fix no search result after switching bottom destination - ([61cbbde](https://github.com/mumu-lhl/Ciyue/commit/61cbbde3a0e4face79078dbc7b0fc083847d762a)) - Mumulhl

### Features

- scan in mutiple paths - ([b1fe716](https://github.com/mumu-lhl/Ciyue/commit/b1fe7163c73687d6645ff67624abd0911cec0b21)) - Mumulhl
- auto export - ([a53ee9b](https://github.com/mumu-lhl/Ciyue/commit/a53ee9b844c55e9e3f1575ace2cda425de383ab3)) - Mumulhl

### Miscellaneous Chores

- **(ci)** disable build appbundle for release - ([92279a2](https://github.com/mumu-lhl/Ciyue/commit/92279a2eb00bb44a9c5cb8139475e41c26b64b5e)) - Mumulhl
- **(deps)** update - ([2ebc6ba](https://github.com/mumu-lhl/Ciyue/commit/2ebc6ba7f58333400f74f034c7471dd4682cc835)) - Mumulhl
- **(deps)** bump mime from 1.0.6 to 2.0.0 (#31) - ([93d53a3](https://github.com/mumu-lhl/Ciyue/commit/93d53a30c9e943436f65fcc69ef1a921e3c8d85b)) - dependabot[bot]
- **(deps)** bump go_router from 14.2.9 to 14.3.0 (#30) - ([0f99fc2](https://github.com/mumu-lhl/Ciyue/commit/0f99fc2602b124056d50f78d579c222309b70d8a)) - dependabot[bot]
- **(deps)** update - ([08ba2fc](https://github.com/mumu-lhl/Ciyue/commit/08ba2fce4ea88076cddd50134cec4c588fa9cc24)) - Mumulhl
- **(deps)** update - ([c2e92d8](https://github.com/mumu-lhl/Ciyue/commit/c2e92d8fa5da477d2ac469eef65fe43949b5f585)) - Mumulhl
- **(version)** update to v0.10.0 - ([16fb8e6](https://github.com/mumu-lhl/Ciyue/commit/16fb8e6124757cb322d9c86d200498926c565377)) - Mumulhl
- regenerate g.dart files - ([ceb8e5f](https://github.com/mumu-lhl/Ciyue/commit/ceb8e5fd9c75904e30e188b9af241b19084ad17f)) - Mumulhl

### Refactoring

- refactor code - ([b9a413e](https://github.com/mumu-lhl/Ciyue/commit/b9a413ef5f75b972e569b74ab39200320399747b)) - Mumulhl
- display empty in workbook screen when there is no dictionary - ([8d69ae8](https://github.com/mumu-lhl/Ciyue/commit/8d69ae862432f1bf197539492f96a7c2d9e6bc47)) - Mumulhl

### Style

- fix typo - ([40ce9b5](https://github.com/mumu-lhl/Ciyue/commit/40ce9b5f69f747324d14cd151fe8216f7bb34c9e)) - Mumulhl
- finish l10n - ([65c9fd0](https://github.com/mumu-lhl/Ciyue/commit/65c9fd0e33612eeb7c446a275ec30a7a2bb93d18)) - Mumulhl

---
## [0.9.0](https://github.com/mumu-lhl/Ciyue/compare/v0.8.3..v0.9.0) - 2024-10-03

### Bug Fixes

- fix read resource if resource is not in mdd - ([99b8ef5](https://github.com/mumu-lhl/Ciyue/commit/99b8ef5f1e99235fff125848192ce3f6a3993bba)) - Mumulhl
- fix entry url for encoded url - ([c9f7fda](https://github.com/mumu-lhl/Ciyue/commit/c9f7fda30b080b5b3c0ccde5f1702b2f277d8153)) - Mumulhl
- fix description display - ([f2e9e66](https://github.com/mumu-lhl/Ciyue/commit/f2e9e669979264eca5ebe73bdf1608879a7fd8af)) - Mumulhl

### Documentation

- **(readme)** add get it on obtainium - ([3b8acd8](https://github.com/mumu-lhl/Ciyue/commit/3b8acd8b61e8b0f8dc2e2ea7bd655a2b8847f590)) - Mumulhl
- **(readme)** update img alt - ([2e8c781](https://github.com/mumu-lhl/Ciyue/commit/2e8c781a5f52b095045580273c6f77deb4d9c768)) - Mumulhl

### Features

- add export and import to wordbook (#25) - ([47fca75](https://github.com/mumu-lhl/Ciyue/commit/47fca75635dcb93ed0c9ed0ab680467ba8646fed)) - Mumulhl
- add viewing description to manage dictionaries - ([bf74358](https://github.com/mumu-lhl/Ciyue/commit/bf74358f716cb6b40d5aa5e870a5cb1a30178ca9)) - Mumulhl
- support scan dictionaries under a path - ([0ac77a2](https://github.com/mumu-lhl/Ciyue/commit/0ac77a2e94660834ad815adac6250727fc575e72)) - Mumulhl
- new icon and support adaptive icon (#27) - ([be0211a](https://github.com/mumu-lhl/Ciyue/commit/be0211a16e586a7ab858317044add643d9f7a656)) - Mumulhl
- support custom font (#28) - ([36eeefc](https://github.com/mumu-lhl/Ciyue/commit/36eeefcc608a2171784b8fcb77b2df057329660c)) - Mumulhl
- show empty when there is nothing in page - ([e3fee9d](https://github.com/mumu-lhl/Ciyue/commit/e3fee9dbfc55ead7dcff272a1c6317d43b410d18)) - Mumulhl

### Miscellaneous Chores

- **(ci)** update flutter version - ([3ce1bd3](https://github.com/mumu-lhl/Ciyue/commit/3ce1bd311b952dfefab80fbdc3d40e01bcd48e58)) - Mumulhl
- **(ci)** fix pr build - ([e3558b2](https://github.com/mumu-lhl/Ciyue/commit/e3558b21477b30fbd5b2f7a92c8faba8e3e62020)) - Mumulhl
- **(ci)** remove useless code - ([4a5a1d6](https://github.com/mumu-lhl/Ciyue/commit/4a5a1d65073cf2ad00a1e27cf33d8148d8d0b81b)) - Mumulhl
- **(ci)** update flutter version - ([3315034](https://github.com/mumu-lhl/Ciyue/commit/331503432d112f5c86ca8930ac5045bf11a6b866)) - Mumulhl
- **(ci)** update java version - ([ab09a2b](https://github.com/mumu-lhl/Ciyue/commit/ab09a2bf192d3d18ca2f666fcc7a5405d7291dcc)) - Mumulhl
- **(deps)** bump flutter_inappwebview from 6.0.0 to 6.1.0+1 (#20) - ([5858af4](https://github.com/mumu-lhl/Ciyue/commit/5858af41801ff55c09bdbc6c00f816aa922e2688)) - dependabot[bot]
- **(deps)** bump flutter_launcher_icons from 0.13.1 to 0.14.0 (#19) - ([b92dc5c](https://github.com/mumu-lhl/Ciyue/commit/b92dc5c6200daabe46b433539d0a66fc1776cae1)) - dependabot[bot]
- **(deps)** bump flutter_launcher_icons from 0.14.0 to 0.14.1 (#21) - ([d3c647f](https://github.com/mumu-lhl/Ciyue/commit/d3c647fe2f379763748957cb566c920bfb063e47)) - dependabot[bot]
- **(deps)** update - ([85ad1ea](https://github.com/mumu-lhl/Ciyue/commit/85ad1ea59069bd5f94a4f391df46fc2e4167d8de)) - Mumulhl
- **(deps)** bump flutter_lints from 4.0.0 to 5.0.0 (#23) - ([0dc525f](https://github.com/mumu-lhl/Ciyue/commit/0dc525ff629722e1bc10745893caba6693533b32)) - dependabot[bot]
- **(deps)** update - ([10f3488](https://github.com/mumu-lhl/Ciyue/commit/10f34888a1a0465d88df8e0870b18941ff6b6e78)) - Mumulhl
- **(deps)** update dict_reader - ([810e74e](https://github.com/mumu-lhl/Ciyue/commit/810e74e11ea2b94c95f47f56332acad753a857c3)) - Mumulhl
- **(deps)** update - ([e6fe39a](https://github.com/mumu-lhl/Ciyue/commit/e6fe39aaa9949a2dcd8d627586347f3c115daeb2)) - Mumulhl
- **(deps)** update - ([6d13550](https://github.com/mumu-lhl/Ciyue/commit/6d1355000167dab00db835d45aa3e21c2304d354)) - Mumulhl
- **(deps)** update flutter_inappwebview_android - ([63375d3](https://github.com/mumu-lhl/Ciyue/commit/63375d3e7f08934894ebfd99f602eecb9c4c3ad5)) - Mumulhl
- **(gradle)** update java version - ([ea16806](https://github.com/mumu-lhl/Ciyue/commit/ea16806cef28e11d42324df0323bc13ac87bf16a)) - Mumulhl
- **(metadata)** update screenshots - ([a3912a4](https://github.com/mumu-lhl/Ciyue/commit/a3912a49560ccbe0992f4f385a90725429c06d91)) - Mumulhl
- **(version)** release v0.9.0 - ([82a6acb](https://github.com/mumu-lhl/Ciyue/commit/82a6acba3fe8d00884ec072694e87d525b440745)) - Mumulhl
- return null for request of favicon.ico - ([7cbbb51](https://github.com/mumu-lhl/Ciyue/commit/7cbbb51ef93d9f90a1c67ec11a809f21855732a6)) - Mumulhl

### Performance

- improve performance when changing dictionaries - ([0378733](https://github.com/mumu-lhl/Ciyue/commit/0378733b4900b2e6920d6d3b5c21469ad0cb1dbf)) - Mumulhl

### Refactoring

- **(l10n)** finish l10n - ([ab4bded](https://github.com/mumu-lhl/Ciyue/commit/ab4bded2b4568904ce92ba5e3d109630bbf2fbef)) - Mumulhl
- add system to language selector - ([eb785cd](https://github.com/mumu-lhl/Ciyue/commit/eb785cd137b99df72a653fccac5936742ca0f5a3)) - Mumulhl
- refactor description feature - ([3ec5135](https://github.com/mumu-lhl/Ciyue/commit/3ec51357d4c66b9a656e0281d4ca60600c18e61b)) - Mumulhl

### Revert

- docs(readme): add get it on obtainium - ([3f6539f](https://github.com/mumu-lhl/Ciyue/commit/3f6539f22441c4641cc4ab1fa927b12fe20efe1f)) - Mumulhl

### Style

- **(comment)** fix typo - ([330ef28](https://github.com/mumu-lhl/Ciyue/commit/330ef28f4651dba8ef0e8bb46ec0cfab01a20185)) - Mumulhl
- rename class name - ([b30817d](https://github.com/mumu-lhl/Ciyue/commit/b30817d25e1499d37f934c322c94b434d0b9376e)) - Mumulhl

---
## [0.8.3](https://github.com/mumu-lhl/Ciyue/compare/v0.8.2..v0.8.3) - 2024-09-22

### Bug Fixes

- fix not being able to find the dictionary on Android 10-12 - ([f154ca5](https://github.com/mumu-lhl/Ciyue/commit/f154ca594b840dcc40c0d977e236e7c9e6af5c71)) - Mumulhl

### Miscellaneous Chores

- **(deps)** bump drift_dev from 2.20.1 to 2.20.2 (#11) - ([2369709](https://github.com/mumu-lhl/Ciyue/commit/2369709bdf8961ccd69fe9487fe07469c0020347)) - dependabot[bot]
- **(deps)** bump drift from 2.20.0 to 2.20.1 (#10) - ([03fd19a](https://github.com/mumu-lhl/Ciyue/commit/03fd19aaf153b8e54cfe7ad84f599b306dee85d5)) - dependabot[bot]
- **(deps)** bump drift from 2.20.0 to 2.20.2 (#13) - ([43b9403](https://github.com/mumu-lhl/Ciyue/commit/43b9403569807b4acd017488911b89ba6abc6f05)) - dependabot[bot]
- **(deps)** bump drift_dev from 2.20.2 to 2.20.3 (#14) - ([8643ba3](https://github.com/mumu-lhl/Ciyue/commit/8643ba3db12419663097b657e77f72471f57cbfa)) - dependabot[bot]
- **(version)** release v0.8.3 - ([fb85273](https://github.com/mumu-lhl/Ciyue/commit/fb85273e287fa73041babba10b57b2fd80095484)) - Mumulhl
- **(workflow)** fix workflow for pr - ([4656bb4](https://github.com/mumu-lhl/Ciyue/commit/4656bb4424420c8b7d9a4ff783036a5ff47bcb14)) - Mumulhl
- update pubspec.lock - ([f41d4d6](https://github.com/mumu-lhl/Ciyue/commit/f41d4d63880b812ddbea5f488d81d626eee9092a)) - Mumulhl

---
## [0.8.2](https://github.com/mumu-lhl/Ciyue/compare/v0.8.1..v0.8.2) - 2024-09-08

### Documentation

- **(readme)** add downloads badges - ([a88e087](https://github.com/mumu-lhl/Ciyue/commit/a88e087702f47a5f694a42abf5c865c7740c93cb)) - Mumulhl

### Miscellaneous Chores

- **(build)** change version code - ([944cdb9](https://github.com/mumu-lhl/Ciyue/commit/944cdb9e5fe9038369c536806bd735419f3e0232)) - Mumulhl
- **(version)** release v0.8.2 - ([1be4d73](https://github.com/mumu-lhl/Ciyue/commit/1be4d735c8d80d45d0747ca3d0fc7afccceed927)) - Mumulhl
- **(workflow)** add dependabot - ([4288151](https://github.com/mumu-lhl/Ciyue/commit/42881513902366db8e4e2897c2ddff9893ded1c6)) - Mumulhl

---
## [0.8.1](https://github.com/mumu-lhl/Ciyue/compare/v0.8.0+19..v0.8.1) - 2024-09-08

### Documentation

- **(readme)** fix release link - ([db13a6e](https://github.com/mumu-lhl/Ciyue/commit/db13a6eec23fbf64b8ef876c6983489f1188ab86)) - Mumulhl

### Miscellaneous Chores

- **(workflow)** fix version code - ([479fd94](https://github.com/mumu-lhl/Ciyue/commit/479fd942e9c04bb64a69611b8e504782d2536cee)) - Mumulhl
- change the publish way - ([0c4e89b](https://github.com/mumu-lhl/Ciyue/commit/0c4e89bb143c66ded3d92d65097bdd634c5c7c79)) - Mumulhl
- fix VERSION_CODE is empty - ([c7cdda9](https://github.com/mumu-lhl/Ciyue/commit/c7cdda9629656121f6617f3a8d1f3c23ef5d0735)) - Mumulhl

---
## [0.8.0+19](https://github.com/mumu-lhl/Ciyue/compare/v0.7.1+18..v0.8.0+19) - 2024-09-07

### Features

- support long press copy on feedback and github buttons - ([2194f86](https://github.com/mumu-lhl/Ciyue/commit/2194f866751c75b44d4cb4569c714cf34a8fd1a6)) - Mumulhl
- support file selector for linux - ([0e3f9c1](https://github.com/mumu-lhl/Ciyue/commit/0e3f9c11fb6987b443d1d593f58e133eb3578663)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.8.0+19 - ([0755acd](https://github.com/mumu-lhl/Ciyue/commit/0755acd8b5ad359d788d3635c17580b1924517e4)) - Mumulhl
- **(workflow)** add different build number to different apks - ([604db64](https://github.com/mumu-lhl/Ciyue/commit/604db64f5ac5c5ccb48593d1697ed8b2ad58c0a4)) - Mumulhl
- upgrade package - ([b86b5bf](https://github.com/mumu-lhl/Ciyue/commit/b86b5bfe9662922614b9d455ce2ef22de9d71bed)) - Mumulhl

---
## [0.7.1+18](https://github.com/mumu-lhl/Ciyue/compare/v0.7.0+17..v0.7.1+18) - 2024-09-01

### Bug Fixes

- **(ui)** fix click theme and language chooser - ([7badd79](https://github.com/mumu-lhl/Ciyue/commit/7badd79aa42cfec0793187bfc622039e35e9e39b)) - Mumulhl

### Miscellaneous Chores

- **(changelog)** allow refactor in release changelog - ([25152ed](https://github.com/mumu-lhl/Ciyue/commit/25152ed9b040cea778532ac287c859edeb1db599)) - Mumulhl
- **(version)** release v0.7.1+18 - ([404c9d6](https://github.com/mumu-lhl/Ciyue/commit/404c9d6b29896140ec3c819881357b4c0c239e18)) - Mumulhl

### Refactoring

- **(ui)** version+buildNumber -> version (buildNumber) - ([e29c6aa](https://github.com/mumu-lhl/Ciyue/commit/e29c6aaf5d23608177f2aa9928f2186df8ea8c06)) - Mumulhl

---
## [0.7.0+17](https://github.com/mumu-lhl/Ciyue/compare/v0.6.0+16..v0.7.0+17) - 2024-09-01

### Documentation

- **(readme)** update wiki link - ([f7c86eb](https://github.com/mumu-lhl/Ciyue/commit/f7c86eb91a7127433941b05eb5c88a6d3419a552)) - Mumulhl
- **(readme)** add the usage of permissions - ([6668327](https://github.com/mumu-lhl/Ciyue/commit/6668327c139a78545319799b673709b36de2ffb5)) - Mumulhl
- **(readme)** fix position - ([a8cee22](https://github.com/mumu-lhl/Ciyue/commit/a8cee22445675172279219b8258e925014c8a243)) - Mumulhl
- **(readme)** add badges - ([e1e91c7](https://github.com/mumu-lhl/Ciyue/commit/e1e91c77e008b6afd726ad5c34496a6cf468e714)) - Mumulhl
- **(readme)** html to markdown - ([3b0af72](https://github.com/mumu-lhl/Ciyue/commit/3b0af72464cc88dadcb9ceeb5e536d3c264e65b1)) - Mumulhl

### Features

- add feedback and github link buttons - ([d3d97a9](https://github.com/mumu-lhl/Ciyue/commit/d3d97a99a3d76478e7bc560398d73e8a041c397a)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.7.0+17 - ([d752a15](https://github.com/mumu-lhl/Ciyue/commit/d752a15db0625804f9dbb6a06abec02503532883)) - Mumulhl
- **(workflow)** fix release changelog - ([3ec5131](https://github.com/mumu-lhl/Ciyue/commit/3ec513176328add7321ab6a678faeedf95163404)) - Mumulhl
- **(workflow)** add lock-threads - ([411ccbd](https://github.com/mumu-lhl/Ciyue/commit/411ccbd1e0ee68746b0d30c6400f8afe9211a8bc)) - Mumulhl
- upgrade packages - ([28c8a83](https://github.com/mumu-lhl/Ciyue/commit/28c8a83c8bd66dc0884988b0778fc44eb913a604)) - Mumulhl
- simplify AndroidManifest.xml - ([c1f6717](https://github.com/mumu-lhl/Ciyue/commit/c1f67179362e3286dd8934a9cc0a8e1776ad695a)) - Mumulhl

### Refactoring

- **(ui)** modify theme and language chooser - ([f2014d9](https://github.com/mumu-lhl/Ciyue/commit/f2014d9790b669cfa6249fb042a75d570c99bbbb)) - Mumulhl

---
## [0.6.0+16](https://github.com/mumu-lhl/Ciyue/compare/v0.4.3+14..v0.6.0+16) - 2024-08-27

### Documentation

- **(readme)** add Translation status - ([b2565f0](https://github.com/mumu-lhl/Ciyue/commit/b2565f0f25ea283247fc1efa445e1ca3d6803059)) - Mumulhl
- **(readme)** update install (#4) - ([4add0df](https://github.com/mumu-lhl/Ciyue/commit/4add0df3c588d06c0738b3bd8e1e4ea5ae34076c)) - Poussinou
- **(readme)** update install in README_CN.md - ([043b3e5](https://github.com/mumu-lhl/Ciyue/commit/043b3e5db7df8350c2a030bff9a452bf1be02f55)) - Mumulhl
- **(readme)** remove 'Github Releases' in README_CN.md - ([183114e](https://github.com/mumu-lhl/Ciyue/commit/183114e81725e4d08db8f732c2a90d6c6ffe2309)) - Mumulhl
- **(readme)** add contributor - ([ab9529f](https://github.com/mumu-lhl/Ciyue/commit/ab9529f4d895ecb1261c22e185ce9a267435d849)) - Mumulhl
- **(readme)** update translation - ([ba06e09](https://github.com/mumu-lhl/Ciyue/commit/ba06e097c04622ec3e3ce3d4da186331e215a1ed)) - Mumulhl

### Features

- add Bokmål language - ([78151a2](https://github.com/mumu-lhl/Ciyue/commit/78151a2194db47aa0ab3b5af57966f3f96eb4b8f)) - Mumulhl
- add about button - ([c846220](https://github.com/mumu-lhl/Ciyue/commit/c846220066c68cb74a9c1eea97713b96fec498f2)) - Mumulhl
- add recommended dictionaries button - ([d93a561](https://github.com/mumu-lhl/Ciyue/commit/d93a561b511da74d6f0657e166601975d077a93f)) - Mumulhl

### Miscellaneous Chores

- **(l10n)** create app_nb.arb - ([b0ceb00](https://github.com/mumu-lhl/Ciyue/commit/b0ceb0052e2c226e58bb7e985f005a4c3421e480)) - Mumulhl
- **(l10n)** delete repeatable arb - ([9498ade](https://github.com/mumu-lhl/Ciyue/commit/9498ade1bbf94af4efd7367156b69f039d4f9015)) - Mumulhl
- **(version)** release v0.5.0+15 - ([406ae8b](https://github.com/mumu-lhl/Ciyue/commit/406ae8b846b56aabe2aa41eb5cd7f6a02ac7fb81)) - Mumulhl
- **(version)** release v0.6.0+16 - ([8bf1ae1](https://github.com/mumu-lhl/Ciyue/commit/8bf1ae17e4387b8dd9076f05c862980c42c1acec)) - Mumulhl
- **(workflow)** fix generate changelog push error - ([70a9c88](https://github.com/mumu-lhl/Ciyue/commit/70a9c88890fdce7b03d39225df1f2e2d17894916)) - Mumulhl
- **(workflow)** fix generate changelog push error again - ([5cc4400](https://github.com/mumu-lhl/Ciyue/commit/5cc4400af0d00651b7f31d003a7768900a47564c)) - Mumulhl
- **(workflow)** fix generate changelog push error again - ([502dcd6](https://github.com/mumu-lhl/Ciyue/commit/502dcd64e2b9371308a51b3aa8f36e63b19d6e72)) - Mumulhl
- **(workflow)** remove useless environment variable - ([3b7ba0d](https://github.com/mumu-lhl/Ciyue/commit/3b7ba0d3eb1d7c1da35f612494e12cd9215497bb)) - Mumulhl
- **(workflow)** push changelog commit by ad-m/github-push-action - ([69ada0c](https://github.com/mumu-lhl/Ciyue/commit/69ada0ccc93060cc2af957ee0c3ef05525cf2826)) - Mumulhl
- **(workflow)** update release - ([820560b](https://github.com/mumu-lhl/Ciyue/commit/820560bb2a481e7a1d7b4ce9e81833d6d3d98afc)) - Mumulhl
- **(workflow)** update release - ([3825e15](https://github.com/mumu-lhl/Ciyue/commit/3825e1552f7dfa07e1dfb0f21127f89d3aa46e47)) - Mumulhl
- **(workflow)** update release - ([3f749b0](https://github.com/mumu-lhl/Ciyue/commit/3f749b089416019a5993617ca921d6743034babb)) - Mumulhl
- **(workflow)** update release - ([a2c5f26](https://github.com/mumu-lhl/Ciyue/commit/a2c5f26cb7cd7d41fdb48115a1b04d448cb063ae)) - Mumulhl
- **(workflow)** update release - ([bd1f9b3](https://github.com/mumu-lhl/Ciyue/commit/bd1f9b3b253a5a040d32447dc894e7eae54d2057)) - Mumulhl
- **(workflow)** make flutter workflow work well when is triggered by pr - ([a49ba8e](https://github.com/mumu-lhl/Ciyue/commit/a49ba8e2a1fb1273c89bd04da89bcc9dc2e279db)) - Mumulhl
- **(workflow)** fix flutter_pr - ([113843d](https://github.com/mumu-lhl/Ciyue/commit/113843d08e5bc47e9a89a79e9513278805fe0305)) - Mumulhl
- **(workflow)** reduce release changelog - ([2018e6f](https://github.com/mumu-lhl/Ciyue/commit/2018e6feb3fef8505ae61a1d92ff06f0659c8327)) - Mumulhl
- remove code of conduct - ([08f9870](https://github.com/mumu-lhl/Ciyue/commit/08f987050878306e89da6b247a6afae547b9586c)) - Mumulhl
- upgrade packages - ([d3c486a](https://github.com/mumu-lhl/Ciyue/commit/d3c486a02744177a88c1b805eb89701b0ec43e99)) - Mumulhl
- upgrade packages - ([456ad7d](https://github.com/mumu-lhl/Ciyue/commit/456ad7d58ca02a31c844bcc01cc5740d9216f9eb)) - Mumulhl
- add issue templates - ([c5c4c42](https://github.com/mumu-lhl/Ciyue/commit/c5c4c423925e68d338a9ac0efc4b1d05c0b284af)) - Mumulhl

### Revert

- chore(workflow): give up to fix push error - ([1bae4c4](https://github.com/mumu-lhl/Ciyue/commit/1bae4c44a0733c32665f45dd4c0dfe6e7b912aab)) - Mumulhl

---
## [0.4.3+14](https://github.com/mumu-lhl/Ciyue/compare/v0.4.3+12..v0.4.3+14) - 2024-08-18

### Documentation

- generate changelog - ([2a3d5e7](https://github.com/mumu-lhl/Ciyue/commit/2a3d5e7130debcfc9a4c197fadbda6b3f00bb3fc)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.4.3+13 - ([940ba1e](https://github.com/mumu-lhl/Ciyue/commit/940ba1ef3ec966c26cb8ea3e68b760c179e5d4dd)) - Mumulhl
- **(version)** release v0.4.3+14 - ([bddeab5](https://github.com/mumu-lhl/Ciyue/commit/bddeab5a3f50edcbf59d8fea0b1872b5a1e22651)) - Mumulhl
- **(workflow)** generate CHANGELOG.md automatically - ([7b3e022](https://github.com/mumu-lhl/Ciyue/commit/7b3e02263ae0cd7ed4d0d85b9bafc7de1c17e310)) - Mumulhl
- **(workflow)** fix step - ([55f964d](https://github.com/mumu-lhl/Ciyue/commit/55f964dfa0b250d8ea1607a7ad7a252ec6e36e3c)) - Mumulhl
- **(workflow)** fix path - ([4a18014](https://github.com/mumu-lhl/Ciyue/commit/4a18014c31f1dc04e1725a3450f3fc1777e04d9a)) - Mumulhl
- **(workflow)** try to fix push error - ([959634d](https://github.com/mumu-lhl/Ciyue/commit/959634dbda79095ab6c9937719904910ba252090)) - Mumulhl
- **(workflow)** give up to fix push error - ([64c299b](https://github.com/mumu-lhl/Ciyue/commit/64c299bf32f33bc6f5088e51989acd28729bb010)) - Mumulhl
- **(workflow)** checkout when build starts - ([cb896a4](https://github.com/mumu-lhl/Ciyue/commit/cb896a42412397295fab108e8bd1337fa9180d59)) - Mumulhl

---
## [0.4.3+12](https://github.com/mumu-lhl/Ciyue/compare/v0.4.2+11..v0.4.3+12) - 2024-08-18

### Miscellaneous Chores

- **(version)** release v0.4.3+12 - ([a66dac6](https://github.com/mumu-lhl/Ciyue/commit/a66dac622405f3b8afb55943500a207991a30950)) - Mumulhl

### Revert

- chore: remove Internet permission - ([8d8f1be](https://github.com/mumu-lhl/Ciyue/commit/8d8f1be5f7f97fd6da23988f9e8953e6f99feb35)) - Mumulhl

---
## [0.4.2+11](https://github.com/mumu-lhl/Ciyue/compare/v0.4.1+5..v0.4.2+11) - 2024-08-18

### Documentation

- **(readme)** add Recommended Dictionaries - ([80217be](https://github.com/mumu-lhl/Ciyue/commit/80217bee9e0eb8f5f0f4cd151b6fc4c0734668d8)) - Mumulhl
- add code of conduct - ([9dacdfd](https://github.com/mumu-lhl/Ciyue/commit/9dacdfd913c8fdb5f8279c3e7b772e32050b5365)) - Mumulhl

### Miscellaneous Chores

- **(l10n)** remove app_zh_CN.arb - ([78d356b](https://github.com/mumu-lhl/Ciyue/commit/78d356b3f3a45a8976556226731bc14c64484943)) - Mumulhl
- **(version)** release v0.4.2+6 - ([077b6b9](https://github.com/mumu-lhl/Ciyue/commit/077b6b9c228f0d7a97f1fc38ad2830706aed1df1)) - Mumulhl
- **(version)** release v0.4.2+7 - ([91703cf](https://github.com/mumu-lhl/Ciyue/commit/91703cf05b2f88c383a4133a069c0eadc1ed6f0a)) - Mumulhl
- **(version)** release v0.4.2+8 - ([39eb27a](https://github.com/mumu-lhl/Ciyue/commit/39eb27a95d011ee1951e4aaab550c5a73cb322a6)) - Mumulhl
- **(version)** release v0.4.2+9 - ([e71d35f](https://github.com/mumu-lhl/Ciyue/commit/e71d35f7bc5432dc885c14a1871c5cee4c697d9a)) - Mumulhl
- **(version)** release v0.4.2+10 - ([bde75da](https://github.com/mumu-lhl/Ciyue/commit/bde75da0f2cb937625df8e272b4bb06c2e739a79)) - Mumulhl
- **(version)** release v0.4.2+11 - ([1ea5f6b](https://github.com/mumu-lhl/Ciyue/commit/1ea5f6b9bef97ed8548194433df26b0828b30687)) - Mumulhl
- **(workflow)** add changelog to release - ([939baad](https://github.com/mumu-lhl/Ciyue/commit/939baad03b9d708a3538b1c8de02abeeaf3fa9b2)) - Mumulhl
- **(workflow)** generate CHANGELOG.md automatically - ([ab75fa7](https://github.com/mumu-lhl/Ciyue/commit/ab75fa7ab7b2b9b18c218cd7b8c77b913d4eed80)) - Mumulhl
- **(workflow)** fix commit changelog - ([4bdf29a](https://github.com/mumu-lhl/Ciyue/commit/4bdf29a3715372b830ca1e1cf64e5eacb91150f3)) - Mumulhl
- **(workflow)** fix src refspec main does not match any - ([8021984](https://github.com/mumu-lhl/Ciyue/commit/8021984d232b087e6a69fd28651009a7f76f7254)) - Mumulhl
- **(workflow)** remove generate CHANGELOG.md - ([9d39ab1](https://github.com/mumu-lhl/Ciyue/commit/9d39ab105fd12bc81cb4c58dbcd6cd818250c3b0)) - Mumulhl
- **(workflow)** add needs - ([0f34370](https://github.com/mumu-lhl/Ciyue/commit/0f34370e06cfe1400b0f42b2ccdbe3b68cc008e2)) - Mumulhl
- **(workflow)** restore release workflow - ([4d32f06](https://github.com/mumu-lhl/Ciyue/commit/4d32f06604749b8b2f9972348559e919affad2e6)) - Mumulhl
- remove Internet permission - ([05abe59](https://github.com/mumu-lhl/Ciyue/commit/05abe59d022d0a2063c4cdde826bdda11e2c7c66)) - Mumulhl

---
## [0.4.1+5](https://github.com/mumu-lhl/Ciyue/compare/v0.4.0+1..v0.4.1+5) - 2024-08-18

### Documentation

- **(readme)** add features - ([9b14f30](https://github.com/mumu-lhl/Ciyue/commit/9b14f30d1453b6c656817dfdc713149cc7cde331)) - Mumulhl
- **(readme)** add features - ([6a6555c](https://github.com/mumu-lhl/Ciyue/commit/6a6555c0b29868ea0416c3fd4a9eaf4da65b77ff)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.4.1+1 - ([a3e0eee](https://github.com/mumu-lhl/Ciyue/commit/a3e0eeee06ee7818ee359a17c423dd56da54489d)) - Mumulhl
- **(version)** release v0.4.1+2 - ([c561ab2](https://github.com/mumu-lhl/Ciyue/commit/c561ab24386d2d5efd41b788587c25499359215e)) - Mumulhl
- **(version)** release v0.4.1+3 - ([9e26454](https://github.com/mumu-lhl/Ciyue/commit/9e26454d6f7bc40f0fbb1b5daf96ca75357fc161)) - Mumulhl
- **(version)** release v0.4.1+4 - ([a139218](https://github.com/mumu-lhl/Ciyue/commit/a139218edebd1a5d690adbadde6b5bd42fc7e45d)) - Mumulhl
- **(version)** release v0.4.1+5 - ([6519b26](https://github.com/mumu-lhl/Ciyue/commit/6519b268d0d503b90ec76a212d48f749b97ec470)) - Mumulhl
- **(workflow)** add flutter-version - ([b1ee295](https://github.com/mumu-lhl/Ciyue/commit/b1ee295a0b7231a7ae2fe40109bbca35eccc82b3)) - Mumulhl
- **(workflow)** fix flutter-version - ([bfdb7f2](https://github.com/mumu-lhl/Ciyue/commit/bfdb7f2de49bb24fa479918dfbf6caab6fcb6617)) - Mumulhl
- **(workflow)** add universal apk - ([7bfbab6](https://github.com/mumu-lhl/Ciyue/commit/7bfbab65b27fd10e8e75bbf235911642b0476fed)) - Mumulhl
- change package name - ([ab9c4aa](https://github.com/mumu-lhl/Ciyue/commit/ab9c4aabf32cc9ce4d31139d6c40c9b3cbfbfc15)) - Mumulhl
- add flutter submodule - ([452361a](https://github.com/mumu-lhl/Ciyue/commit/452361ae707ef87d354a62b57528756562021db6)) - Mumulhl
- add metadata - ([dee13b0](https://github.com/mumu-lhl/Ciyue/commit/dee13b032ec6faacb4ed08b6af44c2d7f30b4860)) - Mumulhl

### Revert

- chore: add flutter submodule - ([9e73f92](https://github.com/mumu-lhl/Ciyue/commit/9e73f92936d7c3060fdc7222ab0c5c4414c0d2a4)) - Mumulhl

---
## [0.4.0+1](https://github.com/mumu-lhl/Ciyue/compare/v0.3.0+1..v0.4.0+1) - 2024-08-17

### Bug Fixes

- load some mdx files failed - ([987f4ce](https://github.com/mumu-lhl/Ciyue/commit/987f4ce838009ac6dca256c79b459de213a0490c)) - Mumulhl

### Features

- support splashscreen - ([5a8cca2](https://github.com/mumu-lhl/Ciyue/commit/5a8cca26a34fbce50ea27b72729addd963ecfd45)) - Mumulhl
- support bigger mdx dictionaries - ([ed86c21](https://github.com/mumu-lhl/Ciyue/commit/ed86c215d8f85adf803342a8886c470460e272d0)) - Mumulhl
- add remove button to search - ([f8b8db8](https://github.com/mumu-lhl/Ciyue/commit/f8b8db89ad14128c2e81642e4148ade1e9b55796)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.4.0+1 - ([9c22202](https://github.com/mumu-lhl/Ciyue/commit/9c22202dd38fef1984624ab3298ff92a06574c5b)) - Mumulhl

---
## [0.3.0+1](https://github.com/mumu-lhl/Ciyue/compare/v0.2.1+5..v0.3.0+1) - 2024-08-17

### Features

- support more mdx files - ([94ad594](https://github.com/mumu-lhl/Ciyue/commit/94ad5943f43e3913dc640075725f870e39ff05b6)) - Mumulhl
- add read loudly button to display word - ([73c0bde](https://github.com/mumu-lhl/Ciyue/commit/73c0bde0fc20a716d154d7c8760f58cb65f6238a)) - Mumulhl
- add read loudly button to search result - ([46982ab](https://github.com/mumu-lhl/Ciyue/commit/46982ab99e62b3fe982d700f6a39dc141cad4ac7)) - Mumulhl

### Miscellaneous Chores

- **(version)** release v0.3.0+1 - ([f8c1e9a](https://github.com/mumu-lhl/Ciyue/commit/f8c1e9a7e7711c906a5894d3fe9a7cee78f7d50a)) - Mumulhl
- update pubspec.lock - ([4bb01a1](https://github.com/mumu-lhl/Ciyue/commit/4bb01a16025258216412da7384783501001c5442)) - Mumulhl

---
## [0.2.1+5](https://github.com/mumu-lhl/Ciyue/compare/v0.2.0+1..v0.2.1+5) - 2024-08-16

### Bug Fixes

- stop CircularProgressIndicator when load mdx file failed - ([8d41626](https://github.com/mumu-lhl/Ciyue/commit/8d416260a69d8aa961abf2403e54d5afcaa5366d)) - Mumulhl

### Documentation

- add license - ([05ee2e0](https://github.com/mumu-lhl/Ciyue/commit/05ee2e0d74dde9e3c94ef338b60d82682d7bd027)) - Mumulhl

### Miscellaneous Chores

- **(action)** fix keystore path - ([03447e1](https://github.com/mumu-lhl/Ciyue/commit/03447e1bbfd76aedbcd9854d3170772902b92343)) - Mumulhl
- **(version)** release v0.2.1+1 - ([aa63632](https://github.com/mumu-lhl/Ciyue/commit/aa63632a1c43ca38e658c014fa786250227f55ef)) - Mumulhl
- **(version)** release v0.2.1+3 - ([fd8487a](https://github.com/mumu-lhl/Ciyue/commit/fd8487a6b1097a7bd6cd1add7817908d548122c3)) - Mumulhl
- **(version)** release v0.2.1+4 - ([d982fee](https://github.com/mumu-lhl/Ciyue/commit/d982fee95244950a6e7459cfb1778a00686e3c37)) - Mumulhl
- **(version)** release v0.2.1+5 - ([7b4f86c](https://github.com/mumu-lhl/Ciyue/commit/7b4f86cc51daeba0d179fe83c16777d3ab0c3835)) - Mumulhl
- **(workflow)** don't run flutter.yml on tag creation - ([63818c0](https://github.com/mumu-lhl/Ciyue/commit/63818c08a57be7bf6b67a8f7d1a5eada010fa747)) - Mumulhl
- **(workflow)** fix key properties path - ([5ed6e98](https://github.com/mumu-lhl/Ciyue/commit/5ed6e98cdb518d5c70028f59e519ce6323323f11)) - Mumulhl
- **(workflow)** fix keystore path - ([3fddd9b](https://github.com/mumu-lhl/Ciyue/commit/3fddd9bb33d93b0e2c7f4407c66bcb634a0cc042)) - Mumulhl
- fix create key.properties - ([d16efbe](https://github.com/mumu-lhl/Ciyue/commit/d16efbef287bc009c0beba67a81eba5556d71bae)) - Mumulhl
- fix sign - ([44f64d7](https://github.com/mumu-lhl/Ciyue/commit/44f64d7073bb49a205f8f7b8a69108cb760712dc)) - Mumulhl
- fix sign - ([87975a2](https://github.com/mumu-lhl/Ciyue/commit/87975a20e2111b7c95e839898f75230c8cbd7486)) - Mumulhl

### Revert

- chore(workflow): don't run flutter.yml on tag creation - ([ec3af4a](https://github.com/mumu-lhl/Ciyue/commit/ec3af4a5c189289495454fd4766edf7661b8b9a5)) - Mumulhl

---
## [0.2.0+1](https://github.com/mumu-lhl/Ciyue/compare/v0.0.1+4..v0.2.0+1) - 2024-08-16

### Bug Fixes

- **(l10n)** fix text for 'not support' - ([83a8e31](https://github.com/mumu-lhl/Ciyue/commit/83a8e3147b515576a9f8257f551e446024b298a9)) - Mumulhl
- language and theme PopupMenuButton Icon - ([02c420e](https://github.com/mumu-lhl/Ciyue/commit/02c420ed858b7a4dfe27cf28cfe6bf629edd9683)) - Mumulhl
- entry scheme for word that longer than two words - ([39f397f](https://github.com/mumu-lhl/Ciyue/commit/39f397f14f8efca51c5ca40ff7ed61d5dd0225db)) - Mumulhl
- show unsupportable mdx file - ([f94439f](https://github.com/mumu-lhl/Ciyue/commit/f94439fded76141dddb19004c0387c5fecfae663)) - Mumulhl

### Documentation

- add install - ([e28c1ab](https://github.com/mumu-lhl/Ciyue/commit/e28c1ab7b8bdee45b3e7129b177e59500fbcc3c6)) - Mumulhl
- add screenshots - ([2d95324](https://github.com/mumu-lhl/Ciyue/commit/2d953244be6a793538aec15c850aa87dc2391ca3)) - Mumulhl
- add language switch - ([0dbc085](https://github.com/mumu-lhl/Ciyue/commit/0dbc08506505793c856ab3b1865d89f3f1c9ba0f)) - Mumulhl
- fix images - ([9a15975](https://github.com/mumu-lhl/Ciyue/commit/9a159759f2a2bb3cdcb614a93456cc9392f9b3ce)) - Mumulhl
- fix images - ([a1466e3](https://github.com/mumu-lhl/Ciyue/commit/a1466e3366202177dc618a1f994484d7be76a739)) - Mumulhl
- fix images - ([6296732](https://github.com/mumu-lhl/Ciyue/commit/6296732bd47bd2d7b3173ccb302607705d1f43be)) - Mumulhl

### Features

- read resources directly if there is no mdd - ([8d1d326](https://github.com/mumu-lhl/Ciyue/commit/8d1d326b80cc9be4df57622f7b8068a8eeb41d82)) - Mumulhl
- remove html package - ([b6efedd](https://github.com/mumu-lhl/Ciyue/commit/b6efedd321ee100cdd135d4fa72d4034d80e9ae8)) - Mumulhl
- support lookup in context menu - ([0a1e584](https://github.com/mumu-lhl/Ciyue/commit/0a1e584146ec1190269385ec452d97d2e9a760e3)) - Mumulhl
- hide system context menu items - ([7c618bb](https://github.com/mumu-lhl/Ciyue/commit/7c618bbbf178426fe4b8deed9e54c47bd1ecfd2e)) - Mumulhl
- support tts - ([dfe9ee2](https://github.com/mumu-lhl/Ciyue/commit/dfe9ee209a5331e94b27a0d3681402aa6bc99b35)) - Mumulhl

### Miscellaneous Chores

- **(v0.2.0+1)** release v0.2.0+1 - ([d502e9a](https://github.com/mumu-lhl/Ciyue/commit/d502e9a6d633d63db6f2c709a927016e2fd840bf)) - Mumulhl
- disable flutter workflow for tag push - ([328ed60](https://github.com/mumu-lhl/Ciyue/commit/328ed60757f029ec2164d273130f8a409ae1d198)) - Mumulhl
- disable **.md for flutter workflow - ([d281da8](https://github.com/mumu-lhl/Ciyue/commit/d281da80db81262ef03b49c1ae843e28a17c15a0)) - Mumulhl
- fix flutter workflow - ([96dab2f](https://github.com/mumu-lhl/Ciyue/commit/96dab2f28ee6a0e1708cc201a6449189a5a87d10)) - Mumulhl
- add cliff - ([fd0145d](https://github.com/mumu-lhl/Ciyue/commit/fd0145de8545ccdd697d528c61a38b1114c9477b)) - Mumulhl
- upload to artifact after building - ([fac2d14](https://github.com/mumu-lhl/Ciyue/commit/fac2d1431cc0f9668eba322a5ce8401cb25f84cd)) - Mumulhl
- release v0.1.0+1 - ([fa7e180](https://github.com/mumu-lhl/Ciyue/commit/fa7e18073c4606c0e1f7be70f895a0a9f202cef0)) - Mumulhl

### Style

- sort members - ([00b5dfc](https://github.com/mumu-lhl/Ciyue/commit/00b5dfcdd67693d0851da93762ebfe646b395ceb)) - Mumulhl

---
## [0.0.1+4] - 2024-08-15

### Documentation

- update readme - ([bd6640e](https://github.com/mumu-lhl/Ciyue/commit/bd6640e2063b10801b4e92741c66ddb47eebe44b)) - Mumulhl

### Miscellaneous Chores

- **(action)** fix JDK version - ([6c9c843](https://github.com/mumu-lhl/Ciyue/commit/6c9c843e86c0aa0f82183e3f71ea390445787aa6)) - Mumulhl
- **(action)** fix JDK version to 17 - ([4b880bc](https://github.com/mumu-lhl/Ciyue/commit/4b880bcf50042f75e48ef2fb86237b050e484c31)) - Mumulhl
- **(action)** update setup-java version - ([2e4749d](https://github.com/mumu-lhl/Ciyue/commit/2e4749da8e3381271ec1ad75f31657b74ee6da33)) - Mumulhl
- initialize - ([692c168](https://github.com/mumu-lhl/Ciyue/commit/692c168cb6dc6be46469bbdcdc2e4d0f5085cc8f)) - Mumulhl
- update description - ([791d2a2](https://github.com/mumu-lhl/Ciyue/commit/791d2a2a85bdd63e810f8c7e14fe27e6cab3fc3e)) - Mumulhl
- add LICENSE - ([b5e02cf](https://github.com/mumu-lhl/Ciyue/commit/b5e02cf17af2a48e0252c86cc4ff6a9a7702b311)) - Mumulhl
- add commitlint workflow - ([963a348](https://github.com/mumu-lhl/Ciyue/commit/963a348053259475bd972a4e8aa74e0ef5d0d630)) - Mumulhl
- add dart workflow - ([bd698eb](https://github.com/mumu-lhl/Ciyue/commit/bd698eb95ce6332ec2b5af68ec8312b08eac8ef6)) - Mumulhl
- update package name - ([c79858c](https://github.com/mumu-lhl/Ciyue/commit/c79858c01ba309ee452fa9355c05af5b9a7a9931)) - Mumulhl
- change dart to flutter workflow - ([9e8eca7](https://github.com/mumu-lhl/Ciyue/commit/9e8eca7a091bbb5d89b3a86cbc4758e2fa0e1d4f)) - Mumulhl
- update l10n - ([cbe4923](https://github.com/mumu-lhl/Ciyue/commit/cbe4923ffcc20b9e729006daf7dedade4cafd13d)) - Mumulhl
- add release workflow - ([fa17159](https://github.com/mumu-lhl/Ciyue/commit/fa17159b9e44310af88e06c37d931b86a5970d78)) - Mumulhl
- change workflow name of release.yml - ([1166b74](https://github.com/mumu-lhl/Ciyue/commit/1166b7414ef018df329d99aef78134d6dc628e92)) - Mumulhl
- fix rename for release.yml - ([287e542](https://github.com/mumu-lhl/Ciyue/commit/287e54220a1d2b557a46ead9b2932e061c6e67fc)) - Mumulhl
- fix rename for release.yml - ([1a7d860](https://github.com/mumu-lhl/Ciyue/commit/1a7d8604dd322221267c693e0ae08aa52002960f)) - Mumulhl
- update build version - ([ee51e11](https://github.com/mumu-lhl/Ciyue/commit/ee51e115ee7e448466f5273b5fdeb3ff2aa9eef0)) - Mumulhl
- fix rename aab - ([51dafa9](https://github.com/mumu-lhl/Ciyue/commit/51dafa96898a28a1447ccdf226447ffec14cd9c7)) - Mumulhl
- update build version - ([2b877f4](https://github.com/mumu-lhl/Ciyue/commit/2b877f41fa5164305fa087fcddd8fb064bf1c8b9)) - Mumulhl
- fix release workflow token - ([d1a72c8](https://github.com/mumu-lhl/Ciyue/commit/d1a72c8ec94109d6afe2d0b76dcddfa90e102386)) - Mumulhl
- update build version - ([0b0202c](https://github.com/mumu-lhl/Ciyue/commit/0b0202c46903c6822fe8b50ae9c02d3c18bf9b6a)) - Mumulhl

<!-- generated by git-cliff -->
