# Crea el icono de la app (1024x1024) con el logo de Cucadinas sobre el beige de la marca.
# El logo está guardado en texto (base64) en scripts/logo/logo_1.b64 ... logo_6.b64.
import base64, glob, io, re
from PIL import Image

partes = sorted(glob.glob("scripts/logo/logo_*.b64"), key=lambda p: int(re.search(r"logo_(\d+)", p).group(1)))
datos = base64.b64decode("".join(open(p).read() for p in partes))
logo = Image.open(io.BytesIO(datos)).convert("RGB")

S = 1024
icono = Image.new("RGB", (S, S), (240, 232, 225))
icono.paste(logo, ((S - logo.width) // 2, (S - logo.height) // 2))
icono.save("Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
print("Icono creado", icono.size)

# Logo pequeño para dentro de la app: el mismo logo con el fondo beige transparente.
import os
fondo = (240, 232, 225)
rgba = Image.open(io.BytesIO(datos)).convert("RGBA")
pix = rgba.load()
for y in range(rgba.height):
    for x in range(rgba.width):
        r, g, b, a = pix[x, y]
        d = max(abs(r - fondo[0]), abs(g - fondo[1]), abs(b - fondo[2]))
        if d < 40:
            # cuanto más se parece al beige, más transparente (bordes suaves)
            alfa = 0 if d < 12 else int(255 * (d - 12) / 28)
            pix[x, y] = (r, g, b, alfa)
os.makedirs("Resources/Assets.xcassets/Logo.imageset", exist_ok=True)
rgba.save("Resources/Assets.xcassets/Logo.imageset/logo.png")
print("Logo pequeño creado", rgba.size)
