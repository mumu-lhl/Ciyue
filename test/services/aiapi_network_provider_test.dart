import "dart:convert";
import "dart:typed_data";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/http_client.dart";
import "package:ciyue/services/ai.dart";
import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.body);

  final Object body;
  final requests = <({Uri uri, Map<String, dynamic> headers})>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add((uri: options.uri, headers: Map.of(options.headers)));
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
    originalAdapter = AppHttp.dio.httpClientAdapter;
  });

  tearDown(() => AppHttp.dio.httpClientAdapter = originalAdapter);

  test("AI API is registered as an OpenAI-compatible gateway", () {
    final provider = ModelProviderManager.modelProviders["aiapi-network"];
    expect(provider, isNotNull);
    expect(provider!.displayedName, "AI API (aiapi.network)");
    expect(provider.apiUrl, "https://api.aiapi.network/v1/chat/completions");
    expect(provider.allowCustomModel, isTrue);
    expect(provider.allowCustomAPIUrl, isFalse);
  });

  test("the model list needs a key and sends nothing without one", () async {
    final adapter = _RecordingAdapter({"data": []});
    AppHttp.dio.httpClientAdapter = adapter;

    expect(fetchModelsRequiresApiKey("aiapi-network"), isTrue);
    await expectLater(
      ModelProviderManager.fetchModels(provider: "aiapi-network", apiKey: " "),
      throwsException,
    );
    expect(adapter.requests, isEmpty);
  });

  test("fetchModels lists only the text models of the key", () async {
    final adapter = _RecordingAdapter({
      "object": "list",
      "data": [
        {"id": "glm-5.3-flash", "name": "GLM 5.3 Flash", "type": "text"},
        {
          "id": "text-embedding-3-small",
          "name": "Text Embedding 3 Small",
          "type": "embeddings",
        },
      ],
    });
    AppHttp.dio.httpClientAdapter = adapter;

    final models = await ModelProviderManager.fetchModels(
      provider: "aiapi-network",
      apiKey: " test-key ",
    );

    expect(models.map((m) => (m.originName, m.shownName)), [
      ("glm-5.3-flash", "GLM 5.3 Flash"),
    ]);
    final request = adapter.requests.single;
    expect(request.uri.toString(), "https://api.aiapi.network/v1/models");
    expect(request.headers["Authorization"], "Bearer test-key");
  });

  test("image generation stays unsupported", () {
    expect(
      ModelProviderManager.supportsImageGeneration("aiapi-network"),
      isFalse,
    );
  });
}
