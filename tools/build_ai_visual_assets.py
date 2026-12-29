#!/usr/bin/env python3
"""Create original, game-ready vector surface textures for NEXT CITY."""
from pathlib import Path
OUT = Path("assets/generated")
OUT.mkdir(parents=True, exist_ok=True)

def write(name, body):
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
    <defs>{body[0]}</defs>{body[1]}</svg>'''
    (OUT / name).write_text(svg, encoding="utf-8")

write("ai_glass_facade.svg", (
'''<linearGradient id="g" x2="1" y2="1"><stop stop-color="#102b3a"/><stop offset=".42" stop-color="#39758a"/><stop offset=".7" stop-color="#142f43"/><stop offset="1" stop-color="#80aeb9"/></linearGradient>
<linearGradient id="r" x2="1"><stop stop-color="#ffffff" stop-opacity=".02"/><stop offset=".45" stop-color="#c9f0ff" stop-opacity=".25"/><stop offset=".55" stop-color="#ffffff" stop-opacity=".03"/><stop offset="1" stop-color="#061b29" stop-opacity=".2"/></linearGradient>
<pattern id="w" width="128" height="128" patternUnits="userSpaceOnUse"><rect width="124" height="124" fill="url(#g)"/><path d="M8 0V128 M64 0V128 M120 0V128 M0 8H128 M0 64H128 M0 120H128" stroke="#a8c6ce" stroke-width="4" opacity=".55"/><path d="M12 12H58V58H12Z M70 12H116V58H70Z" fill="url(#r)"/></pattern>''',
'''<rect width="1024" height="1024" fill="#19394a"/><rect width="1024" height="1024" fill="url(#w)"/><path d="M0 170L1024 0V120L0 330Z M0 650L1024 480V540L0 710Z" fill="#d7f3ff" opacity=".08"/>'''
))
write("ai_concrete_panel.svg", (
'''<filter id="n"><feTurbulence type="fractalNoise" baseFrequency=".72" numOctaves="3" seed="17"/><feColorMatrix values=".25 0 0 0 .35 .25 0 0 0 .37 .25 0 0 0 .38 0 0 0 .22 0"/></filter>
<pattern id="p" width="256" height="256" patternUnits="userSpaceOnUse"><rect width="252" height="252" fill="#a5a8a5"/><rect width="252" height="252" filter="url(#n)" opacity=".48"/><path d="M0 4H252 M4 0V252" stroke="#555e61" stroke-width="5" opacity=".45"/><circle cx="18" cy="18" r="5" fill="#545b5c"/><circle cx="234" cy="18" r="5" fill="#545b5c"/><circle cx="18" cy="234" r="5" fill="#545b5c"/><circle cx="234" cy="234" r="5" fill="#545b5c"/></pattern>''',
'''<rect width="1024" height="1024" fill="url(#p)"/><path d="M0 510L1024 492" stroke="#d3d5d0" stroke-width="4" opacity=".35"/>'''
))
write("ai_asphalt.svg", (
'''<filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="4" seed="23"/><feColorMatrix values=".28 0 0 0 .12 .28 0 0 0 .14 .28 0 0 0 .16 0 0 0 .8 0"/></filter>
<pattern id="agg" width="96" height="96" patternUnits="userSpaceOnUse"><rect width="96" height="96" fill="#30383e"/><circle cx="12" cy="17" r="4" fill="#71777a"/><circle cx="47" cy="31" r="3" fill="#a0a09a"/><circle cx="78" cy="12" r="5" fill="#555d61"/><circle cx="25" cy="75" r="5" fill="#687176"/><circle cx="68" cy="79" r="3" fill="#9b9a91"/><circle cx="90" cy="51" r="4" fill="#20282d"/></pattern>''',
'''<rect width="1024" height="1024" fill="url(#agg)"/><rect width="1024" height="1024" filter="url(#grain)" opacity=".65"/><path d="M0 256H1024 M0 768H1024" stroke="#171e22" stroke-width="2" opacity=".3"/>'''
))
write("ai_water_surface.svg", (
'''<linearGradient id="sea" x2=".2" y2="1"><stop stop-color="#16475c"/><stop offset=".5" stop-color="#0c6074"/><stop offset="1" stop-color="#092e45"/></linearGradient>
<filter id="rip"><feTurbulence type="fractalNoise" baseFrequency=".009 .045" numOctaves="2" seed="11"/><feDisplacementMap in="SourceGraphic" scale="18"/></filter>
<pattern id="waves" width="256" height="128" patternUnits="userSpaceOnUse"><path d="M-20 28Q30 4 80 28T180 28T280 28 M-20 88Q30 64 80 88T180 88T280 88" fill="none" stroke="#78b6c3" stroke-width="5" opacity=".42"/><path d="M0 44Q60 24 120 44T240 44" fill="none" stroke="#d0edf0" stroke-width="2" opacity=".3"/></pattern>''',
'''<rect width="1024" height="1024" fill="url(#sea)"/><rect width="1024" height="1024" fill="url(#waves)" filter="url(#rip)"/><path d="M-80 280Q200 180 440 280T960 280T1480 280" fill="none" stroke="#b9e2e5" stroke-width="12" opacity=".12"/>'''
))
write("ai_brushed_alloy.svg", (
'''<linearGradient id="metal" y2="1"><stop stop-color="#5b6b74"/><stop offset=".25" stop-color="#d5dde0"/><stop offset=".5" stop-color="#82929a"/><stop offset=".75" stop-color="#e0e5e5"/><stop offset="1" stop-color="#687982"/></linearGradient>
<pattern id="brush" width="12" height="12" patternUnits="userSpaceOnUse"><path d="M0 2H12 M0 7H12" stroke="#ffffff" stroke-opacity=".22" stroke-width="1"/><path d="M0 5H12" stroke="#14252d" stroke-opacity=".18"/></pattern>''',
'''<rect width="1024" height="1024" fill="url(#metal)"/><rect width="1024" height="1024" fill="url(#brush)"/><path d="M0 256H1024 M0 768H1024" stroke="#253944" stroke-width="3" opacity=".35"/>'''
))
write("ai_granite_paving.svg", (
'''<filter id="stone"><feTurbulence type="fractalNoise" baseFrequency=".06" numOctaves="3" seed="31"/><feColorMatrix values=".35 0 0 0 .32 .35 0 0 0 .33 .35 0 0 0 .34 0 0 0 .3 0"/></filter>
<pattern id="slab" width="256" height="192" patternUnits="userSpaceOnUse"><rect width="252" height="188" fill="#777d80"/><rect width="252" height="188" filter="url(#stone)" opacity=".5"/><path d="M0 4H252 M4 0V188" stroke="#343b3f" stroke-width="6" opacity=".6"/><path d="M14 14H240V178H14Z" fill="none" stroke="#b5b7b1" stroke-width="2" opacity=".28"/></pattern>''',
'''<rect width="1024" height="1024" fill="#555d62"/><rect width="1024" height="1024" fill="url(#slab)"/>'''
))
print("Generated six original 1024x1024 vector surface textures.")
