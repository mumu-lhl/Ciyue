# Reading mode

Reading mode turns a dictionary into a book. It walks the entries in the order the dictionary stores them instead of looking words up, so a whole dictionary can be read from beginning to end — including the parts no lookup would ever take you to.

It is its own tab, **Reading**, the one just before **Settings**, and it is a separate page with its own search box: what you do here does not change the lookup tab, and reading does not add to the history list.

## Getting in

| Way in | What it starts at |
|---|---|
| The **Reading** tab | Where you left off |
| **Read from here** in an entry's toolbar | The word on screen, in that dictionary |
| **Random word** on the home page or the shuffle button | A random entry of the current group |

*Read from here* appears for the dictionaries that can be browsed, which is MDX, StarDict, ZIM and personal dictionaries. In the **Expansion** layout every dictionary panel gets its own button, so each panel starts its own dictionary instead of all of them starting the first one. **Settings → Other** can turn the button off.

The dictionaries you can read are those of the current group, the same set a lookup uses; reading a dictionary from another group means switching the group first. When a group holds nothing that can be read, the page says so instead of showing an empty entry.

## The order is the dictionary's, not the alphabet

| Format | Order |
|---|---|
| MDX, once its `.cidx` index exists | Normalised headwords in byte order — roughly alphabetical for Latin and Cyrillic, not alphabetical at all for Chinese and Japanese |
| MDX without that index (first open, or the cache was cleared) | The key block's own order, which the dictionary's author chose |
| StarDict | Its `.idx` order |
| ZIM | Dirent order |
| Personal dictionary | The order the words were added |

So a Japanese dictionary may open on a `#凡例` note, pass through its Latin-script entries, then the kana ones, and end in the difficult Chinese character (aka kanji) entries; the middle of the slider is whatever entry happens to sit there. The number on the jump bar is a position, nothing more: it is not how much of the dictionary you have read, and it is not a letter.

Two consequences:

- **Stepping skips neighbouring entries that share a headword.** Dictionaries store several entries under the same spelling for aliases and variants, and stopping on two identical pages in a row reads like a bug.
- **Jumping to a number skips nothing.** If entry 2000 is the second copy of a headword, entry 2000 is what you get — a jump that quietly moved one further would be worse than landing on a duplicate.

## Turning pages

| Way | What it does |
|---|---|
| `‹` / `›` in the toolbar | Previous / next entry |
| `←` / `→` | The same, from the keyboard |
| A horizontal swipe | The same, on a touchscreen |
| The shuffle button | A random entry, never the one on screen |

A swipe is judged by its velocity when it is a flick and by its distance when it is a slow drag; a drag shorter than about a finger's width does nothing, so scrolling an entry never turns the page by accident. With a mouse, dragging still selects text.

The keyboard works the same on Android with a physical keyboard — [Keyboard shortcuts](/guide/keyboard-shortcuts#reading-mode) has the keys, and the note about a swipe that starts at the screen edge.

## Jumping by number

The bottom bar is the whole dictionary on one slider, plus a pin button.

- **Drag the slider** and the headword under your thumb is printed above it; nothing loads until you let go. In a dictionary of two million entries a pixel is tens of thousands of entries, so the word is the only thing that says where you will land.
- **Tap the pin** and type a number. Out of range, empty and non-numeric input is ignored and the position does not move.

The bar is absent when a dictionary holds a single entry.

## Finding an entry here

The search box belongs to this dictionary, and answers with a position in it:

| You | It does |
|---|---|
| Type | Lists up to 50 headwords beginning with what you typed; tapping one goes there |
| `Enter` or the return button | Jumps to the exact spelling. When the dictionary has none and Hunspell is on, it resolves spelling variants (`发` → `發` / `髪`): one variant jumps, several ask which. When nothing resolves, it jumps to the first prefix match |

The return button is not a second way to do the same thing. A Japanese input method keeps `Enter` for itself while it composes, and then the app never sees the key; the button works either way.

Variants are asked about rather than guessed, because `发` is the simplified form of both `發` and `髪` and only you know which page was meant. The list closes the moment you jump, so it cannot end up sitting on top of the entry you landed on.

## Following a link

A link inside the entry opens its target in a sheet over the page. Reading keeps its place, and closing the sheet puts you back on the entry you were reading. *Open in lookup* in the sheet is the way out when you want the whole lookup page for that word.

## Where you stopped

Every dictionary remembers its own position and returns to it — after switching dictionaries, and after restarting the app. A cold start opens the first readable dictionary of the current group.

The position is stored as a number together with the headword. The number is the exact answer but only means something under the same index, and the index is rebuilt whenever the `.cidx` cache is cleared; the headword is the part that stays true. So the app checks whether the stored number still holds the stored word, and re-finds the word when it does not.

## Settings

**Settings → Other**:

| Setting | Default | Effect |
|---|---|---|
| Show "Read from here" on entries | On | The toolbar button described above |
| Skip alias entries | Off | Steps over entries whose content is only a redirect to another headword. Only MDX dictionaries are inspected, and a dictionary with a pronunciation index for its Chinese character entries is what this is for |

The entry's toolbar follows the **toolbar layout** setting, so the actions sit where you chose for the lookup page rather than somewhere reading-specific. The jump bar also carries the e-ink paging buttons when the e-ink layout asks for them.
