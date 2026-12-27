import com.android.build.api.variant.LibraryAndroidComponentsExtension
import com.android.build.gradle.LibraryExtension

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