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
  final requests = <({Uri uri, Map<String, dynamic> headers})>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    var uri = options.uri;
    for (var hop = 0; hop <= options.maxRedirects; hop++) {
      requests.add((uri: uri, headers: Map.of(options.headers)));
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

  test("AI/ML API is registered as an OpenAI-compatible gateway", () {
    final provider = ModelProviderManager.modelProviders["aimlapi"];
    expect(provider, isNotNull);
    expect(provider!.displayedName, "AI/ML API");
    expect(provider.apiUrl, "https://api.aimlapi.com/v1/chat/completions");
    expect(Uri.parse(provider.apiUrl).host, "api.aimlapi.com");
    expect(provider.allowCustomModel, isTrue);
    expect(provider.allowCustomAPIUrl, isFalse);
    expect(
      ModelProviderManager.getModels("aimlapi").first.originName,
      "openai/gpt-6-luna",
    );
  });

  test("default models match IDs checked against the live catalog", () {
    expect(ModelProviderManager.getModels("aimlapi").map((m) => m.originName), [
      "openai/gpt-6-luna",
      "openai/gpt-6-sol",
      "anthropic/claude-sonnet-5-5",
      "anthropic/claude-haiku-5-5",
      "google/gemini-3.8-flash",
      "x-ai/grok-4-7",
      "deepseek/deepseek-v4.1-flash",
      "alibaba/qwen3.8-flash",
    ]);
  });

  test("the public catalog can be browsed without an API key", () {
    expect(fetchModelsRequiresApiKey("aimlapi"), isFalse);
    expect(fetchModelsRequiresApiKey("openrouter"), isFalse);
    expect(fetchModelsRequiresApiKey("ollama"), isFalse);
    expect(fetchModelsRequiresApiKey("openai"), isTrue);
    expect(fetchModelsRequiresApiKey("deepseek"), isTrue);
  });

  test("fetchModels keeps chat-completions models once each and does not "
      "send the key to the public catalog", () async {
    final adapter = _RecordingAdapter(
      (_) => _json({
        "data": [
          {
            "id": "openai/gpt-6-luna",
            "type": "openai/chat-completions",
            "info": {"name": "GPT-6 Luna"},
          },
          {"id": "openai/gpt-6-luna", "type": "anthropic/messages"},
          {
            "id": "openai/gpt-6-luna",
            "type": "openai/chat-completions",
            "info": {"name": "duplicate"},
          },
          {"id": "flux/schnell", "type": "image"},
          {"id": "openai/text-embedding-3-small", "type": "embedding"},
          {"id": "x-ai/grok-4-7", "type": "openai/chat-completions"},
        ],
      }),
    );
    AppHttp.dio.httpClientAdapter = adapter;

    final models = await ModelProviderManager.fetchModels(
      provider: "aimlapi",
      apiKey: " test-key ",
    );

    expect(models.map((m) => m.originName), [
      "openai/gpt-6-luna",
      "x-ai/grok-4-7",
    ]);
    expect(models.first.shownName, "GPT-6 Luna");
    expect(models.last.shownName, "x-ai/grok-4-7");

    expect(adapter.requests, hasLength(1));
    final request = adapter.requests.single;
    expect(request.uri.scheme, "https");
    expect(request.uri.host, "api.aimlapi.com");
    expect(request.uri.path, "/v1/models");
    expect(request.headers.containsKey("Authorization"), isFalse);
  });

  test("fetchModels sorts the catalog by model ID", () async {
    List<Map<String, Object>> entries(List<String> ids) => [
      for (final id in ids) {"id": id, "type": "openai/chat-completions"},
    ];
    const ids = [
      "x-ai/grok-4-7",
      "alibaba/qwen3.8-flash",
      "openai/gpt-6-sol",
      "anthropic/claude-haiku-5-5",
      "openai/gpt-6-luna",
    ];
    final sorted = [...ids]..sort();

    for (final order in [ids, ids.reversed.toList()]) {
      AppHttp.dio.httpClientAdapter = _RecordingAdapter(
        (_) => _json({"data": entries(order)}),
      );
      final models = await ModelProviderManager.fetchModels(
        provider: "aimlapi",
        apiKey: "",
      );
      expect(models.map((m) => m.originName), sorted);
    }
  });

  test(
    "fetchModels works without a key and then sends no Authorization",
    () async {
      final adapter = _RecordingAdapter((_) => _json({"data": []}));
      AppHttp.dio.httpClientAdapter = adapter;

      await ModelProviderManager.fetchModels(provider: "aimlapi", apiKey: "  ");

      expect(
        adapter.requests.single.headers.containsKey("Authorization"),
        isFalse,
      );
    },
  );

  test("fetchModels does not follow a redirect off api.aimlapi.com", () async {
    final adapter = _RecordingAdapter((uri) {
      if (uri.host == "api.aimlapi.com") {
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
      ModelProviderManager.fetchModels(provider: "aimlapi", apiKey: "test-key"),
      throwsA(isA<DioException>()),
    );

    expect(adapter.requests.map((r) => r.uri.host), ["api.aimlapi.com"]);
    expect(
      adapter.requests.where((r) => r.headers["Authorization"] != null),
      isEmpty,
    );
  });
}
