# Dictionary formats

Ciyue reads three dictionary families: **MDict** (`.mdx` / `.mdd`), **StarDict**
(`.ifo` / `.idx` / `.dict`), and **ZIM** (`.zim`). They hold headwords, HTML or
plain-text definitions, and the pictures and audio those definitions reference.

This page describes what is inside each format, what Ciyue reads, and how to convert
a dictionary between the formats it reads.

::: warning One dictionary per stem
Ciyue identifies a dictionary by its path without the extension, so `dict.mdx`
and `dict.ifo` in the same folder count as the same dictionary: only the MDX one
is imported. To keep both, give them different base names — `dict-mdx.mdx` and
`dict-stardict.ifo`, for example.
:::

## Importing other formats

In **Manage dictionaries**, choose the import/export arrows (or the
button listing formats on an empty library). Select one dictionary at a
time. On Android, select both DictD files together, since the document
picker may give the app access to just the selected files.

| Source | What to select |
| --- | --- |
| Lingvo | `.dsl` or `.dsl.dz` with Unicode text. Common styles, indentation, aliases, optional spellings and references are converted to HTML. |
| XDXF | `.xdxf` or `.xdxf.dz` with article keys, definitions and references |
| DictD | `.index` with the matching UTF-8 `.dict` or `.dict.dz` |
| Aard 2 | Single UTF-8 `.slob` file with plain or HTML articles, uncompressed or using zlib, bzip2 or LZMA2 |
| Babylon source | Unicode `.gls` or `.gls.dz` with blank lines separating articles |
| Yomitan | ZIP containing index.json and numbered term, kanji or metadata banks. Readings are searchable. Frequency and pitch positions appear in the article. |
| wudict | Markdown (`.md` or `.md.gz`) starting with a `#` title and `wudict: 1` (any `1.x`, e.g. `1.3`) on the second line |

The app keeps the original intact and creates a private StarDict snapshot.
Import again after editing the source. Identical conversions reuse the same
files. Removing a registration leaves the snapshot on disk except on Android
builds without the full flavor, where removal deletes the StarDict files.
Reimporting the source restores missing files.
Only import trusted dictionaries, since HTML articles can include active content.
The converter runs in memory. Desktop ZIP files are opened on demand. The decoded bank set, other input
files and decompressed text are limited to 128 MiB each. Other external resource packs, split SLOB volumes, legacy
code pages and custom presentation tags are not reproduced.

### Import details

Yomitan banks are processed in numerical order. Jitendex sense groups are
numbered individually. Forms stay outside the numbering, example keywords
are highlighted, and local query links open the corresponding headword.
The converter also handles DSL subentries and right-to-left GLS targets. As in [SilverDict](https://github.com/AlanHuang99/SilverDict), DSL images and recordings can come from a matching `name.dsl.files.zip`. Keep it beside `name.dsl` or `name.dsl.dz` on desktop, or select both together on Android. Ciyue retains the archive as a private resource ZIP without extracting its members.

Implementation references for interoperability and test cases include
[JapanColorado/jidoujisho](https://github.com/JapanColorado/jidoujisho),
[Manabitan](https://github.com/ManabiIO/manabitan),
[OwOtan](https://github.com/AuroraWright/owotan) and
[initial-ddl/GoldenDict](https://github.com/initial-ddl/goldendict).

For how these formats' cross-references and markup map onto Ciyue's link
schemes — and which semantics are lost or degraded in the StarDict snapshot —
see [Links and semantic loss in imported formats](../internals/dictionary-link-schemes#links-and-semantic-loss-in-imported-formats).

### Babylon binary glossaries (`.bgl`)

Compiled Babylon `.bgl` dictionaries can be imported on Android and desktop. Select a `.bgl` file on desktop, or import its folder on Android. Ciyue converts headwords, aliases and HTML definitions into a local StarDict copy. Keep the original file for reimport. Conversion needs temporary space for the inflated glossary as well as space for the resulting dictionary.

Rescanning the folder or selecting the same file again checks the source path, modification time, size, SHA-256 digest and converter version against private metadata. A changed source is converted before replacing the old copy. Invalid input leaves the last successful copy in place, and the dictionary keeps its ID and group assignments. Moving the file to a new path is normally a separate import, but on Android the folder import can copy files into Ciyue's private dictionaries directory, preserving subdirectories: non-full builds always do this, and full builds fall back to it when the picked folder's path cannot be resolved natively (for example on some external volumes). Because the registration key is the resulting private path, re-importing a folder with the same relative layout (e.g. `book.bgl` at the same position under the picked root) refreshes the existing registration; the same filename at a different relative path does not. No background file watcher runs.

Supported encodings are UTF-8, Windows-1250 through 1257, Windows-874, GBK and Shift JIS. Embedded media, inline charset changes and Babylon-specific annotation fields are not converted. Limits are 1 GiB inflated, 16 MiB per parsed block and two million index entries. Only import trusted sources.

**Manage Storage** lists *Converted Babylon copies* (registered — selecting the category opens dictionary management rather than clearing them) and *Unused Babylon copies*, which can be cleared.

## MDict

An MDict dictionary is one `.mdx` file plus optional resource files:

| File | Contents |
| --- | --- |
| `name.mdx` | headwords and definitions |
| `name.mdd` | pictures, audio, CSS, JS |
| `name.1.mdd`, `name.2.mdd` | further resource archives (the `1` and `2` are part of the name) |

They all share the base name. `name.mdx` is the only file Ciyue needs to import
the dictionary, but resources are only found when the `.mdd` files sit next to
it.

::: info
MDict itself is closed-source freeware (Octopus Studio) and the format has never
been published as a specification, so every open-source reader — including the
one Ciyue uses — was reverse-engineered from the files. That is also why support
differs between tools. Versions 1.2 and 2.0 (`GeneratedByEngineVersion` in the
header) are what everything handles; 3.0 changes the encoding rules and is only
partially supported, though dictionaries built with it are rare.
:::

Inside, `.mdx` is a 4-byte header length, an XML header in UTF-16LE (`Title`,
`Description`, `Encoding`, `StyleSheet`, …), then the key index and the record
blocks. Both are compressed in chunks, so a lookup only inflates the block it
needs. `.mdd` uses the same container with file paths as keys. Definitions are
HTML in practice, and resource references use relative names.

Ciyue reads `.mdd` and split `.N.mdd` archives, and falls back to loose files
next to the `.mdx` when a resource is in neither. An MDX compressed with LZO is
rejected on import with an "unsupported compression" message: re-compress it
with zlib or convert the file.

### On the desktop, GoldenDict-ng is the reference

MDict itself renders entries with the old Internet Explorer WebBrowser control
(the IE7/8 generation, with JavaScript stopping at ES5), so a modern `.mdx` that
relies on flexbox, `word-break`, `localStorage` or ES6 does not display
correctly in the app that defined the format. Since GoldenDict-ng is what most
people actually run on a PC, it — not MDict — has become the de facto reference
for new dictionaries. The [`pangloss`](https://lib.rs/crates/pangloss) converter
says so plainly:

> Every non-trivial format targets a concrete reader, f.e. goldendict-ng in the
> case of Mdict. While other readers may be able to import the format, they
> usually don't support the same range of features.

| Format | Target reader |
| --- | --- |
| Yomitan | Yomitan |
| StarDict | KOReader |
| MDict | GoldenDict-ng |
| DSL (read only) | GoldenDict-ng |

Traces of this "written for GoldenDict-ng, not MDict" habit show up everywhere.
For example, many third-party-packaged `.mdx` files carry `bword://word` links
directly — `bword://` is Babylon's `.bgl` cross-reference scheme, which the
original MDict does not understand at all; it only works because GoldenDict-ng
treats `bword://` and `entry://` as the same scheme. In other words, even files
in MDict's own format are authored against GoldenDict-ng's behaviour.

When a dictionary "looks broken" in one app, first check which reader it was
built for: entries are usually written against the newest engine, not the
oldest.

## StarDict

StarDict is a folder of small files that share a base name:

| File | Required | Contents |
| --- | --- | --- |
| `name.ifo` | yes | plain-text metadata: `bookname`, `wordcount`, `idxfilesize`, `sametypesequence`, … |
| `name.idx` | yes | headword index |
| `name.dict` | yes | definitions |
| `name.syn` | no | synonym index |

`bookname` is the title Ciyue shows. Each `.idx` record is the headword as UTF-8,
a `\0`, then a 4-byte big-endian offset and a 4-byte big-endian length into
`.dict`. Records are sorted by byte value, which is what makes the binary search
possible. A `.ifo` that carries `idxoffsetbits=64` uses 8-byte offsets instead
(the StarDict 3.0 layout).

`.dict` holds the definitions. With `sametypesequence` set, every record is a
concatenation of fields of exactly those types and carries no type bytes;
without it, every field is prefixed by one type byte. The common types:

| Type | Meaning |
| --- | --- |
| `m` | plain text |
| `h` | HTML |
| `g` | Pango markup |
| `x` | XDXF |
| `t` | phonetic transcription |
| `y` | Chinese Pinyin / Japanese kana |
| `r` | list of resource files |
| `W` | WAV audio |
| `P` | picture |

`.idx`, `.syn` and `.dict` may be stored compressed: `.idx.gz` / `.syn.gz`
(gzip) and `.dict.dz` (dictzip — a gzip container whose blocks can be read
independently, so lookups stay random-access). Ciyue reads all three spellings.

### Resource files: `res/` and `res.zip`

StarDict itself has no resource container: pictures and audio sit in a `res/`
folder next to the dictionary, and entries reference them as `res/pic.png` or
`pic.png`.

GoldenDict-ng extended this by letting the same folder ship as a zip, with no
unpacking:

| Path | Note |
| --- | --- |
| `res/` | plain directory |
| `res.zip` | archive with the contents of `res/` at its root |
| `name.res.zip` | same, named after the dictionary |

The archive must not add a top-level `res/` of its own — its root *is* `res/`.
Ciyue looks for `res/`, then `res.zip`, `name.res.zip` and `res/res.zip`, and
inside an archive accepts both `pic.png` and `res/pic.png`, so a zip built for
GoldenDict-ng works as it is.

## Which one to use

- **MDict** compresses better and is a single file, which is why most published
  dictionaries ship that way. It is also harder to open: reading or patching an
  `.mdx` needs a tool.
- **StarDict** is plain files and a tiny index format, so it is easy to inspect,
  diff and patch by hand, and almost every open-source dictionary app reads it.
  With `res.zip` and `.dict.dz` it no longer costs thousands of small files.

## Converting

Ciyue writes neither format. Use the tools below.

### MDict → StarDict (pyglossary)

[pyglossary](https://github.com/ilius/pyglossary) needs Python 3.12 or newer:

```bash
pip install pyglossary
pyglossary book.mdx book.ifo
```

Formats are detected from the extensions; pass `--read-format` /
`--write-format` when they are ambiguous (`pyglossary --help` lists the names).
Useful options:

- `--sqlite` — keep the intermediate data in SQLite instead of RAM; use it for
  large dictionaries.
- `--no-interactive` — for scripts; requires both file names.
- `--remove-html-all` — strip HTML from the definitions (needs `lxml` and
  `beautifulsoup4`); usually you want to keep it.

StarDict output has to be sorted, so pyglossary may switch to the SQLite mode on
its own.

### StarDict → MDict (mdict-utils)

pyglossary can read MDict but not write it. To go the other way,
[mdict-utils](https://github.com/zhansliu/mdict-utils) packs the plain-text
format that MDict tools use:

```bash
pip install mdict-utils
mdict -a source.txt book.mdx --title "My dictionary" --description "..."
```

`source.txt` holds one record per headword: the headword on its own line, the
definition after it, and a line with `</>` between records.

```
word
<p>definition</p>
</>
```

pyglossary's tab-separated output is one small step away from that; a short
script that splits each line and writes `</>` between entries is usually all it
takes.

The same tool is handy for inspection:

```bash
mdict -m book.mdx          # header
mdict -k book.mdx | head   # first headwords
mdict -q word book.mdx     # one entry
mdict -x book.mdx -d out/  # unpack entries and .mdd resources
```

## ZIM

The **ZIM** format (`.zim`, openZIM) is an open, highly compressed archive format originally designed to distribute Wikipedia, Wiktionary, Project Gutenberg, and other wiki or educational content offline.

| File | Contents |
| --- | --- |
| `name.zim` | Self-contained single-file archive containing articles, media, CSS, JS, and metadata |

A ZIM dictionary is a single self-contained file. Ciyue indexes article headwords and redirects, serves embedded media (images, stylesheets, fonts, audio, video), and caches the index into `.cidx` for instant startup.

::: info
ZIM archives are published by [Kiwix](https://www.kiwix.org/) and [openZIM](https://openzim.org/). You can download offline copies of Wikipedia, Wiktionary, Wikibooks, Stack Exchange, and more in hundreds of languages.
:::

## Common pitfalls

- **Keep the base name.** Renaming one file of a pair (`.mdx` + `.mdd`) or a trio
  (`.ifo` + `.idx` + `.dict`) breaks the dictionary; rename them together.
- **`res.zip` without an outer folder** if the dictionary also has to work in
  GoldenDict-ng.
- **Check the title after converting.** It comes from the MDict header or the
  StarDict `bookname`, whichever the converter wrote; an empty one falls back to
  the file name.
- **Audio may stop working.** pyglossary rewrites MDict's
  `<a href="sound://…">` into `<audio src="…">`, which some readers do not
  render. If the speaker icon disappears after conversion, that is why.

## Where to find dictionaries

- [FreeMdict forum](https://forum.freemdict.com/) — the largest community for
  MDX/StarDict dictionaries, with format discussions and conversion recipes.
- [GoldenDict-ng's format notes](https://xiaoyifang.github.io/goldendict-ng/dictformats/)
  — the reference for `res.zip`, dictzip and the other formats it reads.

Respect the licence of whatever you download or convert; many dictionaries are
only free for personal use.

## Related

- [Getting started](./getting-started) — importing a dictionary.
- [Word-form lookup](./word-forms) — Hunspell files, which are separate from the
  dictionary format itself and must be UTF-8.
- [FAQ](./faq) — import errors and display problems.
