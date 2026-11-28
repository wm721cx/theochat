"""Top-down layout previews of the generated map (surface + underground)."""
import json, sys
from PIL import Image, ImageDraw, ImageFont

parts = json.load(open("build/parts.json"))
X0, X1, Z0, Z1 = -430, 310, -180, 340
S = 2.2  # px per stud

def proj(x, z):
    return ((x - X0) * S, (z - Z0) * S)

def footprint(p):
    sx, sy, sz = p["s"]; x, y, z = p["p"]; r = p["r"]
    pts = []
    for dx, dz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        lx, lz = dx * sx / 2, dz * sz / 2
        if p["sh"] in ("Cylinder",):
            # vertical cylinders are rotated 90deg about Z: footprint is diameter x diameter
            pass
        wx = x + r[0] * lx + r[2] * lz
        wz = z + r[6] * lx + r[8] * lz
        pts.append(proj(wx, wz))
    return pts

def top(p):
    return p["p"][1] + p["s"][1] / 2

def render(name, pred, title):
    img = Image.new("RGB", (int((X1 - X0) * S), int((Z1 - Z0) * S)), (30, 34, 42))
    d = ImageDraw.Draw(img)
    sel = [p for p in parts if pred(p) and p["t"] < 0.98]
    sel.sort(key=top)
    for p in sel:
        c = tuple(p["c"])
        if p["t"] > 0.3:
            c = tuple(int(v * 0.6 + 40) for v in c)
        if p["sh"] == "Ball":
            x, z = p["p"][0], p["p"][2]; rr = p["s"][0] / 2
            a, b = proj(x - rr, z - rr); e, f = proj(x + rr, z + rr)
            d.ellipse([a, b, e, f], fill=c)
        else:
            d.polygon(footprint(p), fill=c)
    # zones + markers
    for p in parts:
        if "Zones" in p["path"] and pred(p):
            d.polygon(footprint(p), outline=(255, 80, 80))
        if "Markers" in p["path"] and pred(p):
            x, y = proj(p["p"][0], p["p"][2])
            d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(255, 0, 255))
    d.text((10, 10), title, fill=(255, 255, 255))
    img.save(name)
    print("saved", name, len(sel), "parts")

render("art/map_topdown_surface.png", lambda p: top(p) > -3 and p["p"][1] < 60 and "Roof" not in p["n"] and "Ceiling" not in p["n"], "ALIEN LAB - surface (roofs hidden)")
render("art/map_topdown_underground.png", lambda p: p["p"][1] < -5 and "Ceiling" not in p["n"], "ALIEN LAB - sewer + secret lab (ceilings hidden)")
