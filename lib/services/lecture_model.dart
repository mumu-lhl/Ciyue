import "dart:async";
import "dart:io";
import "dart:isolate";

import "package:archive/archive_io.dart";
import "package:crypto/crypto.dart";

enum LectureModel {
  fa(
    "fa-0.42",
    "977cb5faa538f3a835ccfd35f5f6d8284b5c450b89c700b9bd4736b66536ad46",
  ),
  en(
    "en-us-0.15",
    "30f26242c4eb449f948e42cb302dd7a686cb29a3423a8367f99ff41780942498",
  );

  const LectureModel(this.version, this.digest);
  final String version, digest;
  String get folder => "vosk-model-small-$version";
  bool installed(String root) =>
      File("$root/$folder/am/final.mdl").existsSync();

  Future<void> unpack(String path) async {
    final file = File("$path/download");
    if ((await sha256.bind(file.openRead()).first).toString() != digest) {
      throw const FormatException("Invalid speech archive");
    }
    final input = InputFileStream(file.path);
    try {
      final archive = ZipDecoder().decodeStream(input, throwOnError: true);
      for (final entry in archive) {
        final parts = entry.name.split("/");
        if (!entry.isFile ||
            entry.isSymbolicLink ||
            parts.first != folder ||
            parts.length < 3 ||
            !const {"am", "conf", "graph", "ivector"}.contains(parts[1]) ||
            parts.any(
              (part) => part.isEmpty || part == ".." || part.contains("\\"),
            )) {
          continue;
        }
        final target = File("$path/${entry.name}");
        await target.parent.create(recursive: true);
        final out = OutputFileStream(target.path);
        try {
          entry.writeContent(out);
        } finally {
          out.closeSync();
        }
      }
    } finally {
      input.closeSync();
    }
    if (!installed(path)) throw const FormatException("Missing speech model");
  }

  Future<void> install(
    String root,
    HttpClient client,
    bool Function() cancelled,
  ) async {
    final temp = await Directory(root).createTemp("vosk-");
    try {
      Future<HttpClientResponse> download() async {
        final request = await client.getUrl(
          Uri.https("alphacephei.com", "/vosk/models/$folder.zip"),
        );
        return request.close();
      }

      const deadline = Duration(seconds: 45);
      final response = await download().timeout(
        deadline,
        onTimeout: () {
          client.close(force: true);
          throw TimeoutException("Model response timed out", deadline);
        },
      );
      if (response.statusCode != 200) {
        throw HttpException("Model download failed");
      }
      int bytes = 0;
      await response
          .timeout(const Duration(seconds: 45))
          .map((chunk) {
            bytes += chunk.length;
            if (bytes > 64 * 1024 * 1024) {
              throw const FormatException("Oversized download");
            }
            return chunk;
          })
          .pipe(File("${temp.path}/download").openWrite());
      if (cancelled()) return;
      final path = temp.path;
      await Isolate.run(() => unpack(path));
      if (!cancelled() && !installed(root)) {
        final destination = Directory("$root/$folder");
        if (await destination.exists()) {
          if (cancelled() || installed(root)) return;
          await destination.delete(recursive: true);
        }
        if (cancelled() || installed(root)) return;
        await Directory("$path/$folder").rename(destination.path);
      }
    } finally {
      await temp.delete(recursive: true);
    }
  }
}
