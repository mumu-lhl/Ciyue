import "dart:convert";
import "dart:typed_data";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/http_client.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/ai/ai.dart";
import "package:ciyue/repositories/ai_prompts.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/ai.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";
import "package:ciyue/ui/pages/settings/ai_settings/model_setting.dart";
import "package:ciyue/ui/pages/settings/ai_settings/provider_setting.dart";
import "package:ciyue/ui/pages/settings/ai_settings/selection_modal.dart";
import "package:ciyue/viewModels/ai_settings_view_model.dart";
import "package:ciyue/viewModels/home.dart";
import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

class _CatalogAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({
        "data": [
          {"id": "x-ai/grok-4-7", "type": "openai/chat-completions"},
          {"id": "openai/gpt-6-luna", "type": "openai/chat-completions"},
        ],
      }),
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
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
  });

  testWidgets(
    "ModelSetting renders text field and sync button for custom model provider",
    (tester) async {
      settings.aiProvider = "openai";
      final homeModel = HomeModel();
      final prompts = AIPrompts();
      final viewModel = AISettingsViewModel(prompts, homeModel);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiSettingsViewModelProvider.overrideWith((ref) => viewModel),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ModelSetting()),
          ),
        ),
      );

      await tester.pump();

      expect(find.byType(TextFormField), findsOneWidget);

      expect(find.byIcon(Icons.sync), findsOneWidget);

      expect(find.byIcon(Icons.arrow_drop_down), findsOneWidget);
    },
  );

  testWidgets(
    "ModelSetting fetches the public AI/ML API catalog without an API key",
    (tester) async {
      settings.aiProvider = "aimlapi";
      final originalAdapter = AppHttp.dio.httpClientAdapter;
      final adapter = _CatalogAdapter();
      AppHttp.dio.httpClientAdapter = adapter;
      addTearDown(() => AppHttp.dio.httpClientAdapter = originalAdapter);

      final viewModel = AISettingsViewModel(AIPrompts(), HomeModel());
      expect(viewModel.provider, "aimlapi");
      expect(viewModel.apiKey, isEmpty);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiSettingsViewModelProvider.overrideWith((ref) => viewModel),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ModelSetting()),
          ),
        ),
      );
      final context = tester.element(find.byType(ModelSetting));
      final locale = AppLocalizations.of(context)!;

      await tester.runAsync(() async {
        await tester.tap(find.byIcon(Icons.sync));
        for (var i = 0; i < 50 && adapter.requests.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      expect(find.text(locale.apiKeyRequired), findsNothing);
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.uri.host, "api.aimlapi.com");
      expect(
        adapter.requests.single.headers.containsKey("Authorization"),
        isFalse,
      );
      expect(find.text("${locale.fetchModelsSuccess} (2)"), findsOneWidget);
    },
  );

  testWidgets("GMI Cloud prefills DeepSeek and keeps a custom model", (
    tester,
  ) async {
    settings.aiProvider = "deepseek";
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(children: [ProviderSetting(), ModelSetting()]),
          ),
        ),
      ),
    );
    await tester.tap(find.text("DeepSeek"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, "GMI");
    await tester.pump();
    await tester.tap(find.text("GMI Cloud"));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(ModelSetting));
    final viewModel = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(aiSettingsViewModelProvider);
    expect(viewModel.provider, "gmicloud");
    expect(viewModel.model, "deepseek-ai/DeepSeek-V4.1-Flash");
    expect(viewModel.currentModels.single.originName, viewModel.model);
    expect(find.byIcon(Icons.sync), findsNothing);
    expect(isAiProviderConfigured("gmicloud"), isFalse);

    viewModel.setApiKey("test-key");
    expect(isAiProviderConfigured("gmicloud"), isTrue);
    await tester.enterText(find.byType(TextFormField), "my-deepseek-override");
    viewModel.setProvider("deepseek");
    await tester.pump();
    expect(viewModel.model, isEmpty);
    expect(viewModel.apiKey, isEmpty);
    expect(find.byIcon(Icons.sync), findsOneWidget);
    viewModel.setProvider("gmicloud");
    expect(viewModel.model, "my-deepseek-override");
    viewModel.setModel("");
    viewModel.setProvider("deepseek");
    viewModel.setProvider("gmicloud");
    expect(viewModel.model, isEmpty);
    expect(isAiProviderConfigured("gmicloud"), isFalse);
  });

  testWidgets("showSelectionModal filters models with search bar", (
    tester,
  ) async {
    const models = [
      ModelInfo("gpt-4o", "GPT-4o"),
      ModelInfo("gpt-4o-mini", "GPT-4o mini"),
      ModelInfo("o1", "o1"),
      ModelInfo("o3-mini", "o3-mini"),
      ModelInfo("claude-3-7-sonnet", "Claude 3.7 Sonnet"),
      ModelInfo("deepseek-chat", "DeepSeek Chat"),
    ];

    String? selectedModel;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () {
                  showSelectionModal<ModelInfo>(
                    context: context,
                    title: "Select Model",
                    items: models,
                    currentItem: models.first,
                    itemText: (m) => m.shownName,
                    onItemSelected: (m) => selectedModel = m.originName,
                  );
                },
                child: const Text("Open Modal"),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text("Open Modal"));
    await tester.pumpAndSettle();

    expect(find.text("Select Model"), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), "claude");
    await tester.pump();

    expect(find.text("Claude 3.7 Sonnet"), findsOneWidget);
    expect(find.text("GPT-4o"), findsNothing);

    await tester.tap(find.text("Claude 3.7 Sonnet"));
    await tester.pumpAndSettle();

    expect(selectedModel, equals("claude-3-7-sonnet"));
  });
}
