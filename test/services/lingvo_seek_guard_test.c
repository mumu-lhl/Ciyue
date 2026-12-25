// Run from the repository root:
// cc test/services/lingvo_seek_guard_test.c -lm -o seek_test && ./seek_test
#include <stdio.h>
#define STB_VORBIS_NO_PUSHDATA_API
#include "../../packages/lingvo_audio/src/stb_vorbis.c"

int main(void) {
    const unsigned start = 78981;
    int error = 0;
    stb_vorbis *decoder = stb_vorbis_open_filename(
        "test/fixtures/lingvo_seek_guard.ogg", &error, NULL);
    if (!decoder) {
        fprintf(stderr, "Cannot open seek fixture (error %d)\n", error);
        return 1;
    }
    if (stb_vorbis_stream_length_in_samples(decoder) < start + 50) {
        fprintf(stderr, "Fixture does not contain the indexed clip\n");
        stb_vorbis_close(decoder);
        return 1;
    }
    // The public API can also reject a short read. Check the seek itself
    // before any PCM read so removing the failed-frame guard fails this test.
    int accepted = stb_vorbis_seek(decoder, start);
    stb_vorbis_close(decoder);
    if (accepted) {
        fprintf(stderr, "Seek unexpectedly accepted sample %u\n", start);
        return 1;
    }
    return 0;
}
