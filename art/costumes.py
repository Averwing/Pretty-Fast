# Draws Zippy's holiday costumes from Textures/Zippy.tga. Run from the addon's folder: python3 art/costumes.py
# Needs Pillow and cairosvg. Every costume is a whole sheet of its own, and the game only loads the one being worn.
import io, sys
from PIL import Image, ImageChops, ImageDraw
import cairosvg

INK = "#24130f"
# Each pose: middle of the head, top of the head, width of the head (1 = flying pose), tilt. The rain pose (7) has an umbrella on top.
HEADS = {0: (128, 38, 1, 0), 1: (135, 38, 1, 9), 2: (122, 52, .86, -6), 3: (128, 38, 1, 0), 4: (128, 34, .9, 0), 5: (128, 32, .87, 0),
         6: (128, 34, .9, 0), 8: (128, 34, .9, 0), 9: (128, 34, .9, 0), 10: (128, 34, .9, 0), 11: (71, 94, .73, 0), 12: (70, 94, .73, 0),
         13: (78, 94, .73, 0)}

def p(d, fill, w=5): return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def l(d, color, w=4): return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def c(x, y, r, fill, w=4): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{INK}" stroke-width="{w}"/>'
def band(half, drop, thick, fill):     # a strip that follows the curve of the head
    return p(f"M{-half},{drop} Q0,{-drop*.62} {half},{drop} L{half-3},{drop+thick} Q0,{-drop*.62+thick} {-half+3},{drop+thick} Z", fill)
def flower(x, y, r, petal, heart="#ffd23f"):
    import math
    s = ""
    for i in range(5):
        a = math.radians(i * 72 - 90)
        s += c(round(x + math.cos(a) * r * .75, 1), round(y + math.sin(a) * r * .75, 1), r * .62, petal, 3)
    return s + f'<circle cx="{x}" cy="{y}" r="{r*.55}" fill="{heart}"/>'
def heart(x, y, s, fill):
    return p(f"M{x},{y+9*s} C{x-16*s},{y-2*s} {x-9*s},{y-13*s} {x},{y-5*s} C{x+9*s},{y-13*s} {x+16*s},{y-2*s} {x},{y+9*s} Z", fill, 4)

# name: (scarf, darker scarf, drawing). 0,0 is the top of the head; there is room for 35 above it.
COSTUMES = {
    "Santa": ("#2f9e4f", "#1f7a3c",
        p("M-40,8 C-34,-22 -10,-34 14,-30 C36,-27 52,-14 58,4 C44,-6 36,-6 34,-4 L40,8 Q0,-10 -40,8 Z", "#d92f2f")
        + l("M-22,-10 C-14,-20 -4,-23 6,-23", "#f26a5e") + band(47, 13, 13, "#ffffff") + c(59, 7, 9, "#ffffff")),
    "Lantern": ("#f2b632", "#cf8f1c",
        '<g transform="translate(0 3)">' + l("M0,-24 L0,-33", INK, 9) + l("M0,-25 L0,-32", "#ffd23f", 4)
        + p("M-20,2 C-42,-4 -42,-18 -20,-23 L20,-23 C42,-18 42,-4 20,2 Z", "#e0322f") + l("M-14,-20 C-24,-14 -24,-6 -14,0", "#a81d24", 3)
        + l("M14,-20 C24,-14 24,-6 14,0", "#a81d24", 3) + l("M0,-20 L0,0", "#a81d24", 3)
        + p("M-20,-27 L20,-27 L20,-21 L-20,-21 Z", "#ffd23f", 4) + p("M-24,0 Q0,-6 24,0 L24,8 Q0,2 -24,8 Z", "#ffd23f", 4)
        + l("M-34,-4 L-40,10", INK, 7) + l("M34,-4 L40,10", INK, 7) + l("M-34,-4 L-40,10", "#ffd23f", 3) + l("M34,-4 L40,10", "#ffd23f", 3) + "</g>"),
    "Hearts": ("#f0609e", "#cb3f7d",
        l("M-20,2 C-22,-8 -28,-8 -28,-16", INK, 7) + l("M20,2 C22,-8 28,-8 28,-16", INK, 7)
        + band(46, 12, 8, "#f0609e") + heart(-29, -19, 1.15, "#ff3d6e") + heart(29, -19, 1.15, "#ff3d6e")),
    "Bunny": ("#b48be8", "#8f64c9",
        p("M-12,4 C-36,-4 -40,-32 -25,-34 C-10,-34 -4,-12 -4,2 Z", "#ffffff") + p("M-15,-2 C-29,-8 -31,-26 -24,-27 C-16,-26 -11,-12 -11,-3 Z", "#ffa9c9", 0)
        + p("M4,2 C2,-20 10,-34 24,-34 C38,-33 50,-18 48,-4 C42,-12 34,-14 28,-14 C24,-10 18,-2 14,4 Z", "#ffffff")
        + p("M10,-3 C10,-18 16,-27 24,-27 C30,-26 34,-22 36,-18 C26,-20 20,-12 15,-2 Z", "#ffa9c9", 0)
        + band(44, 12, 7, "#ffe27a") + flower(34, 6, 8, "#ffffff")),
    "Beanie": ("#3f8fe0", "#2b6cb5",
        p("M-46,14 C-42,-12 -20,-20 0,-20 C20,-20 42,-12 46,14 Q0,-8 -46,14 Z", "#ffd23f")
        + p("M-18,1 C-18,-10 -10,-18 0,-20 C-22,-20 -40,-10 -46,14 Q-32,6 -18,1 Z", "#e8453c", 4)
        + p("M18,1 C18,-10 10,-18 0,-20 C22,-20 40,-10 46,14 Q32,6 18,1 Z", "#3f8fe0", 4) + band(48, 15, 7, "#4cc06a")
        + l("M0,-20 L0,-28", INK, 6) + p("M0,-28 C-10,-36 -28,-34 -28,-28 C-28,-23 -10,-23 0,-28 Z", "#ff7bb0", 4)
        + p("M0,-28 C10,-36 28,-34 28,-28 C28,-23 10,-23 0,-28 Z", "#7be0c3", 4) + c(0, -28, 3.5, "#ffffff", 3)),
    "Flowers": ("#ff8c2e", "#d9661a",
        p("M-9,0 C-20,-14 -8,-20 -8,-33 C4,-28 4,-22 6,-18 C8,-22 9,-24 9,-28 C20,-16 16,-6 9,0 Z", "#ff7a1f")
        + p("M-4,0 C-9,-9 -1,-12 0,-20 C8,-12 9,-6 5,0 Z", "#ffd23f", 0)
        + band(46, 13, 7, "#3f9e4f") + flower(-37, 10, 9, "#ff6fa5") + flower(-20, 2, 9, "#fff2a8", "#ff8c2e") + flower(0, -1, 10, "#ff5a4f")
        + flower(20, 2, 9, "#fff2a8", "#ff8c2e") + flower(37, 10, 9, "#b48be8")),
    "Pirate": ("#3a3f55", "#272b3d",
        '<g transform="translate(0 4)">' + p("M-56,12 C-50,-14 -26,-32 0,-32 C26,-32 50,-14 56,12 C36,-2 18,-5 0,-5 C-18,-5 -36,-2 -56,12 Z", "#2c3046")
        + l("M-49,3 C-40,-14 -22,-25 0,-25 C22,-25 40,-14 49,3", "#ffd23f", 3)
        + l("M-10,-9 L10,-15 M10,-9 L-10,-15", "#ffffff", 4) + '<circle cx="0" cy="-15" r="6.5" fill="#ffffff"/><circle cx="-2.4" cy="-15" r="1.6" fill="#24130f"/><circle cx="2.4" cy="-15" r="1.6" fill="#24130f"/></g>'),
    "Brewer": ("#4a90d9", "#326fb0",
        p("M20,-10 C28,-34 44,-36 52,-30 C52,-18 40,-8 28,-4 Z", "#f4f0e4", 4) + l("M26,-9 C32,-20 40,-26 46,-28", "#c9bfa5", 3)
        + p("M-32,4 C-32,-22 -20,-32 -10,-28 C-4,-24 4,-24 10,-28 C22,-32 32,-20 32,4 Q0,-8 -32,4 Z", "#3c8a45")
        + p("M-32,-3 Q0,-15 32,-3 L32,5 Q0,-7 -32,5 Z", "#ffd23f", 4) + p("M-54,13 Q0,-16 54,13 Q50,20 44,18 Q0,2 -44,18 Q-50,20 -54,13 Z", "#2f7038")),
    "Witch": ("#ff8c2e", "#d9661a",
        p("M-28,4 C-20,-10 -14,-24 -2,-32 C10,-36 30,-32 38,-20 C28,-23 22,-22 18,-20 C22,-12 26,-4 28,4 Q0,-8 -28,4 Z", "#6a3fa0")
        + l("M-10,-12 C-6,-20 0,-25 6,-27", "#9468cc", 4) + p("M-26,-3 Q0,-14 26,-3 L29,6 Q0,-6 -29,6 Z", "#ff8c2e", 4)
        + p("M-6,-9 L6,-9 L6,1 L-6,1 Z", "#ffd23f", 3) + p("M-60,14 Q0,-16 60,14 Q52,21 44,18 Q0,2 -44,18 Q-52,21 -60,14 Z", "#55308a")),
    "Harvest": ("#c9742c", "#a1571c",
        p("M-28,4 L-23,-30 Q0,-36 23,-30 L28,4 Q0,-8 -28,4 Z", "#7a4a2a") + l("M-16,-26 L-18,-12", "#9c6a42", 4)
        + p("M-27,-5 Q0,-15 27,-5 L29,6 Q0,-6 -29,6 Z", "#e0a030", 4) + p("M-8,-12 L8,-12 L8,2 L-8,2 Z", "#ffd23f", 4) + p("M-3,-8 L3,-8 L3,-2 L-3,-2 Z", "#7a4a2a", 0)
        + p("M-54,13 Q0,-16 54,13 Q50,20 44,18 Q0,2 -44,18 Q-50,20 -54,13 Z", "#6a3f22")
        + p("M34,6 C26,-4 30,-14 40,-18 C50,-12 50,-2 42,6 Z", "#e8552c", 3.5) + l("M39,8 L40,-10", INK, 2)),
}
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))

def bare(sheet):        # without the feathers on top of the head: what sticks out above it goes
    out = sheet.copy()
    for pose, (cx, top, s, tilt) in HEADS.items():
        x0, y0 = pose % 4 * 256, pose // 4 * 256
        big = Image.new("L", (1024, 1024), 0)
        r = 68 * s
        ImageDraw.Draw(big).rectangle([(cx - 46 * s) * 4, 0, (cx + 50 * s) * 4, (top + 22 * s) * 4], fill=255)
        ImageDraw.Draw(big).ellipse([(cx - r) * 4, top * 4, (cx + r) * 4, (top + 2 * r) * 4], fill=0)
        gone = big.resize((256, 256), Image.LANCZOS)
        cell = out.crop((x0, y0, x0 + 256, y0 + 256))
        px = cell.load()
        for y in range(top + 22):        # and the little bit of them that lies over the edge
            for x in range(cx - 45, cx + 50):
                r, g, b, a = px[x, y]
                if r > 50 and g < r * .5 and b > r * .45: px[x, y] = rgb(INK) + (a,)
        cell.putalpha(ImageChops.multiply(cell.getchannel("A"), ImageChops.invert(gone)))
        out.paste(cell, (x0, y0))
    return out

def scarf(sheet, light, dark):
    px = sheet.load()
    light, dark = rgb(light), rgb(dark)
    for y in range(1024):
        for x in range(1024):
            r, g, b, a = px[x, y]
            if a and r > 60 and g < r * .33 and b < r * .33 and not (x > 940 and y < 150):      # not the stop sign
                new, k = (light, r / 212) if r > 196 or abs(g - b) < 3 and r < 170 else (dark, r / 181)
                px[x, y] = tuple(min(255, round(v * k)) for v in new) + (a,)

def main(folder="Textures"):
    plain = Image.open("Textures/Zippy.tga").convert("RGBA")
    head = bare(plain)
    for name, (light, dark, art) in COSTUMES.items():
        sheet = head.copy()
        scarf(sheet, light, dark)
        for pose, (cx, top, s, tilt) in HEADS.items():
            svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">'
                   f'<g transform="rotate({tilt} {cx} {top + 66 * s}) translate({cx} {top}) scale({s})">{art}</g></svg>')
            hat = Image.open(io.BytesIO(cairosvg.svg2png(svg.encode(), output_width=1024))).convert("RGBA").resize((256, 256), Image.LANCZOS)
            sheet.alpha_composite(hat, (pose % 4 * 256, pose // 4 * 256))
        sheet.save(f"{folder}/Zippy{name}.tga")

if __name__ == "__main__": main(*sys.argv[1:])
