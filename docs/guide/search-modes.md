# Search modes

The search bar can look up words in six different ways. Tap the **mode
button** — it sits at the right edge of the search bar, and also in the
expanded search view next to the clear (✕) button — to cycle through them.
The current mode is shown by its icon, and on long-press by a tooltip such
as "Search mode: Prefix". Your choice is saved and restored the next time
you open Ciyue.

The six modes, in cycle order:

| Mode | Icon | Matches | Needs the full-text index? |
| --- | --- | --- | --- |
| Prefix (default) | ⏮ | Headwords **starting with** your query. | No |
| Suffix | ⏭ | Headwords **ending with** your query. | Yes |
| Multi-word | 🔗 | Headwords containing **every** term you type, not necessarily adjacent. | Yes |
| Full text | 🔍 | Text **inside definitions**, not just headwords. | Yes |
| Wildcard | `Icons.pattern` | Headwords matching a pattern with `*` and `?`. | Yes |
| Fuzzy | `Icons.spellcheck` | Headwords within one typo of your query. | Yes |

## Prefix — the default

Headwords that begin with what you type, e.g. `app` → `apple`, `application`.
This is the original Ciyue behaviour and needs no setup: it works as soon as
a dictionary is loaded.

## Suffix — a reverse dictionary

Headwords that **end** with your query, so you can look a word up by its tail.
This is the reverse-dictionary / 倒序词典 idea: if you can only remember the
ending — say you want a word ending in "动" (movement) but can't recall 翕动 —
typing 动 lists 按兵不动, 摆动, 半自动, 暴动, 被动 … and you pick the one you
meant.

Suffix matching is served by a reversed-headword column added to the
full-text index, so it needs that index (see below).

## Multi-word — combine terms

Headwords that contain **all** the characters you type, in any order and not
necessarily next to each other. Search `中国` (or `中 国`) and the suggestions
include 中国 (adjacent, in order), 国中 (adjacent, reversed), 中国通 and
大秦景教流行中国碑 (both containing the adjacent pair 中国), and 中立国,
中华民国鄂州约法, 中华民国北伐铁血团 (with other characters in between).
Every headword holds both characters, but they need not be adjacent or in
order — an intent neither prefix nor suffix matching can express.

## Full text — search the definitions

Matches your query **inside the definitions**, not just the headwords. Type a
concept or a phrase and Ciyue lists every entry whose article mentions it,
with a snippet of the surrounding text. This is the same engine as the
standalone "Search in definitions" results, now available directly in the
search bar.

## Wildcard — `*` and `?`

Use `*` to stand for any number of characters (including none) and `?` for
exactly one character, on the headword. For example `col*r` matches `color`
and `colour`, and `??d` matches three-letter words ending in `d`. SQL
metacharacters such as `%` and `_` are treated as literal characters; only
`*` and `?` are wildcards.

## Fuzzy — tolerate a typo

Matches headwords within **one edit** of your query: one insertion, deletion,
substitution, or swap of two adjacent characters. Useful when you are not sure
of the spelling. Queries must be 2 to 48 Unicode characters long. In the
drop-down, exact matches are listed first, followed by other matches in
headword order (the wide pane sorts by headword).

## The full-text index

Every mode except Prefix reads from the **full-text index** that Ciyue builds
per dictionary. Prefix does not use it.

When you first use one of those indexed modes, Ciyue starts building the index
in the background — the same build the full-text page runs. Until an index is
ready, the search bar shows a status row instead of results:

- **Building…** — the index is being created; results appear once it finishes.
- **Index not built** — tap it to open the full-text page, where the build
  runs and reports progress.
- **Index failed** — tap it to retry from the full-text page.

You can also build and manage every dictionary's index at once from
**Settings → Manage Dictionaries → the index-overview icon**, which lists
each dictionary's status, on-disk size and build / cancel / rebuild actions.

## The search pane on a wide window

A landscape window wide enough for the split view has a column on the left.
While its search box is empty the column shows your history; as soon as you
type it shows the headwords that match, and keeps them on screen while you
scroll. They are the same matches the drop-down offers, as a list to read
rather than one to pick from.

The order follows the mode, which is what makes that list worth scanning:

| Mode | Ordered by |
| --- | --- |
| Prefix | The headword, the way a dictionary is |
| Suffix | The reversed headword, so entries that share an ending sit together — the order a reverse dictionary (倒序词典) uses |
| Multi-word | The headword |
| Full text | The entries that matched, each with its surrounding text |
| Wildcard | The headword |
| Fuzzy | The headword |

The drop-down under the search bar stops at 30 matches per dictionary, because
a drop-down is for picking one; the pane asks for 200, because there it is a
list to read. Only prefix works without an index: the other five need the
full-text index, and the pane reports its state instead of showing an empty
column.

`↑` / `↓` walk the list and show each word in the entry pane. `Ctrl`+`B` hides
and shows the column.

## Online dictionaries and tap-to-lookup

When the search box is not empty, an **Online dictionaries** item appears in
the suggestions list. It opens a menu of web dictionaries (Wiktionary,
WordReference, Merriam-Webster, Cambridge, Oxford Learner's, Collins, Longman,
Dictionary.com, Thesaurus.com, Britannica, and Persian Wiktionary / Vajehyab)
with your query already filled in. On desktop it opens in your browser; on
Android it opens in an in-app WebView with a content filter.

On Android, cross-origin resource redirects are blocked; the WebView can also
optionally filter cross-origin subresource hosts through a DNS-based ad
blocker. Its shield menu offers **DNS over HTTPS**, **plain DNS (UDP)**, or
**DNS off (local filter only)**, plus **Update local list** to download the
HaGeZi Multi LIGHT rules (a smaller built-in ad-host list is always active).
The status line above the WebView shows the active DNS mode and the number of
blocked requests, and there is an option to open the page in an external
browser without filtering. Only trusted sites should be opened with filtering
relaxed.

The **Tap words in definitions to look them up** option (in the home screen's
more menu, off by default) adds lookup for a tap on plain text inside an
entry. Taps on links still follow the entry's own links; the setting does not
replace them.

## See also

- [Word-Form Lookup](./word-forms) — resolve inflected forms to their lemma.
- [Getting Started](./getting-started) — add dictionaries.
- [Issue #824](https://github.com/mumu-lhl/Ciyue/issues/824) — the proposal
  that introduced search modes.
