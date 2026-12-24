import "dart:io";

import "package:ciyue/models/ocr_image.dart";
import "package:flutter/foundation.dart" show visibleForTesting;
import "package:flutter/services.dart";

/// Why an image could not be recognized. Values match the error codes sent by
/// the Android implementation.
class ImageOcrException implements Exception {
  const ImageOcrException(this.code, [this.message]);

  final String code;
  final String? message;

  /// No OCR model is installed or enabled.
  bool get isModelMissing => code == "no_model";

  @override
  String toString() =>
      "ImageOcrException($code${message == null ? "" : ": $message"})";
}

/// Dart side of the Android image OCR entry point.
///
/// The picture is decoded and recognized natively with the same offline engine
/// as the on-screen OCR feature; only the recognized words, full text and the
/// path of a normalized preview image cross the channel. The preview is owned
/// by the caller and should be deleted when it is no longer needed.
class ImageOcr {
  const ImageOcr._();

  static const _platform = MethodChannel("org.eu.mumulhl.ciyue");

  @visibleForTesting
  static bool Function()? debugIsSupportedOverride;

  static bool get isSupported =>
      debugIsSupportedOverride?.call() ?? Platform.isAndroid;

  /// Recognizes [imagePath], rotating it clockwise by [rotation] degrees on
  /// top of its EXIF orientation first.
  static Future<ImageOcrResult> recognize(
    String imagePath, {
    int rotation = 0,
  }) async {
    final normalized = ((rotation % 360) + 360) % 360;
    try {
      final result = await _platform.invokeMapMethod<Object?, Object?>(
        "ocrRecognizeImage",
        {"path": imagePath, "rotation": normalized},
      );
      if (result == null) {
        throw const ImageOcrException("empty_result");
      }
      return ImageOcrResult.fromMap(result);
    } on MissingPluginException {
      throw const ImageOcrException("unsupported");
    } on PlatformException catch (error) {
      throw ImageOcrException(error.code, error.message);
    } on FormatException catch (error) {
      throw ImageOcrException("invalid_result", error.message);
    }
  }
}
