"""Verify the shipped icon actually landed in the built Windows exe and Android APK."""
import io
import subprocess
import sys
import zipfile

from PIL import Image, ImageDraw

ROOT = "C:/Users/chase/lootfall"
OUT = ROOT + "/gallery/icon_ship_check.png"
BG = (34, 34, 42)


def flat(im):
    bg = Image.new("RGBA", im.size, BG + (255,))
    bg.alpha_composite(im)
    return bg.convert("RGB")


def main():
    sheet = Image.new("RGB", (256 * 4 + 50, 290), BG)
    z = zipfile.ZipFile(ROOT + "/build/lootfall.apk")
    z = zipfile.ZipFile(ROOT + "/build/lootfall.apk")
    hi = "res/mipmap-xxxhdpi-v4/"
    fg = Image.open(io.BytesIO(z.read(hi + "icon_foreground.webp"))).convert("RGBA")
    bg = Image.open(io.BytesIO(z.read(hi + "icon_background.webp"))).convert("RGBA")
    mono = Image.open(io.BytesIO(z.read(hi + "icon_monochrome.webp"))).convert("RGBA")
    legacy = Image.open(io.BytesIO(z.read(hi + "icon.webp"))).convert("RGBA")
    print("fg", fg.size, "bg", bg.size, "mono", mono.size, "legacy", legacy.size)

    def adaptive():
        out = bg.copy()
        out.alpha_composite(fg)
        # Launchers show only the centre 264 px of the 432 canvas, usually inside a circle.
        mask = Image.new("L", out.size, 0)
        ImageDraw.Draw(mask).ellipse((84, 84, 347, 347), fill=255)
        clipped = Image.new("RGBA", out.size, BG + (255,))
        clipped.paste(out, (0, 0), mask)
        return clipped.convert("RGB").resize((256, 256), Image.Resampling.LANCZOS)

    tiles = [adaptive(), flat(fg.resize((256, 256), Image.Resampling.LANCZOS)),
             flat(mono.resize((256, 256), Image.Resampling.LANCZOS)),
             flat(legacy.resize((256, 256), Image.Resampling.NEAREST))]
    for i, tile in enumerate(tiles):
        sheet.paste(tile, (10 + (i + 1) * 266, 10))

    exe = ROOT + "/build/win/LOOTFALL.exe"
    tmp_png = "C:/Users/chase/AppData/Local/hermes/cache/scratch/exe_icon_raw.png"
    ps = (
        "Add-Type -AssemblyName System.Drawing; "
        f"[System.Drawing.Icon]::ExtractAssociatedIcon('{exe}')"
        f".ToBitmap().Save('{tmp_png}')"
    )
    subprocess.run(["powershell", "-NoProfile", "-Command", ps], check=True)
    icon = Image.open(tmp_png).convert("RGB")
    print("exe icon", icon.size)
    sheet.paste(icon.resize((256, 256), Image.Resampling.NEAREST), (10, 10))
    sheet.save(OUT)
    print(OUT)


if __name__ == "__main__":
    sys.exit(main())
