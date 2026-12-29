#!/usr/bin/env python3
"""v7 of the printable A4 Singapore 2027 timetable: white sheet with a gradient hero tile and a sunset curve.
Usage: make_sheet_v4.py OUTDIR   (expects logo.png in OUTDIR)"""
import json, sys, datetime as dt, io
import segno
out = sys.argv[1]
D = json.load(open('data/muis/2027.json'))['days']
buf = io.BytesIO()
segno.make('https://prayertimes.asia/2027', error='q').save(buf, kind='svg', scale=1, border=0, dark='#1D1D1F', xmldecl=False, nl=False, svgns=True, omitsize=True)
QR = buf.getvalue().decode()
MON = ['January','February','March','April','May','June','July','August','September','October','November','December']
def t12(s):
    h, m = map(int, s.split(':')); return f'{h % 12 or 12}:{m:02d}'
def main_rows():
    r = []
    for mi in range(12):
        for j, d in enumerate([1, 11, 21]):
            v = D[f'2027-{mi+1:02d}-{d:02d}']
            mc = f'<td class="m" rowspan="3">{MON[mi][:3]}</td>' if j == 0 else ''
            cells = ''.join(f'<td class="{"mg" if i == 4 else ""}">{t12(x)}</td>' for i, x in enumerate(v))
            r.append(f'<tr class="r{j}">{mc}<td class="d">{d}</td>{cells}</tr>')
    return ''.join(r)
def ram_rows():
    s = dt.date(2027, 2, 8); r = []
    for i in range(30):
        day = s + dt.timedelta(days=i); v = D[day.isoformat()]
        h, m = map(int, v[0].split(':')); im = h*60+m-10
        r.append(f'<tr><td class="dt"><i>{day.strftime("%a")}</i> {day.day} {day.strftime("%b")}</td><td class="fj">{im//60}:{im%60:02d}</td><td class="fj">{t12(v[0])}</td><td class="buka">{t12(v[4])}</td></tr>')
    return ''.join(r)
def mins(x):
    h, m = map(int, x.split(':')); return h*60+m
ks = sorted(D); mg = [mins(D[k][4]) for k in ks]
lo, hi = min(mg), max(mg); W, H = 200.0, 46.0
pts = ' '.join(f'{i*W/364:.1f},{H-(v-lo)/(hi-lo)*H:.1f}' for i, v in enumerate(mg))
ihi, ilo = mg.index(hi), mg.index(lo)
def dot(i, v): return f'<circle cx="{i*W/364:.1f}" cy="{H-(v-lo)/(hi-lo)*H:.1f}" r="2.6" fill="#fff" stroke="url(#g)" stroke-width="1.6"/>'
SPARK = f'<svg viewBox="-4 -6 208 58" preserveAspectRatio="none" width="100%" height="100%"><defs><linearGradient id="g" x1="0" x2="1"><stop offset="0" stop-color="#3A3480"/><stop offset=".5" stop-color="#8A5FB0"/><stop offset="1" stop-color="#D29A2E"/></linearGradient><linearGradient id="f" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#8A5FB0" stop-opacity=".22"/><stop offset="1" stop-color="#8A5FB0" stop-opacity="0"/></linearGradient></defs><polygon points="0,{H+6} {pts} {W},{H+6}" fill="url(#f)"/><polyline points="{pts}" fill="none" stroke="url(#g)" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" vector-effect="non-scaling-stroke"/></svg>'
HI_L, LO_L = f'{ihi*100/364:.1f}', f'{ilo*100/364:.1f}'
HI_T, LO_T = t12(D[ks[ihi]][4]), t12(D[ks[ilo]][4])
HI_M, LO_M = MON[int(ks[ihi][5:7])-1][:3], MON[int(ks[ilo][5:7])-1][:3]
CSS = '''
@page{size:A4;margin:0}*{box-sizing:border-box}
:root{--ink:#1D1D1F;--grey:#48484A;--soft:#636366;--card:#F5F5F7;--hair:#D2D2D7;--indigo:#3A3480;--gold:#B98A2B}
body{margin:0;background:#fff;font-family:"Inter","SF Pro Display","Segoe UI",system-ui,sans-serif;color:var(--ink);-webkit-font-smoothing:antialiased}
.page{width:210mm;height:297mm;padding:9mm 10mm 9mm;position:relative;overflow:hidden;background:#fff}
.brand{display:flex;align-items:center;gap:2.5mm;font-size:3.2mm;font-weight:600;color:var(--ink)}
.brand img{width:8mm;height:8mm;border-radius:1.9mm}
.brand span{margin-left:auto;color:var(--soft);font-weight:500}
h1{margin:5.5mm 0 0;font-size:12.5mm;line-height:1.04;font-weight:700;letter-spacing:-.5mm}
h1 em{font-style:normal;background:linear-gradient(90deg,#3A3480 0%,#7A5AA8 45%,#C9962F 100%);-webkit-background-clip:text;background-clip:text;color:transparent}
.sub{margin:2.6mm 0 0;font-size:4.1mm;color:var(--grey);font-weight:500;letter-spacing:-.05mm}
.tiles{display:grid;grid-template-columns:1fr 62mm;gap:4mm;margin-top:3.5mm;height:36.5mm}
.hero{border-radius:6mm;padding:5.5mm 7mm;color:#fff;position:relative;overflow:hidden;background:radial-gradient(120% 140% at 0% 0%,#2A2670 0%,#3A3480 30%,#7B4FA6 62%,#D08A4A 92%,#E8B85C 110%)}
.hero:after{content:"";position:absolute;right:-18mm;top:-22mm;width:62mm;height:62mm;border-radius:50%;background:radial-gradient(circle,rgba(255,226,160,.55) 0%,rgba(255,226,160,0) 68%)}
.hero h1{white-space:nowrap;margin:0;font-size:8.8mm;line-height:1.03;font-weight:700;letter-spacing:-.4mm;color:#fff;position:relative;z-index:1}
.hero h1 span{opacity:.82}
.hero .sub{position:absolute;left:7mm;bottom:5mm;margin:0;font-size:3.2mm;color:#fff;opacity:.92;font-weight:500;z-index:1}
.spark{background:var(--card);border-radius:6mm;padding:3.6mm 5mm 2.4mm;display:flex;flex-direction:column}
.spark .k{font-size:2.6mm;font-weight:700;color:var(--gold)}
.spark b{white-space:nowrap;font-size:4mm;font-weight:700;letter-spacing:-.15mm;line-height:1.1;margin-top:.5mm}
.keys{width:100%;margin-top:1mm;border-collapse:collapse}
.keys td{font-size:2.95mm;height:4mm;padding:0;border-bottom:.15mm solid #E3E3E8;line-height:1}
.keys tr:last-child td{border-bottom:0}
.keys td:last-child{text-align:right;font-weight:700;color:var(--indigo);white-space:nowrap}
.keys td i{font-style:normal;font-weight:500;color:var(--soft)}
.spark .chart{flex:1;position:relative;margin:2.5mm 0 4.2mm}
.spark .chart svg{position:absolute;inset:0}
.spark .lab{position:absolute;font-size:2.3mm;font-weight:700;color:var(--ink);transform:translateX(-50%);white-space:nowrap}
.spark .lab i{font-style:normal;font-weight:500;color:var(--soft)}
.grid{display:grid;grid-template-columns:1fr 62mm;gap:6mm;margin-top:7mm;align-items:start}
table{border-collapse:collapse;width:100%;font-variant-numeric:tabular-nums}
.main th small{display:block;font-size:2.3mm;font-weight:500;color:var(--soft);margin-top:.3mm}.main th{font-size:3mm;font-weight:700;color:var(--ink);text-align:right;padding:0 1.5mm 1.5mm 0;border-bottom:.25mm solid var(--ink)}

.main td{text-align:right;font-size:3.55mm;height:4.3mm;padding:0 1.5mm 0 0;font-weight:500}
.main tr.r0 td{padding-top:.45mm;height:4.75mm}.main tr.r2 td{padding-bottom:.45mm;height:4.75mm;border-bottom:.2mm solid var(--hair)}
.main td.m{text-align:left;vertical-align:top;padding:.75mm 0 0;font-size:3.5mm;font-weight:700;width:12mm;border-bottom:.2mm solid var(--hair)}
.main td.d{color:var(--soft);font-size:3mm;width:7mm}

.unit{white-space:nowrap;font-size:2.55mm;color:var(--grey);margin-top:1.8mm;line-height:1.45}.unit b{color:var(--ink)}
.ram{background:linear-gradient(180deg,#F1EFFA 0%,#F6F4F3 45%,#FBF4E4 100%);border-radius:6mm;padding:4.5mm 5mm 3.5mm}
.ram .k{font-size:2.7mm;font-weight:700;color:var(--gold);letter-spacing:.1mm}
.ram h2{margin:.8mm 0 .6mm;font-size:6.4mm;font-weight:700;letter-spacing:-.2mm;line-height:1.05}
.ram p{margin:0 0 2.6mm;font-size:2.9mm;color:var(--grey);line-height:1.3}
.ram th{font-size:2.4mm;font-weight:600;color:var(--soft);text-align:right;padding:0 0 1.2mm;border-bottom:.2mm solid var(--hair)}
.ram th:first-child{text-align:left}
.ram td{line-height:1;font-size:3mm;height:4.6mm;text-align:right;padding:0;border-bottom:.15mm solid #E3E3E8}
.ram tr:last-child td{border-bottom:0}
.ram td.dt{text-align:left;white-space:nowrap}.ram td.dt i{font-style:normal;color:var(--soft);display:inline-block;width:6.6mm}
.ram td.fj{color:var(--grey);width:10.5mm}
.ram td.buka{font-weight:800;font-size:4mm;letter-spacing:-.1mm;width:13.5mm;color:var(--indigo)}
.ramnote{font-size:2.4mm;color:var(--grey);margin-top:2.4mm;line-height:1.35}
.foot{position:absolute;left:10mm;right:10mm;bottom:9mm;display:flex;gap:6mm;align-items:center;background:var(--card);border-radius:6mm;padding:4.5mm 6mm}
.qr{width:24mm;height:24mm;flex:none;background:#fff;padding:1.8mm;border-radius:3mm}.qr svg{width:100%;height:100%;display:block}
.foot h3{margin:0;font-size:6mm;font-weight:700;letter-spacing:-.2mm}
.foot p{margin:1mm 0 0;font-size:3mm;color:var(--grey);line-height:1.35}
.foot .url{display:inline-block;margin-top:1.8mm;color:#fff;font-weight:600;font-size:3.2mm;padding:1.1mm 3.6mm;border-radius:5mm;background:linear-gradient(90deg,#3A3480,#7B4FA6)}
.src{margin-left:auto;width:64mm;font-size:2.5mm;line-height:1.4;color:var(--grey)}.src b{color:var(--ink)}
'''
HEAD = '<tr><th></th><th></th><th>Fajr<small>Subuh am</small></th><th>Sunrise<small>Syuruk am</small></th><th>Dhuhr<small>Zohor pm</small></th><th>Asr<small>Asar pm</small></th><th>Maghrib<small>pm</small></th><th>Isha<small>Isyak pm</small></th></tr>'
html = f'''<!doctype html>
<!--
  Singapore prayer times 2027, printable A4 sheet, version 7 (audit fixes)
  Created 30 Dec 2026, 03:10 SGT
  Milestones: v1 colour options 29 Dec 2026. v2 and v3 navy and gold 30 Dec 2026. v4 quiet white style 30 Dec 2026. v5 gradient hero and sunset curve 30 Dec 2026. v6 all prayers equal, key dates card 30 Dec 2026. v7 audit fixes (Malay names, Imsak, contact, darker text) 30 Dec 2026.
  Notes: times copied from the MUIS Prayer Timetable 2027. This sheet is made by Prayer Times Asia.
  Final:
  By Aarif Raziff
-->
<html lang="en"><head><meta charset="utf-8"><title>Prayer times in Singapore 2027 by Prayer Times Asia</title><style>{CSS}</style></head><body><div class="page">
<div class="brand"><img src="logo.png" alt=""> Prayer Times Asia<span>A free timetable for residents and visitors</span></div>
<div class="tiles"><div class="hero"><h1>Prayer times in Singapore.<br><span>All of 2027. On one page.</span></h1><div class="sub">Times follow the MUIS Prayer Timetable 2027.</div></div>
<div class="spark"><div class="k">Expected dates, MUIS confirms</div><b>Key dates in 2027</b><table class="keys"><tr><td>Ramadan begins</td><td><i>Mon</i> 8 Feb</td></tr><tr><td>Eid al-Fitr</td><td><i>Wed</i> 10 Mar</td></tr><tr><td>Day of Arafah</td><td><i>Sun</i> 16 May</td></tr><tr><td>Eid al-Adha</td><td><i>Mon</i> 17 May</td></tr><tr><td>Islamic New Year 1449</td><td><i>Sun</i> 6 Jun</td></tr><tr><td>Prophet's Birthday</td><td><i>Sun</i> 15 Aug</td></tr></table></div></div>
<div class="grid"><div><table class="main">{HEAD}{main_rows()}</table><div class="unit"><b>Rows show the 1st, 11th and 21st.</b> Between rows a time can move up to 10 minutes. Scan for the exact day.<br>Singapore time. Asr follows the Shafi\'i method. Friday prayer (Jumuah) is held at mosques.</div></div>
<div class="ram"><div class="k">8 Feb to 9 Mar</div><h2>Ramadan 1448</h2><p>Break your fast at the bold time. Imsak and Fajr are am.</p>
<table><tr><th>Date</th><th>Imsak</th><th>Fajr</th><th>Iftar</th></tr>{ram_rows()}</table>
<div class="ramnote">Dates are expected. MUIS confirms the start of Ramadan and Eid. Imsak is ten minutes before Fajr.</div></div></div>
<div class="foot"><div class="qr">{QR}</div><div><h3>See today's exact times.</h3><p>Scan with your phone camera. No sign up.<br>Free app for iPhone, Android and Windows. No ads.<br><span class="url">prayertimes.asia/2027</span></p></div>
<div class="src">Made and shared freely by Prayer Times Asia, an independent community app. Times are from the MUIS Prayer Timetable 2027. This is not an official MUIS publication.<br><b>Printed Dec 2026, version 7.</b> Seen an error? Write to salam@prayertimes.asia</div></div>
</div></body></html>'''
open(f'{out}/singapore-2027-v7.html', 'w').write(html)
print('ok')
