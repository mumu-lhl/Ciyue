#include <new>
#include <cstdint>
#include <jni.h>
#include <atomic>
#include <cstring>
#include <vector>
#include <transcribe.h>

struct Decoder {
    std::atomic<bool> cancelled{false};
    transcribe_session *session = nullptr;
    ~Decoder() { if (session) transcribe_close(session); }
};

#define GIVIA(method) Java_org_eu_mumulhl_ciyue_Givia_##method
extern "C" JNIEXPORT jlong JNICALL GIVIA(create)(JNIEnv *, jobject) {
    return reinterpret_cast<jlong>(new (std::nothrow) Decoder());
}
extern "C" JNIEXPORT void JNICALL GIVIA(abortRun)(JNIEnv *, jobject, jlong handle) {
    reinterpret_cast<Decoder *>(handle)->cancelled.store(true);
}
extern "C" JNIEXPORT void JNICALL GIVIA(destroy)(JNIEnv *, jobject, jlong handle) {
    delete reinterpret_cast<Decoder *>(handle);
}
extern "C" JNIEXPORT jbyteArray JNICALL GIVIA(decode)(
    JNIEnv *env, jobject, jlong handle, jstring path, jbyteArray bytes) {
    auto *d = reinterpret_cast<Decoder *>(handle);
    const auto n = env->GetArrayLength(bytes);
    if (n < 2 || n % 2 || n > 30 * 32000 || d->cancelled.load()) return nullptr;
    try {
        if (!d->session) {
            transcribe_session_params config;
            transcribe_session_params_init(&config);
            config.n_threads = 4;
            const char *name = env->GetStringUTFChars(path, nullptr);
            if (!name) return nullptr;
            auto status = transcribe_open(name, nullptr, &config, &d->session);
            // AUTO can select a GPU whose driver cannot allocate this model.
            if ((status == TRANSCRIBE_ERR_BACKEND || status == TRANSCRIBE_ERR_OOM) &&
                !d->cancelled.load()) {
                transcribe_model_load_params cpu;
                transcribe_model_load_params_init(&cpu);
                cpu.backend = TRANSCRIBE_BACKEND_CPU;
                status = transcribe_open(name, &cpu, &config, &d->session);
            }
            env->ReleaseStringUTFChars(path, name);
            if (status != TRANSCRIBE_OK || d->cancelled.load()) return nullptr;
            transcribe_set_abort_callback(d->session, [](void *p) {
                return static_cast<Decoder *>(p)->cancelled.load();
            }, d);
        }
        std::vector<int16_t> pcm(n / 2);
        env->GetByteArrayRegion(bytes, 0, n, reinterpret_cast<jbyte *>(pcm.data()));
        if (env->ExceptionCheck()) return nullptr;
        std::vector<float> samples(n / 2);
        for (size_t i = 0; i < samples.size(); ++i) samples[i] = pcm[i] / 32768.f;
        transcribe_run_params params;
        transcribe_run_params_init(&params);
        params.language = "fa";
        if (transcribe_run(d->session, samples.data(), samples.size(), &params) != TRANSCRIBE_OK ||
            d->cancelled.load()) return nullptr;
        const char *text = transcribe_full_text(d->session);
        if (!text) return nullptr;
        const auto len = std::strlen(text);
        auto result = env->NewByteArray(len);
        if (result) env->SetByteArrayRegion(result, 0, len, reinterpret_cast<const jbyte *>(text));
        return result;
    } catch (...) {
        return nullptr;
    }
}
