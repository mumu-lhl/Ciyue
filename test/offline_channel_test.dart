import "package:ciyue/services/offline_translator.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel("ciyue/offline");
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    "offline translation sends normalized languages and unmodified text",
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return "你好";
      });
      expect(await offlineText(" Hi ", "en", "zh_HK"), "你好");
      expect(calls.single.method, "translate");
      expect(calls.single.arguments, {
        "text": " Hi ",
        "from": "en",
        "to": "zh_hant",
      });
    },
  );

  test("blank or null native translations are rejected", () async {
    for (final value in [null, "", "  \n"]) {
      messenger.setMockMethodCallHandler(channel, (_) async => value);
      await expectLater(offlineText("Hi", "en", "fa"), throwsStateError);
    }
  });

  test("native translation failures retain the platform error code", () async {
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: "unavailable");
    });
    await expectLater(
      offlineText("Hi", "en", "fa"),
      throwsA(
        isA<PlatformException>().having((e) => e.code, "code", "unavailable"),
      ),
    );
  });
}
