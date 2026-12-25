# Text recognition (OCR)

On Android, Ciyue can recognize text in images and on screen, then look up words in your dictionaries. Recognition runs on-device with PP-OCR models — no text or image is sent to a server. There are three ways to use it:

- **Image lookup** — pick a photo or screenshot and tap a word in it to look it up.
- **Read text on screen** — a floating button lifts text from other apps and looks words up in a selection overlay.
- **Image input for translation** — recognize a whole passage from an image and insert it into the translation box.

All three share the same OCR models and the **Text recognition** settings under **Settings → Other**.

## Install an OCR model

Recognition needs at least one active OCR model. Open **Resource Store** and download a model from the catalog, or import your own under **Import OCR Models** (a folder or ZIP containing `det.onnx`, a recognition `.onnx`, and `inference.yml`). Activate the model after installing; you can also import from the **OCR models** row in **Settings → Other → Text recognition**. Multiple enabled models are always used together.

::: tip
OCR models are distributed through the Ciyue-Store catalog rather than bundled with the app, so pick one that covers the writing systems you read. If no model is active, the image lookup page asks you to download or enable one first.
:::

### Word splitting script

**Settings → Other → Text recognition → Word splitting script** chooses how recognized text is split into words: **Automatic** (Han-only text defaults to Chinese, kana to Japanese) or a fixed script — Latin, Cyrillic, Chinese, Japanese, Korean, or Devanagari. Override it when automatic detection picks the wrong word boundaries.

## Image lookup

Tap **Image lookup** on the home screen to choose a picture from the gallery or camera. Ciyue decodes and orients it, runs recognition, and shows the result with the words overlaid:

- **Tap a word** to look it up in your dictionaries.
- **Drag** across words to select a phrase.
- **Pinch with two fingers** to zoom and pan; one finger still looks up and selects words at any zoom level.
- **Rotate 90° / 180° / 270°** to re-run recognition on a sideways picture (applied after EXIF orientation).
- **Choose another image** to start over.

## Read text on screen

Enable **Read text on screen** in **Settings → Other** (Android only). It adds a floating button that captures the current screen and shows recognized words over it; tap a word to look it up in Ciyue. Two permissions are involved:

- **Display over other apps** — required for the floating button and the word-selection overlay.
- **Screen capture access** — on Android 11 (API 30) and later, enable Ciyue once in Android Accessibility settings so scans no longer ask for capture permission on every use. If Android shows "Restricted setting", allow it in Ciyue's App info first. On older Android versions this option is hidden and each scan uses the system screen-capture consent dialog instead.

The floating bubble stays where you placed it and only hides at the screen edges, so it does not jump around when apps resize. Lookup also works when Ciyue starts from the background.

## Image input for translation

On the translation page, **Recognize text from image** runs the image OCR flow and inserts the full recognized text — preserving punctuation and line breaks — into the translation input. If the box already has text, choose **Append** or **Replace**.

## See also

- [Translation](./translation) — translate the recognized text with parallel sources.
- [Search Modes](./search-modes) — the lookup modes available for each word.
- [Getting Started](./getting-started) — install Ciyue and add dictionaries.
