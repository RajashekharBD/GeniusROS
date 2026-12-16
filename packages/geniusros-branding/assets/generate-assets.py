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


def _alpha_bbox(surf):
    w, h = surf.get_width(), surf.get_height()
    stride = surf.get_stride()
    data = bytes(surf.get_data())
    x0, y0, x1, y1 = w, h, -1, -1
    for y in range(h):
        row = data[y * stride + 3:(y + 1) * stride:4]
        if not any(row):
            continue
        lo = next(i for i, a in enumerate(row) if a)
        hi = w - 1 - next(i for i, a in enumerate(reversed(row)) if a)
        x0, x1 = min(x0, lo), max(x1, hi)
        y0, y1 = min(y0, y), y
    return x0, y0, x1 + 1, y1 + 1


def trimmed_logo_surface(max_w, max_h):
    """Color logo rasterized at 512px, cropped to its alpha bbox and
    scaled to fit (max_w, max_h) preserving aspect. Returns a surface
    exactly the scaled artwork size (transparent padding removed)."""
    tmp_png = "/tmp/geniusros-logo-512.png"
    GdkPixbuf.Pixbuf.new_from_file_at_size(SRC_COLOR, 512, 512).savev(tmp_png, "png")
    src = cairo.ImageSurface.create_from_png(tmp_png)
    x0, y0, x1, y1 = _alpha_bbox(src)
    bw, bh = x1 - x0, y1 - y0
    scale = min(max_w / bw, max_h / bh)
    out_w, out_h = max(1, round(bw * scale)), max(1, round(bh * scale))
    out = cairo.ImageSurface(cairo.FORMAT_ARGB32, out_w, out_h)
    ctx = cairo.Context(out)
    ctx.scale(scale, scale)
    ctx.set_source_surface(src, -x0, -y0)
    ctx.paint()
    return out


def trimmed_logo_canvas(dst, canvas, inner):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, canvas, canvas)
    ctx = cairo.Context(surf)
    logo = trimmed_logo_surface(inner, inner)
    ctx.set_source_surface(logo, (canvas - logo.get_width()) // 2,
                           (canvas - logo.get_height()) // 2)
    ctx.paint()
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    surf.write_to_png(dst)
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
    # the geniusros and geniusros-desktop icon names, plus the App Center
    # icon used by the /etc/xdg/applications mask entry.
    for name in ("geniusros", "geniusros-desktop", "geniusros-appcenter"):
        copy_to(SRC_COLOR, os.path.join(hicolor, "scalable", "apps", f"{name}.svg"))
        for size in ICON_SIZES:
            raster(SRC_COLOR, size,
                   os.path.join(hicolor, f"{size}x{size}", "apps", f"{name}.png"))

    # GRUB boot logo: trimmed/centered 128x128 (displayed at natural size;
    # GRUB does not reliably scale theme images to the box). The Infinity
    # artwork has uneven transparent padding in its 256 viewBox, so crop
    # to the alpha bbox and center it in the canvas.
    grub_dst = os.path.join(SHARE, "grub", "themes", "geniusros", "logo.png")
    trimmed_logo_canvas(grub_dst, 128, 112)

    # Plymouth watermark: 110px logo + GeniusROS wordmark composite.
    ply_dir = os.path.join(SHARE, "plymouth", "themes", "geniusros")
    W, H = 320, 200
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    ctx = cairo.Context(surf)
    logo_surf = trimmed_logo_surface(110, 110)
    ctx.set_source_surface(logo_surf, (W - logo_surf.get_width()) // 2,
                           (110 - logo_surf.get_height()) // 2)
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
