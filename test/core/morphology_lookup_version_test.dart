import "package:ciyue/core/app_initialization.dart";
import "package:ciyue/core/providers.dart";
import "package:ciyue/models/hunspell.dart";
import "package:ciyue/repositories/settings.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await initPrefs();
  });

  test("changing the morphology mode re-reads cached entries", () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final original = settings.hunspellLookupMode;
    addTearDown(() => settings.setHunspellLookupMode(original));

    final before = container.read(morphologyLookupVersionProvider);

    await settings.setHunspellLookupMode(
      original == HunspellLookupMode.supplement
          ? HunspellLookupMode.fallback
          : HunspellLookupMode.supplement,
    );

    expect(container.read(morphologyLookupVersionProvider), isNot(before));
  });

  test("switching morphology off re-reads cached entries", () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final original = settings.enableHunspellMorphology;
    addTearDown(() => settings.setEnableHunspellMorphology(original));

    final before = container.read(morphologyLookupVersionProvider);

    await settings.setEnableHunspellMorphology(!original);

    expect(container.read(morphologyLookupVersionProvider), isNot(before));
  });
}
