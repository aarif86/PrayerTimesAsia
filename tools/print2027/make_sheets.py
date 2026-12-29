#!/usr/bin/env python3
"""Builds the printable A4 Singapore 2027 timetable mockups (MUIS data) as HTML.
Usage: make_sheets.py OUTDIR   (expects logo.png in OUTDIR)"""
import json, sys, datetime as dt, base64, io, os
import segno
out = sys.argv[1]
D = json.load(open('data/muis/2027.json'))['days']
URL = 'https://prayertimes.asia/2027'
q = segno.make(URL, error=dt.__name__ and 'q')
buf = io.BytesIO(); q.save(buf, kind='svg', scale=1, border=0, dark='#151A45', xmldecl=False, nl=False, svgns=True, omitsize=True)
qr_svg = buf.getvalue().decode()
MON = ['January','February','March','April','May','June','July','August','September','October','November','December']
def t12(s):
    h, m = map(int, s.split(':')); h = h % 12 or 12
    return f'{h}:{m:02d}'
def rows_main(days):
    r = []
    for mi in range(12):
        for d in days:
            k = f'2027-{mi+1:02d}-{d:02d}'
            v = D[k]; wd = dt.date.fromisoformat(k).strftime('%a')
            first = d == days[0]
            lab = f'<b>{MON[mi][:3]}</b>' if first else ''
            r.append(f'<tr class="{"mstart" if first else ""}"><td class="m">{lab}</td><td class="d">{d}</td>' + ''.join(f'<td>{t12(x)}</td>' for x in v) + '</tr>')
    return '\n'.join(r)
def rows_ram():
    s = dt.date(2027,2,8); r = []
    for i in range(30):
        day = s + dt.timedelta(days=i); k = day.isoformat(); v = D[k]
        fri = day.weekday() == 4
        r.append(f'<tr class="{"fri" if fri else ""}"><td class="n">{i+1}</td><td class="dt">{day.strftime("%a")} {day.day} {day.strftime("%b")}</td><td>{t12(v[0])}</td><td class="buka">{t12(v[4])}</td></tr>')
    return '\n'.join(r)
LOGO = 'logo.png'
HEAD = '<tr><th></th><th></th><th>Fajr<small>am</small></th><th>Sunrise<small>am</small></th><th>Dhuhr<small>pm</small></th><th>Asr<small>pm</small></th><th>Maghrib<small>pm</small></th><th>Isha<small>pm</small></th></tr>'
THEMES = {
 'A-navy-gold': dict(ink='#151A45', accent='#C9962F', tint='#FBF6EA', head='#151A45', headtxt='#fff', buka='#151A45', bukabg='#F7E7B8', line='#E6E1D2', note='Navy and gold, the Prayer Times Asia look on white.'),
 'B-sky': dict(ink='#262B5E', accent='#3A3480', tint='#F1F2FB', head='#3A3480', headtxt='#fff', buka='#262B5E', bukabg='#E1E2F7', line='#DCDDEF', note='Soft indigo and sky tint, lighter on the eye and on the ink.'),
 'C-sand-coral': dict(ink='#151A45', accent='#C0553F', tint='#FBF3EE', head='#F2EEE9', headtxt='#151A45', buka='#8E2F1F', bukabg='#F9DDD3', line='#EADCD3', note='Warm sand with a muted coral, header kept light to save ink.'),
}
CSS = '''
@page{size:A4;margin:0}*{box-sizing:border-box}
body{margin:0;background:#fff;font-family:"Nunito","SF Pro Rounded","Segoe UI",system-ui,sans-serif;color:var(--ink)}
.page{width:210mm;height:297mm;padding:9mm 9mm 8mm;position:relative;overflow:hidden;background:#fff}
.top{display:flex;align-items:center;gap:5mm;padding-bottom:3.5mm;border-bottom:1.2mm solid var(--accent)}
.top img{width:19mm;height:19mm;border-radius:4.5mm}
.top h1{margin:0;font-size:9.4mm;line-height:1;letter-spacing:-.2mm}
.top p{margin:1.2mm 0 0;font-size:3.4mm;color:var(--accent);font-weight:700}
.top .yr{margin-left:auto;font-size:15mm;font-weight:900;color:var(--accent);line-height:1}
.grid{display:grid;grid-template-columns:1fr 66mm;gap:5mm;margin-top:4mm}
table{border-collapse:collapse;width:100%;font-variant-numeric:tabular-nums}
.main th{background:var(--head);color:var(--headtxt);font-size:3.1mm;padding:1.6mm .5mm;text-align:center}
.main th small{display:block;font-size:2.2mm;font-weight:600;opacity:.8}
.main td{text-align:center;font-size:3.5mm;height:5.5mm;padding:0;border-bottom:.2mm solid var(--line)}
.main td.m{width:9mm;text-align:left;padding-left:1.5mm;font-size:3.3mm;color:var(--accent)}
.main td.d{width:7mm;color:#6a6f93;font-size:3mm}
.main tr.mstart td{border-top:.5mm solid var(--accent)}
.main tr:nth-child(6n+1) td,.main tr:nth-child(6n+2) td,.main tr:nth-child(6n+3) td{}
.main tr:nth-child(odd) td{background:var(--tint)}
.ram{border:.7mm solid var(--accent);border-radius:3mm;overflow:hidden}
.ram h2{margin:0;padding:2.4mm 2mm;background:var(--accent);color:#fff;font-size:4.2mm;text-align:center;line-height:1.15}
.ram h2 small{display:block;font-size:2.7mm;font-weight:600;opacity:.95}
.ram th{font-size:2.7mm;padding:1.2mm 0;background:var(--tint);color:var(--ink)}
.ram td{text-align:center;font-size:3.1mm;height:5.45mm;border-bottom:.2mm solid var(--line);padding:0}
.ram td.n{color:#8a8fb0;font-size:2.6mm;width:6mm}
.ram td.dt{text-align:left;padding-left:1mm;white-space:nowrap}
.ram td.buka{background:var(--bukabg);color:var(--buka);font-weight:900;font-size:4.3mm}
.ram tr.fri td.dt{font-weight:800}
.ramnote{font-size:2.5mm;padding:1.4mm 2mm 1.8mm;text-align:center;color:#5b6088;line-height:1.25}
.foot{position:absolute;left:9mm;right:9mm;bottom:8mm;display:flex;gap:5mm;align-items:center;border-top:.5mm solid var(--accent);padding-top:3mm}
.qr{width:25mm;height:25mm;padding:1.6mm;border:.5mm solid var(--line);border-radius:2.5mm;flex:none}.qr svg{width:100%;height:100%;display:block}
.foot h3{margin:0;font-size:5mm}.foot p{margin:.8mm 0 0;font-size:3mm;line-height:1.3;color:#4a4f78}
.foot .url{font-weight:900;color:var(--accent);font-size:4.2mm}
.foot .r{margin-left:auto;text-align:right;font-size:2.6mm;color:#5b6088;max-width:62mm;line-height:1.3}
'''
def sheet(name, th):
    css = ':root{'+''.join(f'--{k}:{v};' for k,v in th.items() if k!='note')+'}'+CSS
    return f'''<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Singapore prayer times 2027 {name}</title><style>{css}</style></head><body><div class="page">
<div class="top"><img src="{LOGO}" alt=""><div><h1>Singapore Prayer Times</h1><p>Official MUIS timetable for the whole year. Times in Singapore time.</p></div><div class="yr">2027</div></div>
<div class="grid"><table class="main">{HEAD}{rows_main([1,11,21])}</table>
<div><div class="ram"><h2>Ramadan 1448<small>Break your fast at Maghrib, the bold time</small></h2>
<table><tr><th></th><th>Date</th><th>Fajr<br>am</th><th>Buka<br>pm</th></tr>{rows_ram()}</table>
<div class="ramnote">Ramadan is expected to begin on Mon 8 Feb 2027 and Eid on Wed 10 Mar. MUIS confirms the dates by moon sighting.</div></div></div></div>
<div class="foot"><div class="qr">{qr_svg}</div><div><h3>Scan for today's prayer times</h3><p>Exact times for every day of the year, on your phone, free.<br><span class="url">prayertimes.asia/2027</span></p></div>
<div class="r">Rows show the 1st, 11th and 21st of each month. Between rows a time can shift by a few minutes, so scan the code for an exact day.<br>Prayer Times Asia. Free, no ads. Please follow your local religious authority.</div></div>
</div></body></html>'''
for n, th in THEMES.items():
    open(f'{out}/{n}.html','w').write(sheet(n, th))
print('ok')
