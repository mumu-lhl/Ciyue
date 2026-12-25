# Guide

Welcome to the Ciyue documentation. Start here to install the app, add dictionaries, and get the most out of it.

## Contents

- [Getting Started](./getting-started) — install Ciyue on your device, download dictionaries, and set up the basics.
- [Reading Mode](./reading-mode) — read a dictionary as a book, in its own order, with a jump bar, in-dictionary search, and a remembered position.
- [Dictionary Formats](./dictionary-formats) — what is inside an `.mdx`/`.mdd` or a StarDict dictionary, how `res.zip` works, and how to convert between them.
- [Text Recognition (OCR)](./ocr) — look up words from images and on screen, and feed recognized text into translation (Android).
- [Translation](./translation) — translate with 20+ free, official-API, and AI sources in parallel and compare the results.
- [Cloud Sync](./cloud-sync) — keep your wordbook, tags, flashcards, and history in sync across devices via WebDAV, SFTP, or S3.
- [Word-Form Lookup](./word-forms) — resolve inflected forms back to their lemma with Hunspell, and choose between fallback and supplement modes.
- [Appearance](./appearance) — make dictionary pages follow the app theme, fix entries that are unreadable in dark mode, inject custom CSS, and choose how panel headers look.
- [Pronunciation](./pronunciation) — which audio formats play, and how to convert a pack the device cannot decode.
- [Command Line & ciyue://](./command-line) — look words up from a terminal or a link, and reuse the running window.
- [Keyboard Shortcuts](./keyboard-shortcuts) — keys for lookup, word tabs, dictionary groups, zoom, and reading mode, in the GoldenDict-ng and EBWin tradition, including Android devices with a physical keyboard.
- [Dictionary Links](./dictionary-links) — the `entry://` and `bword://` forms an entry can use, and how to reach a headword that contains `#`.
- [FAQ](./faq) — answers to common questions.

## Internals

How Ciyue works under the hood — for dictionary makers and contributors.

- [Dictionary Link Schemes](../internals/dictionary-link-schemes) — how GoldenDict-ng, MDict and Babylon treat each scheme, and where Ciyue goes further.
- [How Word-Form Lookup Works](../internals/word-forms) — the patched Hunspell build, the Chinese variant-character table, NFC normalisation, and testing a dictionary directly.
