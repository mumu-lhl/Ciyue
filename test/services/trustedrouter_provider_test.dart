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

  test("TrustedRouter is registered as an OpenAI-compatible gateway", () {
    final provider = ModelProviderManager.modelProviders["trustedrouter"];
    expect(provider, isNotNull);
    expect(provider!.displayedName, "TrustedRouter");
    expect(
      provider.apiUrl,
      "https://api.trustedrouter.com/v1/chat/completions",
    );
    expect(provider.allowCustomModel, isTrue);
    expect(provider.allowCustomAPIUrl, isFalse);
  });

  test("default models match IDs checked against the live catalog", () {
    expect(
      ModelProviderManager.getModels("trustedrouter").map((m) => m.originName),
      [
        "deepseek/deepseek-v4-flash",
        "deepseek/deepseek-v4-pro",
        "anthropic/claude-sonnet-5.6",
        "anthropic/claude-haiku-5.5",
        "openai/gpt-6.2-sol",
        "google/gemini-3.8-flash",
        "x-ai/grok-4.7",
        "qwen/qwen3.8-flash",
        "moonshotai/kimi-k3",
        "z-ai/glm-5.3-flash",
        "mistralai/mistral-large-4",
        "minimax/minimax-m4",
      ],
    );
  });

  test("the public catalog can be browsed without an API key", () {
    expect(fetchModelsRequiresApiKey("trustedrouter"), isFalse);
  });

  test("fetchModels keeps chat models once each, sorted, and does not "
      "send the key to the public catalog", () async {
    // Entries trimmed from GET https://api.trustedrouter.com/v1/models.
    final adapter = _RecordingAdapter(
      (_) => _json({
        "data": [
          {
            "id": "z-ai/glm-5.3-flash",
            "name": "Z.ai: GLM 5.3 Flash",
            "context_length": 1048576,
            "architecture": {
              "output_modalities": ["text"],
            },
            "trustedrouter": {"supports_chat": true},
          },
          {
            "id": "anthropic/claude-sonnet-5.6",
            "name": "Anthropic: Claude Sonnet 5.6",
            "context_length": 1000000,
            "architecture": {
              "output_modalities": ["text"],
            },
            "trustedrouter": {"supports_chat": true},
          },
          {
            "id": "openai/gpt-image-2.6-flare",
            "name": "GPT Image 2.6 Flare",
            "context_length": null,
            "architecture": {
              "output_modalities": ["image"],
            },
            "trustedrouter": {"supports_chat": false},
          },
          // Malformed or duplicate entries.
          {"id": "anthropic/claude-sonnet-5.6"},
          {"id": "qwen/qwen3.8-flash", "name": 7},
          "not-an-object",
          {"id": 42},
        ],
      }),
    );
    AppHttp.dio.httpClientAdapter = adapter;

    final models = await ModelProviderManager.fetchModels(
      provider: "trustedrouter",
      apiKey: " test-key ",
    );

    expect(models.map((m) => m.originName), [
      "anthropic/claude-sonnet-5.6",
      "qwen/qwen3.8-flash",
      "z-ai/glm-5.3-flash",
    ]);
    expect(models.map((m) => m.shownName), [
      "Anthropic: Claude Sonnet 5.6",
      "qwen/qwen3.8-flash",
      "Z.ai: GLM 5.3 Flash",
    ]);
    final request = adapter.requests.single;
    expect(request.uri.toString(), "https://api.trustedrouter.com/v1/models");
    expect(request.headers.containsKey("Authorization"), isFalse);
    expect(request.headers["X-Title"], "Ciyue");
  });

  test("fetchModels does not follow a redirect off "
      "api.trustedrouter.com", () async {
    final adapter = _RecordingAdapter((uri) {
      if (uri.host == "api.trustedrouter.com") {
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
      ModelProviderManager.fetchModels(
        provider: "trustedrouter",
        apiKey: "test-key",
      ),
      throwsA(isA<DioException>()),
    );
    expect(adapter.requests.map((r) => r.uri.host), ["api.trustedrouter.com"]);
  });
}
