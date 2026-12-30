import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:integration_test/integration_test.dart";

// On a fresh offline Android device select Givia Q5_K_M, then Shenava's
// test_wavs/1.wav twice (invalid model replacement, then audio input).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    "Givia preserves the model on bad import and recovers after stop",
    (tester) async {
      const c = MethodChannel("ciyue/conversation");
      expect(await c.invokeMethod("giviaState"), "missing");
      Future<void> pick(bool model) async {
        expect(await c.invokeMethod("pickImport", {"model": model}), true);
      }

      await pick(true);
      expect(await c.invokeMethod("giviaImport"), "installed");
      await pick(true);
      await expectLater(
        c.invokeMethod("giviaImport"),
        throwsA(isA<PlatformException>()),
      );
      expect(await c.invokeMethod("giviaState"), "installed");
      await pick(false);
      final data = (await c.invokeMethod<Uint8List>("mediaPcm"))!;
      final cancelled = expectLater(
        c.invokeMethod<String>("giviaDecode", data),
        throwsA(isA<PlatformException>()),
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      await c.invokeMethod("stop");
      await cancelled;
      for (var i = 0; i < 2; i++) {
        final value = await c.invokeMethod<String>("giviaDecode", data);
        expect(value, contains("اعتماد"));
      }
      await c.invokeMethod("giviaClose");
      expect(await c.invokeMethod("giviaDelete"), "missing");
    },
    skip: !const bool.fromEnvironment("GIVIA_DEVICE_TEST"),
    timeout: const Timeout(Duration(minutes: 30)),
  );
}
