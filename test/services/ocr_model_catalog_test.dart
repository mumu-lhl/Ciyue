import "package:ciyue/models/store.dart";
import "package:ciyue/services/ocr_model_catalog.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("built-in OCR models are complete download packages", () {
    final models = builtInOcrModels();

    expect(models, isNotEmpty);
    expect(models.where((model) => model.recommended), hasLength(1));
    expect(
      models.firstWhere((model) => model.recommended).id,
      "ppocr-v6-small",
    );

    for (final model in models) {
      expect(model.type, StoreItemType.ocrModel, reason: model.id);
      expect(model.format, StoreItemFormat.ppocr, reason: model.id);
      expect(model.scripts, isNotEmpty, reason: model.id);
      expect(model.source.type, StoreSourceType.direct, reason: model.id);
      final names = model.source.directFiles
          .map((file) => file.filename)
          .toList();
      expect(names, containsAll(["det.onnx", "rec.onnx", "inference.yml"]));
      for (final file in model.source.directFiles) {
        expect(file.url, startsWith("https://"), reason: model.id);
      }
    }
  });
}
