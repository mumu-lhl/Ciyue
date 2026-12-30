cmake_minimum_required(VERSION 3.22)
project(ciyue_givia LANGUAGES C CXX)
if(NOT ANDROID_ABI MATCHES "^(arm64-v8a|x86_64)$")
    return()
endif()
include(FetchContent)
option(CIYUE_GIVIA_VULKAN "Enable Givia Vulkan with automatic CPU fallback" OFF)
if(CIYUE_GIVIA_VULKAN AND ANDROID_ABI STREQUAL "arm64-v8a")
    # Use headers from the same SDK release for both host and target.
    FetchContent_Declare(vkh
        URL https://codeload.github.com/KhronosGroup/Vulkan-Headers/tar.gz/refs/tags/vulkan-sdk-1.4.328.1
        URL_HASH SHA256=c465aa56757e7746ac707f582b6e2d51546569a4a2488c1172fb543aa5fdfc2c)
    FetchContent_Declare(spvh
        URL https://codeload.github.com/KhronosGroup/SPIRV-Headers/tar.gz/refs/tags/vulkan-sdk-1.4.328.1
        URL_HASH SHA256=602364ab7bf404a7f352df7da5c645f1c4558a9c92616f8ee33422b04d5e35b7)
    FetchContent_MakeAvailable(vkh spvh)
    set(Vulkan_INCLUDE_DIR "${vkh_SOURCE_DIR}/include" CACHE PATH "" FORCE)
    set(SPIRV-Headers_DIR "${CMAKE_CURRENT_BINARY_DIR}/spirv-config")
    file(MAKE_DIRECTORY "${SPIRV-Headers_DIR}")
    file(WRITE "${SPIRV-Headers_DIR}/SPIRV-HeadersConfig.cmake"
        "if(NOT TARGET SPIRV-Headers::SPIRV-Headers)\nmessage(FATAL_ERROR \"Missing SPIR-V headers\")\nendif()\n")
    set(TRANSCRIBE_VULKAN ON CACHE BOOL "" FORCE)
else()
    set(TRANSCRIBE_VULKAN OFF CACHE BOOL "" FORCE)
endif()
set(TRANSCRIBE_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(TRANSCRIBE_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(TRANSCRIBE_X86_CONSERVATIVE ON CACHE BOOL "" FORCE)
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
add_compile_options(-O2)
FetchContent_Declare(tc
    URL https://codeload.github.com/handy-computer/transcribe.cpp/tar.gz/fcdf11ce393741db1bf7a84c9d3b6d74c6684866
    URL_HASH SHA256=2549f11a50447b95db742844b0c1f7c9eb4a9fa9408aa23ff800e34aa7a1a8a2)
FetchContent_MakeAvailable(tc)
target_include_directories(transcribe PUBLIC "$<BUILD_INTERFACE:${tc_SOURCE_DIR}/include>" PRIVATE "${tc_SOURCE_DIR}/src")
add_library(ciyue_givia SHARED givia.cpp)
target_compile_features(ciyue_givia PRIVATE cxx_std_17)
target_link_libraries(ciyue_givia PRIVATE transcribe log)
target_link_options(ciyue_givia PRIVATE "-Wl,--exclude-libs,ALL" "-Wl,-z,max-page-size=16384")
include(Persian.cmake)
