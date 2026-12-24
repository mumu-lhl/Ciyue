import "dart:typed_data";

// StarDict compares UTF-8 bytes with ASCII-only folding, then raw bytes.
int compareStarDictKeys(Uint8List a, Uint8List b) {
  final order = _compareKeys(a, b, true);
  return order == 0 ? _compareKeys(a, b, false) : order;
}

int _compareKeys(Uint8List a, Uint8List b, bool fold) {
  int value(int c) => fold && c >= 65 && c <= 90 ? c + 32 : c;
  for (var i = 0; i < a.length && i < b.length; i++) {
    final delta = value(a[i]) - value(b[i]);
    if (delta != 0) return delta;
  }
  return a.length - b.length;
}
