# Givia acceleration on Android

The standard build keeps the CPU path. For a Vulkan-enabled arm64 build,
set the Gradle project property `ciyueGiviaVulkan=true` or run from the
project root on Linux with the Flutter and Android toolchains configured.

```sh
ORG_GRADLE_PROJECT_ciyueGiviaVulkan=true flutter build apk --flavor full-dev --target-platform android-arm64
```

This optional build targets API 28 or later for Vulkan 1.1 loader symbols.
The conversation features still require Android 12 or later. The shader
generator needs a host C++ compiler, CMake, Ninja and the NDK's glslc.
The build fetches pinned Vulkan and SPIR-V headers. Model downloads remain
optional. Select Givia for Persian imports or manual Persian microphone
input to exercise the backend. The transcribe.cpp automatic backend probes
devices and can select CPU. An allocation or backend error during open
triggers an explicit CPU retry. A successful build alone does not establish
that any particular GPU will run the model.

For device verification, compare the same recording and model with both
builds. Confirm GPU work in a system trace, check the transcript and timing,
and repeat with the device under memory pressure. Keep battery and thermal
conditions comparable. Do not infer battery consumption from CPU time.
