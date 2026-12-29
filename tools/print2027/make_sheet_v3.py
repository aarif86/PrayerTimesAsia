#!/usr/bin/env python3
"""v2 of the printable A4 Singapore 2027 timetable (MUIS data), Prayer Times Asia branded.
Usage: make_sheet_v3.py OUTDIR   (expects logo.png in OUTDIR)"""
import json, sys, datetime as dt, io
import segno
out = sys.argv[1]
D = json.load(open('data/muis/2027.json'))['days']
URL = 'https://prayertimes.asia/2027'
buf = io.BytesIO()
segno.make(URL, error='q').save(buf, kind='svg', scale=1, border=0, dark='#151A45', xmldecl=False, nl=False, svgns=True, omitsize=True)
QR = buf.getvalue().decode()
MON = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec']
def t12(s):
    h, m = map(int, s.split(':')); return f'{h % 12 or 12}:{m:02d}'
def main_rows():
    r = []
    for mi in range(12):
        for j, d in enumerate([1, 11, 21]):
            v = D[f'2027-{mi+1:02d}-{d:02d}']
            mc = f'<td class="m" rowspan="3"><span>{MON[mi]}</span></td>' if j == 0 else ''
            cells = ''.join(f'<td class="{"mg" if i == 4 else ""}">{t12(x)}</td>' for i, x in enumerate(v))
            r.append(f'<tr class="g{mi % 2} r{j}">{mc}<td class="d">{d}</td>{cells}</tr>')
    return ''.join(r)
def ram_rows():
    s = dt.date(2027, 2, 8); r = []
    for i in range(30):
        day = s + dt.timedelta(days=i); v = D[day.isoformat()]
        r.append(f'<tr class="{"fri" if day.weekday() == 4 else ""}"><td class="n">{i+1}</td><td class="dt">{day.strftime("%a")} {day.day} {day.strftime("%b")}</td><td>{t12(v[0])}</td><td class="buka">{t12(v[4])}</td></tr>')
    return ''.join(r)
KAWUNG = "url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='40' height='40' viewBox='0 0 40 40'%3E%3Cg fill='none' stroke='%23E2B65A' stroke-width='1'%3E%3Cellipse cx='10' cy='10' rx='9' ry='4.2' transform='rotate(45 10 10)'/%3E%3Cellipse cx='30' cy='10' rx='9' ry='4.2' transform='rotate(-45 30 10)'/%3E%3Cellipse cx='10' cy='30' rx='9' ry='4.2' transform='rotate(-45 10 30)'/%3E%3Cellipse cx='30' cy='30' rx='9' ry='4.2' transform='rotate(45 30 30)'/%3E%3Ccircle cx='20' cy='20' r='1.4' fill='%23E2B65A' stroke='none'/%3E%3C/g%3E%3C/svg%3E\")"
MOON = '<svg viewBox="0 0 24 24" width="100%" height="100%"><path fill="#E2B65A" d="M20.5 15.2A9 9 0 0 1 8.8 3.5a9 9 0 1 0 11.7 11.7z"/><path fill="#E2B65A" d="M17.5 4.2l.8 1.9 2 .2-1.5 1.3.5 2-1.8-1.1-1.7 1.1.4-2-1.5-1.3 2-.2z"/></svg>'
CSS = '''
@page{size:A4;margin:0}*{box-sizing:border-box}
:root{--navy:#151A45;--indigo:#3A3480;--gold:#E2B65A;--goldtxt:#85600C;--cream:#FBF6EA;--goldtint:#F8E9BE;--line:#E7E1D0;--mute:#5B6088}
body{margin:0;background:#fff;font-family:"Inter","Nunito","Segoe UI",system-ui,sans-serif;color:var(--navy)}
.page{width:210mm;height:297mm;padding:8mm;position:relative;overflow:hidden;background:#fff}
.hero{position:relative;background:linear-gradient(120deg,#151A45 0%,#262B5E 55%,#3A3480 100%);border-radius:6mm;color:#fff;height:43mm;padding:6mm 7mm;display:flex;align-items:center;gap:5.5mm;overflow:hidden}
.hero:before{content:"";position:absolute;inset:0;background-image:KAWUNG;background-size:9mm 9mm;opacity:.2}
.hero:after{content:"";position:absolute;left:3mm;right:3mm;bottom:2.2mm;border-bottom:.35mm dashed #F2EEE9;opacity:.7}
.hero>*{position:relative;z-index:1}
.hero img{width:25mm;height:25mm;border-radius:6mm;box-shadow:0 0 0 .6mm rgba(255,255,255,.18)}
.kick{font-size:3mm;font-weight:700;letter-spacing:.5mm;text-transform:uppercase;color:var(--gold)}
.hero h1{margin:1.2mm 0 1.4mm;font-size:8.2mm;line-height:1;font-weight:800;letter-spacing:-.25mm;white-space:nowrap}
.hero p{margin:0;font-size:3.5mm;color:#EEF0FA;line-height:1.35}
.hero p b{color:var(--gold)}
.yr{margin-left:auto;text-align:center;line-height:1;flex:none;padding:0 3mm 0 6mm}
.yr b{display:block;font-size:13mm;font-weight:500;color:#F2EEE9;letter-spacing:.8mm;padding:0 1mm 2mm;margin-bottom:2.2mm;border-bottom:.4mm solid var(--gold)}
.yr span{font-size:2.5mm;font-weight:700;letter-spacing:.35mm;color:var(--gold)}
.grid{display:grid;grid-template-columns:1fr 64mm;gap:5mm;margin-top:4.5mm;align-items:start}
table{border-collapse:separate;border-spacing:0;width:100%;font-variant-numeric:tabular-nums}
.main th{font-size:3.1mm;font-weight:800;padding:0 0 1.6mm;text-align:center;color:var(--navy);border-bottom:.6mm solid var(--navy)}
.main th small{display:block;font-size:2.3mm;font-weight:600;color:var(--mute)}
.main th.mg{color:var(--goldtxt)}
.main td{text-align:center;font-size:3.55mm;font-weight:500;height:5.3mm;padding:0}
.main tr.g0 td{background:var(--cream)}
.main tr.r2 td{border-bottom:.25mm solid var(--line)}
.main td.m{width:11mm;background:#fff!important;border-bottom:.25mm solid var(--line);padding:0 1mm 0 0}
.main td.m span{display:flex;align-items:center;justify-content:center;height:13.2mm;border-radius:2.4mm;background:var(--navy);color:#fff;font-weight:800;font-size:3.3mm;letter-spacing:.2mm}
.main tr.g1 td.m span{background:var(--indigo)}
.main td.d{width:7mm;color:var(--mute);font-size:3mm;font-weight:600}
.main td.mg{font-weight:800;color:var(--navy);background:var(--goldtint)!important}
.ram{border-radius:5mm;overflow:hidden;border:.6mm solid var(--navy);background:#fff}
.ram .rh{background:var(--navy);color:#fff;padding:3mm 3.5mm;display:flex;align-items:center;gap:2.5mm;position:relative;overflow:hidden}
.ram .rh:before{content:"";position:absolute;inset:0;background-image:KAWUNG;background-size:8mm 8mm;opacity:.16}
.ram .rh>*{position:relative}
.ram .moon{width:9mm;height:9mm;flex:none}
.ram h2{margin:0;font-size:4.6mm;font-weight:800;line-height:1.1}
.ram h2 small{display:block;font-size:2.6mm;font-weight:600;color:var(--gold);margin-top:.6mm}
.ram th{font-size:2.5mm;font-weight:700;padding:1.3mm 0 1mm;color:var(--mute);border-bottom:.3mm solid var(--line)}
.ram th.b{color:var(--goldtxt);font-weight:800}
.ram td{text-align:center;font-size:3.05mm;height:4.75mm;border-bottom:.2mm solid var(--line);padding:0}
.ram td.n{color:#9A9FBE;font-size:2.5mm;width:6mm}
.ram td.dt{text-align:left;padding-left:.8mm;white-space:nowrap}
.ram td{line-height:1}.ram td.buka{background:var(--goldtint);color:var(--navy);font-weight:900;font-size:4.2mm;width:17mm}
.ram tr.fri td.dt{font-weight:800}

.ramnote{font-size:2.4mm;padding:1.8mm 2mm 2.2mm;border-top:.2mm solid var(--line);text-align:center;color:var(--mute);line-height:1.3}
.foot{position:absolute;left:8mm;right:8mm;bottom:8mm;height:34mm;display:flex;gap:5mm;align-items:center;background:var(--cream);border-radius:6mm;padding:4mm 5mm;border:.3mm solid var(--line)}
.qr{width:26mm;height:26mm;padding:2mm;background:#fff;border-radius:3mm;border:.5mm solid var(--navy);flex:none}.qr svg{width:100%;height:100%;display:block}
.foot h3{margin:0;font-size:5.6mm;font-weight:800;letter-spacing:-.1mm}
.foot p{margin:1mm 0 0;font-size:3.05mm;line-height:1.35;color:#3d426e}
.foot .url{display:inline-block;margin-top:1.6mm;font-weight:800;color:#fff;background:var(--indigo);border-radius:5mm;padding:1.2mm 3.4mm;font-size:3.7mm}
.src{margin-left:auto;width:60mm;font-size:2.5mm;line-height:1.38;color:#3d426e;border-left:.5mm solid var(--gold);padding-left:3.5mm}
.src b{color:var(--navy)}
'''.replace('KAWUNG', KAWUNG)
HEAD = '<tr><th></th><th></th><th>Fajr<small>am</small></th><th>Sunrise<small>am</small></th><th>Dhuhr<small>pm</small></th><th>Asr<small>pm</small></th><th class="mg">Maghrib<small>pm</small></th><th>Isha<small>pm</small></th></tr>'
html = f'''<!doctype html>
<!--
  Singapore prayer times 2027, printable A4 sheet, version 3
  Created 30 Dec 2026, 00:10 SGT
  Milestones: v1 three colour options 29 Dec 2026. v2 Prayer Times Asia branded sheet 30 Dec 2026.
  Notes: times copied from the MUIS Prayer Timetable 2027. This sheet is made by Prayer Times Asia.
  Final:
  By Aarif Raziff
-->
<html lang="en"><head><meta charset="utf-8"><title>Prayer times in Singapore 2027 by Prayer Times Asia</title><style>{CSS}</style></head><body><div class="page">
<div class="hero"><img src="logo.png" alt="Prayer Times Asia"><div><div class="kick">A free timetable from Prayer Times Asia</div><h1>Prayer times in Singapore</h1><p>Local times for the whole year, for residents and visitors.<br>Times follow the <b>MUIS Prayer Timetable 2027</b>.</p></div><div class="yr"><b>2027</b><span>1448 to 1449 AH</span></div></div>
<div class="grid"><table class="main">{HEAD}{main_rows()}</table>
<div><div class="ram"><div class="rh"><div class="moon">{MOON}</div><h2>Ramadan 1448<small>Break your fast at the bold time</small></h2></div>
<table><tr><th></th><th>Date</th><th>Fajr<br>am</th><th class="b">Iftar<br>Maghrib pm</th></tr>{ram_rows()}</table>
<div class="ramnote">Ramadan is expected from Mon 8 Feb and Eid on Wed 10 Mar 2027. MUIS confirms the dates.</div></div></div></div>
<div class="foot"><div class="qr">{QR}</div><div><h3>Get the free app</h3><p>Scan to see today's exact times and install the app.<br>For iPhone, Android and Windows. Qibla and azan. No ads.</p><span class="url">prayertimes.asia/2027</span></div>
<div class="src"><b>About this sheet.</b> Made and shared freely by Prayer Times Asia, an independent community app. Times are copied from the MUIS Prayer Timetable 2027. This is not an official MUIS publication. Rows show the 1st, 11th and 21st of each month and a time can shift a few minutes between rows.</div></div>
</div></body></html>'''
open(f'{out}/singapore-2027-v3.html', 'w').write(html)
print('ok')
