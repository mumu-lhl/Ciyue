#!/usr/bin/env bash
set -euo pipefail

# Capture with disposable application data. Existing screenshots are replaced
# only after both locales have completed successfully.
cd "$(dirname "$0")/.."
if [[ "${1:-linux}" != linux ]]; then
  echo "Only Linux capture is currently supported; Android data isolation is not implemented." >&2
  exit 1
fi
for dependency in flutter xvfb-run xdotool import convert awk; do
  if ! command -v "$dependency" >/dev/null 2>&1; then
    echo "Missing required command: $dependency" >&2
    exit 1
  fi
done
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
flutter pub get
for locale in en-US zh-CN; do
  mkdir -p "$root/$locale/data" "$root/$locale/config" "$root/$locale/output"
  echo "=== Capturing $locale ==="
  CIYUE_SCREENSHOT_ISOLATED=1 GDK_BACKEND=x11 \
  XDG_DATA_HOME="$root/$locale/data" XDG_CONFIG_HOME="$root/$locale/config" \
    xvfb-run -a -s '-screen 0 1280x1024x24' \
    flutter test integration_test/screenshots_test.dart -d linux --no-pub \
      --dart-define="SCREENSHOT_LOCALE=$locale" \
      --dart-define="SCREENSHOT_OUT_DIR=$root/$locale/output"
  for idx in 1 2 3 4 5; do
    test -s "$root/$locale/output/$idx.png"
  done
  # A mounted WebView can still be blank; inspect the article area before
  # allowing a successful test to replace the published screenshots.
  contrast="$(convert "$root/$locale/output/5.png" -crop 320x350+40+150 \
    +repage -colorspace Gray -format '%[fx:standard_deviation]' info:)"
  if ! awk -v value="$contrast" 'BEGIN { exit !(value > 0.02) }'; then
    echo "Dictionary article is blank in $locale capture." >&2
    exit 1
  fi
done
for locale in en-US zh-CN; do
  out="metadata/$locale/images/phoneScreenshots"
  mkdir -p "$out"
  cp "$root/$locale/output/"{1,2,3,4,5}.png "$out/"
done
echo "Screenshots updated."
