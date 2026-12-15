"""Lanternfall images: every icon, badge and thumbnail is drawn here as SVG and rendered to PNG (original art).
Palette and style follow design/art-direction.md (warm lantern light vs cold blue fog, 3 px ink outlines, chunky shapes).
Run: python3 gen_images.py <outdir>   (needs cairosvg; thumbnails use the OFL font Lilita One if installed)."""
import os, sys, math, random
import cairosvg

OUT = sys.argv[1] if len(sys.argv) > 1 else "out/images"
os.makedirs(OUT, exist_ok=True)
INK = "#1A1226"
P = dict(fogDeep="#0E1630", fogMid="#1F2D57", fogLight="#3B4F8A", fogMist="#6E86C4", fogGlow="#BFD4FF",
         lampCore="#FFF4C7", lampGlow="#FFD35C", lampAmber="#FFA62B", lampEmber="#E86A1F",
         grass="#7CC44E", grassMid="#4E9A3A", stone="#C9C1B4", stoneDark="#8E867A", wood="#8A5A34", woodDark="#5E3A1E",
         roof="#C2452D", plaster="#F4E6C8", bronze="#B07A3A", iron="#7E8794", ironDark="#4C5360",
         ice="#8FD3FF", iceLight="#E3F6FF", iceDark="#2F8FE0", gold="#F2B630", goldLight="#FFE27A", goldDark="#A8701A")

def svg(w, h, body, defs=""):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{defs}</defs>{body}</svg>'

def save(name, s, w, h):
    cairosvg.svg2png(bytestring=s.encode(), write_to=os.path.join(OUT, name + ".png"), output_width=w, output_height=h)

def st(w=7): return f'stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'
GLOW = '''<radialGradient id="glow"><stop offset="0" stop-color="#FFF4C7" stop-opacity=".95"/><stop offset=".35" stop-color="#FFD35C" stop-opacity=".55"/><stop offset="1" stop-color="#FFA62B" stop-opacity="0"/></radialGradient>
<radialGradient id="iceglow"><stop offset="0" stop-color="#E3F6FF" stop-opacity=".95"/><stop offset=".4" stop-color="#8FD3FF" stop-opacity=".5"/><stop offset="1" stop-color="#2F8FE0" stop-opacity="0"/></radialGradient>
<radialGradient id="fogbody" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="#6E86C4"/><stop offset="1" stop-color="#1F2D57"/></radialGradient>
<linearGradient id="stoneg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#DCD5C8"/><stop offset="1" stop-color="#A69E90"/></linearGradient>
<linearGradient id="woodg" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#A06A3E"/><stop offset="1" stop-color="#734626"/></linearGradient>
<linearGradient id="crys" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#E3F6FF"/><stop offset=".5" stop-color="#8FD3FF"/><stop offset="1" stop-color="#2F8FE0"/></linearGradient>
<linearGradient id="goldg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE27A"/><stop offset="1" stop-color="#E09A20"/></linearGradient>
<linearGradient id="ironbody" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5D6573"/><stop offset="1" stop-color="#2E333D"/></linearGradient>'''

def shadow(cx, cy, rx, ry=None): return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry or rx * 0.22}" fill="{INK}" opacity=".28"/>'
def lantern(cx, cy, s=1.0, glow=True, flame="#FFD35C"):
    g = f'<circle cx="{cx}" cy="{cy}" r="{46 * s}" fill="url(#glow)"/>' if glow else ""
    return g + (f'<path d="M{cx - 9 * s} {cy - 13 * s} h{18 * s} l{4 * s} {6 * s} v{16 * s} l-{4 * s} {6 * s} h-{18 * s} l-{4 * s} -{6 * s} v-{16 * s} z" fill="{P["lampCore"]}" {st(5 * s)}/>'
                f'<path d="M{cx} {cy + 7 * s} q-{6 * s} -{6 * s} 0 -{15 * s} q{6 * s} {9 * s} 0 {15 * s} z" fill="{flame}"/>'
                f'<path d="M{cx - 11 * s} {cy - 14 * s} q{11 * s} -{12 * s} {22 * s} 0" fill="{P["goldDark"]}" {st(5 * s)}/>')
def stone_base(cx, y, w, h):
    x0, x1, xt0, xt1 = cx - w / 2, cx + w / 2, cx - w * 0.38, cx + w * 0.38
    brick = "".join(f'<path d="M{cx - w * 0.3 + i * w * 0.2} {y - h * 0.55} v{h * 0.22}" stroke="{P["stoneDark"]}" stroke-width="4"/>' for i in range(4))
    return (f'<path d="M{x0} {y} L{xt0} {y - h} L{xt1} {y - h} L{x1} {y} Z" fill="url(#stoneg)" {st()}/>'
            f'<path d="M{cx - w * 0.43} {y - h * 0.5} H{cx + w * 0.43}" stroke="{P["stoneDark"]}" stroke-width="4"/>' + brick)

# ---------------- towers (256) ----------------
def tower_marksman():
    b = shadow(128, 236, 84)
    b += stone_base(128, 234, 150, 62)
    b += f'<path d="M86 174 L98 74 L158 74 L170 174 Z" fill="url(#woodg)" {st()}/>'
    b += f'<path d="M100 150 L156 98 M100 98 L156 150" stroke="{P["woodDark"]}" stroke-width="7"/>'
    b += f'<rect x="78" y="58" width="100" height="22" rx="5" fill="{P["wood"]}" {st()}/>'
    b += f'<path d="M72 60 L128 16 L184 60 Z" fill="{P["roof"]}" {st()}/>'
    b += lantern(128, 44, 0.8, glow=True)
    # big crossbow emblem
    b += f'<path d="M40 126 Q128 70 216 126" fill="none" stroke="{P["woodDark"]}" stroke-width="16" stroke-linecap="round"/>'
    b += f'<path d="M40 126 Q128 70 216 126" fill="none" stroke="{P["bronze"]}" stroke-width="7" stroke-linecap="round"/>'
    b += f'<path d="M44 128 L128 150 L212 128" fill="none" stroke="{P["plaster"]}" stroke-width="4"/>'
    b += f'<path d="M128 196 L128 92" stroke="{INK}" stroke-width="12" stroke-linecap="round"/><path d="M128 196 L128 92" stroke="{P["stone"]}" stroke-width="6" stroke-linecap="round"/>'
    b += f'<path d="M128 70 L116 98 L140 98 Z" fill="{P["lampGlow"]}" {st(5)}/>'
    return b
def tower_rapid():
    b = shadow(128, 236, 86) + stone_base(128, 234, 160, 70)
    b += f'<path d="M80 166 L90 96 L166 96 L176 166 Z" fill="url(#woodg)" {st()}/>'
    for x in (100, 128, 156): b += f'<rect x="{x - 7}" y="112" width="14" height="26" rx="3" fill="{P["woodDark"]}"/>'
    b += f'<path d="M72 98 L84 76 L172 76 L184 98 Z" fill="{P["wood"]}" {st()}/>'
    b += f'<path d="M80 78 L80 62 L96 62 L96 72 L112 72 L112 62 L144 62 L144 72 L160 72 L160 62 L176 62 L176 78 Z" fill="{P["stone"]}" {st(6)}/>'
    b += lantern(128, 138, 0.6, glow=False)
    for ang in (-32, 0, 32):  # volley of three arrows
        a = math.radians(ang - 90); ox, oy = 128 + 70 * math.cos(a), 150 + 70 * math.sin(a); x2, y2 = 128 + 118 * math.cos(a), 150 + 118 * math.sin(a)
        b += f'<path d="M{ox:.1f} {oy:.1f} L{x2:.1f} {y2:.1f}" stroke="{INK}" stroke-width="11" stroke-linecap="round"/><path d="M{ox:.1f} {oy:.1f} L{x2:.1f} {y2:.1f}" stroke="{P["plaster"]}" stroke-width="5" stroke-linecap="round"/>'
        b += f'<path d="M{ox:.1f} {oy:.1f} l{-8 * math.cos(a) - 7 * math.sin(a):.1f} {-8 * math.sin(a) + 7 * math.cos(a):.1f} M{ox:.1f} {oy:.1f} l{-8 * math.cos(a) + 7 * math.sin(a):.1f} {-8 * math.sin(a) - 7 * math.cos(a):.1f}" stroke="{P["roof"]}" stroke-width="5" stroke-linecap="round"/>'
        hx, hy = 128 + 130 * math.cos(a), 150 + 130 * math.sin(a); px, py = -math.sin(a), math.cos(a)
        b += f'<path d="M{hx:.1f} {hy:.1f} L{x2 + 10 * px:.1f} {y2 + 10 * py:.1f} L{x2 - 10 * px:.1f} {y2 - 10 * py:.1f} Z" fill="{P["lampGlow"]}" {st(5)}/>'
    return b
def bombard(cx, cy, ang, length, r):
    a = math.radians(ang)
    return (f'<g transform="translate({cx} {cy}) rotate({ang})"><rect x="-{r}" y="-{length}" width="{2 * r}" height="{length}" rx="{r * 0.4}" fill="url(#ironbody)" {st()}/>'
            f'<rect x="-{r + 6}" y="-{length + 6}" width="{2 * r + 12}" height="18" rx="6" fill="{P["ironDark"]}" {st()}/>'
            f'<rect x="-{r + 3}" y="-{length * 0.55}" width="{2 * r + 6}" height="12" rx="4" fill="{P["bronze"]}" {st(5)}/></g>')
def tower_demolisher():
    b = shadow(128, 238, 96) + stone_base(128, 236, 190, 70)
    b += f'<path d="M58 168 Q128 128 198 168 Z" fill="{P["stone"]}" {st()}/>'
    b += bombard(128, 160, 28, 118, 30)
    b += f'<circle cx="128" cy="160" r="28" fill="{P["wood"]}" {st()}/><circle cx="128" cy="160" r="9" fill="{P["ironDark"]}" {st(5)}/>'
    b += f'<circle cx="203" cy="48" r="30" fill="url(#glow)"/><circle cx="200" cy="50" r="14" fill="{P["lampEmber"]}" {st(5)}/>'
    b += lantern(58, 132, 0.65)
    return b
def tower_cluster():
    b = shadow(128, 238, 96) + stone_base(128, 236, 186, 64)
    b += f'<path d="M64 174 L80 150 L176 150 L192 174 Z" fill="{P["wood"]}" {st()}/>'
    for dx, ang in ((-30, -12), (0, 4), (30, 20)): b += bombard(128 + dx, 160, ang, 84, 15)
    for x, y, r in ((70, 36, 13), (126, 22, 15), (186, 40, 13)):
        b += f'<circle cx="{x}" cy="{y}" r="{r + 14}" fill="url(#glow)"/><circle cx="{x}" cy="{y}" r="{r}" fill="{P["lampAmber"]}" {st(5)}/>'
    b += f'<path d="M84 56 Q100 80 110 118 M126 44 L128 90 M172 60 Q160 84 152 118" stroke="{P["lampGlow"]}" stroke-width="5" stroke-dasharray="4 10" fill="none" stroke-linecap="round"/>'
    return b
def crystal(cx, base_y, h, w, fill="url(#crys)"):
    return (f'<path d="M{cx} {base_y - h} L{cx + w / 2} {base_y - h * 0.72} L{cx + w * 0.4} {base_y} L{cx - w * 0.4} {base_y} L{cx - w / 2} {base_y - h * 0.72} Z" fill="{fill}" {st()}/>'
            f'<path d="M{cx} {base_y - h} L{cx - w * 0.08} {base_y} M{cx - w / 2} {base_y - h * 0.72} L{cx - w * 0.08} {base_y - h * 0.62} L{cx + w / 2} {base_y - h * 0.72}" stroke="#FFFFFF" stroke-opacity=".7" stroke-width="4" fill="none"/>')
def tower_deep():
    b = shadow(128, 238, 84) + f'<circle cx="128" cy="96" r="110" fill="url(#iceglow)"/>'
    b += stone_base(128, 236, 160, 58)
    b += crystal(82, 186, 74, 38) + crystal(174, 186, 64, 34)
    b += crystal(128, 184, 160, 70)
    for x, y in ((48, 56), (214, 70), (60, 120), (200, 132)):
        b += f'<path d="M{x} {y - 9} V{y + 9} M{x - 9} {y} H{x + 9} M{x - 6} {y - 6} L{x + 6} {y + 6} M{x - 6} {y + 6} L{x + 6} {y - 6}" stroke="{P["iceLight"]}" stroke-width="3.5" stroke-linecap="round"/>'
    return b
def tower_mark():
    b = shadow(128, 238, 80) + f'<circle cx="128" cy="90" r="100" fill="url(#iceglow)"/>'
    b += stone_base(128, 236, 150, 56)
    b += f'<path d="M96 182 L110 120 L146 120 L160 182 Z" fill="{P["stone"]}" {st()}/>'
    b += f'<circle cx="128" cy="78" r="50" fill="none" stroke="{INK}" stroke-width="14"/><circle cx="128" cy="78" r="50" fill="none" stroke="{P["ice"]}" stroke-width="7"/>'
    b += crystal(128, 124, 96, 48)
    for ang in range(0, 360, 90):
        a = math.radians(ang); x, y = 128 + 64 * math.cos(a), 78 + 64 * math.sin(a)
        b += f'<path d="M{x:.1f} {y:.1f} L{128 + 84 * math.cos(a):.1f} {78 + 84 * math.sin(a):.1f}" stroke="{INK}" stroke-width="12" stroke-linecap="round"/><path d="M{x:.1f} {y:.1f} L{128 + 84 * math.cos(a):.1f} {78 + 84 * math.sin(a):.1f}" stroke="{P["iceLight"]}" stroke-width="5" stroke-linecap="round"/>'
    return b

# ---------------- creatures (256) ----------------
def eyes(x1, x2, y, r, look=2):
    return "".join(f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{r * 1.2}" fill="#E8F6FF" {st(4)}/><circle cx="{x + look}" cy="{y + 3}" r="{r * 0.45}" fill="{P["fogDeep"]}"/><circle cx="{x + look - r * 0.2}" cy="{y - r * 0.2}" r="{r * 0.16}" fill="#fff"/>' for x in (x1, x2))
def mistling():
    b = shadow(128, 226, 64)
    b += f'<path d="M50 200 Q30 90 128 70 Q226 90 206 200 Q128 236 50 200 Z" fill="url(#fogbody)" stroke="{P["fogDeep"]}" stroke-width="7" stroke-linejoin="round"/>'
    b += f'<path d="M72 120 Q86 92 116 88" stroke="{P["fogGlow"]}" stroke-width="10" fill="none" stroke-linecap="round" opacity=".85"/>'
    b += f'<path d="M80 216 q8 12 18 0 M158 216 q8 12 18 0" stroke="{P["fogDeep"]}" stroke-width="7" fill="{P["fogLight"]}"/>'
    b += eyes(100, 156, 148, 18)
    b += f'<path d="M116 186 q12 8 24 0" stroke="{P["fogDeep"]}" stroke-width="5" fill="none" stroke-linecap="round"/>'
    return b
def skitter():
    b = shadow(128, 228, 84)
    for (x1, x2) in ((96, 52), (112, 84), (150, 172), (166, 208)):
        b += f'<path d="M{x1} 140 Q{(x1 + x2) / 2} 120 {x2} 224" stroke="{P["fogDeep"]}" stroke-width="12" fill="none" stroke-linecap="round"/><path d="M{x1} 140 Q{(x1 + x2) / 2} 120 {x2} 224" stroke="{P["fogLight"]}" stroke-width="5" fill="none" stroke-linecap="round"/>'
    b += f'<path d="M64 140 Q70 74 140 66 Q206 70 200 132 Q170 168 110 166 Q70 164 64 140 Z" fill="url(#fogbody)" stroke="{P["fogDeep"]}" stroke-width="7"/>'
    b += f'<path d="M22 112 q14 -8 26 2 M14 136 q16 -6 30 4" stroke="{P["fogMist"]}" stroke-width="6" fill="none" stroke-linecap="round" opacity=".7"/>'
    b += eyes(146, 182, 104, 14, look=4)
    b += f'<path d="M154 136 q12 10 26 -2" stroke="{P["fogDeep"]}" stroke-width="5" fill="none" stroke-linecap="round"/>'
    return b
def shellback():
    b = shadow(128, 232, 104)
    b += f'<path d="M24 214 Q16 100 128 86 Q240 100 232 214 Z" fill="url(#fogbody)" stroke="{P["fogDeep"]}" stroke-width="7" stroke-linejoin="round"/>'
    b += f'<path d="M38 150 Q44 82 128 74 Q212 82 218 150 Q128 124 38 150 Z" fill="{P["bronze"]}" {st()}/>'
    b += f'<path d="M82 92 L80 136 M128 76 L128 128 M174 92 L176 136" stroke="#7A5420" stroke-width="6"/>'
    b += f'<path d="M100 88 L112 104 L104 118" stroke="{INK}" stroke-width="4" fill="none"/>'  # crack line hint
    b += f'<path d="M86 78 Q128 26 170 78 Z" fill="#9C6E30" {st()}/><circle cx="128" cy="40" r="8" fill="{P["goldLight"]}" {st(5)}/>'
    for x in (64, 192): b += f'<circle cx="{x}" cy="132" r="7" fill="{P["goldLight"]}" {st(4)}/>'
    b += eyes(100, 156, 178, 16)
    return b
def cragmaw():
    b = shadow(128, 236, 116)
    b += f'<path d="M14 226 Q8 120 70 84 Q128 46 190 80 Q250 116 244 226 Z" fill="#4A5D3A" {st()}/>'
    b += f'<path d="M40 110 Q60 72 100 70 Q90 92 70 96 Z M150 66 Q190 64 214 98 Q186 92 168 84 Z" fill="#6E8C4A"/>'
    for x, y in ((80, 64), (128, 50), (178, 62)):
        b += f'<path d="M{x} {y + 30} L{x} {y + 8}" stroke="{P["woodDark"]}" stroke-width="7"/>' + lantern(x, y, 0.55)
    b += f'<path d="M50 178 L206 178 L196 226 L60 226 Z" fill="{P["stone"]}" {st()}/>'
    for x in range(70, 200, 26): b += f'<path d="M{x} 178 L{x + 9} 196 L{x + 18} 178" fill="{P["plaster"]}" {st(4)}/>'
    b += f'<path d="M58 140 Q128 116 198 140 L190 178 L66 178 Z" fill="#3A4A2E" {st()}/>'
    for x in (92, 164): b += f'<ellipse cx="{x}" cy="152" rx="15" ry="11" fill="#FFB347" {st(5)}/><ellipse cx="{x}" cy="153" rx="5" ry="8" fill="{INK}"/>'
    return b

# ---------------- currency / resource icons (256) ----------------
def i_gold():
    return (shadow(128, 226, 70) + f'<circle cx="128" cy="128" r="92" fill="url(#goldg)" {st(9)}/><circle cx="128" cy="128" r="66" fill="none" stroke="{P["goldDark"]}" stroke-width="7"/>'
            f'<path d="M128 156 q-22 -22 0 -56 q22 34 0 56 z" fill="{P["lampEmber"]}" {st(6)}/><path d="M74 92 q16 -26 44 -32" stroke="#FFF8E6" stroke-width="10" fill="none" stroke-linecap="round"/>')
def i_cash():
    b = shadow(128, 232, 84)
    for i, (x, y) in enumerate(((96, 186), (160, 186), (128, 152), (96, 118), (150, 96))):
        b += f'<ellipse cx="{x}" cy="{y + 12}" rx="50" ry="22" fill="{P["goldDark"]}" {st(7)}/><ellipse cx="{x}" cy="{y}" rx="50" ry="22" fill="url(#goldg)" {st(7)}/><ellipse cx="{x}" cy="{y}" rx="14" ry="6" fill="{P["goldDark"]}"/>'
    return b
def i_wood():
    b = shadow(128, 226, 92)
    for (x, y) in ((86, 182), (170, 182), (128, 118)):
        b += f'<rect x="{x - 56}" y="{y - 30}" width="112" height="60" rx="30" fill="url(#woodg)" {st(8)}/><ellipse cx="{x + 52}" cy="{y}" rx="24" ry="30" fill="#E2B77A" {st(8)}/><ellipse cx="{x + 52}" cy="{y}" rx="11" ry="15" fill="none" stroke="#B98852" stroke-width="5"/>'
    return b
def i_stone():
    return (shadow(128, 226, 92) + f'<path d="M40 190 L60 96 L132 60 L208 92 L222 184 L150 214 Z" fill="url(#stoneg)" {st(9)}/>'
            f'<path d="M60 96 L130 120 L208 92 M130 120 L150 214" stroke="{INK}" stroke-width="7" fill="none" stroke-linejoin="round"/><path d="M76 104 L122 120 L110 168" stroke="#F2EDE4" stroke-width="7" fill="none" opacity=".7"/>')
def i_iron():
    return (shadow(128, 222, 96) + f'<path d="M30 196 L64 120 L192 120 L226 196 Z" fill="url(#ironbody)" {st(9)}/><path d="M64 120 L84 84 L172 84 L192 120 Z" fill="#9AA3B0" {st(9)}/>'
            f'<path d="M96 94 L160 94" stroke="#E8EEF5" stroke-width="7" stroke-linecap="round"/>')
def i_food():
    b = shadow(128, 226, 88)
    b += f'<path d="M34 182 Q30 112 128 100 Q226 112 222 182 Q128 214 34 182 Z" fill="#E0A458" {st(9)}/>'
    for x in (84, 128, 172): b += f'<path d="M{x - 16} 132 q16 -18 32 0" stroke="#A86A2C" stroke-width="7" fill="none" stroke-linecap="round"/>'
    b += f'<path d="M196 110 Q204 70 218 26" stroke="{INK}" stroke-width="9" fill="none" stroke-linecap="round"/><path d="M196 110 Q204 70 218 26" stroke="#C99A2E" stroke-width="4" fill="none" stroke-linecap="round"/>'
    for i in range(4):
        y = 40 + i * 16; x = 216 - i * 4
        b += f'<ellipse cx="{x - 10}" cy="{y + 4}" rx="8" ry="5" transform="rotate(-35 {x - 10} {y + 4})" fill="#F2C94C" {st(4)}/><ellipse cx="{x + 9}" cy="{y + 8}" rx="8" ry="5" transform="rotate(35 {x + 9} {y + 8})" fill="#F2C94C" {st(4)}/>'
    return b
def i_core():
    return (f'<circle cx="128" cy="128" r="118" fill="url(#glow)"/>' + f'<path d="M128 24 L196 112 L128 232 L60 112 Z" fill="{P["lampGlow"]}" {st(9)}/>'
            f'<path d="M128 24 L150 112 L128 232 L106 112 Z M60 112 H196" fill="{P["lampCore"]}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><path d="M128 54 L108 108" stroke="#FFFFFF" stroke-width="8" stroke-linecap="round"/>')

# ---------------- scenes (icon + thumbnails) ----------------
def fog_layer(w, h, seed, y0, count=26, col="#3B4F8A", op=0.5):
    r = random.Random(seed)
    return "".join(f'<ellipse cx="{r.uniform(-50, w + 50):.0f}" cy="{y0 + r.uniform(-h * 0.06, h * 0.06):.0f}" rx="{r.uniform(w * 0.06, w * 0.16):.0f}" ry="{r.uniform(h * 0.03, h * 0.07):.0f}" fill="{col}" opacity="{op}"/>' for _ in range(count))

def scene_defs(w, h):
    return GLOW + f'''<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0E1630"/><stop offset=".6" stop-color="#1F2D57"/><stop offset="1" stop-color="#3B4F8A"/></linearGradient>
<radialGradient id="pool" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#FFD35C" stop-opacity=".55"/><stop offset="1" stop-color="#FFA62B" stop-opacity="0"/></radialGradient>
<linearGradient id="ground" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4E9A3A"/><stop offset="1" stop-color="#2B5A2A"/></linearGradient>
<linearGradient id="fogside" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#1F2D57" stop-opacity="0"/><stop offset="1" stop-color="#1F2D57" stop-opacity=".55"/></linearGradient>
<filter id="blur"><feGaussianBlur stdDeviation="{w / 160:.1f}"/></filter>'''

def stars(w, h, n, seed):
    r = random.Random(seed)
    return "".join(f'<circle cx="{r.uniform(0, w):.0f}" cy="{r.uniform(0, h * 0.45):.0f}" r="{r.uniform(1, 3) * w / 1920:.1f}" fill="#FFF8E6" opacity="{r.uniform(.3, .9):.2f}"/>' for _ in range(n))

def placed(svgbody, x, y, s):  # place a 256-unit icon drawing in a scene
    return f'<g transform="translate({x - 128 * s:.1f} {y - 236 * s:.1f}) scale({s:.3f})">{svgbody}</g>'

def title(text, x, y, size, anchor="middle", fill="#FFF8E6", stroke=None):
    stroke = stroke or size * 0.12
    f = f'font-family="Lilita One, Inter Black, sans-serif" font-size="{size}" text-anchor="{anchor}"'
    return (f'<text x="{x}" y="{y + size * 0.07}" {f} fill="{INK}" stroke="{INK}" stroke-width="{stroke * 2:.1f}" stroke-linejoin="round" opacity=".45">{text}</text>'
            f'<text x="{x}" y="{y}" {f} fill="{INK}" stroke="{INK}" stroke-width="{stroke * 2:.1f}" stroke-linejoin="round">{text}</text>'
            f'<text x="{x}" y="{y}" {f} fill="{fill}">{text}</text>')

def road(w, h, pts, width):
    d = "M" + " L".join(f"{x:.0f} {y:.0f}" for x, y in pts)
    return f'<path d="{d}" fill="none" stroke="#B98852" stroke-width="{width * 1.25:.0f}" stroke-linecap="round" stroke-linejoin="round"/><path d="{d}" fill="none" stroke="#E2B77A" stroke-width="{width:.0f}" stroke-linecap="round" stroke-linejoin="round"/>'

def thumb(kind):
    w, h = 1920, 1080
    b = f'<rect width="{w}" height="{h}" fill="url(#sky)"/>' + stars(w, h, 90, kind)
    b += f'<path d="M0 {h * 0.58} Q{w * 0.25} {h * 0.5} {w * 0.5} {h * 0.57} T{w} {h * 0.55} V{h} H0 Z" fill="url(#ground)"/>'
    b += f'<g filter="url(#blur)">{fog_layer(w, h, kind * 3, h * 0.6, 30, "#1F2D57", .7)}</g>'
    if kind == 1:  # key art: towers hold the lantern line against the fog horde
        b += road(w, h, [(w * 1.05, h * 0.74), (w * 0.62, h * 0.70), (w * 0.38, h * 0.82), (-40, h * 0.86)], 90)
        b += f'<ellipse cx="{w * 0.3}" cy="{h * 0.76}" rx="{w * 0.36}" ry="{h * 0.2}" fill="url(#pool)"/>'
        for fn, x, y, s in ((tower_marksman, 0.12, 0.80, 1.7), (tower_demolisher, 0.30, 0.95, 1.9), (tower_deep, 0.47, 0.78, 1.5), (tower_rapid, 0.22, 0.62, 1.1)):
            b += placed(fn(), w * x, h * y, s)
        for fn, x, y, s in ((shellback, 0.72, 0.80, 1.25), (mistling, 0.62, 0.84, 0.85), (skitter, 0.84, 0.70, 0.8), (mistling, 0.92, 0.80, 0.7), (skitter, 0.56, 0.68, 0.6)):
            b += placed(fn(), w * x, h * y, s)
        b += f'<rect x="{w * 0.52}" y="0" width="{w * 0.48}" height="{h}" fill="url(#fogside)"/>'
        b += title("LANTERNFALL", w * 0.5, h * 0.25, 230) + title("Hold the light. Wake the fog.", w * 0.5, h * 0.36, 70, fill="#FFD35C")
    elif kind == 2:  # boss
        b += f'<circle cx="{w * 0.66}" cy="{h * 0.52}" r="{h * 0.5}" fill="#FF4D4D" opacity=".10"/>'
        b += placed(cragmaw(), w * 0.68, h * 1.02, 3.6)
        b += placed(tower_demolisher(), w * 0.14, h * 0.98, 1.6) + placed(tower_mark(), w * 0.30, h * 0.92, 1.3)
        b += f'<ellipse cx="{w * 0.2}" cy="{h * 0.86}" rx="{w * 0.24}" ry="{h * 0.14}" fill="url(#pool)"/>'
        b += title("BOSS:", w * 0.06, h * 0.2, 110, anchor="start", fill="#FF8A5C") + title("OLD CRAGMAW", w * 0.06, h * 0.34, 150, anchor="start")
    else:  # co-op + build
        b += road(w, h, [(-40, h * 0.7), (w * 0.5, h * 0.66), (w * 1.05, h * 0.74)], 80)
        towers = (tower_marksman, tower_rapid, tower_demolisher, tower_cluster, tower_deep, tower_mark)
        for i, fn in enumerate(towers):
            x = w * (0.1 + i * 0.16); y = h * (0.97 if i % 2 == 0 else 0.86)
            b += f'<ellipse cx="{x}" cy="{y - 20}" rx="{w * 0.09}" ry="{h * 0.07}" fill="url(#pool)"/>' + placed(fn(), x, y, 1.35)
        b += title("BUILD. UPGRADE. DEFEND.", w * 0.5, h * 0.22, 140) + title("Co-op for 1-4 players", w * 0.5, h * 0.33, 76, fill="#FFD35C")
    return svg(w, h, b, scene_defs(w, h))

def game_icon():
    w = h = 512
    b = f'<rect width="{w}" height="{h}" fill="url(#sky)"/>' + stars(w, h, 30, 5)
    b += f'<path d="M0 360 Q256 320 512 360 V512 H0 Z" fill="url(#ground)"/>'
    b += f'<circle cx="256" cy="200" r="240" fill="url(#glow)" opacity=".8"/>'
    b += placed(tower_marksman(), 256, 470, 1.55)
    b += f'<g filter="url(#blur)">{fog_layer(w, h, 2, 470, 14, "#1F2D57", .8)}</g>'
    for x, y in ((60, 420), (452, 430)): b += eyes(x - 14, x + 14, y, 9)
    return svg(w, h, b, scene_defs(w, h))

def badge(fn, ring="#F2B630"):
    w = 512
    b = f'<circle cx="256" cy="256" r="244" fill="{ring}" {st(14)}/><circle cx="256" cy="256" r="206" fill="url(#sky)" {st(10)}/><circle cx="256" cy="230" r="170" fill="url(#glow)" opacity=".7"/>'
    b += placed(fn(), 256, 420, 1.3)
    return svg(w, w, b, scene_defs(w, w))

ICONS = {
    "tower_archer_marksman": tower_marksman, "tower_archer_rapid": tower_rapid, "tower_siege_demolisher": tower_demolisher,
    "tower_siege_cluster": tower_cluster, "tower_frost_deep": tower_deep, "tower_frost_mark": tower_mark,
    "enemy_grunt_mistling": mistling, "enemy_runner_skitter": skitter, "enemy_brute_shellback": shellback, "enemy_boss_cragmaw": cragmaw,
    "res_wood": i_wood, "res_stone": i_stone, "res_iron": i_iron, "res_gold": i_gold, "res_food": i_food,
    "hud_cash": i_cash, "hud_core": i_core,
}
for name, fn in ICONS.items(): save("icon_" + name, svg(256, 256, fn(), GLOW), 256, 256)
save("game_icon_512", game_icon(), 512, 512)
for k in (1, 2, 3): save(f"thumbnail_{k}_1920x1080", thumb(k), 1920, 1080)
save("badge_first_win", badge(tower_marksman), 512, 512)
save("badge_flawless", badge(i_core, "#8FD3FF"), 512, 512)
save("badge_boss_slayer", badge(cragmaw, "#FF8A5C"), 512, 512)
print("images:", len(os.listdir(OUT)))
