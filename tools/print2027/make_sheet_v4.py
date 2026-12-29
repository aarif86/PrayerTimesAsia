#!/usr/bin/env python3
"""v4 of the printable A4 Singapore 2027 timetable: quiet, white, typographic take.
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
        r.append(f'<tr><td class="dt"><i>{day.strftime("%a")}</i> {day.day} {day.strftime("%b")}</td><td class="fj">{t12(v[0])}</td><td class="buka">{t12(v[4])}</td></tr>')
    return ''.join(r)
CSS = '''
@page{size:A4;margin:0}*{box-sizing:border-box}
:root{--ink:#1D1D1F;--grey:#6E6E73;--soft:#86868B;--card:#F5F5F7;--hair:#D2D2D7;--indigo:#3A3480;--gold:#B98A2B}
body{margin:0;background:#fff;font-family:"Inter","SF Pro Display","Segoe UI",system-ui,sans-serif;color:var(--ink);-webkit-font-smoothing:antialiased}
.page{width:210mm;height:297mm;padding:10mm 12mm 10mm;position:relative;overflow:hidden;background:#fff}
.brand{display:flex;align-items:center;gap:2.5mm;font-size:3.2mm;font-weight:600;color:var(--ink)}
.brand img{width:8mm;height:8mm;border-radius:1.9mm}
.brand span{margin-left:auto;color:var(--soft);font-weight:500}
h1{margin:5.5mm 0 0;font-size:12.5mm;line-height:1.04;font-weight:700;letter-spacing:-.5mm}
h1 em{font-style:normal;background:linear-gradient(90deg,#3A3480 0%,#7A5AA8 45%,#C9962F 100%);-webkit-background-clip:text;background-clip:text;color:transparent}
.sub{margin:2.6mm 0 0;font-size:4.1mm;color:var(--grey);font-weight:500;letter-spacing:-.05mm}
.grid{display:grid;grid-template-columns:1fr 60mm;gap:8mm;margin-top:5.5mm;align-items:start}
table{border-collapse:collapse;width:100%;font-variant-numeric:tabular-nums}
.main th{font-size:2.9mm;font-weight:600;color:var(--grey);text-align:right;padding:0 1.5mm 1.8mm 0;border-bottom:.25mm solid var(--ink)}
.main th.mg{color:var(--ink);font-weight:700}
.main td{text-align:right;font-size:3.5mm;height:4.5mm;padding:0 1.5mm 0 0;font-weight:400}
.main tr.r0 td{padding-top:.5mm;height:5mm}.main tr.r2 td{padding-bottom:.5mm;height:5mm;border-bottom:.2mm solid var(--hair)}
.main td.m{text-align:left;vertical-align:top;padding:.75mm 0 0;font-size:3.5mm;font-weight:700;width:12mm;border-bottom:.2mm solid var(--hair)}
.main td.d{color:var(--soft);font-size:3mm;width:7mm}
.main td.mg{font-weight:700}
.unit{font-size:2.6mm;color:var(--soft);margin-top:2mm}
.ram{background:var(--card);border-radius:5mm;padding:4.5mm 4.5mm 3.5mm}
.ram .k{font-size:2.7mm;font-weight:700;color:var(--gold);letter-spacing:.1mm}
.ram h2{margin:.8mm 0 .6mm;font-size:6.4mm;font-weight:700;letter-spacing:-.2mm;line-height:1.05}
.ram p{margin:0 0 2.6mm;font-size:2.9mm;color:var(--grey);line-height:1.3}
.ram th{font-size:2.4mm;font-weight:600;color:var(--soft);text-align:right;padding:0 0 1.2mm;border-bottom:.2mm solid var(--hair)}
.ram th:first-child{text-align:left}
.ram td{font-size:3mm;height:4.3mm;text-align:right;padding:0;border-bottom:.15mm solid #E3E3E8}
.ram tr:last-child td{border-bottom:0}
.ram td.dt{text-align:left;white-space:nowrap}.ram td.dt i{font-style:normal;color:var(--soft);display:inline-block;width:7.2mm}
.ram td.fj{color:var(--grey)}
.ram td.buka{font-weight:800;font-size:4mm;letter-spacing:-.1mm;width:15mm}
.ramnote{font-size:2.4mm;color:var(--soft);margin-top:2.4mm;line-height:1.35}
.foot{position:absolute;left:12mm;right:12mm;bottom:10mm;display:flex;gap:6mm;align-items:center;border-top:.2mm solid var(--hair);padding-top:5mm}
.qr{width:23mm;height:23mm;flex:none}.qr svg{width:100%;height:100%;display:block}
.foot h3{margin:0;font-size:6mm;font-weight:700;letter-spacing:-.2mm}
.foot p{margin:1mm 0 0;font-size:3mm;color:var(--grey);line-height:1.35}
.foot .url{color:var(--indigo);font-weight:600}
.src{margin-left:auto;width:62mm;font-size:2.4mm;line-height:1.4;color:var(--soft)}
'''
HEAD = '<tr><th></th><th></th><th>Fajr</th><th>Sunrise</th><th>Dhuhr</th><th>Asr</th><th class="mg">Maghrib</th><th>Isha</th></tr>'
html = f'''<!doctype html>
<!--
  Singapore prayer times 2027, printable A4 sheet, version 4 (quiet white style)
  Created 30 Dec 2026, 02:50 SGT
  Milestones: v1 colour options 29 Dec 2026. v2 and v3 navy and gold 30 Dec 2026. v4 quiet white style 30 Dec 2026.
  Notes: times copied from the MUIS Prayer Timetable 2027. This sheet is made by Prayer Times Asia.
  Final:
  By Aarif Raziff
-->
<html lang="en"><head><meta charset="utf-8"><title>Prayer times in Singapore 2027 by Prayer Times Asia</title><style>{CSS}</style></head><body><div class="page">
<div class="brand"><img src="logo.png" alt=""> Prayer Times Asia<span>A free timetable for residents and visitors</span></div>
<h1>Prayer times in Singapore.<br><em>All of 2027. On one page.</em></h1>
<div class="sub">Times follow the MUIS Prayer Timetable 2027.</div>
<div class="grid"><div><table class="main">{HEAD}{main_rows()}</table><div class="unit">Fajr and Sunrise are am. All other times are pm. Rows show the 1st, 11th and 21st of each month.</div></div>
<div class="ram"><div class="k">8 Feb to 9 Mar</div><h2>Ramadan 1448</h2><p>Break your fast at the bold time.</p>
<table><tr><th>Date</th><th>Fajr</th><th>Iftar</th></tr>{ram_rows()}</table>
<div class="ramnote">Dates are expected. MUIS confirms the start of Ramadan and Eid.</div></div></div>
<div class="foot"><div class="qr">{QR}</div><div><h3>Get the free app.</h3><p>Scan for today's exact times, Qibla and azan.<br>iPhone, Android and Windows. No ads. <span class="url">prayertimes.asia/2027</span></p></div>
<div class="src">Made and shared freely by Prayer Times Asia, an independent community app. Times are copied from the MUIS Prayer Timetable 2027. This is not an official MUIS publication. A time can shift a few minutes between rows.</div></div>
</div></body></html>'''
open(f'{out}/singapore-2027-v4.html', 'w').write(html)
print('ok')
