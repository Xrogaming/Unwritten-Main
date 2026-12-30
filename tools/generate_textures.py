#!/usr/bin/env python3
"""
Expanded 116-texture stylized anime art generator for Unwritten: The Gravedigger's Crown.
Generates Genshin/ZZZ-inspired anime faces, hair highlight strips, asymmetrical jacket/coat
fabrics, straps, House crests, weapon rune textures, stylized world surfaces, and anime VFX.
"""
import math
import os
import random
import struct
import zlib

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "textures")


def ensure_dir(p):
    os.makedirs(p, exist_ok=True)


def write_png(rel_path, w, h, buf):
    full = os.path.join(OUT_DIR, rel_path)
    ensure_dir(os.path.dirname(full))
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        start = y * stride
        raw.extend(buf[start : start + stride])

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 5)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(full, "wb") as f:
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


def fill_solid(w, h, col):
    buf = bytearray(w * h * 4)
    r, g, b, a = col
    for i in range(0, w * h * 4, 4):
        buf[i], buf[i + 1], buf[i + 2], buf[i + 3] = r, g, b, a
    return buf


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
        steps = max(4, int(math.hypot(x1 - x0, y1 - y0) * 1.4))
        for s in range(steps + 1):
            t = s / steps
            draw_ellipse(buf, w, h, lerp(x0, x1, t), lerp(y0, y1, t), radius, radius, col, soft=0.9)


# ---------------------------------------------------------------------------
# 1. ANIME FACES (12 textures) — Genshin / ZZZ vibrant gradient irises + lashes
# ---------------------------------------------------------------------------
def generate_anime_face(rel_name, skin, skin_shadow, eye_top, eye_bot, hair_brow,
                        scar=False, fierce=False, glowing_eyes=False, blush=52,
                        stubble=False, visor=False, makeup_wing=False):
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / float(h)
        shade = 1.0
        if v < 0.25:
            shade = lerp(0.92, 1.0, v / 0.25)
        elif v > 0.76:
            shade = lerp(1.0, 0.90, (v - 0.76) / 0.24)
        r, g, b = int(skin[0] * shade), int(skin[1] * shade), int(skin[2] * shade)
        for x in range(w):
            idx = (y * w + x) * 4
            buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = r, g, b, 255

    if visor:
        fill_rect(buf, w, h, 0, 0, w, 250, (32, 34, 46, 255))
        fill_rect(buf, w, h, 0, 206, w, 256, (14, 15, 22, 255))
        fill_rect(buf, w, h, 0, 196, w, 206, (186, 162, 108, 255))
        for side in (-1, 1):
            ex = 256 + side * 66
            draw_ellipse(buf, w, h, ex, 232, 22, 8, (eye_top[0], eye_top[1], eye_top[2], 245), soft=3.0)
            draw_ellipse(buf, w, h, ex, 232, 10, 4, (255, 250, 230, 255), soft=1.0)
        draw_thick_curve(buf, w, h, [(226, 346), (256, 349), (286, 346)], 2.4, (92, 72, 72, 210))
        write_png(f"faces/{rel_name}", w, h, buf)
        return

    # Soft anime cel blush + subtle nose-bridge warmth
    for side in (-1, 1):
        draw_ellipse(buf, w, h, 256 + side * 98, 286, 40, 19, (242, 138, 134, blush), soft=20.0)
        # Anime diagonal blush hash marks (ZZZ touch)
        for k in (-12, 0, 12):
            draw_thick_curve(
                buf, w, h,
                [(256 + side * 94 + k - 4, 290), (256 + side * 94 + k + 4, 278)],
                1.4, (238, 120, 122, int(blush * 1.1))
            )

    if stubble:
        draw_ellipse(buf, w, h, 256, 382, 108, 56, (112, 100, 96, 55), soft=20.0)

    eye_y = 236
    for side in (-1, 1):
        ex = 256 + side * 74
        # Eyelid crease
        draw_thick_curve(
            buf, w, h,
            [(ex - 38 * side, eye_y - 30), (ex, eye_y - 38), (ex + 34 * side, eye_y - 26)],
            1.6, (skin_shadow[0], skin_shadow[1], skin_shadow[2], 185)
        )
        # Crisp glossy sclera
        draw_ellipse(buf, w, h, ex, eye_y, 37, 27, (250, 249, 252, 255), soft=1.5)
        draw_ellipse(buf, w, h, ex, eye_y - 14, 35, 14, (194, 198, 218, 150), soft=4.0)

        # Dual-gradient Genshin/ZZZ anime iris
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 1, 23, 24, (eye_top[0], eye_top[1], eye_top[2], 255), soft=1.2)
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 9, 19, 14, (eye_bot[0], eye_bot[1], eye_bot[2], 240), soft=3.5)
        if glowing_eyes:
            draw_ellipse(buf, w, h, ex - side * 2, eye_y + 2, 26, 26, (eye_bot[0], eye_bot[1], eye_bot[2], 95), soft=6.0)
        # Crisp pupil + crescent bottom highlight
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 2, 9, 10, (20, 18, 28, 255), soft=1.0)
        draw_ellipse(buf, w, h, ex - side * 2, eye_y + 15, 11, 4, (255, 250, 225, 210), soft=1.5)
        # Star/dual anime catchlights
        draw_ellipse(buf, w, h, ex - 10, eye_y - 9, 7.2, 6.2, (255, 255, 255, 250), soft=0.7)
        draw_ellipse(buf, w, h, ex + 9, eye_y + 9, 3.6, 3.4, (255, 252, 242, 230), soft=0.5)

        # Bold winged upper eyelash
        wing_x = ex + 44 * side
        wing_y = eye_y - (18 if makeup_wing else 14)
        draw_thick_curve(
            buf, w, h,
            [(ex - 39 * side, eye_y - 10), (ex - 16 * side, eye_y - 26), (ex + 18 * side, eye_y - 26), (wing_x, wing_y)],
            4.2, (22, 18, 28, 255)
        )
        # Subtle lower lash accent
        draw_thick_curve(
            buf, w, h,
            [(ex - 24 * side, eye_y + 22), (ex, eye_y + 25), (ex + 24 * side, eye_y + 21)],
            1.6, (52, 42, 54, 175)
        )
        # Expressive anime brow
        brow_inner_y = eye_y - (42 if fierce else 48)
        brow_outer_y = eye_y - (54 if fierce else 46)
        draw_thick_curve(
            buf, w, h,
            [(ex - 34 * side, brow_inner_y), (ex, eye_y - 54), (ex + 38 * side, brow_outer_y)],
            3.6, (hair_brow[0], hair_brow[1], hair_brow[2], 240)
        )

    # Stylized anime nose dot + tiny white highlight
    draw_ellipse(buf, w, h, 252, 294, 3.5, 6.5, (skin_shadow[0], skin_shadow[1], skin_shadow[2], 195), soft=1.8)
    draw_ellipse(buf, w, h, 256, 286, 2.5, 4.5, (255, 248, 244, 145), soft=1.2)

    # Expressive anime mouth
    if fierce:
        draw_thick_curve(buf, w, h, [(228, 348), (256, 342), (284, 348)], 2.3, (124, 76, 78, 230))
    else:
        draw_thick_curve(buf, w, h, [(228, 344), (256, 348), (284, 344)], 2.2, (138, 86, 86, 225))
    draw_ellipse(buf, w, h, 256, 356, 13, 4, (skin_shadow[0], skin_shadow[1], skin_shadow[2], 90), soft=3.0)

    if scar:
        draw_thick_curve(buf, w, h, [(334, 276), (344, 298), (350, 320)], 1.6, (186, 108, 104, 175))

    write_png(f"faces/{rel_name}", w, h, buf)


def generate_face_shadow_sdf():
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        ny = y / float(h - 1)
        for x in range(w):
            nx = x / float(w - 1)
            cx = abs(nx - 0.5) * 2.0
            nose_boost = math.exp(-((nx - 0.5) ** 2) / 0.015) * math.exp(-((ny - 0.55) ** 2) / 0.04) * 0.18
            val = clamp(1.0 - cx * 0.72 - max(0.0, ny - 0.65) * 0.35 + nose_boost, 0.05, 1.0)
            c = int(val * 255)
            idx = (y * w + x) * 4
            buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = c, c, c, 255
    write_png("faces/face_shadow_sdf.png", w, h, buf)


# ---------------------------------------------------------------------------
# 2. HOUSE CRESTS & DECALS (10 textures)
# ---------------------------------------------------------------------------
def generate_crest_decal(rel_name, bg_col, fg_col, accent_col, motif="diamond"):
    w, h = 256, 256
    buf = fill_solid(w, h, bg_col)
    # Outer ornate diamond/circle seal
    for y in range(h):
        for x in range(w):
            nx = (x - 128) / 108.0
            ny = (y - 128) / 108.0
            if motif == "diamond":
                d = abs(nx) + abs(ny)
            elif motif == "shield":
                d = max(abs(nx) * 1.15, ny * 0.9 + 0.15) if ny > 0 else max(abs(nx), abs(ny))
            elif motif == "star":
                ang = math.atan2(ny, nx)
                r = math.hypot(nx, ny)
                d = r / (0.68 + 0.32 * abs(math.cos(ang * 2.0)))
            else:
                d = math.hypot(nx, ny)
            if 0.84 <= d <= 0.96:
                blend_pixel(buf, w, h, x, y, fg_col)
            elif 0.62 <= d <= 0.70:
                blend_pixel(buf, w, h, x, y, accent_col)
            elif d <= 0.28:
                blend_pixel(buf, w, h, x, y, accent_col)
    write_png(f"eyes_decals/{rel_name}", w, h, buf)


# ---------------------------------------------------------------------------
# 3. GENSHIN / ZZZ OUTFIT FABRICS, STRIPES, ARMOR & TRIMS (28 textures)
# ---------------------------------------------------------------------------
def generate_outfit_texture(rel_name, c1, c2, accent, pattern="asym_stripe"):
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / float(h)
        for x in range(w):
            u = x / float(w)
            col = (
                lerp(c1[0], c2[0], v),
                lerp(c1[1], c2[1], v),
                lerp(c1[2], c2[2], v),
            )
            draw_acc = False
            if pattern == "asym_stripe":
                draw_acc = abs((u * 0.9 + v * 0.5) - 0.62) < 0.035 or v > 0.88
            elif pattern == "street_tech":
                draw_acc = (0.14 < u < 0.22) or (0.78 < u < 0.86) or abs(v - 0.5) < 0.035
                if (int(u * 16) + int(v * 16)) % 2 == 0 and v > 0.78:
                    draw_acc = True
            elif pattern == "filigree":
                wave = 0.5 + 0.14 * math.sin(u * math.pi * 6.0)
                draw_acc = abs(v - wave) < 0.035 or v > 0.90 or v < 0.08
            elif pattern == "plaid":
                draw_acc = (int(u * 8) % 2 == 0 and abs((u * 8) % 1 - 0.5) < 0.12) or (abs((v * 8) % 1 - 0.5) < 0.12)
            elif pattern == "armor":
                sheen = math.exp(-((u - 0.35 + v * 0.2) ** 2) / 0.04) * 55.0
                col = (col[0] + sheen, col[1] + sheen, col[2] + sheen)
                draw_acc = v < 0.09 or v > 0.91 or abs(u - 0.5) < 0.025
            elif pattern == "hazard":
                band = ((u * 5.0 + v * 5.0) % 1.0) < 0.45 and v > 0.72
                draw_acc = band or abs(v - 0.70) < 0.03
            elif pattern == "weave":
                wval = 8.0 if (x // 4 + y // 4) % 2 == 0 else -8.0
                col = (col[0] + wval, col[1] + wval, col[2] + wval)

            if draw_acc:
                col = accent
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(col[0], 0, 255))
            buf[idx + 1] = int(clamp(col[1], 0, 255))
            buf[idx + 2] = int(clamp(col[2], 0, 255))
            buf[idx + 3] = 255
    write_png(f"outfits/{rel_name}", w, h, buf)


# ---------------------------------------------------------------------------
# 4. GENSHIN / ZZZ MULTI-BAND HAIR TEXTURES (12 textures)
# ---------------------------------------------------------------------------
def generate_hair_texture(rel_name, root_col, tip_col, highlight_col):
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / float(h)
        for x in range(w):
            u = x / float(w)
            strand = math.sin(u * math.pi * 28.0) * 10.0
            r = lerp(root_col[0], tip_col[0], v) + strand
            g = lerp(root_col[1], tip_col[1], v) + strand
            b = lerp(root_col[2], tip_col[2], v) + strand
            # Iconic Genshin/ZZZ zig-zag anime hair halo band
            halo_y = 0.34 + 0.04 * math.sin(u * math.pi * 10.0)
            halo = math.exp(-((v - halo_y) ** 2) / 0.0014)
            halo2 = math.exp(-((v - (halo_y + 0.08)) ** 2) / 0.0005) * 0.55
            h_amt = clamp(halo + halo2, 0.0, 1.0) * (0.65 + 0.35 * math.cos(u * math.pi * 14.0))
            r = lerp(r, highlight_col[0], h_amt)
            g = lerp(g, highlight_col[1], h_amt)
            b = lerp(b, highlight_col[2], h_amt)
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(r, 0, 255))
            buf[idx + 1] = int(clamp(g, 0, 255))
            buf[idx + 2] = int(clamp(b, 0, 255))
            buf[idx + 3] = 255
    write_png(f"hair/{rel_name}", w, h, buf)


# ---------------------------------------------------------------------------
# 5. WEAPON RUNE & MATERIAL TEXTURES (12 textures)
# ---------------------------------------------------------------------------
def generate_weapon_texture(rel_name, base_col, edge_col, rune_col, mode="blade"):
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / float(h)
        for x in range(w):
            u = x / float(w)
            edge = abs(u - 0.5) * 2.0
            col = (
                lerp(base_col[0], edge_col[0], edge ** 1.8),
                lerp(base_col[1], edge_col[1], edge ** 1.8),
                lerp(base_col[2], edge_col[2], edge ** 1.8),
            )
            if mode == "blade":
                if abs(u - 0.5) < 0.035 and 0.15 < v < 0.85:
                    col = rune_col
                elif abs(v - 0.5) < 0.025 and abs(u - 0.5) < 0.18:
                    col = rune_col
            elif mode == "wrap":
                diag = ((u * 6.0 + v * 6.0) % 1.0)
                if diag < 0.14:
                    col = rune_col
            elif mode == "glass":
                glow = 1.0 - math.hypot(u - 0.5, v - 0.5) * 1.4
                col = (lerp(base_col[0], rune_col[0], clamp(glow, 0, 1)),
                       lerp(base_col[1], rune_col[1], clamp(glow, 0, 1)),
                       lerp(base_col[2], rune_col[2], clamp(glow, 0, 1)))
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(col[0], 0, 255))
            buf[idx + 1] = int(clamp(col[1], 0, 255))
            buf[idx + 2] = int(clamp(col[2], 0, 255))
            buf[idx + 3] = 255
    write_png(f"weapons/{rel_name}", w, h, buf)


# ---------------------------------------------------------------------------
# 6. WORLD PAINTED ANIME TEXTURES (24 textures)
# ---------------------------------------------------------------------------
def generate_cobble_variant(rel_name, stone_base, grout_col, moss_amt=0.0, puddle_amt=0.0):
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    rng = random.Random(hash(rel_name) & 0xFFFF)
    rows, cols = 6, 6
    tints = [[(stone_base[0] + rng.randint(-14, 14), stone_base[1] + rng.randint(-14, 14), stone_base[2] + rng.randint(-14, 14)) for _ in range(cols)] for _ in range(rows)]
    for y in range(h):
        ry = y / (h / rows)
        row = int(ry) % rows
        fy = ry - int(ry)
        stagger = 0.5 if row % 2 == 1 else 0.0
        for x in range(w):
            rx = (x / (w / cols) + stagger) % cols
            col = int(rx) % cols
            fx = rx - int(rx)
            edge = max((abs(fx - 0.5) * 2.0) ** 2.4, (abs(fy - 0.5) * 2.0) ** 2.4)
            grout = clamp((edge - 0.64) / 0.18, 0.0, 1.0)
            st = tints[row][col]
            r = lerp(st[0], grout_col[0], grout)
            g = lerp(st[1], grout_col[1], grout)
            b = lerp(st[2], grout_col[2], grout)
            if moss_amt > 0.0 and grout > 0.35:
                r, g, b = lerp(r, 74, moss_amt), lerp(g, 128, moss_amt), lerp(b, 72, moss_amt)
            if puddle_amt > 0.0 and math.hypot((x - 128) / 90.0, (y - 128) / 70.0) < 0.85:
                r, g, b = lerp(r, 118, puddle_amt), lerp(g, 146, puddle_amt), lerp(b, 178, puddle_amt)
            idx = (y * w + x) * 4
            buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = int(clamp(r, 0, 255)), int(clamp(g, 0, 255)), int(clamp(b, 0, 255)), 255
    write_png(f"world/{rel_name}", w, h, buf)


def generate_world_surface(rel_name, c1, c2, style="plaster"):
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / float(h)
        for x in range(w):
            u = x / float(w)
            n = math.sin(u * math.pi * 8.0) * math.cos(v * math.pi * 8.0) * 10.0
            r, g, b = lerp(c1[0], c2[0], v) + n, lerp(c1[1], c2[1], v) + n, lerp(c1[2], c2[2], v) + n
            if style == "cottage":
                if y < 20 or y > h - 20 or abs(y - 128) < 10 or x < 18 or x > w - 18 or abs(x - 128) < 10:
                    r, g, b = 74, 58, 48
                for wx, wy in ((68, 74), (188, 74)):
                    if abs(x - wx) < 22 and abs(y - wy) < 24:
                        if abs(x - wx) > 18 or abs(y - wy) > 20 or abs(x - wx) < 2 or abs(y - wy) < 2:
                            r, g, b = 52, 42, 38
                        else:
                            r, g, b = 255, 206, 108
            elif style == "slate":
                row = int(v * 8.0)
                fy = (v * 8.0) % 1.0
                fx = (u * 6.0 + (0.5 if row % 2 else 0.0)) % 1.0
                if fy > 0.88 or fx < 0.06 or fx > 0.94:
                    r, g, b = r * 0.62, g * 0.62, b * 0.66
            elif style == "gravestone":
                moss = clamp((v - 0.65) * 2.4 + math.sin(u * 12.0) * 0.18, 0.0, 0.8)
                r, g, b = lerp(r, 68, moss), lerp(g, 114, moss), lerp(b, 68, moss)
                if 0.08 < u < 0.92 and 0.08 < v < 0.92 and (u < 0.11 or u > 0.89 or v < 0.11 or v > 0.89):
                    r, g, b = r * 0.72, g * 0.72, b * 0.75
            elif style == "rune_stone":
                d = math.hypot(u - 0.5, v - 0.5)
                if 0.24 < d < 0.29 or (abs(u - 0.5) < 0.025 and 0.18 < v < 0.82):
                    r, g, b = 250, 198, 78
            elif style == "stained_glass":
                ang = math.atan2(v - 0.5, u - 0.5)
                sect = int((ang + math.pi) / (math.pi / 4.0)) % 3
                pal = [(248, 188, 72), (108, 168, 238), (208, 86, 98)][sect]
                lead = abs((math.hypot(u - 0.5, v - 0.5) * 4.0) % 1.0 - 0.5) > 0.42
                r, g, b = (30, 30, 40) if lead else pal
            elif style == "wood":
                grain = math.sin(u * 40.0 + math.sin(v * 8.0) * 2.0) * 10.0
                r, g, b = c1[0] + grain, c1[1] + grain * 0.8, c1[2] + grain * 0.6
                if abs((u * 4.0) % 1.0 - 0.5) > 0.47:
                    r, g, b = r * 0.55, g * 0.55, b * 0.55
            elif style == "grass":
                blade = math.sin(u * 50.0 + v * 22.0) * 14.0
                r, g, b = c1[0] + blade * 0.4, c1[1] + blade, c1[2] + blade * 0.5
            elif style == "book":
                if 0.08 < u < 0.92 and 0.1 < v < 0.9:
                    r, g, b = 236, 224, 196
                    if abs(u - 0.5) < 0.02:
                        r, g, b = 150, 128, 102
                    elif int(v * 18) % 2 == 0 and u > 0.14 and u < 0.86 and abs(u - 0.5) > 0.05:
                        r, g, b = 78, 66, 62
            idx = (y * w + x) * 4
            buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = int(clamp(r, 0, 255)), int(clamp(g, 0, 255)), int(clamp(b, 0, 255)), 255
    write_png(f"world/{rel_name}", w, h, buf)


# ---------------------------------------------------------------------------
# 7. ANIME VFX TEXTURES (18 textures)
# ---------------------------------------------------------------------------
def generate_gravefire_flipbook():
    w, h = 1024, 1024
    buf = bytearray(w * h * 4)
    cell = 256
    for fy in range(4):
        for fx in range(4):
            phase = (fy * 4 + fx) / 16.0 * math.pi * 2.0
            ox, oy = fx * cell, fy * cell
            for py in range(cell):
                v = py / float(cell)
                for px in range(cell):
                    u = (px / float(cell)) - 0.5
                    sway = math.sin(v * 6.5 - phase) * 0.12 * (1.0 - v)
                    width = 0.26 * (1.0 - (1.0 - v) * 0.55) + 0.04 * math.sin(v * 9.0 + phase)
                    d = abs(u - sway) / max(0.03, width)
                    vfade = clamp(1.0 - abs(v - 0.55) * 1.9, 0.0, 1.0)
                    flame = clamp((1.0 - d) * vfade * 1.35, 0.0, 1.0)
                    if flame <= 0.02:
                        continue
                    if flame > 0.62:
                        col = (18, 14, 24, int(235 * flame))
                    elif flame > 0.34:
                        col = (252, 188, 56, int(245 * flame))
                    else:
                        col = (255, 228, 128, int(215 * flame))
                    idx = ((oy + py) * w + (ox + px)) * 4
                    buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = col
    write_png("vfx/gravefire_flipbook_4x4.png", w, h, buf)


def generate_slash_arc(rel_name, core_col, edge_col):
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        ny = (y / float(h) - 0.5) * 2.0
        for x in range(w):
            nx = (x / float(w) - 0.5) * 2.0
            r = math.hypot(nx, ny)
            ang = math.atan2(ny, nx)
            if -1.45 < ang < 1.45:
                taper = math.cos(ang / 1.45 * math.pi * 0.5)
                band = clamp(1.0 - abs(r - 0.72) / max(0.03, 0.22 * taper), 0.0, 1.0)
                if band > 0.02:
                    c = core_col if band > 0.55 else edge_col
                    idx = (y * w + x) * 4
                    buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = c[0], c[1], c[2], int(250 * band)
    write_png(f"vfx/{rel_name}", w, h, buf)


def generate_radial_vfx(rel_name, c1, c2, kind="star"):
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        ny = (y / float(h) - 0.5) * 2.0
        for x in range(w):
            nx = (x / float(w) - 0.5) * 2.0
            r = math.hypot(nx, ny)
            ang = math.atan2(ny, nx)
            alpha = 0.0
            if kind == "star":
                spikes = abs(math.cos(ang * 2.0)) ** 3.0
                alpha = clamp((1.0 - r / (0.28 + 0.72 * spikes)), 0.0, 1.0)
            elif kind == "ring":
                alpha = clamp(1.0 - abs(r - 0.75) / 0.14, 0.0, 1.0)
            elif kind == "speedlines":
                ray = abs(math.sin(ang * 24.0)) ** 6.0
                alpha = clamp(ray * max(0.0, r - 0.28) * 1.4, 0.0, 1.0)
            elif kind == "halftone":
                dot = math.hypot((x % 16) - 8, (y % 16) - 8)
                alpha = clamp((1.0 - dot / (4.5 * max(0.15, r))), 0.0, 0.85)
            elif kind == "glow":
                alpha = clamp((1.0 - r) ** 2.0, 0.0, 1.0)
            elif kind == "reticle":
                ring = abs(r - 0.65) < 0.05
                ticks = (abs(nx) < 0.04 or abs(ny) < 0.04) and 0.35 < r < 0.92
                alpha = 0.95 if (ring or ticks) else 0.0
            elif kind == "vignette":
                alpha = clamp((r - 0.45) * 1.3, 0.0, 0.85)
            if alpha > 0.02:
                col = c1 if alpha > 0.5 else c2
                idx = (y * w + x) * 4
                buf[idx], buf[idx + 1], buf[idx + 2], buf[idx + 3] = col[0], col[1], col[2], int(255 * alpha)
    write_png(f"vfx/{rel_name}", w, h, buf)


def main():
    # 1. Faces (12)
    generate_anime_face("rook_face.png", (244, 224, 210), (206, 174, 162), (240, 164, 52), (255, 222, 118), (36, 34, 46), scar=True, blush=48)
    generate_anime_face("rook_face_fierce.png", (244, 224, 210), (206, 174, 162), (245, 172, 54), (255, 228, 128), (34, 32, 44), scar=True, fierce=True, blush=42)
    generate_anime_face("rook_face_overburn.png", (242, 220, 206), (200, 164, 154), (255, 198, 48), (255, 244, 168), (34, 32, 44), scar=True, fierce=True, glowing_eyes=True, blush=36)
    generate_anime_face("cassian_face.png", (248, 232, 222), (210, 184, 178), (74, 146, 236), (168, 222, 255), (56, 66, 94), blush=38)
    generate_anime_face("cassian_face_phase2.png", (248, 232, 222), (210, 184, 178), (94, 176, 255), (210, 240, 255), (56, 66, 94), fierce=True, glowing_eyes=True, blush=34)
    generate_anime_face("lise_face.png", (250, 230, 218), (214, 182, 172), (196, 134, 68), (248, 204, 122), (104, 68, 52), blush=68)
    generate_anime_face("sable_face.png", (242, 218, 206), (202, 170, 160), (214, 66, 86), (252, 148, 156), (62, 34, 44), fierce=True, makeup_wing=True, blush=44)
    generate_anime_face("isolde_face.png", (250, 236, 228), (212, 186, 182), (146, 118, 216), (214, 192, 255), (168, 146, 114), makeup_wing=True, blush=46)
    generate_anime_face("bram_face.png", (228, 204, 188), (186, 154, 144), (110, 148, 144), (174, 212, 204), (116, 114, 122), stubble=True, blush=30)
    generate_anime_face("harrow_face.png", (226, 202, 188), (180, 148, 138), (242, 82, 68), (255, 160, 120), (40, 38, 44), visor=True)
    generate_anime_face("inquisitor_face.png", (226, 202, 188), (180, 148, 138), (124, 192, 255), (210, 238, 255), (40, 38, 44), visor=True)
    generate_face_shadow_sdf()

    # 2. House Crests & Decals (10)
    generate_crest_decal("ember_gold_crest.png", (24, 22, 32, 255), (248, 190, 62, 255), (255, 230, 145, 255), "star")
    generate_crest_decal("house_harrow_crest.png", (52, 20, 24, 255), (210, 214, 226, 255), (216, 68, 62, 255), "shield")
    generate_crest_decal("house_morvane_crest.png", (28, 24, 48, 255), (168, 134, 236, 255), (236, 214, 255, 255), "diamond")
    generate_crest_decal("house_ysolt_crest.png", (22, 42, 64, 255), (144, 218, 255, 255), (232, 248, 255, 255), "star")
    generate_crest_decal("house_corvell_crest.png", (24, 48, 46, 255), (126, 228, 192, 255), (222, 255, 240, 255), "diamond")
    generate_crest_decal("house_ambry_crest.png", (64, 18, 28, 255), (242, 92, 114, 255), (255, 208, 214, 255), "circle")
    generate_crest_decal("royal_register_seal.png", (38, 32, 54, 255), (242, 202, 92, 255), (255, 240, 186, 255), "circle")
    generate_crest_decal("unwritten_spade_sigil.png", (20, 20, 26, 255), (246, 178, 48, 255), (186, 194, 210, 255), "diamond")
    generate_crest_decal("tourney_banner_emblem.png", (28, 38, 68, 255), (244, 198, 76, 255), (238, 242, 252, 255), "shield")
    generate_crest_decal("rebel_press_seal.png", (34, 26, 26, 255), (234, 88, 64, 255), (246, 224, 182, 255), "star")

    # 3. Genshin / ZZZ Outfit Fabrics & Armor Panels (28)
    outfit_specs = [
        ("rook_coat_main.png", (42, 46, 62), (24, 26, 36), (246, 186, 58), "asym_stripe"),
        ("rook_coat_inner_gold.png", (196, 134, 42), (112, 68, 22), (255, 226, 128), "filigree"),
        ("rook_scarf_stripe.png", (176, 54, 48), (110, 30, 32), (248, 196, 78), "hazard"),
        ("rook_belt_tech_straps.png", (34, 34, 42), (20, 20, 26), (242, 182, 56), "street_tech"),
        ("rook_glove_trim.png", (32, 34, 44), (20, 22, 28), (248, 194, 72), "street_tech"),
        ("rook_boot_buckle.png", (36, 32, 34), (20, 18, 22), (222, 188, 92), "hazard"),
        ("rook_cape_hem_ember.png", (48, 48, 64), (26, 24, 38), (255, 174, 44), "asym_stripe"),
        ("rook_sleeve_patch.png", (52, 56, 74), (32, 34, 48), (246, 192, 68), "street_tech"),
        ("cassian_coat_navy_gold.png", (34, 58, 112), (20, 34, 72), (246, 204, 92), "filigree"),
        ("cassian_cape_filigree.png", (28, 44, 88), (16, 26, 58), (218, 232, 255), "filigree"),
        ("cassian_pauldron_silver.png", (184, 198, 224), (116, 130, 158), (246, 206, 98), "armor"),
        ("cassian_sash_royal.png", (218, 228, 248), (156, 172, 204), (242, 196, 82), "asym_stripe"),
        ("lise_dress_plaid.png", (158, 86, 74), (106, 52, 48), (242, 212, 156), "plaid"),
        ("lise_ribbon_gold.png", (236, 176, 68), (176, 116, 38), (255, 240, 196), "filigree"),
        ("sable_jacket_street.png", (134, 38, 52), (76, 20, 32), (248, 204, 88), "street_tech"),
        ("sable_bandana.png", (196, 54, 62), (124, 28, 38), (248, 236, 218), "hazard"),
        ("bram_stole_rune.png", (76, 72, 82), (48, 44, 54), (212, 178, 96), "filigree"),
        ("isolde_royal_cloak.png", (228, 224, 238), (172, 166, 196), (244, 196, 84), "filigree"),
        ("harrow_brigandine_red.png", (142, 42, 46), (84, 24, 30), (196, 202, 214), "armor"),
        ("harrow_pauldron_iron.png", (118, 124, 138), (68, 72, 84), (222, 74, 64), "armor"),
        ("harrow_cloak_tatter.png", (108, 32, 38), (58, 18, 24), (218, 168, 66), "asym_stripe"),
        ("inquisitor_robe_obsidian.png", (28, 30, 44), (16, 18, 28), (156, 206, 255), "filigree"),
        ("inquisitor_trim_silver.png", (176, 188, 210), (108, 120, 144), (144, 212, 255), "armor"),
        ("cloth_weave_dark.png", (48, 50, 62), (34, 36, 46), (120, 124, 142), "weave"),
        ("cloth_weave_ivory.png", (232, 226, 216), (198, 190, 180), (212, 186, 124), "weave"),
        ("leather_worn_straps.png", (96, 66, 48), (64, 42, 32), (212, 174, 88), "street_tech"),
        ("metal_brushed_gold.png", (234, 186, 74), (168, 122, 38), (255, 240, 176), "armor"),
        ("metal_forged_iron.png", (134, 142, 158), (82, 88, 102), (214, 224, 242), "armor"),
    ]
    for name, c1, c2, acc, pat in outfit_specs:
        generate_outfit_texture(name, c1, c2, acc, pat)

    # 4. Genshin / ZZZ Multi-Band Hair Textures (12)
    hair_specs = [
        ("hair_rook_black_gold.png", (32, 34, 48), (54, 46, 56), (168, 142, 92)),
        ("hair_rook_cinder_tip.png", (32, 34, 48), (196, 118, 36), (255, 216, 112)),
        ("hair_cassian_silver_blue.png", (88, 108, 152), (174, 198, 236), (240, 248, 255)),
        ("hair_lise_chestnut_warm.png", (118, 74, 54), (168, 112, 78), (248, 208, 162)),
        ("hair_sable_crimson_dark.png", (76, 24, 34), (164, 46, 62), (252, 162, 172)),
        ("hair_isolde_platinum_gold.png", (214, 198, 158), (244, 232, 196), (255, 252, 236)),
        ("hair_bram_ash_grey.png", (112, 114, 124), (162, 164, 172), (224, 228, 236)),
        ("hair_strand_dark.png", (28, 30, 40), (48, 50, 66), (138, 146, 176)),
        ("hair_strand_silver.png", (148, 156, 176), (206, 214, 232), (255, 255, 255)),
        ("hair_strand_copper.png", (148, 74, 44), (204, 114, 62), (255, 204, 148)),
        ("hair_fur_trim_white.png", (224, 226, 236), (244, 246, 252), (255, 255, 255)),
        ("hair_fur_trim_black.png", (26, 28, 36), (48, 50, 62), (118, 124, 148)),
    ]
    for name, rc, tc, hc in hair_specs:
        generate_hair_texture(name, rc, tc, hc)

    # 5. Weapons (12)
    weapon_specs = [
        ("spade_blade_mourner.png", (136, 146, 164), (208, 216, 232), (248, 192, 66), "blade"),
        ("spade_blade_overburn.png", (52, 46, 58), (248, 172, 46), (255, 224, 116), "blade"),
        ("spade_shaft_wrapped.png", (88, 62, 44), (58, 40, 28), (234, 178, 64), "wrap"),
        ("spade_gold_guard.png", (224, 176, 68), (156, 112, 34), (255, 236, 162), "blade"),
        ("estoc_blade_froststeel.png", (166, 192, 228), (236, 246, 255), (124, 196, 255), "blade"),
        ("estoc_hilt_filigree.png", (212, 176, 78), (138, 108, 44), (168, 216, 255), "wrap"),
        ("halberd_blade_harrow.png", (128, 134, 148), (196, 202, 216), (214, 58, 54), "blade"),
        ("halberd_shaft_iron.png", (62, 54, 58), (40, 34, 38), (186, 52, 52), "wrap"),
        ("inquisitor_blade_rune.png", (76, 82, 102), (164, 178, 206), (132, 214, 255), "blade"),
        ("lantern_glass_amber.png", (218, 128, 36), (144, 72, 20), (255, 234, 152), "glass"),
        ("lantern_cage_iron.png", (48, 52, 62), (28, 30, 38), (242, 186, 74), "wrap"),
        ("bell_bronze_engraved.png", (186, 144, 68), (118, 86, 36), (248, 214, 118), "blade"),
    ]
    for name, bc, ec, rc, md in weapon_specs:
        generate_weapon_texture(name, bc, ec, rc, md)

    # 6. World Surfaces (24)
    generate_cobble_variant("cobble_albedo.png", (98, 102, 114), (44, 46, 54))
    generate_cobble_variant("cobble_wet_puddle.png", (84, 92, 108), (38, 42, 52), puddle_amt=0.55)
    generate_cobble_variant("cobble_mossy.png", (92, 98, 104), (42, 46, 48), moss_amt=0.7)
    generate_world_surface("cottage_albedo.png", (196, 184, 166), (176, 164, 148), "cottage")
    generate_world_surface("cottage_door_carved.png", (102, 72, 52), (78, 54, 38), "wood")
    generate_world_surface("cottage_stained_glass.png", (180, 140, 210), (120, 160, 220), "stained_glass")
    generate_world_surface("roof_slate_albedo.png", (76, 86, 112), (56, 66, 88), "slate")
    generate_world_surface("roof_copper_patina.png", (78, 138, 128), (58, 108, 102), "slate")
    generate_world_surface("gravestone_albedo.png", (142, 146, 154), (118, 124, 132), "gravestone")
    generate_world_surface("gravestone_rune_glow.png", (128, 134, 146), (104, 110, 124), "rune_stone")
    generate_world_surface("grass_stylized_blade.png", (64, 128, 78), (48, 104, 62), "grass")
    generate_world_surface("marsh_mud_painted.png", (72, 64, 58), (52, 46, 44), "plaster")
    generate_world_surface("marsh_water_ripple.png", (48, 86, 108), (34, 64, 86), "plaster")
    generate_world_surface("timber_beam_dark.png", (78, 56, 42), (56, 40, 30), "wood")
    generate_world_surface("stone_wall_dressed.png", (134, 136, 146), (112, 114, 126), "slate")
    generate_world_surface("iron_fence_ornate.png", (52, 56, 68), (36, 38, 48), "slate")
    generate_world_surface("shrine_marble_cracked.png", (206, 206, 214), (176, 178, 192), "gravestone")
    generate_world_surface("shrine_gold_inlay.png", (166, 168, 182), (138, 142, 158), "rune_stone")
    generate_world_surface("parish_book_open.png", (98, 66, 44), (78, 52, 34), "book")
    generate_world_surface("brazier_embers.png", (248, 146, 42), (168, 52, 24), "rune_stone")
    generate_world_surface("crate_timber.png", (136, 98, 64), (106, 74, 48), "wood")
    generate_world_surface("barrel_ironband.png", (118, 84, 54), (94, 66, 42), "wood")
    generate_world_surface("bridge_planks.png", (112, 82, 56), (86, 62, 44), "wood")
    generate_world_surface("banner_harrow_torn.png", (148, 38, 44), (94, 24, 30), "rune_stone")

    # 7. Anime VFX (18)
    generate_gravefire_flipbook()
    generate_slash_arc("slash_arc_gold.png", (255, 244, 186), (248, 174, 44))
    generate_slash_arc("slash_arc_black_ember.png", (22, 18, 28), (252, 184, 48))
    generate_slash_arc("slash_arc_steel_blue.png", (226, 244, 255), (86, 166, 248))
    generate_radial_vfx("parry_spark_star.png", (255, 248, 210), (248, 186, 56), "star")
    generate_radial_vfx("hit_flash_halftone.png", (255, 252, 240), (248, 198, 78), "halftone")
    generate_radial_vfx("buried_hands_sigil.png", (252, 178, 46), (34, 28, 38), "ring")
    generate_radial_vfx("grave_echo_ripple.png", (252, 214, 108), (186, 146, 64), "ring")
    generate_radial_vfx("dodge_afterimage_mask.png", (156, 232, 255), (78, 168, 248), "glow")
    generate_radial_vfx("dust_puff_cel.png", (214, 208, 198), (168, 160, 152), "glow")
    generate_radial_vfx("rain_splash_ring.png", (214, 232, 248), (156, 188, 224), "ring")
    generate_radial_vfx("ember_mote_glow.png", (255, 224, 128), (248, 154, 38), "glow")
    generate_radial_vfx("boss_aura_ring.png", (118, 188, 255), (248, 184, 62), "ring")
    generate_radial_vfx("lockon_reticle_anime.png", (255, 212, 78), (248, 148, 42), "reticle")
    generate_radial_vfx("overburn_vignette.png", (236, 98, 34), (24, 16, 22), "vignette")
    generate_radial_vfx("wind_ribbon_streak.png", (236, 248, 255), (154, 214, 248), "star")
    generate_radial_vfx("telegraph_danger_slash.png", (255, 76, 64), (248, 186, 52), "star")
    generate_radial_vfx("impact_speedlines.png", (255, 246, 214), (248, 186, 64), "speedlines")

    print("Generated 116 stylized Genshin/ZZZ-inspired anime textures!")


if __name__ == "__main__":
    main()
