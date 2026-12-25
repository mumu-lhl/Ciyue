import "package:code_assets/code_assets.dart";
import "package:hooks/hooks.dart";
import "package:native_toolchain_c/native_toolchain_c.dart";

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    await CBuilder.library(
      name: "lingvo_audio",
      assetName: "lingvo_audio.dart",
      sources: ["src/clip.c"],
      libraries: input.config.code.targetOS == OS.windows ? [] : ["m"],
    ).run(input: input, output: output);
    output.dependencies.add(input.packageRoot.resolve("src/stb_vorbis.c"));
  });
}
