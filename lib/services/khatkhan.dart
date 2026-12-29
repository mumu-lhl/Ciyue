import "dart:convert";
import "dart:io";
import "dart:isolate";

import "package:archive/archive.dart";
import "package:crypto/crypto.dart";

const _digest =
    "16b9ded6dce81bab1cddeaad3a7e1ef5d237ffbf9c59daf416dd373f049c1a4e";

/// Convert the pinned K8 reader to the same layout as local Paddle imports.
/// The store appends the final space class itself.
Future<void> stageKhatkhan(Directory dir, File? source) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  try {
    Stream<List<int>> stream;
    if (source == null) {
      final request = await client.getUrl(
        Uri.parse(
          "https://github.com/RezaRoustaei/khatkhan/releases/download/v1.0.0/khatkhan-k8.zip",
        ),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 45),
      );
      if (response.statusCode != 200) {
        throw HttpException("HTTP ${response.statusCode}");
      }
      stream = response;
    } else {
      stream = source.openRead();
    }
    final zip = File("${dir.path}/k8.zip");
    var total = 0;
    await stream
        .timeout(const Duration(seconds: 45))
        .map((chunk) {
          total += chunk.length;
          if (total > 32 * 1024 * 1024) {
            throw const FormatException("Oversized K8 archive");
          }
          return chunk;
        })
        .pipe(zip.openWrite());
    await Isolate.run(() => unpackKhatkhan(zip));
  } finally {
    client.close(force: true);
  }
}

void unpackKhatkhan(File zip) {
  final bytes = zip.readAsBytesSync();
  if (sha256.convert(bytes).toString() != _digest) {
    throw const FormatException(
      "Expected the official Khatkhan K8 v1.0.0 archive",
    );
  }
  final archive = ZipDecoder().decodeBytes(bytes);
  final dir = zip.parent.path;
  for (final entry in {
    "det.onnx": "det/inference.onnx",
    "rec.onnx": "rec.onnx",
  }.entries) {
    File("$dir/${entry.key}")
        .writeAsBytesSync(archive.findFile(entry.value)!.content);
  }
  final keys = utf8
      .decode(archive.findFile("rec.dict.txt")!.content)
      .split("\n");
  if (keys.length != 749) throw const FormatException("Unexpected K8 alphabet");
  File("$dir/inference.yml").writeAsStringSync(
    jsonEncode({
      "PostProcess": {"character_dict": keys},
    }),
  );
}
