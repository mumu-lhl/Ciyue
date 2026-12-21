import "dart:convert";
import "dart:io";

import "package:path/path.dart" as p;

const int _maxFilenameBytes = 255;

/// Returns an unused path in [directory] for staging [filename].
///
/// Collisions get a numeric prefix, and the base name is shortened so the
/// result stays within the common 255-byte filename limit while preserving the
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
String stagedFilename(String filename, int suffix) {
  final prefix = suffix == 0 ? "" : "${suffix}_";
  final dot = filename.lastIndexOf(".");
  final hasExtension = dot > 0 && dot < filename.length - 1;
  final base = hasExtension ? filename.substring(0, dot) : filename;
  final extension = hasExtension ? filename.substring(dot) : "";
  final available =
      _maxFilenameBytes -
      utf8.encode(prefix).length -
      utf8.encode(extension).length;
  if (available <= 0) return "$prefix$extension";
  return "$prefix${_truncateUtf8(base, available)}$extension";
}

String _truncateUtf8(String value, int maxBytes) {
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
