import "package:ciyue/services/entry_translation_cache.dart";
import "package:ciyue/services/translation_sources.dart";
import "package:material_ui/material_ui.dart";

/// Translate [texts] one by one through [translate], tolerating individual
/// refusals while bounding the total failure window to [deadline]. Once the
/// window expires, remaining positions are padded with empty strings so
/// translations already collected still reach __ciyueApplyTranslations. If
/// every snippet fails, throw so the caller shows a failure. [shouldCancel] is
/// checked before each request so dismissal stops further native bindings.
Future<List<String>> translateEntrySnippets(
  List<String> texts,
  String target, {
  String source = "auto",
  Future<String> Function(String, String)? translate,
  DateTime Function()? now,
  bool Function()? shouldCancel,
  Duration deadline = const Duration(seconds: 60),
}) async {
  final run =
      translate ??
      (String text, String to) =>
          entryTranslations.translate(text, to, source: source);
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

/// Translates [texts] with the entry translation source selected by the user:
/// - on-device Bergamot: single batch call
/// - on-device companion app: cached per-snippet calls with deadline-bounded
///   fault tolerance
/// - any configured online/AI source: per-snippet [TranslationSource.translate]
///   with the same deadline-bounded fault tolerance
/// Shared by the entry translation UIs so source dispatch lives in one place.
Future<List<String>> translateEntryWithSource(
  BuildContext context,
  List<String> texts,
  String source,
  String target, {
  bool Function()? shouldCancel,
}) {
  final id = entryTranslationSource.value;
  final selected = translationSourceById(id);
  if (selected == null || selected.isOnDevice) {
    return offlineTranslationBackend.value == companionAppSource.id
        ? translateEntrySnippets(
            texts,
            target,
            source: source,
            shouldCancel: shouldCancel,
          )
        : offlineSource.batch(texts, source, target);
  }
  return translateEntrySnippets(
    texts,
    target,
    translate: (text, target) async => (await selected.translate(
      context,
      text: text,
      sourceLanguage: source,
      targetLanguage: target,
    )).text,
    shouldCancel: shouldCancel,
  );
}
