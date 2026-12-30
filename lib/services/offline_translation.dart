import "package:ciyue/services/entry_translation_cache.dart";
import "package:ciyue/services/translation_sources.dart";

/// Translate [texts] one by one through [translate], tolerating individual
/// refusals while bounding the total failure window to [deadline]. Once the
/// window expires, remaining positions are padded with empty strings so
/// translations already collected still reach __ciyueApplyTranslations. If
/// every snippet fails, throw so the caller shows a failure. [shouldCancel] is
/// checked before each request so dismissal stops further native bindings.
Future<List<String>> translateEntrySnippets(
  List<String> texts,
  String target, {
  Future<String> Function(String, String)? translate,
  DateTime Function()? now,
  bool Function()? shouldCancel,
  Duration deadline = const Duration(seconds: 60),
}) async {
  final run = translate ?? entryTranslations.translate;
  final clock = now ?? DateTime.now;
  final values = <String>[];
  // Native companion calls each have a 60s timeout and report every failure as
  // "unavailable", so a hung companion would otherwise start a fresh 60s
  // request for every remaining snippet. Bound the total failure window so
  // refusal recovery stays, but an unresponsive companion fails fast.
  final failureDeadline = clock().add(deadline);
  var stopped = false;
  for (final text in texts) {
    if (shouldCancel?.call() ?? false) return values;
    if (stopped) {
      values.add("");
      continue;
    }
    try {
      values.add(await run(text, target));
    } catch (_) {
      // Empty value means "no translation" to __ciyueApplyTranslations:
      // one refused snippet must not discard the whole entry. Once the failure
      // window expires, pad remaining positions with empty values so
      // already-collected translations still get applied.
      if (clock().isAfter(failureDeadline)) stopped = true;
      values.add("");
    }
  }
  if (values.every((value) => value.isEmpty)) {
    throw StateError("Entry translation failed");
  }
  return values;
}

/// Translates [texts] with the currently selected on-device backend:
/// Bergamot batch, or the companion app with per-snippet caching and
/// deadline-bounded fault tolerance. Shared by the entry translation UIs so
/// backend dispatch lives in one place.
Future<List<String>> translateOnDeviceBatch(
  List<String> texts,
  String source,
  String target, {
  bool Function()? shouldCancel,
}) => offlineTranslationBackend.value == companionAppSource.id
    ? translateEntrySnippets(texts, target, shouldCancel: shouldCancel)
    : offlineSource.batch(texts, source, target);
