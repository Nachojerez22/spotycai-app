# Genera las piezas del logo (antifaz de carnaval con un "play" en un ojo).
# Los PNG (iconos de Android y assets/images/logo_mark.png) se renderizan desde
# estos SVG con un navegador (Chromium) a cada tamaño.
MASK = ("M16,36 C24,37 30,38 38,40 C44,41.5 49,44 54,44 C59,44 64,41.5 70,40 "
        "C78,38 84,37 92,36 C90,50 82,66 70,67 C62,68 58,62 54,62 "
        "C50,62 46,68 38,67 C26,66 18,50 16,36 Z")
EYE_L = "M29,50.5 C32.5,45.5 40,45.5 44.5,51 C40,55.5 32.5,55.5 29,50.5 Z"
PLAY = "M63,45 L77,52.5 L63,60 Z"
STREAMER = "M30,30 C34,22 42,24 40,30 C38,36 46,38 50,30 C53,24 60,22 62,28"

def mark(scale=0.8, gold="url(#gold)", confetti=True, streamer=True):
    t = f"translate(54 54) scale({scale}) translate(-54 -46)"
    parts = [f'<g transform="{t}">']
    if streamer:
        parts.append(f'<path d="{STREAMER}" fill="none" stroke="#2BB3B1" stroke-width="3.2" stroke-linecap="round"/>')
    parts.append(f'<path d="{MASK} {EYE_L} {PLAY}" fill="{gold}" fill-rule="evenodd" stroke="{gold}" stroke-width="1.2" stroke-linejoin="round"/>')
    if confetti:
        parts += ['<circle cx="74" cy="26" r="3" fill="#E8508A"/>',
                  '<circle cx="84" cy="74" r="2.6" fill="#2BB3B1"/>',
                  '<circle cx="24" cy="72" r="2.4" fill="#FFF4E0"/>',
                  '<rect x="82" y="44" width="5" height="3" rx="1" transform="rotate(30 84 45)" fill="#FFF4E0"/>',
                  '<rect x="20" y="28" width="5" height="3" rx="1" transform="rotate(-25 22 29)" fill="#F2B33D"/>']
    parts.append('</g>')
    return "\n".join(parts)

DEFS = '''<defs>
<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#E0483B"/><stop offset="0.55" stop-color="#A8243F"/><stop offset="1" stop-color="#3A1A4F"/>
</linearGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#FFD66B"/><stop offset="1" stop-color="#F2A12E"/>
</linearGradient>
</defs>'''

def full_icon(rounded=True):
    r = 24 if rounded else 0
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108">{DEFS}
<rect width="108" height="108" rx="{r}" fill="url(#bg)"/>
{mark(1.0)}
</svg>'''

def background():
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108">{DEFS}<rect width="108" height="108" fill="url(#bg)"/></svg>'

def foreground():
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108">{DEFS}{mark(0.86)}</svg>'

def monochrome():
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108">{mark(0.86, gold="#FFFFFF", confetti=False, streamer=False)}</svg>'

def mark_only():
    # Para usar dentro de la app (sin fondo).
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="10 22 88 70">{DEFS}{mark(1.0)}</svg>'

if __name__ == "__main__":
    for name, fn in [("icon", full_icon), ("background", background), ("foreground", foreground),
                     ("monochrome", monochrome), ("mark", mark_only)]:
        open(f"{name}.svg", "w").write(fn())
    print(MASK, EYE_L, PLAY, sep="\n")
