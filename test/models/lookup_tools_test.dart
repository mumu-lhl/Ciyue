import "package:ciyue/models/lookup_tools.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("online lookup keeps the entire term in one HTTPS path segment", () {
    const word = "می‌رَوَم / a?#b";
    final sites = onlineDictionaries(word);
    expect(sites, hasLength(12));
    for (final uri in sites.values) {
      expect(uri.scheme, "https");
      expect(uri.hasFragment, isFalse);
      if (uri.hasQuery) {
        expect(uri.queryParameters.values.single, word);
      } else {
        expect(uri.pathSegments.last, anyOf(word, word.replaceAll(" ", "-")));
      }
    }
  });
}
