"""Fondo de los créditos: la ciudad de noche de assets/ui/menu/nash.png, muy desenfocada y oscurecida
(así tampoco se leen los textos del mockup que trae dibujados). Salida: assets/ui/menu/credits_bg.jpg (1280x720).

    python Tools/make_credits_bg.py [--src assets/ui/menu/nash.png] [--blur 16] [--dark 0.38]
"""
import argparse
import cv2
import numpy as np
from PIL import Image, ImageFilter, ImageEnhance

p = argparse.ArgumentParser()
p.add_argument("--src", default="assets/ui/menu/nash.png")
p.add_argument("--dst", default="assets/ui/menu/credits_bg.jpg")
p.add_argument("--blur", type=float, default=22)
p.add_argument("--dark", type=float, default=0.38)
a = p.parse_args()
img = Image.open(a.src).convert("RGB").resize((1280, 720), Image.LANCZOS)
# Se borra lo que el mockup trae dibujado (logo, menú, reloj, pie y cinta de noticias) rellenando desde el entorno.
mask = np.zeros((720, 1280), np.uint8)
for x0, y0, x1, y1 in [(30, 30, 400, 300), (30, 330, 300, 590), (960, 40, 1260, 100), (0, 600, 1280, 720)]:
    mask[y0:y1, x0:x1] = 255
filled = cv2.inpaint(cv2.cvtColor(np.array(img), cv2.COLOR_RGB2BGR), mask, 9, cv2.INPAINT_TELEA)
img = Image.fromarray(cv2.cvtColor(filled, cv2.COLOR_BGR2RGB))
img = img.filter(ImageFilter.GaussianBlur(a.blur))
img = ImageEnhance.Brightness(img).enhance(a.dark)
img = ImageEnhance.Color(img).enhance(0.8)
img.save(a.dst, quality=88)
print(a.dst)
