import "dart:convert";
import "dart:typed_data";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/http_client.dart";
import "package:ciyue/services/ai.dart";
import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

/// Records every request and answers like a real client would,
/// including following a redirect with the original headers (what
/// dart:io does) whenever the request allows redirects.
class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.respond);

  final ResponseBody Function(Uri uri) respond;
  final requests = <({Uri uri, Map<String, dynamic> headers, Object? data})>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    var uri = options.uri;
    for (var hop = 0; hop <= options.maxRedirects; hop++) {
      requests.add((
        uri: uri,
        headers: Map.of(options.headers),
        data: options.data,
      ));
      final response = respond(uri);
      final location = response.headers["location"]?.first;
      if (!options.followRedirects ||
          location == null ||
          response.statusCode < 300 ||
          response.statusCode >= 400) {
        return response;
      }
      uri = uri.resolve(location);
    }
    throw StateError("too many redirects");
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

void main() {
  late HttpClientAdapter originalAdapter;

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
    originalAdapter = AppHttp.dio.httpClientAdapter;
  });

  tearDown(() => AppHttp.dio.httpClientAdapter = originalAdapter);

  test("MartLLM is registered as an OpenAI-compatible gateway", () {
    final provider = ModelProviderManager.modelProviders["martllm"];
    expect(provider, isNotNull);
    expect(provider!.displayedName, "MartLLM");
    expect(provider.apiUrl, "https://api.martllm.com/v1/chat/completions");
    expect(provider.allowCustomModel, isTrue);
    expect(provider.allowCustomAPIUrl, isFalse);
  });

  test("default models match IDs checked against the live catalog", () {
    expect(ModelProviderManager.getModels("martllm").map((m) => m.originName), [
      "deepseek/deepseek-v4-flash",
      "deepseek/deepseek-v4-pro",
      "anthropic/claude-sonnet-5.5",
      "anthropic/claude-haiku-4.5",
      "google/gemini-3.5-flash",
      "qwen/qwen3.7-plus",
      "moonshotai/kimi-k2.6",
      "x-ai/grok-4.20",
    ]);
  });

  test("the public catalog can be browsed without an API key", () {
    expect(fetchModelsRequiresApiKey("martllm"), isFalse);
  });

  test("fetchModels keeps chat models once each, sorted, and does not "
      "send the key to the public catalog", () async {
    final adapter = _RecordingAdapter(
      (_) => _json({
        "data": [
          {
            "id": "x-ai/grok-4.20",
            "type": "chat",
            "display_name": "",
            "name": "Grok 4.20",
          },
          {
            "id": "deepseek/deepseek-v4-flash",
            "type": "chat",
            "display_name": "DeepSeek V4 Flash",
          },
          {"id": "deepseek/deepseek-v4-flash", "type": "chat"},
          {"id": "google/nano-banana-2-1", "type": "image"},
          {"id": "qwen/qwen3.7-plus", "name": 7},
          "not-an-object",
          {"id": 42, "type": "chat"},
          {
            "id": "moonshotai/kimi-k2.6",
            "type": "chat",
            "display_name": 7,
            "name": "Kimi K2.6",
          },
          {
            "id": "anthropic/claude-haiku-5.5",
            "type": "chat",
            "display_name": "Claude Haiku 5.5",
            "available": false,
          },
        ],
      }),
    );
    AppHttp.dio.httpClientAdapter = adapter;

    final models = await ModelProviderManager.fetchModels(
      provider: "martllm",
      apiKey: " test-key ",
    );

    expect(models.map((m) => m.originName), [
      "deepseek/deepseek-v4-flash",
      "moonshotai/kimi-k2.6",
      "qwen/qwen3.7-plus",
      "x-ai/grok-4.20",
    ]);
    expect(models.map((m) => m.shownName), [
      "DeepSeek V4 Flash",
      "Kimi K2.6",
      "qwen/qwen3.7-plus",
      "Grok 4.20",
    ]);
    final request = adapter.requests.single;
    expect(request.uri.toString(), "https://api.martllm.com/v1/models");
    expect(request.headers.containsKey("Authorization"), isFalse);
    expect(request.headers["X-Title"], "Ciyue");
  });

  test("fetchModels does not follow a redirect off api.martllm.com", () async {
    final adapter = _RecordingAdapter((uri) {
      if (uri.host == "api.martllm.com") {
        return ResponseBody.fromString(
          "",
          302,
          headers: {
            "location": ["https://evil.example.com/v1/models"],
          },
        );
      }
      return _json({"data": []});
    });
    AppHttp.dio.httpClientAdapter = adapter;

    await expectLater(
      ModelProviderManager.fetchModels(provider: "martllm", apiKey: "test-key"),
      throwsA(isA<DioException>()),
    );
    expect(adapter.requests.map((r) => r.uri.host), ["api.martllm.com"]);
  });

  test("image generation asks for the picture inside the answer", () async {
    expect(ModelProviderManager.supportsImageGeneration("martllm"), isTrue);
    expect(
      ModelProviderManager.imageGenerationsUrl("martllm"),
      "https://api.martllm.com/v1/images/generations",
    );
    expect(
      ModelProviderManager.getImageModels("martllm").first.originName,
      "google/nano-banana-2-1",
    );

    final adapter = _RecordingAdapter(
      (_) => _json({
        "data": [
          {"b64_json": "QUJD"},
        ],
      }),
    );
    AppHttp.dio.httpClientAdapter = adapter;

    final bytes = await AiImageGenerator.generate(
      provider: "martllm",
      model: "google/nano-banana-2-1",
      prompt: "a cat",
      apiKey: " test-key ",
    );

    expect(bytes, utf8.encode("ABC"));
    final request = adapter.requests.single;
    expect(request.uri.path, "/v1/images/generations");
    expect(request.headers["Authorization"], "Bearer test-key");
    expect(
      request.headers["HTTP-Referer"],
      "https://github.com/mumu-lhl/Ciyue",
    );
    expect(request.headers["X-Title"], "Ciyue");
    final body = request.data as Map;
    expect(body["model"], "google/nano-banana-2-1");
    expect(body["response_format"], "b64_json");
  });
}
