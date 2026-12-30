#!/usr/bin/env python3
"""
Procedural stylized anime texture generator for Unwritten: The Gravedigger's Crown.
Generates UV-aligned anime faces, face shadow SDF map, Gallowmere painted world textures,
and a 4x4 Gravefire flipbook sprite sheet into godot/assets/textures/ using stdlib only.
"""
import math
import os
import random
import struct
import zlib

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "textures")


def ensure_dir(p):
    os.makedirs(p, exist_ok=True)


def write_png(path, w, h, buf):
    # buf: bytearray of length w * h * 4 (RGBA)
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        start = y * stride
        raw.extend(buf[start : start + stride])

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def lerp(a, b, t):
    return a + (b - a) * t


def blend_pixel(buf, w, h, x, y, col):
    if x < 0 or y < 0 or x >= w or y >= h:
        return
    idx = (y * w + x) * 4
    sa = col[3] / 255.0
    da = 1.0 - sa
    buf[idx] = int(clamp(buf[idx] * da + col[0] * sa, 0, 255))
    buf[idx + 1] = int(clamp(buf[idx + 1] * da + col[1] * sa, 0, 255))
    buf[idx + 2] = int(clamp(buf[idx + 2] * da + col[2] * sa, 0, 255))
    buf[idx + 3] = int(clamp(max(buf[idx + 3], col[3]), 0, 255))


def fill_rect(buf, w, h, x0, y0, x1, y1, col):
    for y in range(max(0, int(y0)), min(h, int(y1))):
        for x in range(max(0, int(x0)), min(w, int(x1))):
            blend_pixel(buf, w, h, x, y, col)


def draw_ellipse(buf, w, h, cx, cy, rx, ry, col, soft=1.5):
    pad_x = rx + soft * max(1.0, rx / max(0.5, ry)) + 2
    pad_y = ry + soft * max(1.0, ry / max(0.5, rx)) + 2
    x0 = max(0, int(cx - pad_x))
    x1 = min(w, int(cx + pad_x + 1))
    y0 = max(0, int(cy - pad_y))
    y1 = min(h, int(cy + pad_y + 1))
    for y in range(y0, y1):
        for x in range(x0, x1):
            dx = (x - cx) / max(0.01, rx)
            dy = (y - cy) / max(0.01, ry)
            d = math.sqrt(dx * dx + dy * dy)
            if d <= 1.0:
                blend_pixel(buf, w, h, x, y, col)
            elif soft > 0.0:
                edge = (d - 1.0) * max(rx, ry)
                if edge < soft:
                    a = int(col[3] * (1.0 - edge / soft))
                    blend_pixel(buf, w, h, x, y, (col[0], col[1], col[2], a))


def draw_thick_curve(buf, w, h, pts, radius, col):
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        steps = max(4, int(math.hypot(x1 - x0, y1 - y0) * 1.5))
        for s in range(steps + 1):
            t = s / steps
            px = lerp(x0, x1, t)
            py = lerp(y0, y1, t)
            draw_ellipse(buf, w, h, px, py, radius, radius, col, soft=1.0)


def generate_anime_face(filename, skin, skin_shadow, eye_color, hair_brow, scar=False, dirt=False, stubble=False, helm_visor=False):
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    # Fill base skin tone
    for y in range(h):
        # Soft top forehead / under-chin gradient
        v = y / h
        shade = 1.0
        if v < 0.28:
            shade = lerp(0.88, 1.0, v / 0.28)
        elif v > 0.72:
            shade = lerp(1.0, 0.86, (v - 0.72) / 0.28)
        r = int(skin[0] * shade)
        g = int(skin[1] * shade)
        b = int(skin[2] * shade)
        for x in range(w):
            idx = (y * w + x) * 4
            buf[idx] = r
            buf[idx + 1] = g
            buf[idx + 2] = b
            buf[idx + 3] = 255

    if helm_visor:
        # Iron helm shadow & dark visor strip across upper face
        fill_rect(buf, w, h, 0, 0, w, 252, (42, 46, 54, 255))
        fill_rect(buf, w, h, 0, 210, w, 258, (18, 20, 26, 255))
        # Metallic rim highlight
        fill_rect(buf, w, h, 0, 198, w, 210, (125, 134, 148, 255))
        # Glowing grim eyes inside visor slit
        for side in (-1, 1):
            ex = 256 + side * 66
            draw_ellipse(buf, w, h, ex, 234, 18, 7, (eye_color[0], eye_color[1], eye_color[2], 235), soft=2.0)
        # Mouth + chin guard
        draw_thick_curve(buf, w, h, [(224, 344), (256, 348), (288, 344)], 2.6, (95, 72, 68, 210))
        write_png(os.path.join(OUT_DIR, "faces", filename), w, h, buf)
        return

    # Subtle anime cheek blush/warmth
    for side in (-1, 1):
        draw_ellipse(buf, w, h, 256 + side * 96, 286, 38, 20, (226, 138, 126, 48), soft=18.0)

    if dirt:
        # Gravedigger ash/mud smudge on left cheek
        draw_ellipse(buf, w, h, 174, 304, 24, 10, (88, 76, 68, 95), soft=8.0)
        draw_ellipse(buf, w, h, 184, 314, 16, 6, (72, 62, 56, 80), soft=6.0)

    if stubble:
        # Subtle chin & jaw shadow for Brother Bram
        draw_ellipse(buf, w, h, 256, 376, 112, 62, (98, 88, 84, 65), soft=18.0)

    # Eyes (centered around u=0.5 -> x=256; left/right at +/- 74px, eye line y=236)
    eye_y = 236
    for side in (-1, 1):
        ex = 256 + side * 74
        # Soft eyelid crease
        draw_thick_curve(
            buf, w, h,
            [(ex - 36 * side, eye_y - 30), (ex, eye_y - 36), (ex + 34 * side, eye_y - 26)],
            1.8, (skin_shadow[0], skin_shadow[1], skin_shadow[2], 170)
        )
        # Sclera (white of eye)
        draw_ellipse(buf, w, h, ex, eye_y, 35, 25, (246, 245, 248, 255), soft=1.8)
        # Upper sclera shadow
        draw_ellipse(buf, w, h, ex, eye_y - 12, 33, 14, (198, 200, 214, 145), soft=4.0)
        # Outer iris ring
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 2, 21, 22, (max(10, eye_color[0] - 42), max(10, eye_color[1] - 42), max(10, eye_color[2] - 42), 255), soft=1.2)
        # Inner vibrant iris
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 3, 17, 18, (eye_color[0], eye_color[1], eye_color[2], 255), soft=1.5)
        # Lower iris light bounce
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 11, 11, 7, (min(255, eye_color[0] + 65), min(255, eye_color[1] + 55), min(255, eye_color[2] + 40), 190), soft=3.0)
        # Dark pupil
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 2, 8, 9, (22, 20, 26, 255), soft=1.0)
        # Specular anime catchlights
        draw_ellipse(buf, w, h, ex - 9, eye_y - 8, 6.5, 5.5, (255, 255, 255, 245), soft=0.8)
        draw_ellipse(buf, w, h, ex + 8, eye_y + 9, 3.2, 3.0, (255, 252, 240, 220), soft=0.6)
        # Crisp upper eyelash line
        draw_thick_curve(
            buf, w, h,
            [(ex - 38 * side, eye_y - 12), (ex - 16 * side, eye_y - 25), (ex + 16 * side, eye_y - 25), (ex + 38 * side, eye_y - 14)],
            3.8, (26, 22, 26, 255)
        )
        # Eyebrow
        draw_thick_curve(
            buf, w, h,
            [(ex - 34 * side, eye_y - 46), (ex, eye_y - 52), (ex + 36 * side, eye_y - 44)],
            3.6, (hair_brow[0], hair_brow[1], hair_brow[2], 235)
        )

    # Subtle anime nose bridge dot/shadow
    draw_ellipse(buf, w, h, 252, 294, 4, 8, (skin_shadow[0], skin_shadow[1], skin_shadow[2], 190), soft=2.0)
    draw_ellipse(buf, w, h, 258, 298, 5, 3, (skin_shadow[0], skin_shadow[1], skin_shadow[2], 150), soft=1.5)

    # Mouth (calm determined line + subtle lower lip shadow)
    draw_thick_curve(buf, w, h, [(228, 344), (256, 347), (284, 344)], 2.2, (132, 86, 82, 225))
    draw_ellipse(buf, w, h, 256, 355, 14, 4, (skin_shadow[0], skin_shadow[1], skin_shadow[2], 95), soft=3.0)

    if scar:
        draw_thick_curve(buf, w, h, [(334, 274), (344, 296), (350, 318)], 1.5, (175, 108, 102, 155))

    write_png(os.path.join(OUT_DIR, "faces", filename), w, h, buf)


def generate_face_shadow_sdf():
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        ny = y / float(h - 1)
        for x in range(w):
            nx = x / float(w - 1)
            # Symmetric anime SDF: center bridge & brow stay lit longer, cheek edges shadow smoothly
            cx = abs(nx - 0.5) * 2.0
            nose_boost = math.exp(-((nx - 0.5) ** 2) / 0.015) * math.exp(-((ny - 0.55) ** 2) / 0.04) * 0.18
            val = clamp(1.0 - cx * 0.72 - max(0.0, ny - 0.65) * 0.35 + nose_boost, 0.05, 1.0)
            c = int(val * 255)
            idx = (y * w + x) * 4
            buf[idx] = c
            buf[idx + 1] = c
            buf[idx + 2] = c
            buf[idx + 3] = 255
    write_png(os.path.join(OUT_DIR, "faces", "face_shadow_sdf.png"), w, h, buf)


def generate_cobble_texture():
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    rng = random.Random(42)
    rows, cols = 8, 8
    cell_w = w / cols
    cell_h = h / rows
    # Precompute stone tints per cell (tiled)
    tints = [[(rng.randint(74, 104), rng.randint(74, 98), rng.randint(78, 102)) for _ in range(cols)] for _ in range(rows)]
    for y in range(h):
        ry = y / cell_h
        row = int(ry) % rows
        fy = ry - int(ry)
        stagger = 0.5 if (row % 2 == 1) else 0.0
        for x in range(w):
            rx = (x / cell_w + stagger) % cols
            col = int(rx) % cols
            fx = rx - int(rx)
            dx = abs(fx - 0.5) * 2.0
            dy = abs(fy - 0.5) * 2.0
            edge = max(dx ** 2.4, dy ** 2.4)
            grout = clamp((edge - 0.64) / 0.18, 0.0, 1.0)
            stone = tints[row][col]
            grain = math.sin(x * 0.14 + y * 0.09) * 5.0
            r = lerp(stone[0] + grain, 38, grout)
            g = lerp(stone[1] + grain, 37, grout)
            b = lerp(stone[2] + grain, 40, grout)
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(r, 0, 255))
            buf[idx + 1] = int(clamp(g, 0, 255))
            buf[idx + 2] = int(clamp(b, 0, 255))
            buf[idx + 3] = 255
    write_png(os.path.join(OUT_DIR, "world", "cobble_albedo.png"), w, h, buf)


def generate_cottage_texture():
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            # Plaster base with subtle aged grain
            noise = math.sin(x * 0.07) * math.cos(y * 0.08) * 9.0 + math.sin((x + y) * 0.19) * 4.0
            r, g, b = 178 + noise, 166 + noise, 148 + noise
            # Dark timber Tudor beams (border + crossbeams)
            in_beam = (y < 36 or y > h - 36 or abs(y - 256) < 18 or x < 34 or x > w - 34 or abs(x - 256) < 18)
            if in_beam:
                wood_grain = math.sin(y * 0.35 + x * 0.06) * 8.0
                r, g, b = 64 + wood_grain, 48 + wood_grain * 0.8, 36 + wood_grain * 0.6
            # Warm candlelit windowpanes on upper & lower quarters
            for wx, wy in ((136, 148), (376, 148)):
                if abs(x - wx) < 42 and abs(y - wy) < 48:
                    if abs(x - wx) > 35 or abs(y - wy) > 41 or abs(x - wx) < 4 or abs(y - wy) < 4:
                        r, g, b = 52, 40, 32
                    else:
                        glow = 1.0 - math.hypot(x - wx, y - wy) / 62.0
                        r = lerp(215, 255, glow)
                        g = lerp(142, 220, glow)
                        b = lerp(58, 125, glow)
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(r, 0, 255))
            buf[idx + 1] = int(clamp(g, 0, 255))
            buf[idx + 2] = int(clamp(b, 0, 255))
            buf[idx + 3] = 255
    write_png(os.path.join(OUT_DIR, "world", "cottage_albedo.png"), w, h, buf)


def generate_roof_slate_texture():
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    rng = random.Random(99)
    rows, cols = 10, 8
    shingles = [[rng.randint(-12, 12) for _ in range(cols)] for _ in range(rows)]
    for y in range(h):
        ry = y / (h / rows)
        row = int(ry) % rows
        fy = ry - int(ry)
        stagger = 0.5 if row % 2 == 1 else 0.0
        for x in range(w):
            rx = (x / (w / cols) + stagger) % cols
            col = int(rx) % cols
            fx = rx - int(rx)
            v = shingles[row][col]
            seam = (fy > 0.88 or fx < 0.06 or fx > 0.94)
            base = (48 + v, 54 + v, 68 + v) if not seam else (28, 32, 42)
            idx = (y * w + x) * 4
            buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = base[0], base[1], base[2], 255
    write_png(os.path.join(OUT_DIR, "world", "roof_slate_albedo.png"), w, h, buf)


def generate_gravestone_texture():
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            grain = math.sin(x * 0.11) * math.cos(y * 0.13) * 10.0 + math.sin(y * 0.03) * 6.0
            r, g, b = 122 + grain, 126 + grain, 130 + grain
            # Moss creeping up from base
            moss = clamp((y - 340) / 172.0 + math.sin(x * 0.06) * 0.25, 0.0, 0.85)
            r = lerp(r, 56, moss)
            g = lerp(g, 82, moss)
            b = lerp(b, 52, moss)
            # Carved border frame
            if 34 < x < w - 34 and 34 < y < h - 34:
                if x < 44 or x > w - 44 or y < 44 or y > h - 44:
                    r, g, b = r * 0.72, g * 0.72, b * 0.72
            idx = (y * w + x) * 4
            buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = int(clamp(r, 0, 255)), int(clamp(g, 0, 255)), int(clamp(b, 0, 255)), 255
    write_png(os.path.join(OUT_DIR, "world", "gravestone_albedo.png"), w, h, buf)


def generate_gravefire_flipbook():
    # 4x4 grid of 256x256 frames -> 1024x1024
    w, h = 1024, 1024
    buf = bytearray(w * h * 4)
    cell = 256
    for fy in range(4):
        for fx in range(4):
            frame_idx = fy * 4 + fx
            phase = frame_idx / 16.0 * math.pi * 2.0
            ox = fx * cell
            oy = fy * cell
            for py in range(cell):
                v = py / float(cell)
                for px in range(cell):
                    u = (px / float(cell)) - 0.5
                    sway = math.sin(v * 6.5 - phase) * 0.12 * (1.0 - v)
                    width = 0.26 * (1.0 - (1.0 - v) * 0.55) + 0.04 * math.sin(v * 9.0 + phase)
                    d = abs(u - sway) / max(0.03, width)
                    vertical_fade = clamp((1.0 - abs(v - 0.55) * 1.9), 0.0, 1.0)
                    flame = clamp((1.0 - d) * vertical_fade * 1.35, 0.0, 1.0)
                    if flame <= 0.02:
                        continue
                    # Black core with bright gold/amber outer rim (anime hand-inked Gravefire)
                    if flame > 0.62:
                        col = (18, 14, 22, int(235 * flame))
                    elif flame > 0.34:
                        col = (248, 184, 56, int(245 * flame))
                    else:
                        col = (255, 225, 118, int(210 * flame))
                    gx = ox + px
                    gy = oy + py
                    idx = (gy * w + gx) * 4
                    buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = col
    write_png(os.path.join(OUT_DIR, "vfx", "gravefire_flipbook_4x4.png"), w, h, buf)


def main():
    ensure_dir(os.path.join(OUT_DIR, "faces"))
    ensure_dir(os.path.join(OUT_DIR, "world"))
    ensure_dir(os.path.join(OUT_DIR, "vfx"))

    generate_anime_face("rook_face.png", (236, 214, 198), (196, 166, 152), (196, 144, 64), (36, 34, 42), scar=True, dirt=True)
    generate_anime_face("cassian_face.png", (244, 224, 212), (206, 178, 168), (82, 138, 218), (64, 72, 92))
    generate_anime_face("harrow_face.png", (222, 196, 180), (174, 144, 132), (225, 78, 66), (40, 38, 44), helm_visor=True)
    generate_anime_face("lise_face.png", (246, 222, 208), (212, 178, 166), (176, 128, 72), (98, 66, 48))
    generate_anime_face("bram_face.png", (224, 198, 182), (180, 148, 136), (112, 138, 132), (108, 106, 114), stubble=True)
    generate_face_shadow_sdf()

    generate_cobble_texture()
    generate_cottage_texture()
    generate_roof_slate_texture()
    generate_gravestone_texture()
    generate_gravefire_flipbook()
    print("Generated all anime face, world, and Gravefire flipbook PNG textures.")


if __name__ == "__main__":
    main()
