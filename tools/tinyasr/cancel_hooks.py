"""Add cooperative cancellation to the pinned TinyASR build only."""
from pathlib import Path
import sys

root = Path(sys.argv[1])
with (root / "ffi.rs").open("a") as lib:
    lib.write("""
pub(crate) fn ciyue_cancelled() -> bool {
    unsafe extern "C" { fn ciyue_cancelled() -> i32; }
    // No pointers cross this boundary. The provider retains the pipe.
    unsafe { ciyue_cancelled() != 0 }
}
""")


def insert(file, start, anchor, statement):
    path = root / file
    src = path.read_text()
    pos = src.index(anchor, src.index(start)) + len(anchor)
    path.write_text(src[:pos] + "\n" + statement + src[pos:])


# Empty encoder output is translated to None before any head reads it.
for file, start, anchor in [
    ("model.rs", "fn encode(&self", "for (s, st) in self.stacks.iter().enumerate() {"),
    ("zapformer.rs", "pub fn encode(&self", "for st in &self.stacks {"),
]:
    insert(file, start, anchor,
           "            if crate::ffi::ciyue_cancelled() { return (Vec::new(), 0); }")

p = root / "model.rs"
src = p.read_text()
anchor = "Some(self.encode_full(&feats, t, lang))"
assert src.count(anchor) == 1
p.write_text(src.replace(anchor, """let result = self.encode_full(&feats, t, lang);
        if crate::ffi::ciyue_cancelled() { return None; }
        Some(result)"""))
for method, result in [("beam_rnnt", ""), ("beam_tdt", " Vec::new()")]:
    insert("model.rs", "fn " + method + "(", "for i in 0..t {",
           "            if crate::ffi::ciyue_cancelled() { return" + result + "; }")
insert("file.rs", "fn next_here(", "loop {",
       "            if crate::ffi::ciyue_cancelled() { return None; }")
insert("file.rs", "fn next_here(", "while b < n && b < cap_end && quiet < LONG {",
       "                if crate::ffi::ciyue_cancelled() { return None; }")
