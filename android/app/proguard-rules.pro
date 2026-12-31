# ONNX Runtime is driven from native code, which resolves Java classes such as
# ai.onnxruntime.TensorInfo by name. R8 must not rename or strip them, or
# OrtSession.run aborts the process with a ClassNotFoundException in JNI.
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**

# ML Kit on-device language identification (ciyue/local-language identify):
# R8 full mode breaks its internal method-call handler, which then throws
# NullPointerException on every identifyLanguage() call.
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**
