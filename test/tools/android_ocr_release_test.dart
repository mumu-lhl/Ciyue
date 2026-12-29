import "dart:io";

import "package:flutter_test/flutter_test.dart";

/// Guards the release-only requirement of the OCR backend.
///
/// Release builds run R8. ONNX Runtime's native code resolves Java classes such
/// as `ai.onnxruntime.TensorInfo` by name, so shrinking them aborts the app
/// inside `OrtSession.run` with a `ClassNotFoundException` in JNI (SIGABRT).
void main() {
  final gradle = File("android/app/build.gradle.kts").readAsStringSync();
  final rules = File("android/app/proguard-rules.pro").readAsStringSync();

  test("release keeps ONNX Runtime classes for JNI", () {
    expect(rules, contains("-keep class ai.onnxruntime.** { *; }"));
  });

  test("release build applies the OCR keep rules", () {
    expect(gradle, contains("proguard-rules.pro"));
    expect(
      gradle,
      contains('getDefaultProguardFile("proguard-android-optimize.txt")'),
    );
  });

  test("OCR runs on ONNX Runtime", () {
    expect(gradle, contains("com.microsoft.onnxruntime:onnxruntime-android"));
  });

  test("OCR models are downloaded from the store, not bundled in the APK", () {
    expect(gradle, isNot(contains("addGeneratedSourceDirectory")));
    expect(gradle, isNot(contains("bundlePersianOcr")));
    final assets = Directory("android/app/src/main/assets");
    expect(
      assets
          .listSync(recursive: true)
          .whereType<File>()
          .any((file) => file.path.endsWith(".onnx")),
      isFalse,
    );
  });
}
