import "dart:convert";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/database/app/app.dart";
import "package:ciyue/database/app/daos.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/viewModels/ai_explanation.dart";
import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

const _model = "deepseek-ai/DeepSeek-V4.1-Flash";

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
  });

  test("GMI Cloud requires its own key and does not generate images", () async {
    settings.aiProvider = "gmicloud";
    settings.aiExplainWord = true;
    await settings.saveAiProviderConfig(
      "deepseek",
      "deepseek-flash",
      "other-key",
    );
    await settings.saveAiProviderConfig("gmicloud", _model, "  ");
    expect(isAiExplainWordEnabled(settings), isFalse);
    expect(TranslationSourcesConfig.resolve().skipped.single.id, "ai:gmicloud");
    expect(ModelProviderManager.supportsImageGeneration("gmicloud"), isFalse);

    await settings.saveAiProviderConfig("gmicloud", _model, "test-key");
    expect(isAiExplainWordEnabled(settings), isTrue);
    expect(TranslationSourcesConfig.resolve().active.single.id, "ai:gmicloud");
  });

  final requests = <http.Request>[];
  setUp(requests.clear);

  http.Client client() => MockClient((request) async {
    requests.add(request);
    if (jsonDecode(request.body)["stream"] == true) {
      return http.Response(
        'data: {"choices":[{"index":0,"delta":{"content":"a small "}}]}\n\n'
        'data: {"choices":[{"index":0,"delta":{"content":"bird"},"finish_reason":"stop"}]}\n\n'
        "data: [DONE]\n\n",
        200,
        headers: {"content-type": "text/event-stream"},
      );
    }
    return http.Response(
      jsonEncode({
        "choices": [
          {
            "index": 0,
            "message": {"role": "assistant", "content": "bonjour"},
            "finish_reason": "stop",
          },
        ],
      }),
      200,
      headers: {"content-type": "application/json"},
    );
  });

  void checkRequest(String word, {required bool streaming}) {
    final request = requests.single;
    expect(request.method, "POST");
    expect(
      request.url.toString(),
      "https://api.gmi-serving.com/v1/chat/completions",
    );
    expect(request.headers["authorization"], "Bearer test-key");
    final body = jsonDecode(request.body);
    expect(body["model"], _model);
    expect(body["stream"] ?? false, streaming);
    final message = body["messages"].last;
    expect(message["role"], "user");
    final content = message["content"];
    expect(content is List ? content.single["text"] : content, contains(word));
  }

  testWidgets(
    "translation uses the GMI source even when DeepSeek is selected",
    (tester) async {
      settings.aiProvider = "deepseek";
      await settings.saveAiProviderConfig(
        "deepseek",
        "deepseek-flash",
        "other-key",
      );
      await settings.saveAiProviderConfig("gmicloud", _model, "test-key");
      await tester.pumpWidget(const ProviderScope(child: SizedBox()));
      final context = tester.element(find.byType(SizedBox));
      final source = translationSourceById("ai:gmicloud")!;
      final result = await http.runWithClient(
        () => source.translate(
          context,
          text: "hello",
          sourceLanguage: "en",
          targetLanguage: "fr",
        ),
        client,
      );
      expect(result.text, "bonjour");
      checkRequest("hello", streaming: false);
    },
  );

  test(
    "dictionary explanations stream through the selected GMI provider",
    () async {
      settings.aiProvider = "gmicloud";
      settings.aiExplainStructured = false;
      await settings.saveAiProviderConfig("gmicloud", _model, "test-key");
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final model = AIExplanationModel(dao: AiExplanationDao(db));
      addTearDown(model.dispose);
      await http.runWithClient(() => model.getExplanation("sparrow"), client);
      expect(model.explanation, "a small bird");
      checkRequest("sparrow", streaming: true);
    },
  );
}
