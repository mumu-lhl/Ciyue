import "package:ciyue/services/ai.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("resolveProviderApiKey", () {
    test("fills in a placeholder for keyless providers without a key", () {
      // The Genkit OpenAI plugin returns an empty stream (no chunks, no
      // error) for a blank key, so local endpoints must never be sent one.
      for (final provider in keylessAiProviders) {
        expect(
          resolveProviderApiKey(provider, ""),
          keylessPlaceholderApiKey,
          reason: "$provider must not send a blank key",
        );
        expect(
          resolveProviderApiKey(provider, "  \n"),
          keylessPlaceholderApiKey,
          reason: "$provider must not send a whitespace-only key",
        );
      }
    });

    test("keeps a key the user supplied", () {
      expect(resolveProviderApiKey("openai_compatible", "none"), "none");
      expect(
        resolveProviderApiKey("openai_compatible", "sk-local"),
        "sk-local",
      );
      expect(resolveProviderApiKey("ollama", "secret"), "secret");
    });

    test(
      "leaves hosted providers untouched so their missing-key error stays",
      () {
        // These report AiNotConfiguredException before any request, which is a
        // clearer failure than silently substituting a placeholder.
        expect(resolveProviderApiKey("openai", ""), "");
        expect(resolveProviderApiKey("deepseek", ""), "");
        expect(resolveProviderApiKey("openrouter", ""), "");
      },
    );
  });
}
