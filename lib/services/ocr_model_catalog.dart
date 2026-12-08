import "package:ciyue/models/store.dart";

/// OCR models shipped in the Resource Store instead of the APK.
///
/// Every entry is a complete PP-OCR package: the shared text detector, the
/// recognition model, and the inference YAML the installer turns into the
/// character list. The models are Apache-2.0 and are downloaded from their
/// PaddlePaddle Hugging Face repositories.
const _detectorUrl =
    "https://huggingface.co/PaddlePaddle/PP-OCRv6_tiny_det_onnx/resolve/main/inference.onnx";

StoreItem _ocrModel({
  required String id,
  required String name,
  required String description,
  required String repo,
  required List<String> languages,
  required List<String> scripts,
  required Map<String, StoreTranslation> translations,
  bool recommended = false,
}) {
  final base = "https://huggingface.co/PaddlePaddle/$repo/resolve/main";
  return StoreItem(
    id: id,
    type: StoreItemType.ocrModel,
    name: name,
    description: description,
    author: "PaddleOCR",
    license: "Apache-2.0",
    sourceUrl: "https://huggingface.co/PaddlePaddle/$repo",
    languages: languages,
    format: StoreItemFormat.ppocr,
    extract: false,
    recommended: recommended,
    scripts: scripts,
    translations: translations,
    source: StoreSourceConfig(
      type: StoreSourceType.direct,
      directFiles: [
        // The downloaded names are the layout the native engine reads.
        const StoreDirectFile(url: _detectorUrl, filename: "det.onnx"),
        StoreDirectFile(url: "$base/inference.onnx", filename: "rec.onnx"),
        StoreDirectFile(url: "$base/inference.yml", filename: "inference.yml"),
      ],
    ),
  );
}

List<StoreItem> builtInOcrModels() => [
  _ocrModel(
    id: "ppocr-v6-small",
    name: "PP-OCRv6 Small",
    description:
        "The model Ciyue used to bundle. Balances accuracy and size for Latin, "
        "Chinese, and Japanese text, and is a good default on most devices.",
    repo: "PP-OCRv6_small_rec_onnx",
    languages: const ["en", "zh", "ja"],
    scripts: const ["latin", "chinese", "japanese"],
    recommended: true,
    translations: const {
      "ru": StoreTranslation(
        name: "PP-OCRv6 Small (рекомендуется)",
        description:
            "Модель, которая раньше входила в Ciyue. Хороший баланс точности "
            "и размера для латиницы, китайского и японского текста.",
      ),
    },
  ),
  _ocrModel(
    id: "ppocr-v6-tiny",
    name: "PP-OCRv6 Tiny",
    description:
        "A smaller and faster recognition model for Latin, Chinese, and "
        "Japanese. Best when storage or speed matters more than accuracy.",
    repo: "PP-OCRv6_tiny_rec_onnx",
    languages: const ["en", "zh", "ja"],
    scripts: const ["latin", "chinese", "japanese"],
    translations: const {
      "ru": StoreTranslation(
        name: "PP-OCRv6 Tiny",
        description:
            "Меньшая и более быстрая модель для латиницы, китайского и "
            "японского. Подходит, когда важнее скорость и размер.",
      ),
    },
  ),
  _ocrModel(
    id: "ppocr-v5-latin",
    name: "PP-OCRv5 Mobile Latin",
    description:
        "A compact Latin-script recognition model. Useful as an alternative "
        "when the v6 model misreads a particular font.",
    repo: "latin_PP-OCRv5_mobile_rec_onnx",
    languages: const ["en"],
    scripts: const ["latin"],
    translations: const {
      "ru": StoreTranslation(
        name: "PP-OCRv5 Mobile Latin",
        description:
            "Компактная модель для латиницы. Альтернатива модели v6, если "
            "она плохо читает конкретный шрифт.",
      ),
    },
  ),
  _ocrModel(
    id: "ppocr-v5-cyrillic",
    name: "PP-OCRv5 Mobile Cyrillic",
    description:
        "Recognition for Russian, Ukrainian, Bulgarian, Serbian, and other "
        "Cyrillic-script languages. This model was previously bundled.",
    repo: "cyrillic_PP-OCRv5_mobile_rec_onnx",
    languages: const ["ru", "uk", "bg", "sr", "mk", "kk"],
    scripts: const ["cyrillic"],
    translations: const {
      "ru": StoreTranslation(
        name: "PP-OCRv5 Mobile Cyrillic",
        description:
            "Распознавание русского, украинского, болгарского, сербского и "
            "других языков с кириллицей. Раньше эта модель входила в Ciyue.",
      ),
    },
  ),
  _ocrModel(
    id: "ppocr-v5-korean",
    name: "PP-OCRv5 Mobile Korean",
    description:
        "Recognition for Korean text. This model was previously bundled.",
    repo: "korean_PP-OCRv5_mobile_rec_onnx",
    languages: const ["ko"],
    scripts: const ["korean"],
    translations: const {
      "ru": StoreTranslation(
        name: "PP-OCRv5 Mobile Korean",
        description: "Распознавание корейского текста. Раньше эта модель входила в Ciyue.",
      ),
    },
  ),
  _ocrModel(
    id: "ppocr-v5-devanagari",
    name: "PP-OCRv5 Mobile Devanagari",
    description:
        "Recognition for Hindi, Marathi, Nepali, and other Devanagari-script "
        "languages. This model was previously bundled.",
    repo: "devanagari_PP-OCRv5_mobile_rec_onnx",
    languages: const ["hi", "mr", "ne"],
    scripts: const ["devanagari"],
    translations: const {
      "ru": StoreTranslation(
        name: "PP-OCRv5 Mobile Devanagari",
        description:
            "Распознавание хинди, маратхи, непальского и других языков с "
            "письмом деванагари. Раньше эта модель входила в Ciyue.",
      ),
    },
  ),
];
