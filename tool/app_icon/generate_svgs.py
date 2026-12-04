# Generates the Beihilfelotse lighthouse icon SVG layers.
BG = '''<defs><linearGradient id="bg" x1="0" y1="-256" x2="0" y2="1280" gradientUnits="userSpaceOnUse">
<stop offset="0" stop-color="#2A86A3"/><stop offset=".55" stop-color="#1F6F8B"/><stop offset="1" stop-color="#0E3F52"/></linearGradient>
<linearGradient id="beam" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#FFE08A" stop-opacity=".75"/><stop offset="1" stop-color="#FFE08A" stop-opacity="0"/></linearGradient>
<linearGradient id="beamL" x1="1" y1="0" x2="0" y2="0"><stop offset="0" stop-color="#FFE08A" stop-opacity=".55"/><stop offset="1" stop-color="#FFE08A" stop-opacity="0"/></linearGradient></defs>
<rect x="-256" y="-256" width="1536" height="1536" fill="url(#bg)"/>
<path d="M512 322 L1280 110 L1280 560 Z" fill="url(#beam)"/>
<path d="M512 322 L-256 110 L-256 560 Z" fill="url(#beamL)"/>
<path d="M-256 850 Q-60 790 140 850 T540 850 T940 850 T1340 850 L1340 1280 L-256 1280 Z" fill="#164F63"/>
<path d="M-256 930 Q-40 880 180 930 T620 930 T1060 930 T1500 930 L1500 1280 L-256 1280 Z" fill="#0B3242"/>'''
TOWER = '''<path d="M438 420 L586 420 L636 838 L388 838 Z" fill="#FFFFFF"/>
<path d="M428 500 L596 500 L605 578 L419 578 Z" fill="#E4572E"/>
<path d="M410 660 L614 660 L623 738 L401 738 Z" fill="#E4572E"/>
<rect x="420" y="404" width="184" height="26" rx="8" fill="#FFFFFF"/>
<rect x="458" y="300" width="108" height="104" rx="10" fill="#FFD866"/>
<rect x="500" y="300" width="24" height="104" fill="#F2C14E"/>
<path d="M444 300 L512 236 L580 300 Z" fill="#FFFFFF"/>
<circle cx="512" cy="226" r="14" fill="#FFFFFF"/>
<path d="M480 838 V790 a32 32 0 0 1 64 0 V838 Z" fill="#0E3F52"/>'''
MONO = ('<defs><mask id="m" maskUnits="userSpaceOnUse" x="-256" y="-256" width="1536" height="1536">'
        + TOWER.replace('#E4572E','#000000').replace('#0E3F52','#000000').replace('#FFD866','#FFFFFF').replace('#F2C14E','#FFFFFF')
        + '</mask></defs><rect x="-256" y="-256" width="1536" height="1536" fill="#000" mask="url(#m)"/>')
def svg(vb, body): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}">{body}</svg>'
SQ = "0 0 1024 1024"; AD = "-256 -256 1536 1536"
files = {
 'icon.svg': svg(SQ, BG+TOWER),            # iOS / master
 'adaptive_background.svg': svg(AD, BG),
 'adaptive_foreground.svg': svg(AD, TOWER),
 'adaptive_monochrome.svg': svg(AD, MONO),
}
import sys, pathlib
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for n, s in files.items(): (out/n).write_text(s)
