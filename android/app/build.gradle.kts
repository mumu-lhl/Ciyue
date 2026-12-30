import com.android.build.api.variant.FilterConfiguration.FilterType.*
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val localProperties = Properties()
val localPropertiesFile = rootProject.file("local.properties")
if (localPropertiesFile.exists()) {
    localProperties.load(FileInputStream(localPropertiesFile))
}

var flutterVersionCode: String? = localProperties.getProperty("flutter.versionCode")
if (flutterVersionCode == null) {
    flutterVersionCode = "1"
}

var flutterVersionName: String? = localProperties.getProperty("flutter.versionName")
if (flutterVersionName == null) {
    flutterVersionName = "1.0"
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val giviaVulkan = providers.gradleProperty("ciyueGiviaVulkan").orNull == "true"

android {
    namespace = "org.eu.mumulhl.ciyue"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
    }

    buildFeatures {
        aidl = true
        resValues = true
    }

    defaultConfig {
        externalNativeBuild {
            cmake {
                arguments += "-DCIYUE_GIVIA_VULKAN=" + (if (giviaVulkan) "ON" else "OFF")
            }
        }
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        applicationId = "org.eu.mumulhl.ciyue"
        minSdk = if (giviaVulkan) maxOf(28, flutter.minSdkVersion) else flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutterVersionCode!!.toInt()
        versionName = flutterVersionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        release {
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }

        debug {}
    }

    flavorDimensions += "default"
    productFlavors {
        create("common") {
            dimension = "default"
        }

        create("dev") {
            dimension = "default"
            resValue(
                type = "string",
                name = "appName",
                value = "Ciyue Dev")
            applicationIdSuffix = ".dev"
        }

        create("full") {
            dimension = "default"
            applicationIdSuffix = ".full"
        }

        create("full-dev") {
            dimension = "default"
            applicationIdSuffix = ".full.dev"
        }
    }

    dependenciesInfo {
        // Disables dependency metadata when building APKs.
        includeInApk = false
        // Disables dependency metadata when building Android App Bundles.
        includeInBundle = false
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_21
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("com.google.mlkit:language-id:17.0.6")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("androidx.documentfile:documentfile:1.1.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.11.0")

    // Free, offline OCR: PaddleOCR's PP-OCR models (Apache-2.0) executed by
    // ONNX Runtime (MIT), shared with sherpa_onnx 2.0.4 (ORT API 28).
    implementation("com.microsoft.onnxruntime:onnxruntime-android") {
        version { strictly("1.28.0") }
        because("SherpaOrt.align requires audited VERS_1.28.0 exports on every ABI")
    }
    implementation("com.alphacephei:vosk-android:0.3.75")

    // Flutter plugins bring older test libraries into the debug runtime.
    // AGP resolves instrumentation dependencies consistently with that runtime.
    constraints {
        add("debugImplementation", "androidx.test:runner:1.6.2")
        add("debugImplementation", "junit:junit:4.13.2")
    }
    testImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("junit:junit:4.13.2")
}

val abiCodes = mapOf(
    "x86_64" to 1,
    "armeabi-v7a" to 2,
    "arm64-v8a" to 3,
    "universal" to 4,
)

androidComponents {
    onVariants { variant ->
        variant.outputs.forEach { output ->
            val abi = output.filters.find { it.filterType == ABI }?.identifier ?: "universal"
            val abiCode = abiCodes[abi] ?: error("Unsupported APK ABI: $abi")
            output.versionCode.set(flutter.versionCode * 10000 + abiCode * 1000)
        }
    }
}
