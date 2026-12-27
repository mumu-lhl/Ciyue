# Internals

How Ciyue works under the hood — for dictionary makers and contributors who want the reasoning behind the behaviour, not just the behaviour itself.

## Contents

- [Dictionary Link Schemes](./dictionary-link-schemes) — how GoldenDict-ng, MDict and Babylon treat each scheme, and where Ciyue goes further.
- [How Word-Form Lookup Works](./word-forms) — the patched Hunspell build, the Chinese variant-character table, UTF-8 and NFC normalisation, and testing a dictionary directly.
- [The ColorDict Protocol](./colordict-protocol) — how the undocumented popup-geometry convention lets readers place a half-screen window off the selected word, why it is complementary to `ACTION_PROCESS_TEXT`, and what readers and dictionaries must implement.
