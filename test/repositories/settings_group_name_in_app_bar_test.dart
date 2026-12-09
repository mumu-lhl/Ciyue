import "package:ciyue/core/app_globals.dart";
import "package:ciyue/repositories/settings.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart";
import "package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
  });

  setUp(() async {
    await prefs.clear();
  });

  test("group name in the app bar is on by default", () {
    expect(Settings().showGroupNameInAppBar, isTrue);
  });

  test("the switch is written to the preferences and read back", () async {
    final settings = Settings();
    await settings.setShowGroupNameInAppBar(false);

    expect(settings.showGroupNameInAppBar, isFalse);
    expect(prefs.getBool("showGroupNameInAppBar"), isFalse);
    expect(Settings().showGroupNameInAppBar, isFalse);
  });

  test("setting the switch notifies the listeners", () async {
    final settings = Settings();
    var notified = 0;
    settings.addListener(() => notified++);

    await settings.setShowGroupNameInAppBar(false);
    expect(notified, 1);
  });
}
