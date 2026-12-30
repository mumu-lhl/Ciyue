# The ColorDict Protocol and Selection Avoidance

When you select a word in a reader such as [Moon+ Reader](https://www.moondownload.com/)
(静读天下) or [FBReader](https://github.com/geometer/FBReaderJ) and tap
**Dictionary**, the reader hands [Ciyue](https://github.com/mumu-lhl/Ciyue) the word
together with a small piece of **popup geometry**. Ciyue uses it to place a
half-screen window on the side of the screen that does not cover the selected
word — the intended behavior on both sides, though whether the popup actually
avoids the selection depends on the geometry the reader reports. This path does
not use Android's standard
[`ACTION_PROCESS_TEXT`](https://developer.android.com/reference/android/content/Intent#ACTION_PROCESS_TEXT);
it uses an older, undocumented convention that is still widespread among Android
readers: the **ColorDict Intent protocol**.

The [floating window FAQ](../guide/faq) covers how to set up and use the
floating window. This page explains *why* the protocol looks the way it does,
*where* the geometry parameters came from, and what a compatible reader or
dictionary app
*must* (and *need not*) implement.

## What the protocol looks like

On 24 January 2011, Social & Mobile — the makers of ColorDict — published the
[ColorDict Intent API for 3rd party developers](https://blog.socialnmobile.com/2011/01/colordict-api-for-3rd-party-developers.html),
defining two actions:

- `colordict.intent.action.SEARCH`: look up a word and show the result as a popup (the focus of this page);
- `colordict.intent.action.PICK_RESULT`: return the user's selected definition via `startActivityForResult`.

`SEARCH` takes nine extras:

| Extra | Meaning |
| --- | --- |
| `EXTRA_QUERY` | the word to look up |
| `EXTRA_FULLSCREEN` | whether to display full-screen |
| `EXTRA_HEIGHT` | popup height in pixels |
| `EXTRA_WIDTH` | suggested width in pixels |
| `EXTRA_GRAVITY` | which side of the screen the popup attaches to (`Gravity.TOP` / `Gravity.BOTTOM`) |
| `EXTRA_MARGIN_LEFT` / `TOP` / `RIGHT` / `BOTTOM` | margins in pixels |

The blog's example hardcodes the values: `EXTRA_HEIGHT = 400`,
`EXTRA_GRAVITY = Gravity.BOTTOM`, `EXTRA_MARGIN_LEFT = 100`. It states that you
"can use PopUp dialog style ColorDict result on your app" and "can specify
FrameLayout LayoutParams for dialog", and includes an `isIntentAvailable()` helper
— the ancestor of the "query apps that support this protocol" logic used today by
both Ciyue and readers.

**The crucial point: the original document says nothing about computing geometry
from the selection position, and never specifies what the margins should be.**
It only says a popup *may* carry geometry; it does not say *how* that geometry is
derived.

## Where the geometry came from: a standard with no spec

"Put the popup in the half of the screen that avoids the selected word" —
something that now seems obvious — was **not** part of the protocol when it was
published. It evolved later inside the readers themselves, and only then did
dictionary apps have to adapt to it.

### Readers invented dynamic calculation independently

Only the reader knows where the selection sits in its own text layout; a
dictionary app cannot. So readers began translating the selection position into
`EXTRA_GRAVITY` / `EXTRA_HEIGHT` in the intent, leaving the dictionary to place
the window accordingly. Two representative implementations:

- **[Moon+ Reader](https://www.moondownload.com/) (静读天下)**: compares the
  selected line's y coordinate with half the screen height; for a selection in the
  upper half it sends `Gravity.TOP` (48) with a height reaching to the bottom of
  the screen, and for the lower half `Gravity.BOTTOM` (80) with a height reaching
  to the top. The height **subtracts one line height** to leave the selected line
  uncovered; all four margins are `4`.
- **[FBReader](https://github.com/geometer/FBReaderJ) (open-source FBReaderJ)**:
  `PopupFrameMetric(metrics, selectionTop, selectionBottom)` compares the space
  above and below the selection, takes the larger side minus a small inset, and
  clamps it between `minHeight` and `maxHeight` (at most 2/3 of the screen height).

Tellingly, the two readers **disagree on the meaning of `EXTRA_GRAVITY`**:
FBReader writes `Gravity.BOTTOM` for "place the window at the bottom", while
Moon+ Reader reportedly writes `Gravity.TOP` when the selection is in the upper
half — a mapping that is not verified in this repository. Dictionary apps do not
invert gravity per reader: Ciyue anchors the requested band at the top for
`Gravity.TOP` and at the bottom for `Gravity.BOTTOM`, then aligns the popup
inside that band according to the user's popup position. Under the `TOP` mapping
described above, avoidance is therefore not guaranteed: a top-anchored band tall
enough to reach the selection can still cover it. This is characteristic of a
*de facto* standard that converges loosely through implementations rather than
a specification.

### How dictionary apps pick it up

A dictionary app needs to detect whether a given call carries geometry, and then
lay out its window accordingly:

- **[GoldenDict Mobile](http://goldendict.mobi/)**: `PopupActivity` parses all
  nine extras and **only applies the geometry layout when both `EXTRA_HEIGHT` and
  `EXTRA_GRAVITY` are present** — using those two keys as the signal that the
  caller supplied popup position. It uses an ordinary Dialog-themed Activity
  (translucent), needs no overlay permission, and does not track touch to locate
  the window.
- **[Ciyue](https://github.com/mumu-lhl/Ciyue)**: `ProcessTextActivity` receives
  the ColorDict / GoldenDict actions. `ColorDict.hasGeometry()` checks for
  `EXTRA_HEIGHT` / `EXTRA_WIDTH` / `EXTRA_GRAVITY` or any margin; with geometry it
  enters `HALF` mode, without it falls back to a `TRANSPARENT` centered card.
  `ColorDict.geometry()` normalizes `EXTRA_GRAVITY` to `TOP`/`BOTTOM` along the
  vertical axis and reads positive width/height and the four margins.
  `FloatingWindowActivity.applyWindowLayout()` sets the size with
  `Window.setLayout/setGravity` **when the window is created**, then limits it
  to the user's configured panel fractions via `readPanelFraction` (which may be
  set as high as 1.0, so this does not by itself guarantee a non-full-screen
  popup).
  When forwarding the intent to the floating Activity, `forwardGeometry()` copies
  only geometry-related keys so unrelated extras cannot affect the layout.

Ciyue deliberately **ignores** the four margins sent by readers: mainstream
readers (Moon+ Reader among them) report a fixed `4` on every side, which is a
compatibility value rather than positional information. The window position is
determined by `EXTRA_GRAVITY` and `EXTRA_HEIGHT`.

## Difference from `ACTION_PROCESS_TEXT`

Android 6.0 introduced `ACTION_PROCESS_TEXT` as the system-level "hand selected
text to a third party" intent, but its extras are only `EXTRA_PROCESS_TEXT` and
`EXTRA_PROCESS_TEXT_READONLY` — **no position information at all**. The
dictionary receives an isolated word and can only present it in a fixed shape
(full-screen page or centered card) without knowing which side to avoid.

The two are therefore **complementary**, not substitutes:

| | `ACTION_PROCESS_TEXT` | ColorDict protocol |
| --- | --- | --- |
| Payload | text | text + popup geometry |
| Position info | none | `EXTRA_GRAVITY` / `EXTRA_HEIGHT` / `EXTRA_WIDTH` / margins |
| Dictionary layout | fixed (full-screen / centered card) | half-screen avoidance of the selection |
| Standardization | official Android standard | undocumented *de facto* standard |

This is why a convention defined by a 2011 closed-source app is still maintained
by modern dictionaries such as [Ciyue](https://github.com/mumu-lhl/Ciyue),
[GoldenDict Mobile](http://goldendict.mobi/),
[DictTango](https://github.com/Jimex/DictTango-Android) and
[Eudic](https://www.eudic.net/) (欧路), and by readers such as
[Moon+ Reader](https://www.moondownload.com/),
[FBReader](https://github.com/geometer/FBReaderJ),
[Legado](https://github.com/LegadoTeam/legado) and
[Legado with MD3](https://github.com/HapeLee/legado-with-MD3): `PROCESS_TEXT`
solves "get the word there", while the ColorDict protocol additionally solves
"don't cover the line I'm reading".

## Ecosystem at a glance

Support for this protocol varies across open-source readers — worth knowing when
implementing either side:

| Reader | External dictionary path | Dynamic geometry |
| --- | --- | --- |
| [Moon+ Reader](https://www.moondownload.com/), [FBReader](https://github.com/geometer/FBReaderJ) | ColorDict protocol | Yes (origin of the *de facto* standard) |
| [Librera](https://github.com/foobnix/LibreraReader) | Probes ColorDict / `PROCESS_TEXT` / `ACTION_SEARCH` / `ACTION_SEND` | No; fixed 3/4-screen height, bottom-aligned |
| [KOReader](https://github.com/koreader/koreader) | Mostly `ACTION_SEND`; its `colordictAction` actually sends `aard2.lookup` | No |
| [Readest](https://github.com/readest/readest) | `ACTION_PROCESS_TEXT` | No (bundled StarDict/MDict parsing) |
| [Legado](https://github.com/LegadoTeam/legado) (LegadoTeam fork) | ColorDict protocol | Yes (computed from the selection) |
| [Legado with MD3](https://github.com/HapeLee/legado-with-MD3) (HapeLee fork) | ColorDict protocol | Yes (computed from the selection) |

Note that having "ColorDict" in the name does not guarantee this protocol is used:
[KOReader](https://github.com/koreader/koreader)'s dictionary table lists
ColorDict but actually sends `ACTION_SEND`, and
[Readest](https://github.com/readest/readest) mentions ColorDict in comments only
as an `ACTION_PROCESS_TEXT` receiver.

## Guidance for implementers

- **Reader side**: to let the dictionary avoid the selection, send
  `colordict.intent.action.SEARCH` (optionally also supporting
  `goldendict.intent.action.SEARCH`) with `EXTRA_QUERY`, a non-full-screen
  `EXTRA_FULLSCREEN`, and `EXTRA_GRAVITY` / `EXTRA_HEIGHT` computed from the
  selection; reporting `4` for all four margins is sufficient. Also declare both
  actions in `<queries>` in `AndroidManifest.xml`, or Android 11+ package
  visibility will break app discovery.
- **Dictionary side**: treat the presence of both `EXTRA_HEIGHT` and
  `EXTRA_GRAVITY` as the "has geometry" signal, matching GoldenDict; when geometry
  is absent, fall back to a centered or full-screen card rather than assuming all
  nine extras are always present.
- **Both sides should support `ACTION_PROCESS_TEXT`**: it covers dictionaries and
  readers that do not implement the ColorDict protocol, and is the modern
  complement to this older convention.

## References

- [ColorDict Intent API for 3rd party developers](https://blog.socialnmobile.com/2011/01/colordict-api-for-3rd-party-developers.html) (Social & Mobile, 2011-01-24)
- [Android `ACTION_PROCESS_TEXT`](https://developer.android.com/reference/android/content/Intent#ACTION_PROCESS_TEXT)
- Ciyue implementation: `android/app/src/main/kotlin/org/eu/mumulhl/ciyue/` —
  `FloatingWindowSettings.kt`, `FloatingWindowActivity.kt`,
  `ProcessTextActivity.kt`, `TextIntentUtils.kt`
