import java.net.URI
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.security.MessageDigest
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

android {
    namespace = "org.eu.mumulhl.ciyue"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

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
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        applicationId = "org.eu.mumulhl.ciyue"
        minSdk = flutter.minSdkVersion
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

// Keep the pinned model cache outside build/ so flutter clean and offline
// rebuilds can reuse it. Only verified files enter the generated asset tree.
abstract class BundlePersianOcr : DefaultTask() {
    @get:OutputDirectory abstract val output: DirectoryProperty
    @get:Internal abstract val cache: DirectoryProperty
    @get:Input abstract val offline: Property<Boolean>
    @get:Input abstract val sources: MapProperty<String, String>

    @TaskAction
    fun bundle() {
        for ((name, spec) in sources.get()) {
            val (path, digest) = spec.split("#")
            val file = cache.file(digest).get().asFile
            fun verified(candidate: File): Boolean {
                if (!candidate.isFile) return false
                val hash = MessageDigest.getInstance("SHA-256")
                candidate.inputStream().use { input ->
                    val block = ByteArray(65536)
                    while (true) {
                        val size = input.read(block)
                        if (size < 0) break
                        hash.update(block, 0, size)
                    }
                }
                return hash.digest().joinToString("") { "%02x".format(it) } == digest
            }
            if (!verified(file)) {
                check(!offline.get()) { "Missing verified OCR model. Populate $file with $path" }
                file.parentFile.mkdirs()
                val temp = File.createTempFile("ocr", ".part", file.parentFile)
                try {
                    val connection = URI("https://huggingface.co/$path").toURL().openConnection()
                    connection.connectTimeout = 30000
                    connection.readTimeout = 120000
                    connection.getInputStream().use { input ->
                        temp.outputStream().use { input.copyTo(it) }
                    }
                    check(verified(temp)) { "SHA-256 mismatch for $name" }
                    Files.move(temp.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING)
                } finally {
                    temp.delete()
                }
            }
            file.copyTo(output.file("ketab/$name").get().asFile, overwrite = true)
        }
    }
}

val bundlePersianOcr = tasks.register<BundlePersianOcr>("bundlePersianOcr") {
    output.set(layout.buildDirectory.dir("generated/ketabAssets"))
    cache.set(gradle.gradleUserHomeDir.resolve("caches/ciyue-ocr"))
    offline.set(gradle.startParameter.isOffline)
    sources.put("det.onnx", "PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/2ba1506c0380b8f0b03dd142459aac66d4421f6c/inference.onnx#193bab7a04fca699a6c82e6abb5b81bdb28177f0abd4062552b04908dafb19f8")
    sources.put("rec.onnx", "iw4p/ketab-ocr/resolve/0aad2d7444c142b433e19ddf7c2f62520db8bd1b/models/v10.onnx#98208e30cc78d10baa4db833f6152904b70ff36d9690fb96dc310ae23e15d144")
}

androidComponents.onVariants { variant ->
    variant.sources.assets?.addGeneratedSourceDirectory(bundlePersianOcr, BundlePersianOcr::output)
}
