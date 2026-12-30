# ONNX Runtime is driven from native code, which resolves Java classes such as
# ai.onnxruntime.TensorInfo by name. R8 must not rename or strip them, or
# OrtSession.run aborts the process with a ClassNotFoundException in JNI.
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**

# Preserve native entry points for the optional Vosk speech recognizer.
-keep class org.vosk.** { *; }
-keep class com.sun.jna.** { *; }

# Only JNA's desktop window helpers reference AWT. Android Vosk uses no AWT.
-dontwarn java.awt.Component
-dontwarn java.awt.GraphicsEnvironment
-dontwarn java.awt.HeadlessException
-dontwarn java.awt.Window
-keep class org.eu.mumulhl.ciyue.Givia { *; }
