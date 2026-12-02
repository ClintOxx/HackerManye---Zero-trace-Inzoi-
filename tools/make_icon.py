# Draws the HackerManye phone-app icon (original art).
# Usage: python tools/make_icon.py <out.png> [size]
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

out = sys.argv[1]
size = int(sys.argv[2]) if len(sys.argv) > 2 else 256
S = 1024  # draw big, scale down

def rounded_mask(s, r):
    m = Image.new("L", (s, s), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, s - 1, s - 1], r, fill=255)
    return m

# Background: vertical gradient deep violet -> near black.
bg = Image.new("RGB", (S, S))
px = bg.load()
for y in range(S):
    t = y / (S - 1)
    r = int(38 * (1 - t) + 6 * t)
    g = int(10 * (1 - t) + 4 * t)
    b = int(70 * (1 - t) + 18 * t)
    for x in range(S):
        px[x, y] = (r, g, b)

d = ImageDraw.Draw(bg)

# Sun: a magenta-orange disc with horizontal cut lines, behind the horizon.
horizon = int(S * 0.62)
sun = Image.new("RGB", (S, S), (0, 0, 0))
sm = Image.new("L", (S, S), 0)
sd = ImageDraw.Draw(sm)
cx, cy, rad = S // 2, horizon - 30, int(S * 0.27)
sd.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=255)
for i in range(6):
    yy = cy + int(rad * 0.15) + i * 34
    sd.rectangle([0, yy, S, yy + 8 + i * 3], fill=0)
sd.rectangle([0, horizon, S, S], fill=0)
sp = sun.load()
for y in range(cy - rad, horizon):
    t = (y - (cy - rad)) / (2 * rad)
    col = (int(255), int(70 + 120 * t), int(200 - 150 * t))
    for x in range(cx - rad, cx + rad):
        sp[x, y] = col
bg.paste(sun, (0, 0), sm)

# Neon grid floor.
grid = Image.new("RGB", (S, S), (0, 0, 0))
gd = ImageDraw.Draw(grid)
cyan = (0, 240, 255)
mag = (255, 40, 200)
gd.line([0, horizon, S, horizon], fill=mag, width=10)
for i in range(-12, 13):
    x_far = S / 2 + i * 40
    x_near = S / 2 + i * 260
    gd.line([x_far, horizon, x_near, S], fill=mag, width=6)
y = horizon
step = 16
while y < S:
    gd.line([0, y, S, y], fill=mag, width=6)
    step *= 1.45
    y += int(step)
glow = grid.filter(ImageFilter.GaussianBlur(14))
bg = ImageChops.add(bg, glow)
bg = ImageChops.add(bg, grid)

# Terminal prompt ">_" with a chromatic glitch split.
def prompt_layer(color, dx):
    lay = Image.new("RGB", (S, S), (0, 0, 0))
    ld = ImageDraw.Draw(lay)
    w = 46
    x0, y0 = 250 + dx, 230
    ld.line([x0, y0, x0 + 170, y0 + 150], fill=color, width=w)
    ld.line([x0 + 170, y0 + 150, x0, y0 + 300], fill=color, width=w)
    ld.rectangle([x0 + 240, y0 + 270, x0 + 500, y0 + 270 + w], fill=color)
    return lay

red = prompt_layer((255, 30, 120), -16)
blue = prompt_layer((0, 200, 255), 16)
white = prompt_layer((230, 255, 255), 0)
for lay, blur in ((red, 0), (blue, 0)):
    bg = ImageChops.screen(bg, lay)
bg = ImageChops.screen(bg, white.filter(ImageFilter.GaussianBlur(22)))
bg = ImageChops.screen(bg, white)

# Glitch: shift a few horizontal slices.
for (y0, h, dx) in ((300, 26, 38), (420, 14, -30), (560, 20, 24)):
    band = bg.crop((0, y0, S, y0 + h))
    bg.paste(band, (dx, y0))

# Scanlines.
sl = Image.new("L", (S, S), 255)
sld = ImageDraw.Draw(sl)
for yy in range(0, S, 8):
    sld.rectangle([0, yy, S, yy + 2], fill=200)
bg = Image.composite(bg, Image.new("RGB", (S, S), (0, 0, 0)), sl)

# Rounded corners + thin cyan rim.
rim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(rim).rounded_rectangle([6, 6, S - 7, S - 7], 200, outline=cyan + (255,), width=12)
img = bg.convert("RGBA")
img = Image.alpha_composite(img, rim)
img.putalpha(ImageChops.multiply(img.getchannel("A"), rounded_mask(S, 206)))
img.resize((size, size), Image.LANCZOS).save(out)
print("wrote", out)
