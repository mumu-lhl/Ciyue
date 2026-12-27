"""Exercise the paired StarDict books on a disposable, rooted API 28 AVD.

Snapshot diagnostic, not a permanent CI gate: the pixel rows, tap coordinates,
182px content offset, package name and dictionary_list.sqlite schema below are
pinned to Ciyue Full Dev `99003bc` (Flutter 3.50.3) on an API 28 x86_64 AVD at
400x760 / 200 dpi. UI, font, menu or DB schema changes require re-recording the
reference PNGs in this directory. Triggered manually via
.github/workflows/entry-direction.yml.
"""
import io
import os
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image, ImageChops

PACKAGE = "org.eu.mumulhl.ciyue.full.dev"
DATA = f"/data/data/{PACKAGE}"
DB = f"{DATA}/app_flutter/dictionary_list.sqlite"
OUT = Path("results")
MODES = {"auto": 80, "rtl": 140, "ltr": 200}


def adb(*args, stdin=None):
    return subprocess.check_output(["adb", *args], input=stdin, timeout=120).decode().strip()


def shell(command):
    return adb("shell", command)


def wait_for(predicate, label, timeout=60):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if predicate():
            return
        time.sleep(2)
    raise RuntimeError(f"Timed out waiting for {label}")


def launch():
    shell(f"am start -W -n {PACKAGE}/org.eu.mumulhl.ciyue.MainActivity")


def seed():
    launch()
    # Drift creates the history table before completing the initial migration.
    # Stopping early can leave indexes behind with user_version still zero.
    def initialized():
        sql = "PRAGMA user_version; SELECT count(*) FROM dict_group WHERE id=1;"
        rows = shell(f'test -s {DB} && sqlite3 {DB} "{sql}" 2>/dev/null || true').splitlines()
        return len(rows) == 2 and int(rows[0]) > 0 and rows[1] == "1"

    wait_for(initialized, "completed Ciyue migration and default group", timeout=120)
    shell(f"am force-stop {PACKAGE}")
    adb("push", "books", "/data/local/tmp/")
    shell(f"cd {DATA} && cp -R /data/local/tmp/books files/ && "
          "chown -R $(stat -c %u .) files/books && restorecon -RF files/books")
    # IDs are deterministic only on a fresh install. Fail on a populated DB.
    sql = f""".bail on
BEGIN;
INSERT INTO dictionary_list(id,title,"order",path,type)
VALUES(1,'HTML',0,'{DATA}/files/books/HTML',2),(2,'Native',1,'{DATA}/files/books/Native',2);
UPDATE dict_group SET dict_ids='1,2' WHERE id=1;
INSERT INTO history(word) VALUES('bus');
COMMIT;
"""
    adb("shell", "sqlite3", DB, stdin=sql.encode())
    launch()


def screenshot():
    data = subprocess.check_output(["adb", "exec-out", "screencap", "-p"], timeout=30)
    return Image.open(io.BytesIO(data)).convert("RGB")


# Vertical bounds of each line at 400 x 760, 200 dpi, with the header removed.
ROWS = {"HTML": (2, 34), "CSS": (34, 61), "mixed": (63, 93),
        "bdo": (101, 137), "code": (142, 175), "native": (258, 296)}


def period_box(family, mode, row):
    # The 2x2 period in [Colloq.] is smaller than the row noise allowance.
    # Coordinates are relative to the same fixed reference crop as ROWS.
    if row == "HTML":
        x = 196 if mode == "ltr" or (mode == "auto" and family == "66") else 296
        y = 25
    elif row == "mixed":
        x = 177 if mode == "ltr" else 236
        y = 82 if family == "66" else 83
    elif row == "native":
        x = 288 if mode == "rtl" else 184
        y = 283 if family == "66" else 284
    else:
        return None
    return (x, y - ROWS[row][0], x + 2, y - ROWS[row][0] + 2)


def compare(screen, version, mode):
    # The three newer providers share the same expected layout.
    family = "66" if version.startswith("66.") else "83"
    reference = Path(__file__).with_name(f"{family}-{mode}.png")
    with Image.open(reference) as expected:
        errors = []
        for name, (top, bottom) in ROWS.items():
            box = (0, top, 318, bottom)
            target = expected.crop(box)
            # Allow small raster offsets, but retain absolute alignment.
            period = period_box(family, mode, name)
            best = float("inf")
            for dx in range(-2, 3):
                for dy in range(-3, 4):
                    sample = screen.crop((dx, 182 + top + dy, 318 + dx, 182 + bottom + dy))
                    diff = ImageChops.difference(target, sample).convert("L")
                    # Ignore the two outer columns affected by horizontal offsets.
                    count = sum(diff.crop((2, 0, 316, bottom - top)).histogram()[75:])
                    if count <= 15 and period:
                        # Check at the same offset that aligns the rest of the line.
                        if sample.crop(period).convert("L").getextrema()[0] >= 170:
                            continue
                    best = min(best, count)
            if best == float("inf"):
                errors.append(f"{name}: missing period inside [Colloq.]")
            elif best > 15:
                errors.append(f"{name}: {best} differing pixels")
        return errors


def check_mode(version, mode):
    shell("input tap 190 65")
    time.sleep(1)
    shell(f"input tap 216 {MODES[mode]}")
    time.sleep(2)
    verify_render(version, mode, mode)


def verify_render(version, mode, label):
    for _ in range(10):
        screen = screenshot()
        screen.save(OUT / f"{label}.png")
        errors = compare(screen, version, mode)
        if not errors:
            return
        time.sleep(1)
    raise AssertionError(f"{label}: {errors}")


def open_entry(version, prefix=""):
    # Wait for the history row instead of tapping during the Flutter splash.
    def home_ready():
        screen = screenshot()
        screen.save(OUT / f"{prefix}home.png")
        return sum(screen.crop((94, 250, 138, 282)).convert("L").histogram()[:100]) > 30

    wait_for(home_ready, "bus in search history", timeout=120)
    pids = shell(f"pidof {PACKAGE} || true").split()
    if not pids:
        raise RuntimeError("Ciyue exited before opening the entry")
    pid = pids[0]
    shell("input tap 112 265")
    expected = f"Loading com.android.webview version {version} ("
    wait_for(lambda: expected in adb("logcat", "-d", f"--pid={pid}", "-s", "WebViewFactory:I"),
             "WebViewFactory in Ciyue", timeout=120)

    def entry_ready():
        screen = screenshot()
        screen.save(OUT / f"{prefix}initial.png")
        return sum(screen.crop((10, 435, 308, 480)).convert("L").histogram()[:100]) > 100

    wait_for(entry_ready, "native definition", timeout=120)
    return pid


def guard_session(version, pid, active):
    problems = []
    if not active():
        problems.append(f"WebView provider changed (expected {version}, see provider.txt)")
    if pid not in shell(f"pidof {PACKAGE} || true").split():
        problems.append(f"Ciyue exited or restarted (expected PID {pid})")
    if problems:
        raise AssertionError("; ".join(problems))


def check_restart(version, pid, active):
    shell(f"am force-stop {PACKAGE}")
    launch()
    new_pid = open_entry(version, "restart-")
    if new_pid == pid:
        raise AssertionError("Ciyue retained the original PID after force-stop")
    # LTR is the last selected mode. Reopening must not touch the menu.
    verify_render(version, "ltr", "restart-ltr")
    guard_session(version, new_pid, active)


def main(version):
    def active():
        state = shell("dumpsys webviewupdate")
        (OUT / "provider.txt").write_text(state)
        return f"Current WebView package (name, version): (com.android.webview, {version})" in state

    wait_for(active, version)
    seed()
    pid = open_entry(version)
    failures = []
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as summary:
        for mode in MODES:
            try:
                check_mode(version, mode)
                status = "PASS"
            except AssertionError as exc:
                failures.append(str(exc))
                status = "FAIL"
            print(version, mode, status, flush=True)
            print(f"- WebView {version} / {mode}: {status}", file=summary, flush=True)
        try:
            guard_session(version, pid, active)
            if not failures:
                check_restart(version, pid, active)
                print(f"- WebView {version} / LTR after restart: PASS", file=summary)
        except (AssertionError, RuntimeError, subprocess.SubprocessError) as exc:
            failures.append(str(exc))
        if failures:
            reason = "; ".join(failures)
            print(f"- WebView {version} / FAIL: {reason}", file=summary)
            raise SystemExit(f"Entry checks failed: {reason}")


if __name__ == "__main__":
    main(sys.argv[1])
