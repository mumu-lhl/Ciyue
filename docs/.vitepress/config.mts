import { defineConfig } from 'vitepress'

// https://vitepress.dev/reference/site-config
export default defineConfig({
  title: "Ciyue",
  description: "A mdict dictionary with Android/Windows/Linux/macOS support",
  base: '/Ciyue/',
  lastUpdated: true,

  // Without an explicit icon link, browsers fall back to the site-root
  // /favicon.ico, which serves the blog's icon instead of Ciyue's.
  head: [['link', { rel: 'icon', href: '/Ciyue/favicon.ico' }]],

  locales: {
    root: {
      label: 'English',
      lang: 'en-US',
      title: "Ciyue",
      description: "A mdict dictionary with Android/Windows/Linux/macOS support",
      themeConfig: {
        nav: [
          { text: 'Home', link: '/' },
          { text: 'Download', link: '/download' },
          { text: 'Guide', link: '/guide/' },
          { text: 'Internals', link: '/internals/' },
          { text: 'FAQ', link: '/guide/faq' }
        ],
        sidebar: [
          { text: 'Download', link: '/download' },
          {
            text: 'Guide',
            items: [
              { text: 'Overview', link: '/guide/' },
              { text: 'Getting Started', link: '/guide/getting-started' },
              { text: 'Search Modes', link: '/guide/search-modes' },
              { text: 'Reading Mode', link: '/guide/reading-mode' },
              { text: 'Text Recognition (OCR)', link: '/guide/ocr' },
              { text: 'Dictionary Formats', link: '/guide/dictionary-formats' },
              { text: 'Translation', link: '/guide/translation' },
              { text: 'Cloud Sync', link: '/guide/cloud-sync' },
              { text: 'Word-Form Lookup', link: '/guide/word-forms' },
              { text: 'Appearance', link: '/guide/appearance' },
              { text: 'Pronunciation', link: '/guide/pronunciation' },
              { text: 'Command Line & ciyue://', link: '/guide/command-line' },
              { text: 'Keyboard Shortcuts', link: '/guide/keyboard-shortcuts' },
              { text: 'Dictionary Links', link: '/guide/dictionary-links' },
              { text: 'FAQ', link: '/guide/faq' },
            ]
          },
          {
            text: 'Internals',
            items: [
              { text: 'Overview', link: '/internals/' },
              { text: 'Dictionary Link Schemes', link: '/internals/dictionary-link-schemes' },
              { text: 'How Word-Form Lookup Works', link: '/internals/word-forms' },
              { text: 'The ColorDict Protocol', link: '/internals/colordict-protocol' },
            ]
          }
        ],
        editLink: {
          pattern: 'https://github.com/mumu-lhl/Ciyue/edit/main/docs/:path',
          text: 'Edit this page on GitHub'
        },
      }
    },
    zh: {
      label: '简体中文',
      lang: 'zh-CN',
      link: '/zh/',
      title: "词悦",
      description: "支持 Android/Windows/Linux/macOS 的 mdict 词典",
      themeConfig: {
        nav: [
          { text: '首页', link: '/zh/' },
          { text: '下载', link: '/zh/download' },
          { text: '指南', link: '/zh/guide/' },
          { text: '实现与原理', link: '/zh/internals/' },
          { text: '常见问题', link: '/zh/guide/faq' }
        ],
        sidebar: [
          { text: '下载', link: '/zh/download' },
          {
            text: '指南',
            items: [
              { text: '总览', link: '/zh/guide/' },
              { text: '快速上手', link: '/zh/guide/getting-started' },
              { text: '搜索模式', link: '/zh/guide/search-modes' },
              { text: '阅读模式', link: '/zh/guide/reading-mode' },
              { text: '文字识别（OCR）', link: '/zh/guide/ocr' },
              { text: '词典格式', link: '/zh/guide/dictionary-formats' },
              { text: '翻译', link: '/zh/guide/translation' },
              { text: '云同步', link: '/zh/guide/cloud-sync' },
              { text: '词形还原', link: '/zh/guide/word-forms' },
              { text: '词典外观', link: '/zh/guide/appearance' },
              { text: '发音与发音包', link: '/zh/guide/pronunciation' },
              { text: '命令行与 ciyue://', link: '/zh/guide/command-line' },
              { text: '键盘快捷键', link: '/zh/guide/keyboard-shortcuts' },
              { text: '词条内链接', link: '/zh/guide/dictionary-links' },
              { text: '常见问题', link: '/zh/guide/faq' },
            ]
          },
          {
            text: '实现与原理',
            items: [
              { text: '总览', link: '/zh/internals/' },
              { text: '词典链接 Scheme 原理', link: '/zh/internals/dictionary-link-schemes' },
              { text: '词形还原的实现', link: '/zh/internals/word-forms' },
              { text: 'ColorDict 协议与选区避让', link: '/zh/internals/colordict-protocol' },
            ]
          }
        ],
        editLink: {
          pattern: 'https://github.com/mumu-lhl/Ciyue/edit/main/docs/:path',
          text: '在 GitHub 上编辑此页'
        },
        lastUpdated: {
          text: '最后更新于'
        },
        docFooter: {
          prev: '上一页',
          next: '下一页'
        },
        search: {
          provider: 'local',
          options: {
            locales: {
              zh: {
                translations: {
                  button: {
                    buttonText: '搜索文档',
                    buttonAriaLabel: '搜索文档'
                  },
                  modal: {
                    noResultsText: '无法找到相关结果',
                    resetButtonTitle: '清除查询条件',
                    footer: {
                      selectText: '选择',
                      navigateText: '切换'
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  },

  themeConfig: {
    logo: 'https://raw.githubusercontent.com/mumu-lhl/Ciyue/main/assets/icon.png',

    search: {
      provider: 'local'
    },

    socialLinks: [
      { icon: 'github', link: 'https://github.com/mumu-lhl/Ciyue' },
      { icon: 'discord', link: 'https://discord.gg/BazBZuvKZG' }
    ],

    footer: {
      message: 'Released under the <a href="https://github.com/mumu-lhl/Ciyue/blob/main/LICENSE">MIT License</a>.',
      copyright: 'Copyright © 2024-present mumu-lhl'
    }
  }
})
