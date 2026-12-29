import "dart:convert";
import "dart:io";

import "package:ciyue/services/bergamot/local_engine.dart";
import "package:ciyue/services/tinytranslate/catalogue.dart";
import "package:ciyue/services/tinytranslate/packs.dart";
import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";

// Independent inputs avoid using the engine's own output as a reference.
const samples = {
  "en": ["I drink water.", "Thank you."],
  "af": ["Ek drink water.", "Dankie."],
  "am": ["ውሃ እጠጣለሁ።", "አመሰግናለሁ።"],
  "ar": ["أنا أشرب الماء.", "شكراً لك."],
  "as": ["মই পানী খাওঁ।", "ধন্যবাদ।"],
  "az": ["Mən su içirəm.", "Təşəkkür edirəm."],
  "ba": ["Мин һыу эсәм.", "Рәхмәт."],
  "be": ["Я п'ю ваду.", "Дзякуй."],
  "bg": ["Аз пия вода.", "Благодаря."],
  "bn": ["আমি পানি পান করি।", "ধন্যবাদ।"],
  "bs": ["Pijem vodu.", "Hvala."],
  "ca": ["Bec aigua.", "Gràcies."],
  "cs": ["Piju vodu.", "Děkuji."],
  "cy": ["Dw i'n yfed dŵr.", "Diolch."],
  "da": ["Jeg drikker vand.", "Tak."],
  "de": ["Ich trinke Wasser.", "Danke."],
  "el": ["Πίνω νερό.", "Ευχαριστώ."],
  "es": ["Bebo agua.", "Gracias."],
  "et": ["Ma joon vett.", "Aitäh."],
  "fi": ["Juon vettä.", "Kiitos."],
  "fr": ["Je bois de l'eau.", "Merci."],
  "gl": ["Bebo auga.", "Grazas."],
  "gu": ["હું પાણી પીઉં છું.", "આભાર."],
  "he": ["אני שותה מים.", "תודה."],
  "hi": ["मैं पानी पीता हूँ।", "धन्यवाद।"],
  "hr": ["Pijem vodu.", "Hvala."],
  "hu": ["Vizet iszom.", "Köszönöm."],
  "hy": ["Ես ջուր եմ խմում։", "Շնորհակալություն։"],
  "id": ["Saya minum air.", "Terima kasih."],
  "is": ["Ég drekk vatn.", "Takk."],
  "it": ["Bevo acqua.", "Grazie."],
  "ja": ["私は水を飲みます。", "ありがとうございます。"],
  "jv": ["Aku ngombe banyu.", "Matur nuwun."],
  "ka": ["მე წყალს ვსვამ.", "მადლობა."],
  "kk": ["Мен су ішемін.", "Рақмет."],
  "km": ["ខ្ញុំផឹកទឹក។", "អរគុណ។"],
  "kn": ["ನಾನು ನೀರು ಕುಡಿಯುತ್ತೇನೆ.", "ಧನ್ಯವಾದಗಳು."],
  "ko": ["저는 물을 마십니다.", "감사합니다."],
  "ku": ["Ez avê vedixwim.", "Spas."],
  "ky": ["Мен суу ичем.", "Рахмат."],
  "lo": ["ຂ້ອຍດື່ມນ້ຳ.", "ຂອບໃຈ."],
  "lt": ["Aš geriu vandenį.", "Ačiū."],
  "lv": ["Es dzeru ūdeni.", "Paldies."],
  "mk": ["Пијам вода.", "Благодарам."],
  "ml": ["ഞാൻ വെള്ളം കുടിക്കുന്നു.", "നന്ദി."],
  "mn": ["Би ус уудаг.", "Баярлалаа."],
  "mr": ["मी पाणी पितो.", "धन्यवाद."],
  "ms": ["Saya minum air.", "Terima kasih."],
  "mt": ["Nixrob l-ilma.", "Grazzi."],
  "my": ["ကျွန်တော် ရေသောက်တယ်။", "ကျေးဇူးတင်ပါတယ်။"],
  "ne": ["म पानी पिउँछु।", "धन्यवाद।"],
  "nl": ["Ik drink water.", "Dank je wel."],
  "no": ["Jeg drikker vann.", "Takk."],
  "or": ["ମୁଁ ପାଣି ପିଏ।", "ଧନ୍ୟବାଦ।"],
  "pa": ["ਮੈਂ ਪਾਣੀ ਪੀਂਦਾ ਹਾਂ।", "ਧੰਨਵਾਦ।"],
  "pl": ["Piję wodę.", "Dziękuję."],
  "ps": ["زه اوبه څښم.", "مننه."],
  "pt": ["Eu bebo água.", "Obrigado."],
  "ro": ["Eu beau apă.", "Mulțumesc."],
  "ru": ["Я пью воду.", "Спасибо."],
  "si": ["මම වතුර බොනවා.", "ස්තූතියි."],
  "sk": ["Pijem vodu.", "Ďakujem."],
  "sl": ["Pijem vodo.", "Hvala."],
  "so": ["Waxaan cabbaa biyo.", "Mahadsanid."],
  "sq": ["Unë pi ujë.", "Faleminderit."],
  "sr": ["Пијем воду.", "Хвала."],
  "sv": ["Jag dricker vatten.", "Tack."],
  "ta": ["நான் தண்ணீர் குடிக்கிறேன்.", "நன்றி."],
  "te": ["నేను నీరు తాగుతాను.", "ధన్యవాదాలు."],
  "tg": ["Ман об менӯшам.", "Ташаккур."],
  "th": ["ฉันดื่มน้ำ", "ขอบคุณ"],
  "tk": ["Men suw içýärin.", "Sag boluň."],
  "tl": ["Umiinom ako ng tubig.", "Salamat."],
  "tr": ["Su içiyorum.", "Teşekkür ederim."],
  "tt": ["Мин су эчәм.", "Рәхмәт."],
  "uk": ["Я п'ю воду.", "Дякую."],
  "ur": ["میں پانی پیتا ہوں۔", "شکریہ۔"],
  "uz": ["Men suv ichaman.", "Rahmat."],
  "vi": ["Tôi uống nước.", "Cảm ơn."],
  "yue": ["我飲水。", "多謝。"],
  "zh": ["我喝水。", "谢谢。"],
};

// Check the water and gratitude concepts independently of exact wording.
// These probes detect missing content, not grammar or overall accuracy.
const terms = {
  "en": ["water", "thank"],
  "af": ["water", "dank"],
  "am": ["ውሃ", "አመሰግናለሁ"],
  "ar": ["ماء", "شكر"],
  "as": ["পানী", "ধন্যবাদ"],
  "az": ["su", "təşəkkür"],
  "ba": ["һыу", "рәхмәт"],
  "be": ["ваду", "дзякуй"],
  "bg": ["вода", "благодаря"],
  "bn": ["পানি", "ধন্যবাদ"],
  "bs": ["vodu", "hvala"],
  "ca": ["aigua", "gràcies"],
  "cs": ["vodu", "děkuji"],
  "cy": ["dŵr", "diolch"],
  "da": ["vand", "tak"],
  "de": ["wasser", "danke"],
  "el": ["νερό", "ευχαριστώ"],
  "es": ["agua", "gracias"],
  "et": ["vett", "aitäh"],
  "fi": ["vettä", "kiitos"],
  "fr": ["eau", "merci"],
  "gl": ["auga", "grazas"],
  "gu": ["પાણી", "આભાર"],
  "he": ["מים", "תודה"],
  "hi": ["पानी", "धन्यवाद"],
  "hr": ["vodu", "hvala"],
  "hu": ["vizet", "köszönöm"],
  "hy": ["ջուր", "շնորհակալություն"],
  "id": ["air", "terima"],
  "is": ["vatn", "takk"],
  "it": ["acqua", "grazie"],
  "ja": ["水", "ありがとう"],
  "jv": ["banyu", "matur"],
  "ka": ["წყალს", "მადლობა|გმადლობ"],
  "kk": ["су", "рақмет|рахмет"],
  "km": ["ទឹក", "អរគុណ"],
  "kn": ["ನೀರು", "ಧನ್ಯವಾದ"],
  "ko": ["물", "감사"],
  "ku": ["avê", "spas"],
  "ky": ["суу", "рахмат"],
  "lo": ["ນ້ຳ", "ຂອບໃຈ"],
  "lt": ["vandenį", "ačiū"],
  "lv": ["ūdeni", "paldies"],
  "mk": ["вода", "благодарам"],
  "ml": ["വെള്ളം", "നന്ദി"],
  "mn": ["ус", "баярлалаа"],
  "mr": ["पाणी", "धन्यवाद"],
  "ms": ["air", "terima"],
  "mt": ["ilma", "grazzi"],
  "my": ["ရေ", "ကျေးဇူး"],
  "ne": ["पानी", "धन्यवाद"],
  "nl": ["water", "dank"],
  "no": ["vann", "takk"],
  "or": ["ପାଣି", "ଧନ୍ୟବାଦ"],
  "pa": ["ਪਾਣੀ", "ਧੰਨਵਾਦ"],
  "pl": ["wodę", "dziękuję"],
  "ps": ["اوبه", "مننه"],
  "pt": ["água", "obrigad"],
  "ro": ["apă", "mulțumesc"],
  "ru": ["воду", "спасибо"],
  "si": ["වතුර|ජලය", "ස්තූතියි"],
  "sk": ["vodu", "ďakujem"],
  "sl": ["vodo", "hvala"],
  "so": ["biyo", "mahadsanid"],
  "sq": ["ujë|uji", "faleminderit"],
  "sr": ["воду", "хвала"],
  "sv": ["vatten", "tack"],
  "ta": ["தண்ணீர்", "நன்றி"],
  "te": ["నీరు|నీళ్లు", "ధన్యవాదాలు"],
  "tg": ["об", "ташаккур"],
  "th": ["น้ำ", "ขอบคุณ"],
  "tk": ["suw", "sag"],
  "tl": ["tubig", "salamat"],
  "tr": ["su", "teşekkür"],
  "tt": ["су", "рәхмәт"],
  "uk": ["воду", "дякую"],
  "ur": ["پانی", "شکریہ"],
  "uz": ["suv", "rahmat"],
  "vi": ["nước", "cảm"],
  "yue": ["水", "多謝"],
  "zh": ["水", "谢谢"],
};

// Known omissions in the pinned model. Keep them visible and allow strict
// quality runs without changing the engine or the reference vocabulary.
const knownOmissions = {
  "yue:0": "i drink.",
  "si:0": "i am drowning.",
  "tl:0": "i have a drink.",
  "kk:1": "raqmet.",
  "bs:0": "i'm pouring water.",
  "et:0": "i'm pointing water.",
};

void checkContent(
  String src,
  String dst,
  List<String> result,
  List<String> failures,
) {
  const strict = bool.fromEnvironment("TINY_STRICT");
  for (final (i, pattern) in terms[dst]!.indexed) {
    final text = result[i].toLowerCase();
    final present = pattern.split("|").any((term) => text.contains(term));
    final drink = dst != "en" || i != 0 || text.contains("drink");
    if (present && drink) continue;
    final message = "$src->$dst sample $i missing key content: $text";
    final known = dst == "en" && knownOmissions["$src:$i"] == text;
    if (!strict && known) {
      debugPrintSynchronously("TINY_KNOWN_MISS $message");
    } else {
      failures.add(message);
    }
  }
}

Future<void> install(TinyStore store, String code) async {
  for (var attempt = 1; ; attempt++) {
    try {
      await store.install(code, CancelToken(), (_) {});
      return;
    } on DioException catch (error) {
      if (attempt >= 3 || error.type == DioExceptionType.cancel) rethrow;
      await Future<void>.delayed(Duration(seconds: attempt * 2));
    }
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    "English and all remaining TinyTranslate pairs",
    (tester) async {
      await tester.runAsync(() async {
        final codes = tinyLanguages.keys.toSet()..removeAll(["en", "fa"]);
        expect(samples.keys, unorderedEquals(["en", ...codes]));
        const shard = int.fromEnvironment("TINY_SHARD");
        const shards = int.fromEnvironment("TINY_SHARDS", defaultValue: 1);
        expect(shard, inInclusiveRange(0, shards - 1));
        expect(terms.keys, unorderedEquals(samples.keys));
        final root = await tinyRoot();
        expect(
          await root.exists(),
          isFalse,
          reason:
              "Use a fresh emulator. After an interrupted test, manually remove "
              "only the test-created directory at ${root.path}.",
        );
        final store = TinyStore(root);
        final failures = <String>[];
        try {
          await install(store, "en");
          for (final (index, code) in codes.indexed) {
            if (index % shards != shard) continue;
            try {
              await install(store, code);
              await store.activate(true);
              for (final (src, dst) in [("en", code), (code, "en")]) {
                try {
                  final timer = Stopwatch()..start();
                  final input = samples[src]!;
                  final result = await translateLocally(input, src, dst);
                  debugPrintSynchronously(
                    "TINY_ROW ${jsonEncode([src, dst, timer.elapsedMilliseconds, result])}",
                  );
                  if (result.length != input.length ||
                      result.any((s) => s.trim().isEmpty || s.contains("�")) ||
                      listEquals(input, result)) {
                    failures.add("$src->$dst invalid output");
                  } else {
                    checkContent(src, dst, result, failures);
                  }
                } catch (error) {
                  failures.add("$src->$dst $error");
                }
              }
            } catch (error) {
              failures.add("$code installation: $error");
            } finally {
              await store.remove(code);
            }
          }
          expect(failures, isEmpty);
        } finally {
          if (await root.exists()) await root.delete(recursive: true);
        }
      });
    },
    skip: !Platform.isAndroid,
    timeout: const Timeout(Duration(minutes: 40)),
  );
}
