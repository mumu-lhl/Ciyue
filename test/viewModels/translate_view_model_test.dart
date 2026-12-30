import "dart:async";

import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/models/translation_result.dart";
import "package:ciyue/models/language.dart";
import "package:ciyue/repositories/settings.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:ciyue/viewModels/translate_view_model.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
    await settings.reloadFromPrefs();
    await settings.setTranslationProvider("google");
    settings.enableTranslationHistory = false;
  });

  tearDown(() => AiTranslateViewModel.debugTranslateOverride = null);

  Future<BuildContext> pumpContext(WidgetTester tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (builderContext) {
            context = builderContext;
            return const SizedBox();
          },
        ),
      ),
    );
    return context;
  }

  testWidgets("setInputText replaces the input and clears stale results", (
    tester,
  ) async {
    AiTranslateViewModel.debugTranslateOverride = ({
      required sourceId,
      required text,
      required sourceLanguage,
      required targetLanguage,
    }) async => TranslationResult(text: "translated:$text");

    final viewModel = AiTranslateViewModel();
    addTearDown(viewModel.dispose);
    final context = await pumpContext(tester);

    viewModel.setInputText("first");
    await viewModel.translateText(context);
    expect(viewModel.hasTranslated, isTrue);
    expect(viewModel.results, isNotEmpty);
    expect(viewModel.results.first.result?.text, "translated:first");

    viewModel.setInputText("second");
    expect(viewModel.inputController.text, "second");
    expect(viewModel.inputController.selection.baseOffset, "second".length);
    expect(viewModel.hasTranslated, isFalse);
    expect(viewModel.results, isEmpty);
  });

  testWidgets("setInputText clears results even when the text is unchanged", (
    tester,
  ) async {
    AiTranslateViewModel.debugTranslateOverride = ({
      required sourceId,
      required text,
      required sourceLanguage,
      required targetLanguage,
    }) async => TranslationResult(text: "translated:$text");

    final viewModel = AiTranslateViewModel();
    addTearDown(viewModel.dispose);
    final context = await pumpContext(tester);

    viewModel.setInputText("first");
    await viewModel.translateText(context);
    expect(viewModel.hasTranslated, isTrue);

    // Manual edits do not clear results; importing the edited text must.
    viewModel.inputController.text = "edited";
    expect(viewModel.hasTranslated, isTrue);
    viewModel.setInputText("edited");

    expect(viewModel.inputController.text, "edited");
    expect(viewModel.hasTranslated, isFalse);
    expect(viewModel.results, isEmpty);
  });

  testWidgets("a superseded run cannot update the detected language", (
    tester,
  ) async {
    final completer = Completer<TranslationResult>();
    AiTranslateViewModel.debugTranslateOverride = ({
      required sourceId,
      required text,
      required sourceLanguage,
      required targetLanguage,
    }) => completer.future;

    final viewModel = AiTranslateViewModel();
    addTearDown(viewModel.dispose);
    final context = await pumpContext(tester);

    viewModel.setTargetLanguage("zh");
    viewModel.setInputText("first");
    final run = viewModel.translateText(context);
    await tester.pump();

    viewModel.setInputText("second");
    completer.complete(
      const TranslationResult(text: "translated", detectedLanguage: "ja"),
    );
    await run;

    final fallback = resolveTranslateTargetDefault();
    viewModel.swapLanguages();
    expect(viewModel.sourceLanguage, "zh");
    expect(viewModel.targetLanguage, fallback == "zh" ? "en" : fallback);
  });

  test(
    "configured pt_BR resolves to a picker-supported provider code",
    () async {
      final previous = settings.language;
      addTearDown(() => settings.language = previous);
      settings.language = "pt_BR";

      final target = resolveTranslateTargetDefault();
      expect(target, "pt");
      expect(languageMap.containsKey(target), isTrue);
      expect(deeplTargetLang(target), "PT-BR");
    },
  );
}
