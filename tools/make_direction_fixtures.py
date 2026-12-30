#!/usr/bin/env python3
"""Generate paired StarDict entries for an in-app Android WebView check.

Run python3 tools/make_direction_fixtures.py OUTPUT_DIR with a new directory.
Import both books into an otherwise empty group and look up "bus". Switch
from Auto to RTL to LTR, then restart the app and verify LTR on "bus".

Compare the closing punctuation with the native entry. In Auto the HTML
paragraph has explicit RTL alignment. The CSS label reports whether Ciyue
applied plaintext, and yellow marks generated isolation in the mixed line.
These signals are independent. In forced LTR on WebView 66, the English
paragraph shows "native CSS" while the mixed line still highlights the
English segment. Check that both glosses read "An omnibus. [Colloq.]"
with the closing bracket on the right.

Regardless of highlighting, inspect the mixed line in each mode. Verify
that اتوبوس reads right to left and "Bus [Colloq.]" reads left to right
as one unit, with the period inside the brackets. In forced LTR the
Persian word should be to the left of the English segment. In forced RTL
it should be to the right.

Record the provider with adb shell dumpsys webviewupdate. If CPU emulation
crashes during V8 startup, repeat on a hardware-accelerated AVD before
attributing the crash to the entry script.
"""

import argparse
import struct
from pathlib import Path

HTML = """<style>
#latin,#mix,#explicit{margin:0;padding:4px}
#latin + .signal:after{content:"native CSS"}
#latin[style*="plaintext"] + .signal:after{content:"legacy CSS"}
#mix bdi{background:#ffec9e}
.signal{color:#005fa0;font-size:15px}
</style><p dir="rtl" id="latin">An omnibus. [Colloq.]</p><div class="signal"></div><p id="mix">اتوبوس Bus [Colloq.]</p><div id="explicit">مثال <bdo dir="ltr">Bus [ABC]</bdo></div><div dir="rtl"><code>bus[i]</code></div>"""


def write_book(base: Path, field: str, definition: str) -> None:
    data = definition.encode("utf-8")
    index = b"bus\0" + struct.pack(">II", 0, len(data))
    base.with_suffix(".dict").write_bytes(data)
    base.with_suffix(".idx").write_bytes(index)
    base.with_suffix(".ifo").write_bytes(
        (
            "StarDict's dict ifo file\nversion=2.4.2\n"
            f"bookname={base.name}\nwordcount=1\nidxfilesize={len(index)}\n"
            f"sametypesequence={field}\n"
        ).encode("utf-8")
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output_dir", type=Path)
    output = parser.parse_args().output_dir
    output.mkdir(parents=True)
    write_book(output / "HTML", "h", HTML)
    write_book(output / "Native", "m", "An omnibus. [Colloq.]")
