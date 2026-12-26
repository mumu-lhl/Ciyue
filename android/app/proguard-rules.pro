# ONNX Runtime is driven from native code, which resolves Java classes such as
# ai.onnxruntime.TensorInfo by name. R8 must not rename or strip them, or
# OrtSession.run aborts the process with a ClassNotFoundException in JNI.
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**

# Preserve native entry points for the optional Vosk speech recognizer.
-keep class org.vosk.** { *; }
-keep class com.sun.jna.** { *; }
