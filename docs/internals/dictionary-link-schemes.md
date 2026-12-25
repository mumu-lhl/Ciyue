# Dictionary Link Schemes: A Deep Dive

Ciyue supports the link conventions that MDict, Babylon and GoldenDict
dictionaries already use. The [Dictionary Links](../guide/dictionary-links) page lists
the shapes you can *write*. This page explains *why* those rules exist — by
looking at how GoldenDict-ng, MDict and Babylon actually treat them, where
Ciyue goes further, and what a compatible reader must (and must not) support.

## Two layers of schemes

Every link scheme in this ecosystem falls into one of two layers.

**Authored into dictionary files** — what dictionary makers actually write:

| Scheme | Origin | Meaning |
| --- | --- | --- |
| `entry://word` | MDX / MDict | jump to entry `word` |
| `bword://word` | Babylon `.bgl` | same as `entry://word` |
| `gdlookup://localhost/word` | GoldenDict-ng | cross-dictionary lookup of `word` |
| `sound://file` | MDX / Babylon | play audio `file` |

**Generated at runtime by GoldenDict-ng's loaders** — never present in a source
file: `gdau`, `bres`, `gico`, `gdprg`, `gdtts`, `gdinternal`.

GoldenDict-ng registers *both* `bword` and `entry` (and `gdlookup`) as custom
URL schemes and treats them identically: it extracts the headword and looks it
up across all loaded dictionaries (`main.cc` registers the schemes;
`utils.hh` resolves `bword`/`entry`/`gdlookup` the same way). That is why a
single reader can follow either spelling.

### Cross-format mixing only works in GoldenDict-ng

Because each loader only rewrites *its own* scheme, you can build hybrids that
only GoldenDict-ng understands:

- An **MDX that contains `bword://word`**: the MDX loader's link rewriter only
  knows `entry://` and `sound://`; it leaves `bword://` untouched, and the
  global `bword` scheme handler picks it up. Original MDict never sees `bword:`
  and cannot follow it.
- A **Babylon `.bgl` that contains `entry://word`**: the BGL loader only
  normalizes `bword:`, so `entry://` passes through to the global handler.
  Original Babylon does not understand `entry://`.

Even for the "standard" spelling the behavior differs: GoldenDict-ng rewrites
`entry://word` into `gdlookup://localhost/word`, a lookup that spans **all**
loaded dictionaries, whereas MDict's own `entry://` only jumps **within the
current `.mdx`**.

## `sound://` and the StarDict conversion trap

`sound://` is the MDX/Babylon audio convention. In GoldenDict-ng **only the MDX
loader** rewrites `sound://` → `gdau://` (the internal audio scheme). The
StarDict loader does *not* rewrite `sound://`: its link rewriter passes any `a`
link that contains a `:` through untouched, and its `<audio>` handler only
converts sources that have **no** `://` in them. Since `sound` is not a
registered scheme, a `sound://` link surviving into a StarDict file is simply a
dead link.

This is exactly why converting an MDX to StarDict with a tool that keeps the
MDX-style `sound://` links makes the audio stop working: the audio tag is no
longer rewritten. By contrast, `<audio src="relative.wav">` (no `://`) *does*
work in the StarDict loader, because it gets rewritten into `gdau://`.

Practical guidance:

- If a dictionary has MDX audio, just load the original MDX — it is natively
  supported and `sound://` is handled correctly.
- If you must produce StarDict, make the converter emit StarDict-native relative
  resources (a relative `<audio>` source, or the `snd:` resource form) rather
  than MDX-style `sound://` links.

## `gdlookup://localhost/word` — the stable cross-reference

Unlike `gdau://` (below), this form is **stable and portable**:

- `localhost` is a hard-coded constant in GoldenDict-ng's scheme handling; the
  meaningful part is the headword in the path.
- Resolution looks the word up across all loaded dictionaries, so moving,
  renaming, or copying the dictionary file does not matter.
- It is content-addressed, not location-addressed, which means it can be
  hand-authored — and indeed appears in real dictionaries (including some made
  by the Ciyue author).

Ciyue supports it: its entry-URL check accepts `gdlookup` with host
`localhost`.

### Why `localhost` at all?

The original GoldenDict commit `e4e5a969` (Konstantin Isakov, the GoldenDict
author) says it plainly:

> Switch to `gdlookup://localhost/word` scheme in dsl word references. This
> fixes cases with uppercased/capitalized words.

A URL **host** is always folded to lower case by the parser; a **path** is not.
`gdlookup://Word` would arrive as `word`, breaking case-sensitive lookups. The
dummy authority `localhost` exists for one reason: to push the headword into
the **path**, where its case is preserved.

Ciyue rediscovered the same bug and fixed it in the same way. Earlier Ciyue
carried the headword in the host, so `entry://Abend` arrived as `abend`, and
`entry://A.D.` / `entry://tag:sumeru` were parsed as `host:port` and resolved
to nothing (the `:` in `tag:sumeru` is read as the port separator — a pitfall
first hit while building a Genshin dictionary, where links like
`entry://tag:sumeru` are used). The fix moves the word into the path as
`gdlookup://localhost/<percent-encoded>`, which is exactly the shape GoldenDict
uses, for exactly the same reason. Those cases are now permanent regression
tests in Ciyue.

## `gdau://` — why a compatible reader can ignore it

`gdau://<id>/file` looks similar to `gdlookup://` but is fundamentally
different:

- `<id>` is an **MD5 of the dictionary's absolute file path(s)**
  (`makeDictionaryId` in GoldenDict-ng). It changes if the file moves or the
  machine changes.
- `<file>` is the resource name within that dictionary.
- It is resolved by looking the dictionary up *by that id hash*, then fetching
  the resource.

Because the id is a path-derived hash, `gdau://` is **not portable and not
authorable** — you cannot write a `gdau://` link that works anywhere but the
machine/session that produced it. And it is only ever *emitted at runtime* by
GoldenDict-ng's loaders (MDX rewrites `sound://` → `gdau://`; StarDict rewrites
`<audio src="rel">` → `gdau://`). No source dictionary file contains `gdau://`.

So a third-party reader that wants to be a superset of GoldenDict-ng should
support the *authored* layer (`entry`, `bword`, `gdlookup://localhost/…`,
`sound://`) and need not — and should not expect to receive — `gdau://`. Ciyue
uses its own audio plumbing (`sound://` plus a local HTTP server serving the
dictionary's `res/` and `.mdd` resources) instead.

## `#` handling: where Ciyue is a strict superset

For the **anchor** (scroll-to) part, GoldenDict-ng and Ciyue are equivalent:
both carry it as a `?gdanchor=` query parameter rather than a `#` fragment,
precisely so the fragment is not swallowed before the handler sees it.

The difference is what happens when a **special character appears inside the
headword itself**:

- GoldenDict-ng inserts the headword **raw** into the path
  (`gdlookup://localhost/<word>`). A `#` (or `?` or `/`) inside the word becomes
  a fragment/query/path separator and truncates the word; its `gdlookup` +
  fragment branch then falls back to a fragile `window.location = url`.
- Ciyue **percent-encodes every byte** of the headword, so `#` → `%23`,
  `/` → `%2F`, `?` → `%3F` never collide with URL syntax. The word round-trips
  intact (verified by tests such as `a%2Fb` → `a/b` and
  `%74%61%67%3A…` → `tag:sumeru`). Ciyue also rescues a `#` that survives in
  the fragment when the page script did not rewrite the link.

So on the "special characters inside the identifier" axis, Ciyue ⊃
GoldenDict-ng.

## Links and semantic loss in imported formats

The import formats — Babylon `.bgl`, Lingvo DSL, GLS, XDXF, DictD, SLOB, Yomitan and wudict — are converted into private StarDict snapshots: a headword → HTML fragment + optional `res.zip` container. Ciyue treats StarDict as a shell and defines link and rendering semantics in the host, so each format's authored link conventions are folded into the scheme set described above rather than preserved as format-specific protocols.

**Link normalisation pipeline.** The converters emit `entry://` for the references they generate (DSL `<<word>>` / `[ref]`, XDXF `<kref>`, Yomitan `?query=` links), while `bword://` written in BGL/GLS/SLOB articles passes through unchanged. `normalizeDictionaryUrls` (`lib/models/dictionary_links.dart`) then rewrites both `bword://` and `sound://` — moving the payload into the path so the URL parser does not fold its case — and the injected `entry_link_script.dart` accepts `entry://`, `bword://`, `gdlookup://localhost/…` and `sound://`. Entry references resolve to `gdlookup://localhost/<percent-encoded word>` with `?gdanchor=` for anchors and lead to a lookup; `sound://` links normalise to `sound://localhost/<percent-encoded file>` and route to audio playback instead. Relative `<audio src="…">` becomes a `sound://` link via `rewriteMediaTags` (`lib/services/media_tags.dart`); sources that already carry a scheme are left alone. So `bword://` is an authored spelling difference, not a Babylon-only semantic that survives conversion.

**What each format adds, and what survives the conversion:**

| Format | Authored links / extra semantics | After conversion |
| --- | --- | --- |
| Babylon `.bgl` | `bword://`; superscript postfixes (`$1$`, homonym order); RTL articles; aliases; embedded media, inline charset changes and annotation fields | Links normalised; headwords, aliases, HTML and RTL kept; embedded media, inline charset changes and annotation fields dropped |
| Lingvo DSL | `<<word>>`, `[ref]`, `@` subentries → `gdlookup`; `[s]` → `bres` / `gdau` in goldendict-ng (`[wav]` is not converted by Ciyue); `[b/i/c/m/s/ex/p/trn/t]`, `~` headword, `&#123;&#123;…&#125;&#125;`, `(…)` optional headword expansion, `name.dsl.files.zip` | References → `entry://`; `[s]` resources → `<img>` / `<audio src="res/…">` (with `name.dsl.files.zip` kept as `res.zip`), whereas `[wav]` tags are dropped and only their text remains; colours, indentation and card styling degrade to `span` / `div` classes |
| GLS | `bword://`, `word#anchor` → `?gdanchor=`; `### Target language:` header, `\|`-separated headwords, RTL | Header parsed, RTL applied, headwords split; richer markup largely passed through or degraded |
| XDXF | `<kref>` → entry, `<iref>`, `<rref>` resources; `<k>` / `<opt>` / `<ex>` / `<gr>` / `<tr>` / `<c>` schema | `<kref>` → `entry://`, `<rref>` images → `<img src="res/…">` (the image file itself is **not** copied into the snapshot), other elements mapped to `sd-*` HTML classes |
| SLOB (Aard 2) | `w:` / `s:` prefixes and `#` anchors rewritten to `bword:` / `gdlookup` in goldendict-ng (`aard.cc`); content types, TOC, tags, resources | Only `text/plain`, `text/html` and `application/xhtml+xml` are read; `w:` / `s:` prefixes are **not** rewritten, so such links remain literal |
| Yomitan | `?query=` local links → entry; term / kanji / freq / pitch / tag banks, sense groups, example keywords, readings | Sense groups numbered, keywords `<mark>`ed, xrefs coloured, readings indexed as extra headwords; freq / pitch / tags degrade to plain-text notes |
| DictD | none (index + data), the simplest | Plain text escaped |
| wudict | Markdown + `# title` / `wudict: 1`, minimal | Rendered as HTML |

**Runtime-only schemes are never emitted.** goldendict-ng's loaders generate `gdau://`, `bres://`, `gdvideo://` and `gdprg://` at runtime (DSL `[s]` / `[wav]` → `bres` / `gdau`, BGL/GLS media → `bres`). Ciyue does not parse these: its converters emit StarDict-native relative resources (`res/…` plus `<audio>` / `<img>`), which the host resolves through its `res/` lookup and local HTTP server, as described in the `gdau://` section above.

The practical consequence: a converted snapshot is readable by any StarDict reader, but its cross-references, audio and RTL behaviour depend on Ciyue's host layer, and a few format-specific semantics — DSL cards/colours, BGL embedded media, Yomitan interactive pitch/tags, SLOB `w:` / `s:` links — are lost or degraded. See [Importing other formats](../guide/dictionary-formats#importing-other-formats) for what to select for each source.

## Summary

| Scheme | Authored? | Stable / portable? | GD-ng | Ciyue |
| --- | --- | --- | --- | --- |
| `entry://word` | yes (MDX) | yes | yes | yes |
| `bword://word` | yes (Babylon) | yes | yes | yes |
| `gdlookup://localhost/word` | yes (can be hand-written) | yes (content-addressed) | yes | yes |
| `sound://file` | yes (MDX/Babylon) | yes | MDX loader rewrites → `gdau` | yes (+ local server) |
| `<audio src="rel">` | yes | yes | StarDict loader → `gdau` | yes |
| `gdau://<id>/file` | no (runtime only) | no (path-MD5 id) | yes (internal) | no (own audio mechanism) |
| `bres`/`gico`/`gdprg`/`gdtts`/`gdinternal` | no (runtime only) | no | yes (internal) | no (own resource mechanism) |

**Takeaway.** To be a true superset of GoldenDict-ng at the *dictionary-loading*
layer, support the de-facto authored conventions — `entry`, `bword`,
`gdlookup://localhost/…`, and `sound://`. The GD-internal schemes
(`gdau`, `bres`, `gico`, `gdprg`, `gdtts`, `gdinternal`) are runtime artifacts;
substitute your own resource mechanism for them rather than trying to parse
them.
