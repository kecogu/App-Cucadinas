# Crea el icono de la app (1024x1024) a partir del logo de Cucadinas (scripts/logo.b64).
import base64, io
from PIL import Image

with open("scripts/logo.b64") as f:
    datos = base64.b64decode(f.read())
im = Image.open(io.BytesIO(datos)).convert("RGB")
if im.size != (1024, 1024):
    im = im.resize((1024, 1024), Image.LANCZOS)
im.save("Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
print("Icono creado", im.size)
