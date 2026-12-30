#include "engine.h"
#include <jni.h>
#include <new>
#include <vector>

#define API(method) Java_org_eu_mumulhl_ciyue_PersianWhisper_##method
extern "C" JNIEXPORT jlong JNICALL API(create)(JNIEnv *, jobject) {
    return reinterpret_cast<jlong>(new (std::nothrow) PersianDecoder());
}
extern "C" JNIEXPORT void JNICALL API(abortRun)(JNIEnv *, jobject, jlong handle) {
    reinterpret_cast<PersianDecoder *>(handle)->cancelled.store(true);
}
extern "C" JNIEXPORT void JNICALL API(destroy)(JNIEnv *, jobject, jlong handle) {
    delete reinterpret_cast<PersianDecoder *>(handle);
}
extern "C" JNIEXPORT jbyteArray JNICALL API(decode)(
    JNIEnv *env, jobject, jlong handle, jstring path, jbyteArray bytes) {
    auto *decoder = reinterpret_cast<PersianDecoder *>(handle);
    const auto n = env->GetArrayLength(bytes);
    if (!decoder || n < 2 || n % 2 || n > 960000 || decoder->cancelled.load()) return nullptr;
    try {
        if (!decoder->ctx) {
            const char *name = env->GetStringUTFChars(path, nullptr);
            if (!name) return nullptr;
            std::string file(name);
            env->ReleaseStringUTFChars(path, name);
            if (!decoder->open(file.c_str())) return nullptr;
        }
        std::vector<int16_t> pcm(n / 2);
        env->GetByteArrayRegion(bytes, 0, n, reinterpret_cast<jbyte *>(pcm.data()));
        if (env->ExceptionCheck()) return nullptr;
        std::vector<float> samples(n / 2);
        for (size_t i = 0; i < samples.size(); ++i) samples[i] = pcm[i] / 32768.f;
        std::string text;
        if (!decoder->run(samples.data(), samples.size(), 2, text)) return nullptr;
        auto result = env->NewByteArray(text.size());
        if (result) env->SetByteArrayRegion(result, 0, text.size(), reinterpret_cast<const jbyte *>(text.data()));
        return result;
    } catch (...) {
        return nullptr;
    }
}
