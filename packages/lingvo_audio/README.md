# Lingvo audio

The parser reads L9SA indexes with UTF-16LE filenames. Each clip is addressed
by its starting PCM frame and length in a single embedded Ogg Vorbis stream.
The native hook builds a small seek/read wrapper around stb_vorbis v1.25
(2026-11-19), vendored from nothings/stb (stb_vorbis.c). The original
license is at the end of src/stb_vorbis.c. No build-time download is required.

The test fixture is a generated mono Vorbis stream, 16 kHz, with a 440 Hz tone
followed by an 880 Hz tone, each lasting 0.5 s.
