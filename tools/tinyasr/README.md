# Optional TinyASR companion for Android 12+ (arm64)

This is a separate APK, built outside the Ciyue Gradle project. The companion
sources in this directory are GPL-3.0-or-later. They use the
[TinyASR library and models](https://github.com/dkaraush/tinyasr/tree/39021c5372df3d311c9968583c60331e03ab097b)
by the TinyASR contributors. The build includes the upstream license.
When distributing the companion, provide the corresponding sources, pinned
upstream sources and build instructions with it. Ciyue does not link the library.

## Build from this directory on Linux

Install Python 3, tar, JDK 21, zip, Rust stable with rustup, Android platform 35, build tools
35 and NDK r27d. Use absolute paths and a clean checkout.

    export ANDROID_JAR="$ANDROID_HOME/platforms/android-35/android.jar"
    export BUILD_TOOLS="$ANDROID_HOME/build-tools/35.0.0"
    export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/27.3.13750724"
    export TINYASR="$HOME/tinyasr"
    git clone https://github.com/dkaraush/tinyasr.git "$TINYASR"
    git -C "$TINYASR" checkout 39021c5372df3d311c9968583c60331e03ab097b
    rustup target add aarch64-linux-android
    bash build.sh
    "$BUILD_TOOLS/apksigner" sign --ks /path/to/your.keystore --out tiny.apk tiny-unsigned.apk
    "$BUILD_TOOLS/apksigner" verify tiny.apk
    adb install -r tiny.apk

The APK includes the joint English/Persian model, Silero VAD and TinyLID.
Uninstall the companion to remove all three. No model download occurs at runtime.

## Try it

Only install a build you trust. Package names do not authenticate publishers.
Reopen Conversation, expand speech models and enable TinyASR. Choose automatic
detection for bilingual turns or select a specific side. Captions use the
selected input language. Check both draft and final text and export SRT/VTT.
The existing segmenter supplies snapshots and final segments, each decoded
independently. Word times refine the final cue within the capture window.
Compare single-word search with a forced language in Conversation if automatic
identification is unreliable on short input.

The search microphone is a separate opt-in per lookup. Recognition sends
16 kHz mono PCM via read-only shared memory to the installed local provider.
Ciyue checks the package and rejects companions with Internet permission.
The companion requests no permissions, persists no audio and accepts calls
only from Ciyue package names. Translation and lookup still follow Ciyue's
settings. Android playback restrictions and microphone consent still apply.

Rebuild and update the companion to enable cooperative search cancellation.
Closing the request pipe stops transcription between 100 ms input chunks
and between decoded segments. The build applies cancel_hooks.py to a temporary
copy of the pinned Rust sources. This checks cancellation inside the encoder,
beam search and segment loop. A running kernel can still finish before the
next check. Include the script with the corresponding sources.
Older companions ignore the optional descriptor and finish decoding.

### Offline model import

Build with `TINYASR_EXTERNAL_MODEL=1 bash build.sh` to leave the bilingual
pack out of the APK. Install the companion, open Conversation → Models in
Ciyue and select the original `models/en-fa.tzf.gz` from the pinned TinyASR
revision. Do not decompress or recompress it. The provider accepts only the
SHA-256 pinned in SpeechProvider and replaces its private copy after verification.
The default APK still works without a separate import. Other language packs
and different native model formats are unsupported.

### Language switching

Rebuild and install the companion to enable speculative recognition. The
first automatic turn runs TinyLID first. Later turns run it concurrently
with recognition in the last successful language. On a mismatch the provider
discards the draft and decodes the same in-memory audio in the detected
language. Silence returns an empty result. The hint is process-local and
the provider still serializes client calls. Explicit language requests skip
detection. No draft crosses the provider boundary.

For a device check, alternate Persian and English, repeat the same language,
then cancel during recognition. Verify that only the final language appears
and a cancelled turn cannot provide the following turn's text.
