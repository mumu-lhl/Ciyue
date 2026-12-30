import "dart:typed_data";

enum SpeechProfile { manual, automatic, fast, balanced, accurate }

class SpeechBudget {
  final int cores, freeMiB;
  const SpeechBudget(this.cores, this.freeMiB);

  bool get roomy => cores >= 6 && freeMiB >= 3000;
  bool get constrained => cores < 4 || freeMiB < 1500;

  SpeechProfile resolve(SpeechProfile profile) {
    if (profile != SpeechProfile.automatic) return profile;
    if (constrained) return SpeechProfile.fast;
    return roomy ? SpeechProfile.accurate : SpeechProfile.balanced;
  }

  bool parallel(SpeechProfile profile, {required bool large}) =>
      profile != SpeechProfile.manual && roomy && (!large || freeMiB >= 5000);
}

// Suppress digital silence and single-sample glitches without normalizing
// soft voices. Native speech detection still handles background noise.
bool hasSpeechSignal(Uint8List pcm) {
  final data = ByteData.sublistView(pcm);
  var count = 0;
  for (var i = 0; i + 1 < pcm.length; i += 2) {
    if (data.getInt16(i, Endian.little).abs() >= 16 && ++count >= 80) {
      return true;
    }
  }
  return false;
}

// Each lane owns its own recognizer and accepts one request at a time.
// Complete the pair before submitting another so cancellation bounds memory.
Future<void> decodeInOrder<T>(
  Iterable<T> items,
  Future<String> Function(T) first,
  Future<String> Function(T)? second,
  bool Function() active,
  Future<void> Function(T, String) accept,
) async {
  final it = items.iterator;
  while (active() && it.moveNext()) {
    final a = it.current;
    if (second == null || !it.moveNext()) {
      final text = await first(a);
      if (active()) await accept(a, text);
      continue;
    }
    final b = it.current;
    final results = await Future.wait<String?>([
      first(a),
      (() async {
        try {
          return await second!(b);
        } catch (_) {
          return null;
        }
      })(),
    ]);
    if (!active()) return;
    await accept(a, results.first!);
    if (!active()) return;
    if (results.last == null) second = null;
    final text = results.last ?? await first(b);
    if (active()) await accept(b, text);
  }
}
