#include <jni.h>
#include <poll.h>
#include <pthread.h>
#include <stdatomic.h>

// The client closes its own write end. No second Binder call needs to
// acquire the provider's decode lock. Older clients pass no descriptor.
static int cancelled(int fd) {
    if (fd < 0) return 0;
    struct pollfd p = { .fd = fd, .events = POLLIN };
    return poll(&p, 1, 0) > 0;
}
// SpeechProvider serializes native requests. Rust may run encoder work
// on another thread, so publish the borrowed fd only during file_next.
static _Atomic int active_fd = -1;
int ciyue_cancelled(void) {
    return cancelled(atomic_load(&active_fd));
}

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tinyasr.h"
#include "tinylid.h"

// The provider serializes calls. Model lifetime matches its process.
static tinyasr_models *models;
static TinylidModel *lid;
#define PTR(x) (*env)->GetDirectBufferAddress(env, x)
#define LEN(x) (*env)->GetDirectBufferCapacity(env, x)

// The provider serializes requests. Only TinyLID runs on the helper thread,
// sharing immutable samples with the decoder, never its mutable model state.
static char last_language[16];
struct detection {
    const float *pcm;
    size_t count;
    char lang[16];
    int status;
};

static void *identify(void *arg) {
    struct detection *d = arg;
    d->status = tinylid_detect(lid, d->pcm, d->count, "en,fa", d->lang, sizeof d->lang, NULL);
    return NULL;
}

static int recognize(const float *pcm, size_t n, const char *lang, int cancel_fd, char *out) {
    int used = snprintf(out, 65536, "%s", lang);
    char err[256];
    if (*lang) {
        tinyasr_file *file = tinyasr_file_new(models, lang, 4, err, sizeof err);
        if (!file) return -1;
        for (size_t offset = 0; offset < n; offset += 1600) {
            if (cancelled(cancel_fd)) { tinyasr_file_free(file); return -1; }
            size_t count = n - offset;
            tinyasr_file_push(file, pcm + offset, count < 1600 ? count : 1600);
        }
        if (cancelled(cancel_fd)) { tinyasr_file_free(file); return -1; }
        tinyasr_file_finish(file);
        const char *part;
        while (!cancelled(cancel_fd)) {
            atomic_store(&active_fd, cancel_fd);
            part = tinyasr_file_next(file);
            atomic_store(&active_fd, -1);
            if (!part || cancelled(cancel_fd)) break;
            int length = snprintf(out + used, 65536 - used, "\n%s", part);
            if (length < 0 || length >= 65536 - used) {
                tinyasr_file_free(file);
                return -1;
            }
            used += length;
        }
        tinyasr_file_free(file);
    }
    if (cancelled(cancel_fd)) return -1;
    return used;
}

JNIEXPORT jboolean JNICALL Java_io_ciyue_tiny_SpeechProvider_modelsLoaded(
    JNIEnv *env, jclass cls) {
    (void)env;
    (void)cls;
    return models != NULL ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jbyteArray JNICALL Java_io_ciyue_tiny_SpeechProvider_transcribe(
    JNIEnv *env, jclass cls, jobject audio, jint mode, jobject model, jobject vad, jobject detector, jint cancel_fd) {
    if (cancelled(cancel_fd)) return NULL;
    (void)cls;
    char err[256], lang[16] = "";
    if (!models) {
        if (!model || !vad || !detector) return NULL;
        lid = tinylid_load(PTR(detector), LEN(detector));
        if (!lid) return NULL;
        if (tinylid_set_vad(lid, PTR(vad), LEN(vad)) == 0)
            models = tinyasr_load(PTR(model), LEN(model), PTR(vad), LEN(vad), err, sizeof err);
        if (!models) { tinylid_free(lid); return NULL; }
        tinyasr_set_threads(models, 2);
    }
    if (cancelled(cancel_fd)) return NULL;
    const int16_t *samples = PTR(audio);
    size_t n = LEN(audio) / 2;
    if (!samples || !n || n > 480000) return NULL;
    float *pcm = malloc(n * sizeof(float));
    if (!pcm) return NULL;
    for (size_t i = 0; i < n; ++i) pcm[i] = samples[i] / 32768.f;
    char *out = malloc(65536);
    if (!out) { free(pcm); return NULL; }
    jbyteArray result = NULL;
    int used = -1;
    if (mode) {
        strcpy(lang, mode == 1 ? "fa" : "en");
    } else {
        struct detection d = { .pcm = pcm, .count = n };
        pthread_t thread;
        if (*last_language && pthread_create(&thread, NULL, identify, &d) == 0) {
            used = recognize(pcm, n, last_language, cancel_fd, out);
            pthread_join(thread, NULL);
        } else {
            identify(&d);
        }
        if (d.status < 0 || cancelled(cancel_fd)) goto done;
        if (!d.status) {
            used = 0;
        } else {
            strcpy(lang, d.lang);
            if (strcmp(lang, last_language)) used = -1;
        }
    }
    if (used < 0 && !cancelled(cancel_fd)) {
        used = recognize(pcm, n, lang, cancel_fd, out);
    }
    if (used < 0 || cancelled(cancel_fd)) goto done;
    if (used > (int)strlen(lang)) strcpy(last_language, lang);
    result = (*env)->NewByteArray(env, used);
    if (result) (*env)->SetByteArrayRegion(env, result, 0, used, (jbyte *)out);
done:
    free(out);
    free(pcm);
    return result;
}
