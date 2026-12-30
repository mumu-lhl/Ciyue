# whisper.cpp and transcribe.cpp pin different ggml revisions. Build the
# former in a separate project and keep its symbols private to this JNI DSO.
include(ExternalProject)
set(wroot "${CMAKE_CURRENT_BINARY_DIR}/fa-whisper")
set(wlibs
    "${wroot}/src/libwhisper.a"
    "${wroot}/ggml/src/libggml.a"
    "${wroot}/ggml/src/libggml-cpu.a"
    "${wroot}/ggml/src/libggml-base.a")
ExternalProject_Add(persian_whisper
    URL https://codeload.github.com/ggml-org/whisper.cpp/tar.gz/refs/tags/v1.8.3
    DOWNLOAD_NAME whisper.tar.gz
    URL_HASH SHA256=870ba21409cdf66697dc4db15ebdb13bc67037d76c7cc63756c81471d8f1731a
    BINARY_DIR "${wroot}"
    CMAKE_ARGS
        -DCMAKE_TOOLCHAIN_FILE=${CMAKE_TOOLCHAIN_FILE}
        -DCMAKE_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}
        -DGGML_AVX=OFF -DGGML_AVX2=OFF -DGGML_BMI2=OFF -DGGML_FMA=OFF -DGGML_F16C=OFF
        -DANDROID_ABI=${ANDROID_ABI} -DANDROID_PLATFORM=android-${CMAKE_SYSTEM_VERSION}
        -DANDROID_STL=c++_static -DCMAKE_BUILD_TYPE=Release
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DBUILD_SHARED_LIBS=OFF
        -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF -DGGML_LLAMAFILE=OFF
        -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=OFF
        -DWHISPER_BUILD_SERVER=OFF
    BUILD_COMMAND ${CMAKE_COMMAND} --build <BINARY_DIR> --target whisper --parallel 3
    BUILD_BYPRODUCTS ${wlibs}
    INSTALL_COMMAND "")
ExternalProject_Get_Property(persian_whisper SOURCE_DIR)
add_library(ciyue_persian SHARED persian.cpp)
add_dependencies(ciyue_persian persian_whisper)
target_include_directories(ciyue_persian PRIVATE "${SOURCE_DIR}/include" "${SOURCE_DIR}/ggml/include")
target_compile_features(ciyue_persian PRIVATE cxx_std_17)
target_link_libraries(ciyue_persian PRIVATE -Wl,--start-group ${wlibs} -Wl,--end-group log android)
target_link_options(ciyue_persian PRIVATE "-Wl,--exclude-libs,ALL" "-Wl,-z,max-page-size=16384")
