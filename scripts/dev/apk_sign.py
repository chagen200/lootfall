"""Align + sign an exported Lootfall APK in place, regenerate the .idsig, then verify.

Godot's Android export reports 'Could not find release keystore' after writing the APK,
so the file is valid but unsigned; this finishes the job with the local debug keystore.
Usage: python scripts/dev/apk_sign.py [build/lootfall.apk]
"""
import os
import subprocess
import sys

BT = "C:/Users/chase/AppData/Local/Android/Sdk/build-tools/36.1.0"
KS = "C:/Users/chase/.android/debug.keystore"


def main():
    apk = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else "build/lootfall.apk")
    tmp = apk + ".al"
    subprocess.run([BT + "/zipalign.exe", "-p", "-f", "4", apk, tmp], check=True)
    os.replace(tmp, apk)
    idsig = apk + ".idsig"
    if os.path.exists(idsig):
        os.remove(idsig)
    sign = [BT + "/apksigner.bat", "sign", "--ks", KS, "--ks-pass", "pass:android",
            "--key-pass", "pass:android", "--ks-key-alias", "androiddebugkey",
            "--v4-signing-enabled", "true", apk]
    subprocess.run(sign, check=True)
    subprocess.run([BT + "/apksigner.bat", "verify", "--print-certs", apk], check=True)
    print("signed + verified:", apk, os.path.getsize(apk), "bytes")


if __name__ == "__main__":
    sys.exit(main())
