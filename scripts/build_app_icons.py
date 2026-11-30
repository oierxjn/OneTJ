#!/usr/bin/env python3
"""Rebuild every app-icon artifact from a single full-bleed master.

Source of truth: assets/icon/origin.png.

Master contract (validated below):
  * square, at least 1024x1024
  * fully opaque: alpha == 255 everywhere
  * full-bleed: the background reaches all four edges; no transparent
    margin, no baked-in rounded corners, no border, no drop shadow
  * key content inside the platform safe zones (see docs/app-icons.zh-CN.md)

The script does not key out a background colour, flatten a badge onto a
field, or invent a foreground layer. Those steps existed only to compensate
for the old badge-style master (transparent surround + flat field) and are
not valid for a full-bleed illustration.

    python scripts/build_app_icons.py

Outputs: iOS/macOS asset catalogs, Web icons (including maskable), Windows
ICO, Android legacy mipmaps + adaptive icon layers, HarmonyOS start window
and layered icon, and the in-app 256px logo.
"""
from __future__ import annotations

import json
import os
import shutil
import sys

import numpy as np
from PIL import Image

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(REPO)

MASTER = "assets/icon/origin.png"
MIN_MASTER_SIZE = 1024

IN_APP_ASSET = "assets/icon/logo.png"
ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)
ICO_PATH = "assets/icon/logo.ico"
ICO_COPY = "windows/runner/resources/logo.ico"

IOS_DIR = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
MACOS_DIR = "macos/Runner/Assets.xcassets/AppIcon.appiconset"

WEB_FILES = {
    "web/favicon.png": 64,
    "web/icons/Icon-192.png": 192,
    "web/icons/Icon-512.png": 512,
    "web/icons/Icon-maskable-192.png": 192,
    "web/icons/Icon-maskable-512.png": 512,
}
# Maskable icons guarantee visibility inside the central 80% circle; the
# artwork is scaled to that circle and the ring is filled by edge clamping.
WEB_MASKABLE = {"web/icons/Icon-maskable-192.png", "web/icons/Icon-maskable-512.png"}
WEB_MASKABLE_SAFE = 0.80

ANDROID_LEGACY = {
    "android/app/src/main/res/mipmap-mdpi": 48,
    "android/app/src/main/res/mipmap-hdpi": 72,
    "android/app/src/main/res/mipmap-xhdpi": 96,
    "android/app/src/main/res/mipmap-xxhdpi": 144,
    "android/app/src/main/res/mipmap-xxxhdpi": 192,
}
ANDROID_ADAPTIVE = {
    "android/app/src/main/res/drawable-mdpi": 108,
    "android/app/src/main/res/drawable-hdpi": 162,
    "android/app/src/main/res/drawable-xhdpi": 216,
    "android/app/src/main/res/drawable-xxhdpi": 324,
    "android/app/src/main/res/drawable-xxxhdpi": 432,
}
ANDROID_BACKGROUND_NAME = "ic_launcher_background.png"
ANDROID_FOREGROUND_NAME = "ic_launcher_foreground.png"
ANDROID_XML = "android/app/src/main/res/mipmap-anydpi-v26/launcher_icon.xml"

OHOS_START_WINDOW = "ohos/entry/src/main/resources/base/media/logo.jpg"
OHOS_LAYER_BACK = "ohos/AppScope/resources/base/media/background.png"
OHOS_LAYER_FRONT = "ohos/AppScope/resources/base/media/foreground.png"
OHOS_LAYER_SIZE = 1024

# Content scale inside the 108dp adaptive canvas. The launcher only shows the
# central 72dp; 0.62 keeps the whole artwork (including the bottom wordmark)
# inside that circle. The remaining margin is filled by edge clamping, not a
# flat colour, so parallax/zoom never exposes a hard ring.
ADAPTIVE_SAFE = 0.62


def load_master() -> Image.Image:
    if not os.path.isfile(MASTER):
        sys.exit(f"master not found: {MASTER}")
    im = Image.open(MASTER)
    if im.width != im.height:
        sys.exit(f"master must be square, got {im.size}")
    if im.width < MIN_MASTER_SIZE:
        sys.exit(f"master must be at least {MIN_MASTER_SIZE}px, got {im.size}")
    im = im.convert("RGBA")
    alpha = np.asarray(im)[..., 3]
    if alpha.min() != 255:
        bad = float((alpha < 255).mean() * 100)
        sys.exit(
            f"master is not fully opaque ({bad:.1f}% of pixels have alpha < 255).\n"
            "The master must be full-bleed: background to all four edges, no\n"
            "transparent margin, rounded corners, border or drop shadow.")
    return im.convert("RGB")


def edge_extend(master: Image.Image, size: int, scale: float) -> Image.Image:
    """Place `master` at `scale` of the canvas and clamp its edge pixels out."""
    inner = max(1, round(size * scale))
    art = master.resize((inner, inner), Image.LANCZOS)
    canvas = np.zeros((size, size, 3), np.uint8)
    off = (size - inner) // 2
    canvas[off:off + inner, off:off + inner] = np.asarray(art)
    if off:
        canvas[:, :off] = canvas[:, off:off + 1]
        canvas[:, off + inner:] = canvas[:, off + inner - 1:off + inner]
        canvas[:off, :] = canvas[off:off + 1, :]
        canvas[off + inner:, :] = canvas[off + inner - 1:off + inner, :]
    return Image.fromarray(canvas, "RGB")


def read_catalog(contents_path: str) -> list[tuple[str, int]]:
    """Parse (filename, pixel size) pairs out of an appiconset Contents.json."""
    with open(contents_path, encoding="utf-8") as fh:
        data = json.load(fh)
    out: list[tuple[str, int]] = []
    for entry in data.get("images", []):
        name = entry.get("filename")
        spec = entry.get("size")  # e.g. "83.5x83.5"
        scale = entry.get("scale")  # e.g. "2x"
        if not name or not spec or not scale:
            continue
        side = float(spec.split("x")[0])
        out.append((name, round(side * float(scale.rstrip("x")))))
    return out


def rebuild_catalog(master: Image.Image, dir_path: str) -> None:
    contents = os.path.join(dir_path, "Contents.json")
    if not os.path.isfile(contents):
        print(f"  skip {dir_path} (no Contents.json)")
        return
    entries = read_catalog(contents)
    for name, px in entries:
        master.resize((px, px), Image.LANCZOS).save(
            os.path.join(dir_path, name), optimize=True)
    # Warn about files nothing references, so catalogs stay clean.
    declared = {n for n, _ in entries}
    actual = {f for f in os.listdir(dir_path) if f.lower().endswith(".png")}
    orphans = sorted(actual - declared)
    print(f"  {dir_path}: {len(entries)} icons"
          + (f"  ORPHANS={orphans}" if orphans else ""))


def write_ico(master: Image.Image) -> None:
    master.resize((256, 256), Image.LANCZOS).save(
        ICO_PATH, format="ICO", sizes=[(s, s) for s in ICO_SIZES])
    os.makedirs(os.path.dirname(ICO_COPY), exist_ok=True)
    shutil.copyfile(ICO_PATH, ICO_COPY)
    print(f"  ico  {ICO_PATH} ({os.path.getsize(ICO_PATH)} B) sizes={list(ICO_SIZES)}")
    print(f"       -> {ICO_COPY}")


def rebuild_web(master: Image.Image) -> None:
    for path, size in WEB_FILES.items():
        if path in WEB_MASKABLE:
            img = edge_extend(master, size, WEB_MASKABLE_SAFE)
        else:
            img = master.resize((size, size), Image.LANCZOS)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        img.save(path, optimize=True)
    print(f"  web: {len(WEB_FILES)} icons")


def rebuild_android_legacy(master: Image.Image) -> None:
    for dir_path, size in ANDROID_LEGACY.items():
        os.makedirs(dir_path, exist_ok=True)
        master.resize((size, size), Image.LANCZOS).save(
            os.path.join(dir_path, "launcher_icon.png"), optimize=True)
    print(f"  legacy: {len(ANDROID_LEGACY)} mipmaps")


def rebuild_android_adaptive(master: Image.Image) -> None:
    for dir_path, size in ANDROID_ADAPTIVE.items():
        os.makedirs(dir_path, exist_ok=True)
        edge_extend(master, size, ADAPTIVE_SAFE).save(
            os.path.join(dir_path, ANDROID_BACKGROUND_NAME), optimize=True)
        # The background layer carries the artwork; the foreground is empty.
        Image.new("RGBA", (size, size), (0, 0, 0, 0)).save(
            os.path.join(dir_path, ANDROID_FOREGROUND_NAME), optimize=True)

    os.makedirs(os.path.dirname(ANDROID_XML), exist_ok=True)
    with open(ANDROID_XML, "w", encoding="utf-8") as fh:
        fh.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            f'  <background android:drawable="@drawable/'
            f'{os.path.splitext(ANDROID_BACKGROUND_NAME)[0]}"/>\n'
            f'  <foreground android:drawable="@drawable/'
            f'{os.path.splitext(ANDROID_FOREGROUND_NAME)[0]}"/>\n'
            '</adaptive-icon>\n')
    print(f"  adaptive: {len(ANDROID_ADAPTIVE)} backgrounds @ {ADAPTIVE_SAFE} "
          f"+ transparent foregrounds + {ANDROID_XML}")


def rebuild_ohos(master: Image.Image) -> None:
    os.makedirs(os.path.dirname(OHOS_START_WINDOW), exist_ok=True)
    master.resize((512, 512), Image.LANCZOS).save(OHOS_START_WINDOW, quality=92)

    os.makedirs(os.path.dirname(OHOS_LAYER_BACK), exist_ok=True)
    edge_extend(master, OHOS_LAYER_SIZE, ADAPTIVE_SAFE).save(
        OHOS_LAYER_BACK, optimize=True)
    Image.new("RGBA", (OHOS_LAYER_SIZE, OHOS_LAYER_SIZE), (0, 0, 0, 0)).save(
        OHOS_LAYER_FRONT, optimize=True)
    print(f"  ohos: {OHOS_START_WINDOW} + layered background/foreground")


def main() -> None:
    master = load_master()
    print(f"master : {MASTER} {master.size} opaque=100%")
    print(f"scale  : adaptive/ohos {ADAPTIVE_SAFE}, web maskable {WEB_MASKABLE_SAFE}")

    print("flutter / installer")
    os.makedirs(os.path.dirname(IN_APP_ASSET), exist_ok=True)
    master.resize((256, 256), Image.LANCZOS).save(IN_APP_ASSET, optimize=True)
    print(f"  asset {IN_APP_ASSET} 256px ({os.path.getsize(IN_APP_ASSET)} B)")
    write_ico(master)

    print("ios / macos")
    rebuild_catalog(master, IOS_DIR)
    rebuild_catalog(master, MACOS_DIR)

    print("web")
    rebuild_web(master)

    print("android")
    rebuild_android_legacy(master)
    rebuild_android_adaptive(master)

    print("ohos")
    rebuild_ohos(master)

    print("\ndone. one command builds every platform; no keying, no flattening.")


if __name__ == "__main__":
    main()
