#pragma once
#include <whisper.h>
#include <atomic>
#include <string>

struct PersianDecoder {
    std::atomic<bool> cancelled{false};
    whisper_context *ctx = nullptr;
    ~PersianDecoder() { if (ctx) whisper_free(ctx); }

    bool open(const char *path) {
        auto cfg = whisper_context_default_params();
        cfg.use_gpu = false;
        ctx = whisper_init_from_file_with_params(path, cfg);
        return ctx != nullptr;
    }

    bool run(const float *pcm, int count, int threads, std::string &text) {
        if (!ctx || cancelled.load() || count <= 0 || count > 480000) return false;
        auto params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
        params.n_threads = threads;
        params.language = "fa";
        params.no_context = true;
        params.no_timestamps = true;
        params.print_progress = params.print_realtime = params.print_timestamps = false;
        params.temperature_inc = 0;
        params.greedy.best_of = 1;
        params.abort_callback = [](void *user) {
            return static_cast<PersianDecoder *>(user)->cancelled.load();
        };
        params.abort_callback_user_data = this;
        if (whisper_full(ctx, params, pcm, count) != 0 || cancelled.load()) return false;
        for (int i = 0; i < whisper_full_n_segments(ctx); ++i) {
            const char *part = whisper_full_get_segment_text(ctx, i);
            if (part) text += part;
        }
        return true;
    }
};
