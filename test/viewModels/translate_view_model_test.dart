import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/models/translation_result.dart";
import "package:ciyue/repositories/settings.dart";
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

    viewModel.setInputText("second");
    expect(viewModel.hasTranslated, isFalse);
  });
}
