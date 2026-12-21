import "dart:convert";
import "dart:io";

import "package:path/path.dart" as p;

const int _maxFilenameBytes = 255;

/// Returns an unused path in [directory] for staging [filename].
///
/// Collisions get a numeric prefix, and the name is shortened so the result
/// stays within the common 255-byte filename limit while preserving the
/// extension. Each candidate is checked against the filesystem, which also
/// handles case-insensitive volumes.
Future<File> uniqueStagingFile(Directory directory, String filename) async {
  var suffix = 0;
  while (true) {
    final candidate = File(
      p.join(directory.path, stagedFilename(filename, suffix)),
    );
    if (!await candidate.exists()) return candidate;
    suffix++;
  }
}

/// Builds the [suffix]-th candidate name for [filename].
///
/// The result is never longer than 255 UTF-8 bytes. Base names that carry a
/// `det` or `rec` role hint keep that hint when truncated, because the import
/// pipeline uses the staged basename to pick the detector and recognizer.
String stagedFilename(String filename, int suffix) {
  final prefix = suffix == 0 ? "" : "${suffix}_";
  final prefixBytes = utf8.encode(prefix).length;
  if (prefixBytes >= _maxFilenameBytes) {
    return _truncateUtf8(prefix, _maxFilenameBytes);
  }

  final dot = filename.lastIndexOf(".");
  final hasExtension = dot > 0 && dot < filename.length - 1;
  final base = hasExtension ? filename.substring(0, dot) : filename;
  var extension = hasExtension ? filename.substring(dot) : "";

  final extensionBudget = _maxFilenameBytes - prefixBytes;
  if (utf8.encode(extension).length > extensionBudget) {
    extension = _truncateUtf8(extension, extensionBudget);
  }
  final available =
      _maxFilenameBytes - prefixBytes - utf8.encode(extension).length;
  return "$prefix${_shortenBase(base, available)}$extension";
}

String _shortenBase(String base, int maxBytes) {
  if (maxBytes <= 0) return "";
  if (utf8.encode(base).length <= maxBytes) return base;

  final hints = _roleHints(base);
  if (hints.isEmpty) return _truncateUtf8(base, maxBytes);

  final prefix = _truncateUtf8(base, maxBytes);
  if (_containsAllHints(prefix, hints)) return prefix;

  final tail = _suffixUtf8(base, maxBytes);
  if (_containsAllHints(tail, hints)) return tail;

  final marker = hints.join("_");
  final markerBytes = utf8.encode(marker).length;
  final restBudget = maxBytes - markerBytes - 1;
  if (restBudget <= 0) return _truncateUtf8(marker, maxBytes);
  return "${marker}_${_truncateUtf8(base, restBudget)}";
}

List<String> _roleHints(String value) {
  final lower = value.toLowerCase();
  return [
    if (lower.contains("det")) "det",
    if (lower.contains("rec")) "rec",
  ];
}

bool _containsAllHints(String value, List<String> hints) {
  final lower = value.toLowerCase();
  return hints.every(lower.contains);
}

String _truncateUtf8(String value, int maxBytes) {
  if (maxBytes <= 0) return "";
  if (utf8.encode(value).length <= maxBytes) return value;
  var used = 0;
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final character = String.fromCharCode(rune);
    final length = utf8.encode(character).length;
    if (used + length > maxBytes) break;
    buffer.write(character);
    used += length;
  }
  return buffer.toString();
}

String _suffixUtf8(String value, int maxBytes) {
  if (maxBytes <= 0) return "";
  final runes = value.runes.toList(growable: false);
  var used = 0;
  final selected = <int>[];
  for (var i = runes.length - 1; i >= 0; i--) {
    final character = String.fromCharCode(runes[i]);
    final length = utf8.encode(character).length;
    if (used + length > maxBytes) break;
    selected.add(runes[i]);
    used += length;
  }
  return String.fromCharCodes(selected.reversed);
}
