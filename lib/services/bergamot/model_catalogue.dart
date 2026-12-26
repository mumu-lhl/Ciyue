part of "language_packs.dart";

const runtimeFiles = <String, String>{
  "bergamot-translator-worker.js":
      "748b2418418a2ffc6e70721aeb10098d8e6fb589ea156b91f4ae8bc3490d8f7a",
  "bergamot-translator-worker.wasm":
      "95a2b58dd6773bf1b3f345d71f9149928b9f75f4ec9c9064c0b3e42c298671b2",
  "translator-worker.js":
      "90257af9ee0758983501bdce77ca7ec168cd7360d4689298c20a81b0251d6b62",
};

const modelCatalogue = <String, List<PackFile>>{
  "en-fa": [
    (
      name: "model.enfa.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-fa/h1-2025_c_TYU1BOTByxOnnkAunO7g/exported/model.enfa.intgemm.alphas.bin.gz",
      digest:
          "456ad3952bcc59d208c76baba4dcef340ee4239416bd760d6fec27f9a16228f8",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.enfa.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-fa/h1-2025_c_TYU1BOTByxOnnkAunO7g/exported/lex.50.50.enfa.s2t.bin.gz",
      digest:
          "8542e7fb2bfa3a11b89f8392b8adb0dbbf863cd34569488b7c4535a91c3ae6b4",
      bytes: 3631332,
    ),
    (
      name: "vocab.enfa.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-fa/h1-2025_c_TYU1BOTByxOnnkAunO7g/exported/vocab.enfa.spm.gz",
      digest:
          "6435d3d9d766159fe192ab90892540b438ad7adb7ab4ea4049f68d0b4cdea3bd",
      bytes: 843133,
    ),
  ],
  "fa-en": [
    (
      name: "model.faen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/fa-en/h1-2025_dyvKzoMQToKWHx7bbP-TtQ/exported/model.faen.intgemm.alphas.bin.gz",
      digest:
          "aa326306c177e11129de5bfeba518abc499c0b6005492766748a9c9ea6f4c712",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.faen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/fa-en/h1-2025_dyvKzoMQToKWHx7bbP-TtQ/exported/lex.50.50.faen.s2t.bin.gz",
      digest:
          "4828cb060bd4375f8aabb85fed39c18aca52b738838394546f2ddbf707a6f28e",
      bytes: 3896420,
    ),
    (
      name: "vocab.faen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/fa-en/h1-2025_dyvKzoMQToKWHx7bbP-TtQ/exported/vocab.faen.spm.gz",
      digest:
          "bf36943053883d6c0fc98c2985f676a0a37042e796bad0e3df0a813d9d5393f4",
      bytes: 843153,
    ),
  ],
  "en-ja": [
    (
      name: "model.enja.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ja/llmaat_finetune10M_qe8_f2_ApiGGQIwTKuF9i_k3n9Q2Q/exported/model.enja.intgemm.alphas.bin.gz",
      digest:
          "59ae659f9bb63e4f81f474fe3c03d3f4499434b5f9e779fab7c12a45f31fd562",
      bytes: 43849787,
    ),
    (
      name: "lex.50.50.enja.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ja/llmaat_finetune10M_qe8_f2_ApiGGQIwTKuF9i_k3n9Q2Q/exported/lex.50.50.enja.s2t.bin.gz",
      digest:
          "edfb7eb47b98a2689b804ab3614c31b24f1257aa54b1154da3d85e1ae8152d9f",
      bytes: 4128360,
    ),
    (
      name: "srcvocab.enja.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ja/llmaat_finetune10M_qe8_f2_ApiGGQIwTKuF9i_k3n9Q2Q/exported/srcvocab.enja.spm.gz",
      digest:
          "970c98d174fc01e0339fbabbf45af36a4be3f26f819ec1a5ea1189f71e091889",
      bytes: 796275,
    ),
    (
      name: "trgvocab.enja.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ja/llmaat_finetune10M_qe8_f2_ApiGGQIwTKuF9i_k3n9Q2Q/exported/trgvocab.enja.spm.gz",
      digest:
          "3b3d9f8f3a034d98d0a476f1794fa79c01e4e98a967ceb6777a66ba2d03ec1e1",
      bytes: 827144,
    ),
  ],
  "ja-en": [
    (
      name: "model.jaen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ja-en/cjk_retrain_base-memory_NLRJLD_pQFyrvgKtbie2nA/exported/model.jaen.intgemm.alphas.bin.gz",
      digest:
          "3a603e20bfe1be86071913f9e23ab5129075bc0a8490151020ac4821e4f17302",
      bytes: 43977787,
    ),
    (
      name: "lex.50.50.jaen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ja-en/cjk_retrain_base-memory_NLRJLD_pQFyrvgKtbie2nA/exported/lex.50.50.jaen.s2t.bin.gz",
      digest:
          "525f412f0d210536c2933c78ae395fa0bf2b5ee6cc5dda61ebc2e79410ebaee4",
      bytes: 9348172,
    ),
    (
      name: "vocab.jaen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/ja-en/cjk_retrain_base-memory_NLRJLD_pQFyrvgKtbie2nA/exported/vocab.jaen.spm.gz",
      digest:
          "5cb217758bae05877bb3f0c2f612e4e7c1e4cb03c10db11f4a47098d7ae62919",
      bytes: 1443222,
    ),
  ],
  "de-en": [
    (
      name: "model.deen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/de-en/retrain_hr2_WZOW24i4QJmIib61LeHfwg/exported/model.deen.intgemm.alphas.bin.gz",
      digest:
          "3e6f7c2c2425d10824797270b382bee718ff34af2cab9308841c82ca46dc6f20",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.deen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/de-en/retrain_hr2_WZOW24i4QJmIib61LeHfwg/exported/lex.50.50.deen.s2t.bin.gz",
      digest:
          "113b98460468360cca68c042e1cddf49c4e1931cbb975ed04349c9a3bd607010",
      bytes: 4945796,
    ),
    (
      name: "vocab.deen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/de-en/retrain_hr2_WZOW24i4QJmIib61LeHfwg/exported/vocab.deen.spm.gz",
      digest:
          "69f730becafa48e3bb2c244eab66456877c08959a02f2bd5519b5a3088b62f9c",
      bytes: 810073,
    ),
  ],
  "en-de": [
    (
      name: "model.ende.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-de/retrain_hr_fix_names_SCgGhxUPQ2WAECHLRtzrMg/exported/model.ende.intgemm.alphas.bin.gz",
      digest:
          "8df29d9494d19f47fd5d97c6a73474c6f657e9f81c1a607c431d02befdf3810f",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.ende.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-de/retrain_hr_fix_names_SCgGhxUPQ2WAECHLRtzrMg/exported/lex.50.50.ende.s2t.bin.gz",
      digest:
          "7ed39f1cffbd68a27ddf05bbfe068de2060f1d7e69f1a20e27ae923551dd7393",
      bytes: 4347672,
    ),
    (
      name: "vocab.ende.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-de/retrain_hr_fix_names_SCgGhxUPQ2WAECHLRtzrMg/exported/vocab.ende.spm.gz",
      digest:
          "69f730becafa48e3bb2c244eab66456877c08959a02f2bd5519b5a3088b62f9c",
      bytes: 810073,
    ),
  ],
  "en-fr": [
    (
      name: "model.enfr.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-fr/retrain_hr_NLIxDbE1TBGyOTI-zwZagw/exported/model.enfr.intgemm.alphas.bin.gz",
      digest:
          "6322e296d4fecfe395a8d5723da4ec37ecbe6d7613bb1dfcf4b28e2a47498b68",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.enfr.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-fr/retrain_hr_NLIxDbE1TBGyOTI-zwZagw/exported/lex.50.50.enfr.s2t.bin.gz",
      digest:
          "2585ed98d3af0bc949865aedeb390493d591f56870814376e73e4144c41ed059",
      bytes: 4372936,
    ),
    (
      name: "vocab.enfr.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-fr/retrain_hr_NLIxDbE1TBGyOTI-zwZagw/exported/vocab.enfr.spm.gz",
      digest:
          "783abf3abe075afdf8d85d233994bef2c3a064e935ab1bed946820aff6ac002a",
      bytes: 814404,
    ),
  ],
  "fr-en": [
    (
      name: "model.fren.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/fr-en/retrain_hr_EFgIftH_RrCyzl5gjemVNg/exported/model.fren.intgemm.alphas.bin.gz",
      digest:
          "15f997bc0d13808b0b0fbd0786e684a3c8a52adcd8071844b76123fdacbf2b90",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.fren.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/fr-en/retrain_hr_EFgIftH_RrCyzl5gjemVNg/exported/lex.50.50.fren.s2t.bin.gz",
      digest:
          "87c6752ea908f5f0347c10ac0cf7d80d9c2f4f20c81c90168f3e8230b56d4440",
      bytes: 4824120,
    ),
    (
      name: "vocab.fren.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/fr-en/retrain_hr_EFgIftH_RrCyzl5gjemVNg/exported/vocab.fren.spm.gz",
      digest:
          "783abf3abe075afdf8d85d233994bef2c3a064e935ab1bed946820aff6ac002a",
      bytes: 814404,
    ),
  ],
  "en-zh": [
    (
      name: "model.enzh.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh/llmaat_finetune10M_qe8_f2_ByQcSxGXQRqGi-UTxYE43g/exported/model.enzh.intgemm.alphas.bin.gz",
      digest:
          "4e5accc141373565ddc8fa1565bceaa8d0c3482a82cab8131c719ebcc6c2157c",
      bytes: 43849787,
    ),
    (
      name: "lex.50.50.enzh.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh/llmaat_finetune10M_qe8_f2_ByQcSxGXQRqGi-UTxYE43g/exported/lex.50.50.enzh.s2t.bin.gz",
      digest:
          "8575d8daa10e2dbff316dcdf8e1ce475357bcc2c92bdc63b736a2d5add22f681",
      bytes: 4485184,
    ),
    (
      name: "srcvocab.enzh.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh/llmaat_finetune10M_qe8_f2_ByQcSxGXQRqGi-UTxYE43g/exported/srcvocab.enzh.spm.gz",
      digest:
          "bd9b65504acc6d9726dd281f7defc2adb7c2c22d0688fe2f84697de25197c8c5",
      bytes: 806952,
    ),
    (
      name: "trgvocab.enzh.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh/llmaat_finetune10M_qe8_f2_ByQcSxGXQRqGi-UTxYE43g/exported/trgvocab.enzh.spm.gz",
      digest:
          "aded6993c36e440284d11cec3f6b8aef9c0e43188a772d80be342a713adf223d",
      bytes: 772004,
    ),
  ],
  "zh-en": [
    (
      name: "model.zhen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/zh-en/cjk_retrain_base-memory_cNY_yaJCStGwnTeXgW8A5w/exported/model.zhen.intgemm.alphas.bin.gz",
      digest:
          "5cd149601802fc8a18124a1c1306144dbbedc058630c4ddb2d53aa76fa9c7c06",
      bytes: 43977787,
    ),
    (
      name: "lex.50.50.zhen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/zh-en/cjk_retrain_base-memory_cNY_yaJCStGwnTeXgW8A5w/exported/lex.50.50.zhen.s2t.bin.gz",
      digest:
          "8524dd4c93ffd7f0ae7be32f77a7c14fea7cdbbebe34ea6ad0ec368d5ddd8b13",
      bytes: 9219192,
    ),
    (
      name: "vocab.zhen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/zh-en/cjk_retrain_base-memory_cNY_yaJCStGwnTeXgW8A5w/exported/vocab.zhen.spm.gz",
      digest:
          "dff594318ab7d8b7b60b844ab98ebe6b932ae8045fab15235404c787715965b3",
      bytes: 1359697,
    ),
  ],
  "en-zh_hant": [
    (
      name: "model.enzh_hant.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh_hant/zh_hant_llmaat_finetune10M_qe8_f2_aQ8azdOMQOSBVjBDOVDIZQ/exported/model.enzh_hant.intgemm.alphas.bin.gz",
      digest:
          "559ab90d723a58c1f1e2ab7cc12137bc667af5ba3e325e3eb30b5cdc930db520",
      bytes: 43849787,
    ),
    (
      name: "lex.50.50.enzh_hant.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh_hant/zh_hant_llmaat_finetune10M_qe8_f2_aQ8azdOMQOSBVjBDOVDIZQ/exported/lex.50.50.enzh_hant.s2t.bin.gz",
      digest:
          "d891404d1436a7334df12539fe30a26f9e9f2b80bd42fdb8b5f8849e8a1e942b",
      bytes: 4057188,
    ),
    (
      name: "srcvocab.enzh_hant.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh_hant/zh_hant_llmaat_finetune10M_qe8_f2_aQ8azdOMQOSBVjBDOVDIZQ/exported/srcvocab.enzh_hant.spm.gz",
      digest:
          "2266df70492162a249ab1c0154f929bd6098b246544c666c1a0d5a24dde7d2ea",
      bytes: 803694,
    ),
    (
      name: "trgvocab.enzh_hant.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-zh_hant/zh_hant_llmaat_finetune10M_qe8_f2_aQ8azdOMQOSBVjBDOVDIZQ/exported/trgvocab.enzh_hant.spm.gz",
      digest:
          "22b91a4436d70b91ab8777c677252ab5fae2bc284d71f977df5206c110e3444c",
      bytes: 751671,
    ),
  ],
  "zh_hant-en": [
    (
      name: "model.zh_hanten.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/zh_hant-en/zh_hant_openlid_zh_tw_lr0002_WJi5Ozi7SZWC6hgfD5GhTA/exported/model.zh_hanten.intgemm.alphas.bin.gz",
      digest:
          "0aee91790894458f5d367551f6edcd4c9cb97852c34f221bcbf9f4701ebcf0cd",
      bytes: 43849787,
    ),
    (
      name: "lex.50.50.zh_hanten.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/zh_hant-en/zh_hant_openlid_zh_tw_lr0002_WJi5Ozi7SZWC6hgfD5GhTA/exported/lex.50.50.zh_hanten.s2t.bin.gz",
      digest:
          "aa7daf6cfc85c0cd2c10e2944d66f6da55497c9c6408789f3adfded4074c2fb1",
      bytes: 6385944,
    ),
    (
      name: "srcvocab.zh_hanten.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/zh_hant-en/zh_hant_openlid_zh_tw_lr0002_WJi5Ozi7SZWC6hgfD5GhTA/exported/srcvocab.zh_hanten.spm.gz",
      digest:
          "5cc6a76611dbf86219f109141533606b15ecb34eee83673bb86b2c16b14734db",
      bytes: 769669,
    ),
    (
      name: "trgvocab.zh_hanten.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/zh_hant-en/zh_hant_openlid_zh_tw_lr0002_WJi5Ozi7SZWC6hgfD5GhTA/exported/trgvocab.zh_hanten.spm.gz",
      digest:
          "7bf002db37c10d3b114cc5588d7fdcb16c57d0fd1e2c34354c22cc9f0b6c3c29",
      bytes: 812572,
    ),
  ],
  "en-ko": [
    (
      name: "model.enko.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ko/cjk_retrain_base-memory_GP50C3MpQ9apCWZOW-f3PA/exported/model.enko.intgemm.alphas.bin.gz",
      digest:
          "ffe5ef2ce3f2e944055e35310bab186f6a70d533a0ee4394adf716a0e383afbb",
      bytes: 43849787,
    ),
    (
      name: "lex.50.50.enko.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ko/cjk_retrain_base-memory_GP50C3MpQ9apCWZOW-f3PA/exported/lex.50.50.enko.s2t.bin.gz",
      digest:
          "96efba97d4bb93ab362e5569bea0f115184d2f68d63b67305ee663c18e32fbeb",
      bytes: 6449612,
    ),
    (
      name: "srcvocab.enko.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ko/cjk_retrain_base-memory_GP50C3MpQ9apCWZOW-f3PA/exported/srcvocab.enko.spm.gz",
      digest:
          "8d4e3141868efd410eb86c2b60d41aa6bc6b46e4c4b2c0b85e3792493c69d802",
      bytes: 791280,
    ),
    (
      name: "trgvocab.enko.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ko/cjk_retrain_base-memory_GP50C3MpQ9apCWZOW-f3PA/exported/trgvocab.enko.spm.gz",
      digest:
          "2ece21b28dd7022d36127d17423a74dabf544787dfc1cf614f7b565f93a4a1d3",
      bytes: 815353,
    ),
  ],
  "ko-en": [
    (
      name: "model.koen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ko-en/cjk_retrain_base-memory_QgYNtG3BTzKBFSV1wl06Pg/exported/model.koen.intgemm.alphas.bin.gz",
      digest:
          "7cb30cbc0a86e242084756445268a2346136771c92b884d9b4ebb077f67d5507",
      bytes: 43977787,
    ),
    (
      name: "lex.50.50.koen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ko-en/cjk_retrain_base-memory_QgYNtG3BTzKBFSV1wl06Pg/exported/lex.50.50.koen.s2t.bin.gz",
      digest:
          "b26291f063ce216a74239275f0485534a38111203e59d42a2a56ba62d6eeb196",
      bytes: 8617516,
    ),
    (
      name: "vocab.koen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/ko-en/cjk_retrain_base-memory_QgYNtG3BTzKBFSV1wl06Pg/exported/vocab.koen.spm.gz",
      digest:
          "1c72b740ab793cdc3a8f16913dd6b4e806c77421077dd2d85edeb7be38418598",
      bytes: 1410063,
    ),
  ],
  "en-es": [
    (
      name: "model.enes.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-es/retrain_hr_fix_names_CUAEXUHoQum_cFqh-ZAryw/exported/model.enes.intgemm.alphas.bin.gz",
      digest:
          "3b1c399511c01c84c36fae5c0524df44096288efdc8236e182b5c97d7ad2244c",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.enes.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-es/retrain_hr_fix_names_CUAEXUHoQum_cFqh-ZAryw/exported/lex.50.50.enes.s2t.bin.gz",
      digest:
          "7d51237c0a07027dcd61643cfbbb0f8c48597d19907ef53d2cae9d6bec2cf25c",
      bytes: 4198436,
    ),
    (
      name: "vocab.enes.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-es/retrain_hr_fix_names_CUAEXUHoQum_cFqh-ZAryw/exported/vocab.enes.spm.gz",
      digest:
          "5ae254fa9b15aa182e70fd2a6186b1333c63a29a48043a9224c6aa4fcac058ad",
      bytes: 816054,
    ),
  ],
  "es-en": [
    (
      name: "model.esen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/es-en/retrain_hr_HbNjJ60BTwmVTbhfFxuduA/exported/model.esen.intgemm.alphas.bin.gz",
      digest:
          "4aed7734152ae0045d1a69ae49c86cfda18f53c61f90e95e1d1de1c7c7c3b033",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.esen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/es-en/retrain_hr_HbNjJ60BTwmVTbhfFxuduA/exported/lex.50.50.esen.s2t.bin.gz",
      digest:
          "e2610211d3b9577d012638fe7e7e74ed7b4b708ce96b9e792e67c282a6492daa",
      bytes: 4636248,
    ),
    (
      name: "vocab.esen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/es-en/retrain_hr_HbNjJ60BTwmVTbhfFxuduA/exported/vocab.esen.spm.gz",
      digest:
          "5ae254fa9b15aa182e70fd2a6186b1333c63a29a48043a9224c6aa4fcac058ad",
      bytes: 816054,
    ),
  ],
  "en-ru": [
    (
      name: "model.enru.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ru/retrain_base-memory_KJ23-iDVTcymG1ZldWY17w/exported/model.enru.intgemm.alphas.bin.gz",
      digest:
          "184cb5cda528eeefc0f75f5d0035d787b71d74af135e3c5608d01ae02ecfb920",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.enru.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ru/retrain_base-memory_KJ23-iDVTcymG1ZldWY17w/exported/lex.50.50.enru.s2t.bin.gz",
      digest:
          "4d91839726b960e70b6d05c53d0cffd16262832b1c0e1ea99d66f412dcc6a239",
      bytes: 2774540,
    ),
    (
      name: "vocab.enru.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ru/retrain_base-memory_KJ23-iDVTcymG1ZldWY17w/exported/vocab.enru.spm.gz",
      digest:
          "56ee63e14e8cb926c394242adc3ed7cc602644c3d33058cff2ce2959d52a6258",
      bytes: 904455,
    ),
  ],
  "ru-en": [
    (
      name: "model.ruen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ru-en/next26_RSpwfHrcSUC_rKTnhOEXzw/exported/model.ruen.intgemm.alphas.bin.gz",
      digest:
          "aa0efa194b3dbd2da129ba0b8db8ef139126cb0914e57072f62061294746f1e2",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.ruen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ru-en/next26_RSpwfHrcSUC_rKTnhOEXzw/exported/lex.50.50.ruen.s2t.bin.gz",
      digest:
          "c944e753f298bbdf6506388de7257fb48cbd12c83e2807e2c284fc323771895b",
      bytes: 4397908,
    ),
    (
      name: "vocab.ruen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/ru-en/next26_RSpwfHrcSUC_rKTnhOEXzw/exported/vocab.ruen.spm.gz",
      digest:
          "93bdc941b16e523695c319f74778bca9fd8b75a25ad75020cdc98aef74cdc0fc",
      bytes: 905257,
    ),
  ],
  "en-hi": [
    (
      name: "model.enhi.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-hi/h1-2025_KoJuCNf_Q42R2Bz6j2jlOQ/exported/model.enhi.intgemm.alphas.bin.gz",
      digest:
          "18682fa6aa1c1b2f78a6fcbcb354755094d623e65436ef7821720c5213e11a49",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.enhi.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-hi/h1-2025_KoJuCNf_Q42R2Bz6j2jlOQ/exported/lex.50.50.enhi.s2t.bin.gz",
      digest:
          "b473f6fe41cdb7c1dbeeb714fc50314feab77b0af2b2da6f7830ee14492dd847",
      bytes: 3504820,
    ),
    (
      name: "vocab.enhi.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-hi/h1-2025_KoJuCNf_Q42R2Bz6j2jlOQ/exported/vocab.enhi.spm.gz",
      digest:
          "8017cbf812bae400794c424699b89de90db06ac7a4ca67a420013a9f68b270c1",
      bytes: 925360,
    ),
  ],
  "hi-en": [
    (
      name: "model.hien.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/hi-en/h1-2025_IcUQD-GbSJWB6WV08oDoEw/exported/model.hien.intgemm.alphas.bin.gz",
      digest:
          "c82fd6ed3794b79fb9dde0718a22324502a408a9eca73497b5d0a4b8024ec6de",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.hien.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/hi-en/h1-2025_IcUQD-GbSJWB6WV08oDoEw/exported/lex.50.50.hien.s2t.bin.gz",
      digest:
          "e789be33dfdb639e98f5cf9eb01aa945ec3c882f68f3c8860389cf846f0112d8",
      bytes: 4605984,
    ),
    (
      name: "vocab.hien.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/hi-en/h1-2025_IcUQD-GbSJWB6WV08oDoEw/exported/vocab.hien.spm.gz",
      digest:
          "9cbc02094ac2ebd75211b3bb6789a9d6fa112ce3c08e897f1645f18b21fbab00",
      bytes: 925436,
    ),
  ],
  "bn-en": [
    (
      name: "model.bnen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/bn-en/h1-2025_XcpBlhA1SyOJCH2UzoIMyQ/exported/model.bnen.intgemm.alphas.bin.gz",
      digest:
          "14c1d9e92918e8d04cb0ed351ae386c3b5d5c62a6dc601d9515f4c7e6c2a3a56",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.bnen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/bn-en/h1-2025_XcpBlhA1SyOJCH2UzoIMyQ/exported/lex.50.50.bnen.s2t.bin.gz",
      digest:
          "aea901a6bd8722962551c0349b8570af684444028b62bbff465be9931e6e9800",
      bytes: 4793596,
    ),
    (
      name: "vocab.bnen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/bn-en/h1-2025_XcpBlhA1SyOJCH2UzoIMyQ/exported/vocab.bnen.spm.gz",
      digest:
          "8a6a4de992ccd47bae4227ec6420866374137d6cc88ed6e8b2f16b36322a9d37",
      bytes: 981300,
    ),
  ],
  "en-bn": [
    (
      name: "model.enbn.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-bn/h1-2025_TYlSskC_Sk6lBlfWRetXmg/exported/model.enbn.intgemm.alphas.bin.gz",
      digest:
          "b63c8d5f8fdc1fcb8bbb2d20c751faab94af67ee1822427665119c93a11f6596",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.enbn.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-bn/h1-2025_TYlSskC_Sk6lBlfWRetXmg/exported/lex.50.50.enbn.s2t.bin.gz",
      digest:
          "74ad4234a0a9cf57b21d99b34fefc14f7c731d7e76da7940eb0155c13a234b5e",
      bytes: 3207488,
    ),
    (
      name: "vocab.enbn.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-bn/h1-2025_TYlSskC_Sk6lBlfWRetXmg/exported/vocab.enbn.spm.gz",
      digest:
          "8895bebb290adc2a5ef46710d81be13d341883a8c6c233e0c060f968df0deef4",
      bytes: 981226,
    ),
  ],
  "ca-en": [
    (
      name: "model.caen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ca-en/target-side-dedup_xxxxxxxxRxSxxxxxxxxxxA/exported/model.caen.intgemm.alphas.bin.gz",
      digest:
          "b7f9c70823052f60c257eb1c4eff893abea3648aa9d1c23c8774e1e5ef061434",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.caen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ca-en/target-side-dedup_xxxxxxxxRxSxxxxxxxxxxA/exported/lex.50.50.caen.s2t.bin.gz",
      digest:
          "74880047539925630601d61aa6c29a0672046236ca6cf33eeaf6f6f6690e914e",
      bytes: 4359552,
    ),
    (
      name: "vocab.caen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/ca-en/target-side-dedup_xxxxxxxxRxSxxxxxxxxxxA/exported/vocab.caen.spm.gz",
      digest:
          "6d22da90905873c2793d0805e34e5c27901b16e7e7a7a427696696f67dfe1f0e",
      bytes: 810273,
    ),
  ],
  "en-ca": [
    (
      name: "model.enca.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ca/short-sentences_dqpjVFEaT2WLVB2nV0_H2g/exported/model.enca.intgemm.alphas.bin.gz",
      digest:
          "735881c99ff303e55eb2e92a3b86762523d5dd1a4797b2574b851062051426ee",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.enca.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ca/short-sentences_dqpjVFEaT2WLVB2nV0_H2g/exported/lex.50.50.enca.s2t.bin.gz",
      digest:
          "8f2151a7fb75454f5167a8df8758ec02ab02c0302893851bad7caa6b729822fb",
      bytes: 4344092,
    ),
    (
      name: "vocab.enca.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ca/short-sentences_dqpjVFEaT2WLVB2nV0_H2g/exported/vocab.enca.spm.gz",
      digest:
          "64ebcb5f6cb5a954ced615e48a44a85e77a644e4910544014b299b8ee0fa1b1f",
      bytes: 810653,
    ),
  ],
  "en-nb": [
    (
      name: "model.ennb.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-nb/h1-2025_A0d8NsivR6Szy2dI4Nz6FQ/exported/model.ennb.intgemm.alphas.bin.gz",
      digest:
          "78429eb7f544361061c9d9ec2f0872adf30b76e4c9ef3dbaab1210a0f2aa19b5",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.ennb.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-nb/h1-2025_A0d8NsivR6Szy2dI4Nz6FQ/exported/lex.50.50.ennb.s2t.bin.gz",
      digest:
          "0780a1659ef460864ba92da6d58ca6f9056fb8ec8be507c189aeb25ce23e429f",
      bytes: 4234572,
    ),
    (
      name: "vocab.ennb.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-nb/h1-2025_A0d8NsivR6Szy2dI4Nz6FQ/exported/vocab.ennb.spm.gz",
      digest:
          "cad75f2c3eccb9545b571ca32f235e6ffaae6d8a77bfa808cf8068948c421f10",
      bytes: 802190,
    ),
  ],
  "nb-en": [
    (
      name: "model.nben.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/nb-en/h1-2025_YKogHXi6Q4es3P7fEWEaBw/exported/model.nben.intgemm.alphas.bin.gz",
      digest:
          "00ab7b969156f6c948be59dad4755e47a24eeb31aa39f02f1de7bce43081cc2a",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.nben.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/nb-en/h1-2025_YKogHXi6Q4es3P7fEWEaBw/exported/lex.50.50.nben.s2t.bin.gz",
      digest:
          "cc07976874c905e859918be71d3fe993c9ec8696d986db2418bb1a16ff4ea500",
      bytes: 4517876,
    ),
    (
      name: "vocab.nben.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/nb-en/h1-2025_YKogHXi6Q4es3P7fEWEaBw/exported/vocab.nben.spm.gz",
      digest:
          "23eb1743070efac5a447f4f72aafda69b1985af272cece85a2f0bb08e6fcdeef",
      bytes: 802367,
    ),
  ],
  "en-ta": [
    (
      name: "model.enta.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ta/next26-nobcbpcc_RgO3iURPQH2EjhUm533NWA/exported/model.enta.intgemm.alphas.bin.gz",
      digest:
          "83266ea604611756d1c3c358d7bed1fdf79a646c1f701b42c1db501c237c0f3b",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.enta.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ta/next26-nobcbpcc_RgO3iURPQH2EjhUm533NWA/exported/lex.50.50.enta.s2t.bin.gz",
      digest:
          "1c8a503dd72f1c59e0ee0a231bda8acfba510e38f767039c1daedf21d2e84fc4",
      bytes: 2862696,
    ),
    (
      name: "vocab.enta.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-ta/next26-nobcbpcc_RgO3iURPQH2EjhUm533NWA/exported/vocab.enta.spm.gz",
      digest:
          "52a02652818903c82d4f2dd680aa89ee8993eaad40c04d3496ef119cb75fb710",
      bytes: 1090089,
    ),
  ],
  "ta-en": [
    (
      name: "model.taen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ta-en/next26_dwRqBIcMSDG7drW2_xDIMA/exported/model.taen.intgemm.alphas.bin.gz",
      digest:
          "5413fca6c35cd9c50157df1ebd425d6ca02713bfedc1ba7e5fb3050a437b13b6",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.taen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/ta-en/next26_dwRqBIcMSDG7drW2_xDIMA/exported/lex.50.50.taen.s2t.bin.gz",
      digest:
          "2eb77117d9997984fe700c386126865a6ca951fcfb78b3c29b2921a6a770d63a",
      bytes: 4940884,
    ),
    (
      name: "vocab.taen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/ta-en/next26_dwRqBIcMSDG7drW2_xDIMA/exported/vocab.taen.spm.gz",
      digest:
          "5ce5f840335d9cbbbd76ef160ee2566ebe239d820d66a827996f40dd01467a92",
      bytes: 1104678,
    ),
  ],
  "bg-en": [
    (
      name: "model.bgen.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/bg-en/retrain_hr_WvwHu4k6TgmJ2YTvL4Mu2g/exported/model.bgen.intgemm.alphas.bin.gz",
      digest:
          "78f7e6e1435cc2d4a29cf597f493187fe29ddb9ce9d3766c287e2e6d37052d01",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.bgen.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/bg-en/retrain_hr_WvwHu4k6TgmJ2YTvL4Mu2g/exported/lex.50.50.bgen.s2t.bin.gz",
      digest:
          "e661dfdd88aa9ff9606f237a60c910d97c2e710960199589579f628c5d8aa899",
      bytes: 4355920,
    ),
    (
      name: "vocab.bgen.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/bg-en/retrain_hr_WvwHu4k6TgmJ2YTvL4Mu2g/exported/vocab.bgen.spm.gz",
      digest:
          "4bafad5fcc0e771ed82233d1e99d69dcb96487b430702f7e688615c8a61f3df4",
      bytes: 922482,
    ),
  ],
  "en-bg": [
    (
      name: "model.enbg.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-bg/retrain_hr_eAF9fkYRScmBmvvfdT4XWw/exported/model.enbg.intgemm.alphas.bin.gz",
      digest:
          "e2b30db98ac6706efc893067a74e51f36f015a8f820fe8a4f0f5052fa6a22f30",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.enbg.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-bg/retrain_hr_eAF9fkYRScmBmvvfdT4XWw/exported/lex.50.50.enbg.s2t.bin.gz",
      digest:
          "93d4ca4412db269cc4164cbfa04c08edd0f65690c8264d6215a0522d4a13ec1a",
      bytes: 3075948,
    ),
    (
      name: "vocab.enbg.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-bg/retrain_hr_eAF9fkYRScmBmvvfdT4XWw/exported/vocab.enbg.spm.gz",
      digest:
          "4bafad5fcc0e771ed82233d1e99d69dcb96487b430702f7e688615c8a61f3df4",
      bytes: 922482,
    ),
  ],
  "en-vi": [
    (
      name: "model.envi.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-vi/test_prompsit_Ep8JhBQ3QRizDT91JVy8KQ/exported/model.envi.intgemm.alphas.bin.gz",
      digest:
          "04fa6044593a404c2aa02b3096f203880852df6f8f41e5eb966ed9f2b4366737",
      bytes: 31561787,
    ),
    (
      name: "lex.50.50.envi.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-vi/test_prompsit_Ep8JhBQ3QRizDT91JVy8KQ/exported/lex.50.50.envi.s2t.bin.gz",
      digest:
          "18116817fcd3d24dcdfd97cb57e9e60472800dae3b8a007f6f36d61d645f699c",
      bytes: 4597684,
    ),
    (
      name: "vocab.envi.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/en-vi/test_prompsit_Ep8JhBQ3QRizDT91JVy8KQ/exported/vocab.envi.spm.gz",
      digest:
          "76daa9a49e393e50c865c889290e4dc36e9453e5e1ec9df7b9f3bc39ea782537",
      bytes: 785200,
    ),
  ],
  "vi-en": [
    (
      name: "model.vien.intgemm.alphas.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/vi-en/spring-2024_Nc0SHbrgQaiFt4_FmKBXOA/exported/model.vien.intgemm.alphas.bin.gz",
      digest:
          "de4bf2b9ffb4d910e32720ec3a43655fb6f4062ce5219332f824fc1bdca7a5f4",
      bytes: 17141051,
    ),
    (
      name: "lex.50.50.vien.s2t.bin",
      url: "https://offline-translator.davidv.dev/translation/1/models/vi-en/spring-2024_Nc0SHbrgQaiFt4_FmKBXOA/exported/lex.50.50.vien.s2t.bin.gz",
      digest:
          "3a071ed3d982f6eb6ee116b84067bf70041e4229e43ea65ecb6d7c2796e8851b",
      bytes: 3910184,
    ),
    (
      name: "vocab.vien.spm",
      url: "https://offline-translator.davidv.dev/translation/1/models/vi-en/spring-2024_Nc0SHbrgQaiFt4_FmKBXOA/exported/vocab.vien.spm.gz",
      digest:
          "cb152765d1e71ea3cf96fdb339c764b7201be7b9ab32e20cfebcf16a20fc0939",
      bytes: 757250,
    ),
  ],
};
