#include <stdint.h>
#include <stdio.h>
#ifdef _WIN32
#include <windows.h>
#define EXPORT __declspec(dllexport)
#else
#define EXPORT __attribute__((visibility("default")))
#endif
#define STB_VORBIS_NO_PUSHDATA_API
#include "stb_vorbis.c"

static FILE *open_archive(const char *path) {
#ifdef _WIN32
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!n) return NULL;
    wchar_t *wide = calloc(n, sizeof(wchar_t));
    if (!wide) return NULL;
    FILE *file = NULL;
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, n))
        file = _wfopen(wide, L"rb");
    free(wide);
    return file;
#else
    return fopen(path, "rb");
#endif
}

// The compressed stream follows the index. Decode only the requested frames.
EXPORT int32_t ciyue_lingvo_clip(const char *path, uint32_t offset,
    uint32_t start, uint32_t frames, short *pcm, int32_t *format) {
    FILE *file = open_archive(path);
    if (!file) return 0;
    int result = 0;
    if (fseek(file, 0, SEEK_END)) goto done;
    long size = ftell(file);
    if (size <= 0 || size > INT32_MAX || offset >= (uint32_t)size ||
        fseek(file, offset, SEEK_SET)) goto done;
    stb_vorbis *decoder = stb_vorbis_open_file_section(file, 0, NULL, NULL, (unsigned)(size - offset));
    if (!decoder) goto done;
    stb_vorbis_info info = stb_vorbis_get_info(decoder);
    if ((info.channels == 1 || info.channels == 2) &&
        info.sample_rate >= 8000 && info.sample_rate <= 192000 &&
        frames > 0 && frames <= 2000000 &&
        (uint64_t)start + frames <= stb_vorbis_stream_length_in_samples(decoder) &&
        stb_vorbis_seek(decoder, start)) {
        format[0] = info.channels;
        format[1] = info.sample_rate;
        result = stb_vorbis_get_samples_short_interleaved(decoder, info.channels, pcm, frames * info.channels);
    }
    stb_vorbis_close(decoder);
done:
    fclose(file);
    return result;
}
