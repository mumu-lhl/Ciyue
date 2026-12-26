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
        // The four Piper runtime packages ship only JNI libraries but
        // declare the same manifest package, which AGP rejects at merge.
        if (project.name.startsWith("sherpa_onnx_android_")) {
            val abiModule = project.name
            val manifest = rootProject.file("sherpa-runtime.xml")
            extensions.getByType<LibraryAndroidComponentsExtension>().finalizeDsl { android ->
                android.namespace = "com.k2fsa.sherpa.onnx.$abiModule"
                android.sourceSets.getByName("main").manifest.srcFile(manifest)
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