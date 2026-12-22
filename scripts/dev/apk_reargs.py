#!/usr/bin/env python3
"""Rewrite an exported Godot Android APK's baked launch args (assets/_cl_).

Lets us try different runtime flags (e.g. --kick, --rendering-driver vulkan)
without a full re-export: copy the APK, swap _cl_, re-align, re-sign with the
debug keystore, install, launch, and report whether the process survived.

Usage:
  python scripts/dev/apk_reargs.py --args "--audio-driver Dummy --kick" [--run 30]
"""
import argparse
import os
import shutil
import struct
import subprocess
import sys
import time
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SDK = os.path.expanduser(r"~/AppData/Local/Android/Sdk/build-tools/36.0.0")
ZIPALIGN = os.path.join(SDK, "zipalign.exe")
APKSIGNER = os.path.join(SDK, "apksigner.bat")
KEYSTORE = os.path.expanduser(r"~/.android/debug.keystore")
PKG = "com.chagen.lootfall.dev"


def pack_args(argv):
    out = struct.pack("<i", len(argv))
    for a in argv:
        b = a.encode("utf-8")
        out += struct.pack("<i", len(b)) + b
    return out


def rewrite(src, dst, argv):
    blob = pack_args(argv)
    with zipfile.ZipFile(src) as zin, zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            data = blob if item.filename == "assets/_cl_" else zin.read(item.filename)
            zout.writestr(item, data)
    return dst


def sign(path):
    aligned = path.replace(".apk", "-aligned.apk")
    subprocess.run([ZIPALIGN, "-p", "-f", "4", path, aligned], check=True)
    shutil.move(aligned, path)
    subprocess.run([APKSIGNER, "sign", "--ks", KEYSTORE,
                    "--ks-pass", "pass:android", "--key-pass", "pass:android",
                    "--ks-key-alias", "androiddebugkey", path], check=True)
    return path


def adb(*a, **kw):
    return subprocess.run(["adb", *a], capture_output=True, text=True, **kw)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "build", "lootfall-dev.apk"))
    ap.add_argument("--out", default=os.path.join(ROOT, "build", "lootfall-retest.apk"))
    ap.add_argument("--args", required=True)
    ap.add_argument("--run", type=int, default=30, help="seconds to watch the process")
    ap.add_argument("--no-run", action="store_true")
    a = ap.parse_args()

    argv = a.args.split()
    rewrite(a.src, a.out, argv)
    sign(a.out)
    print("built", a.out, "args:", argv)
    if a.no_run:
        return

    for attempt in range(4):
        r = adb("install", "-r", a.out)
        if "Success" in (r.stdout + r.stderr):
            break
        adb("wait-for-device")
        time.sleep(5)
    else:
        sys.exit("install failed")

    adb("logcat", "-c")
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")
    t0 = time.time()
    alive_for = 0
    while time.time() - t0 < a.run:
        time.sleep(3)
        pid = adb("shell", "pidof", PKG).stdout.strip()
        if not pid:
            print("DIED after %.0fs" % (time.time() - t0))
            log = adb("logcat", "-d").stdout
            for line in log.splitlines():
                if "Fatal signal" in line or "Force finishing" in line:
                    print(" ", line.strip()[:160])
            break
        alive_for = time.time() - t0
    else:
        print("ALIVE after %ds (pid %s)" % (alive_for, pid))
        adb("shell", "screencap", "-p", "/sdcard/retest.png")
        shot = os.path.join(ROOT, "shots", "retest.png")
        os.makedirs(os.path.dirname(shot), exist_ok=True)
        adb("pull", "/sdcard/retest.png", shot)
        print("shot", shot)


if __name__ == "__main__":
    main()
