"""Extract an unmodified AOSP WebView from a pinned SDK product partition."""
import hashlib
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

from dissect.extfs import ExtFS
from dissect.util.stream import RangeStream

# SDK revision, product extent (start and length in 512-byte sectors relative
# to super), SHA-256 of the APK. These offsets are pinned to these exact AOSP
# system images for the manual entry-direction diagnostic (API 28 / Flutter
# 3.50.3 baseline) and apply only to these revisions.
IMAGES = {
    "83": ("30_r11", 2318336, 517024,
           "feb78c88510ae408e659a815bf82695282c5a83b7748634437d7456520d5d484"),
    "101": ("33_r02", 1994752, 621528,
            "3ec255b34c16370033dde391a1e0f1e9ac1c3971ec26a9e60421e48191b76d1c"),
    "113": ("34_r04", 2015232, 660504,
            "409a16424ec3cf8889bdd0f422b372a4d35a3b55cb46e2e323137c9fba6195e0"),
}


def extract(major, output):
    revision, start, length, digest = IMAGES[major]
    if output.is_file():
        with output.open("rb") as cached:
            if hashlib.file_digest(cached, "sha256").hexdigest() == digest:
                return
        output.unlink()
    url = ("https://dl.google.com/android/repository/sys-img/android/"
           f"x86_64-{revision}.zip")
    with tempfile.TemporaryDirectory() as tmp:
        archive = Path(tmp) / "image.zip"
        subprocess.run(["curl", "-fsSL", "--retry", "3", url, "-o", archive], check=True)
        with zipfile.ZipFile(archive) as z:
            path = z.extract("x86_64/system.img", tmp)
        with open(path, "rb") as image, output.open("wb") as apk:
            fs = ExtFS(RangeStream(image, (4096 + start) * 512, length * 512))
            shutil.copyfileobj(fs.get("/app/webview/webview.apk").open(), apk)
    with output.open("rb") as apk:
        if hashlib.file_digest(apk, "sha256").hexdigest() != digest:
            raise ValueError("Unexpected WebView APK")


if __name__ == "__main__":
    extract(sys.argv[1], Path(sys.argv[2]))
