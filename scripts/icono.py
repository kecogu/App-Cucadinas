# Dibuja el icono de la app (1024x1024) al compilar en GitHub.
from PIL import Image, ImageDraw
S = 1024
im = Image.new("RGB", (S, S), (225, 115, 73))
d = ImageDraw.Draw(im)
m, L, seg, gap, w = 110, S - 220, 46, 30, 14
hilo = (255, 248, 240)
for lado in range(4):
    x = 0
    while x < L:
        a, b = x, min(x + seg, L)
        if lado == 0: d.line([(m + a, m), (m + b, m)], fill=hilo, width=w)
        if lado == 1: d.line([(S - m, m + a), (S - m, m + b)], fill=hilo, width=w)
        if lado == 2: d.line([(m + a, S - m), (m + b, S - m)], fill=hilo, width=w)
        if lado == 3: d.line([(m, m + a), (m, m + b)], fill=hilo, width=w)
        x += seg + gap
r, cy, cx = 110, S // 2, S // 2
for i, c in enumerate([(255, 250, 246), (141, 187, 184), (240, 179, 91)]):
    x = cx + (i - 1) * 260
    d.ellipse([x - r, cy - r, x + r, cy + r], fill=c)
im.save("Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
