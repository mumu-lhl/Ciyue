import com.android.build.api.variant.LibraryAndroidComponentsExtension
import com.android.build.gradle.LibraryExtension
import java.security.MessageDigest

// Sherpa 2.0.4 imports OrtGetApiBase and the NNAPI provider at VERS_1.28.2.
// Maven Central publishes 1.28.0 for API 28. Android requires an exact ELF
// version match even for these two unchanged C entry points. Retarget only
// their version requirement in the staged copy, never the pub cache. Remove
// this adapter when the AAR and Sherpa ship matching native patch versions.
// On upgrades run python3 android/tools/audit_sherpa_ort.py <resolved.aar> after flutter pub get.
object SherpaOrt {
    private val audited = mapOf(
        "arm64-v8a" to "96610fac88176275f59f54f6b5f27f8a5e1d3d0ed6c7182026b3aa70e5b63578",
        "armeabi-v7a" to "69210f94215e99eacbf6bbcfc3d8c95e6045d4b7984637b8606d004efd0e0d48",
        "x86" to "71a63eceec38657af678451862579396e16d5aa25f29a05fba8724d712e96e5e",
        "x86_64" to "24a85998328ff99b6e314148bb3252d4ad2bbf21f6d5ded7e31bf48cb2766fa3",
    )

    fun align(file: File) {
        val bytes = file.readBytes()
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
            .joinToString("") { "%02x".format(it) }
        check(audited[file.parentFile.name] == digest) {
            "Unexpected Sherpa binary for ${file.parentFile.name}. Recheck the ONNX imports before updating."
        }
        // ISO-8859-1 preserves the byte offset of each character.
        val image = bytes.toString(Charsets.ISO_8859_1)
        fun replaceUnique(old: String, new: String) {
            val offset = image.indexOf(old)
            check(offset >= 0 && offset == image.lastIndexOf(old) && old.length == new.length)
            new.toByteArray(Charsets.ISO_8859_1).copyInto(bytes, offset)
        }
        replaceUnique("VERS_1.28.2\u0000", "VERS_1.28.0\u0000")
        // Elf_Vernaux.vna_hash, little-endian SysV ELF hashes of the names.
        replaceUnique("\u0082\u00fe\u007b\u0002", "\u0080\u00fe\u007b\u0002")
        file.writeBytes(bytes)
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")

    plugins.withId("com.android.library") {
        // Use the app's Microsoft AAR for both OCR and ASR. Keep only
        // Sherpa's own JNI libraries from each ABI-specific plugin.
        if (project.name.startsWith("sherpa_onnx_android_")) {
            val speechJni = tasks.register<Sync>("stageSherpaJni") {
                from("src/main/jniLibs") { exclude("**/libonnxruntime.so") }
                into(layout.buildDirectory.dir("generated/sherpaJni"))
                doLast {
                    val library = destinationDir.walkTopDown().single {
                        it.name == "libsherpa-onnx-c-api.so"
                    }
                    SherpaOrt.align(library)
                }
            }
            tasks.named("preBuild").configure { dependsOn(speechJni) }
            extensions.getByType<LibraryAndroidComponentsExtension>().finalizeDsl { android ->
                android.sourceSets.getByName("main").jniLibs.setSrcDirs(listOf(speechJni))
            }
        }
        if (name == "jni" || name == "cnativeapi") {
            extensions.configure<LibraryExtension>("android") {
                defaultConfig {
                    externalNativeBuild {
                        cmake {
                            arguments += "-DCMAKE_SHARED_LINKER_FLAGS=-Wl,--build-id=none"
                        }
                    }
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}