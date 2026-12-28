"""Run after flutter pub get with the resolved ORT AAR before changing SherpaOrt pins."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from urllib.parse import unquote, urljoin, urlparse
from zipfile import ZipFile

android = Path(__file__).resolve().parents[1]
config = android.parent / ".dart_tool/package_config.json"
packages = json.loads(config.read_text())["packages"]
pins = dict(re.findall(r'"([\w-]+)" to "([a-f0-9]{64})"', (android / "build.gradle.kts").read_text()))
abis = {"arm64-v8a", "armeabi-v7a", "x86", "x86_64"}
ort_pins = {
    "arm64-v8a": "f826d8efb03adf0a84f10e7ba408f9d4cd11b0a2ccd8d08aeb0f7451fb50cacc",
    "armeabi-v7a": "19e4ab7b9c374d9a3900a6382b2e4978267b8d4b874596c64c8bf49bb7560b47",
    "x86": "f089a53f1a02f26cb85fc52626c6a652b04d4a9abe319af64ad8623f2c00739e",
    "x86_64": "8a31feb45126d981ffac430bd10bc66cfa1036e0864a9fbd80a94121f3085800",
}
symbols = {"OrtGetApiBase", "OrtSessionOptionsAppendExecutionProvider_Nnapi"}


def dynamic_symbols(path):
    return subprocess.check_output(["readelf", "--dyn-syms", "--wide", path], text=True)


def audit(aar, directory):
    seen = set()
    for pkg in packages:
        if not pkg["name"].startswith("sherpa_onnx_android_"):
            continue
        root = Path(unquote(urlparse(urljoin(config.as_uri(), pkg["rootUri"])).path))
        for lib in root.glob("android/src/main/jniLibs/*/libsherpa-onnx-c-api.so"):
            abi = lib.parent.name
            digest = hashlib.sha256(lib.read_bytes()).hexdigest()
            runtime = directory / "libonnxruntime.so"
            runtime.write_bytes(aar.read(f"jni/{abi}/libonnxruntime.so"))
            imports = set(re.findall(r"UND (\w+)@VERS_[\d.]+", dynamic_symbols(lib)))
            exports = set(re.findall(r" (\w+)@@VERS_1\.28\.0\b", dynamic_symbols(runtime)))
            ort_digest = hashlib.sha256(runtime.read_bytes()).hexdigest()
            print(abi, "Sherpa", digest, "ORT", ort_digest)
            if (
                abi in seen
                or digest != pins.get(abi)
                or ort_digest != ort_pins.get(abi)
                or imports != symbols
                or not symbols <= exports
            ):
                raise SystemExit(f"Review SherpaOrt compatibility for {abi}")
            seen.add(abi)
    if seen != abis or set(pins) != abis:
        raise SystemExit(f"Incomplete ABI audit: {seen}")


with ZipFile(sys.argv[1]) as archive, tempfile.TemporaryDirectory() as tmp:
    audit(archive, Path(tmp))
