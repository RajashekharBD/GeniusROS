#!/usr/bin/env python3
"""Generate all derived GeniusROS logo variants from the authoritative
Infinity source SVGs in assets/logos/.

Run by scripts/build-branding.sh. Writes derived files into the package
tree (usr/share/...). The assets/ source directory itself is excluded
from the production .deb by the build script.

Sources (authoritative, do not edit derivatives by hand):
  assets/logos/geniusros-infinity.svg           (color)
  assets/logos/geniusros-infinity-monochrome.svg (currentColor mono)
"""
import os
import shutil
import sys

import gi
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf
import cairo

HERE = os.path.dirname(os.path.abspath(__file__))
TREE = os.path.dirname(HERE)
SRC_COLOR = os.path.join(HERE, "logos", "geniusros-infinity.svg")
SRC_MONO = os.path.join(HERE, "logos", "geniusros-infinity-monochrome.svg")
SHARE = os.path.join(TREE, "usr", "share")

ICON_SIZES = (16, 22, 24, 32, 48, 64, 128, 256)


def copy_to(src, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(src, dst)
    print("copy", os.path.relpath(dst, TREE))


def raster(svg, size, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    pixbuf = GdkPixbuf.Pixbuf.new_from_file_at_size(svg, size, size)
    pixbuf.savev(dst, "png")
    print("icon", os.path.relpath(dst, TREE), os.path.getsize(dst))


def main():
    for src in (SRC_COLOR, SRC_MONO):
        if not os.path.isfile(src):
            sys.exit(f"missing source asset: {src}")

    pixmaps = os.path.join(SHARE, "pixmaps")
    # Desktop pixmap logos (filenames preserved: os-release LOGO= and the
    # runtime audit reference geniusros-logo.svg).
    copy_to(SRC_COLOR, os.path.join(pixmaps, "geniusros-logo.svg"))
    copy_to(SRC_COLOR, os.path.join(pixmaps, "geniusros-logo-dark.svg"))
    copy_to(SRC_COLOR, os.path.join(pixmaps, "geniusros-logo-light.svg"))
    copy_to(SRC_MONO, os.path.join(pixmaps, "geniusros-logo-mono.svg"))
    copy_to(SRC_COLOR, os.path.join(pixmaps, "geniusros-control-center.svg"))

    hicolor = os.path.join(SHARE, "icons", "hicolor")
    # Symbolic category icon: monochrome with the sparkle stroke converted
    # to currentColor so it follows the icon theme foreground.
    with open(SRC_MONO) as f:
        mono = f.read()
    symbolic = mono.replace('stroke="#FFFFFF"', 'stroke="currentColor"')
    sym_dst = os.path.join(hicolor, "scalable", "categories",
                           "geniusros-desktop-symbolic.svg")
    os.makedirs(os.path.dirname(sym_dst), exist_ok=True)
    with open(sym_dst, "w") as f:
        f.write(symbolic)
    print("icon", os.path.relpath(sym_dst, TREE))

    # Application icons (full color): scalable + raster sizes, for both
    # the geniusros and geniusros-desktop icon names.
    for name in ("geniusros", "geniusros-desktop"):
        copy_to(SRC_COLOR, os.path.join(hicolor, "scalable", "apps", f"{name}.svg"))
        for size in ICON_SIZES:
            raster(SRC_COLOR, size,
                   os.path.join(hicolor, f"{size}x{size}", "apps", f"{name}.png"))

    # GRUB boot logo (displayed at 112px on the 1024x768 canvas).
    raster(SRC_COLOR, 256,
           os.path.join(SHARE, "grub", "themes", "geniusros", "logo.png"))

    # Plymouth watermark: 110px logo + GeniusROS wordmark composite.
    ply_dir = os.path.join(SHARE, "plymouth", "themes", "geniusros")
    W, H = 320, 200
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    ctx = cairo.Context(surf)
    tmp_png = "/tmp/geniusros-plymouth-logo.png"
    GdkPixbuf.Pixbuf.new_from_file_at_size(SRC_COLOR, 110, 110).savev(tmp_png, "png")
    img = cairo.ImageSurface.create_from_png(tmp_png)
    ctx.set_source_surface(img, (W - 110) // 2, 0)
    ctx.paint()
    ctx.set_source_rgb(0xe6/255, 0xed/255, 0xf3/255)
    ctx.select_font_face("Ubuntu", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(30)
    ext = ctx.text_extents("GeniusROS")
    ctx.move_to((W - ext.width) / 2 - ext.x_bearing, 168)
    ctx.show_text("GeniusROS")
    dst = os.path.join(ply_dir, "watermark.png")
    surf.write_to_png(dst)
    print("plymouth", os.path.relpath(dst, TREE), os.path.getsize(dst))


if __name__ == "__main__":
    main()
