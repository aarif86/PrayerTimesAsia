/** The look shared by every generated page (city pages, planner). Same tokens as the home page and site/pages.css:
 *  Inter, white or black, soft gold buttons. No bright orange. */
export const CSS = `
  @font-face{font-family:"Inter";font-weight:100 900;font-display:swap;src:url("/fonts/inter-latin-ext-wght-normal.woff2") format("woff2");unicode-range:U+0100-02BA,U+1E00-1E9F,U+1EF2-1EFF,U+20A0-20AB,U+20AD-20C0}
  @font-face{font-family:"Inter";font-weight:100 900;font-display:swap;src:url("/fonts/inter-latin-wght-normal.woff2") format("woff2");unicode-range:U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215}
  :root{--night:#000;--card:#1d1d1f;--line:rgba(255,255,255,.14);--text:#f5f5f7;--muted:#a1a1a6;--gold:#e8c779;--goldbtn:linear-gradient(180deg,#f2d892,#e0b964);--nav:rgba(22,22,23,.78);--radius:24px;color-scheme:dark;
    --font:"Inter",ui-sans-serif,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
  :root[data-theme=light]{--night:#fff;--card:#f5f5f7;--line:rgba(0,0,0,.12);--text:#1d1d1f;--muted:#66666b;--gold:#8a6212;--nav:rgba(255,255,255,.78);color-scheme:light}
  *{box-sizing:border-box}
  html{-webkit-text-size-adjust:100%;overflow-x:clip}
  body{margin:0;background:var(--night);color:var(--text);font-family:var(--font);font-size:17px;line-height:1.5;-webkit-font-smoothing:antialiased;overflow-x:clip}
  a{color:var(--gold)}
  .wrap{max-width:980px;margin:0 auto;padding:0 22px}
  header.top{position:sticky;top:0;z-index:10;backdrop-filter:saturate(1.8) blur(20px);-webkit-backdrop-filter:saturate(1.8) blur(20px);background:var(--nav);border-bottom:1px solid var(--line)}
  header.top .wrap{display:flex;align-items:center;justify-content:space-between;height:52px;gap:10px}
  .brand{display:flex;align-items:center;gap:10px;color:var(--text);text-decoration:none;font-weight:600;letter-spacing:-.02em;white-space:nowrap}
  .brand img{width:26px;height:26px;border-radius:7px}
  .tr{display:flex;align-items:center;gap:8px}
  .langs{display:flex;gap:2px}.langs a{border:1px solid transparent;border-radius:999px;padding:6px 11px;font-size:.78rem;font-weight:600;color:var(--muted);text-decoration:none;min-height:34px;display:inline-flex;align-items:center}
  .langs a[aria-current]{background:var(--card);color:var(--text);border-color:transparent}
  .mode{width:34px;height:34px;flex:none;border-radius:50%;border:0;padding:0;background:var(--card);color:var(--text);cursor:pointer;display:grid;place-items:center}.mode[hidden]{display:none}.mode svg{width:15px;height:15px}
  .btn{display:inline-flex;align-items:center;justify-content:center;background:var(--goldbtn);color:#1b1505;font-weight:500;border-radius:999px;padding:12px 22px;min-height:46px;text-decoration:none;margin:4px 8px 4px 0;border:0;font-family:inherit;font-size:1rem;cursor:pointer}
  .cta{display:flex;flex-wrap:wrap;gap:10px;margin:14px 0}.cta .btn{margin:0}
  .btn.o{background:none;color:var(--gold);border:1px solid var(--gold)}
  .btn.sm{padding:8px 14px;min-height:40px;font-size:.9rem;margin:0}
  .pair{display:flex;flex-wrap:wrap;gap:12px;margin-top:14px}
  @media(max-width:520px){.tr .btn.sm{display:none}}
  :lang(th),:lang(my),:lang(km),:lang(si),:lang(hi),:lang(ne){letter-spacing:0!important;text-transform:none}
  h1{font-size:clamp(38px,7vw,68px);font-weight:700;margin:36px 0 14px;letter-spacing:-.04em;line-height:1.06;text-wrap:balance}
  h2{font-size:clamp(26px,3.6vw,38px);font-weight:700;letter-spacing:-.03em;line-height:1.12;margin:64px 0 16px}
  .srcbadge{margin:8px 0;font-size:.9rem}.srcbadge span{color:var(--muted)}.srcbadge b{display:inline-block;border:1px solid var(--gold);border-radius:99px;padding:2px 12px;color:var(--gold);margin-left:6px}
  .eyebrow{display:inline-block;font-size:clamp(17px,1.8vw,20px);font-weight:600;color:var(--gold);margin-top:40px}
  .date{color:var(--muted);margin:0 0 14px}.lead{color:var(--muted);font-size:clamp(18px,2vw,21px);font-weight:500;line-height:1.42;letter-spacing:-.012em}
  .times{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:12px;margin:18px 0 6px;padding:0;list-style:none}
  .times li{background:var(--card);border-radius:var(--radius);padding:18px 20px}
  .times b{display:block;color:var(--muted);font-weight:700;font-size:.9rem}
  .times span{font-size:1.7rem;font-weight:700;letter-spacing:-.03em;color:var(--text);white-space:nowrap}
  .card{background:var(--card);border-radius:var(--radius);padding:22px 26px;margin:14px 0}
  .card p{margin:6px 0}
  main>.printbrand+nav.date{margin-top:22px}
  table{width:100%;border-collapse:collapse;font-size:.92rem}
  th,td{text-align:left;padding:9px 10px;border-bottom:1px solid var(--line);white-space:nowrap}
  th{color:var(--muted);font-weight:700}
  tr.now td{color:var(--gold);font-weight:700}
  .scroll{overflow-x:auto;border-radius:var(--radius);padding:6px 10px;margin:10px 0;background:var(--card)}
  details{margin:10px 0}summary{cursor:pointer;font-weight:700}
  dt{font-weight:600;font-size:1.1rem;margin-top:24px}dd{margin:4px 0 0;color:var(--muted)}
  .links{display:flex;flex-wrap:wrap;gap:8px;padding:0;list-style:none}
  .links a{display:inline-block;background:var(--card);border-radius:999px;padding:9px 17px;text-decoration:none;color:var(--text);font-size:.95rem}
  footer{color:var(--muted);padding:34px 0 70px;margin-top:80px;border-top:1px solid var(--line);font-size:.8rem}
  footer a{color:var(--muted)}
  footer .wrap{display:flex;flex-wrap:wrap;justify-content:space-between;gap:14px}
  @media print{
    .printbrand{display:flex!important}
    body{background:#fff!important;color:#000!important;font-size:11pt}header.top,footer,.noprint,.cta{display:none!important}
    .card,.scroll,.times li{background:#fff!important;border:1px solid #999!important;color:#000!important}
    .times span,tr.now td,a,.eyebrow{color:#000!important}th,.date,.lead,dd{color:#333!important}
    table{font-size:9pt}th,td{padding:3px 5px;border-bottom:1px solid #bbb}
    h2{break-after:avoid}table,.card{break-inside:avoid}.print-only{display:block!important}
  }
  .print-only{display:none}
  .printbrand{align-items:center;gap:10px;font-weight:800;margin-bottom:8px}.printbrand img{border-radius:8px}
  [dir=rtl] th,[dir=rtl] td{text-align:right}
  @media(max-width:700px){.langs a{padding:6px 8px;font-size:.72rem}.tr{gap:5px}}
  @media(max-width:560px){.bt{display:none}.scroll.fit td,.scroll.fit th{white-space:normal}}
`
export const THEME = `<script>(function(){var t=null;try{t=localStorage.getItem('pta-theme')}catch(e){}if(t!=='light'&&t!=='dark'){t=window.matchMedia&&window.matchMedia('(prefers-color-scheme: light)').matches?'light':'dark'}document.documentElement.setAttribute('data-theme',t);var m=document.querySelector('meta[name="theme-color"]');if(m)m.content=t==='light'?'#ffffff':'#000000'})()</script>`
export const TOGGLE = `<script>(function(){var b=document.querySelector('.mode');if(!b)return;b.hidden=false;function paint(){var m=document.querySelector('meta[name="theme-color"]');if(m)m.content=document.documentElement.getAttribute('data-theme')==='light'?'#ffffff':'#000000';b.innerHTML=document.documentElement.getAttribute('data-theme')==='light'?'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4.2" fill="currentColor"/><path d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.6 1.6M17.1 17.1l1.6 1.6M5.3 18.7l1.6-1.6M17.1 6.9l1.6-1.6"/></svg>':'<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M20.5 14.2A8.5 8.5 0 0 1 9.8 3.5a.7.7 0 0 0-.9-.8A9.9 9.9 0 1 0 21.3 15.1a.7.7 0 0 0-.8-.9z"/></svg>'}paint();b.addEventListener('click',function(){var t=document.documentElement.getAttribute('data-theme')==='light'?'dark':'light';document.documentElement.setAttribute('data-theme',t);try{localStorage.setItem('pta-theme',t)}catch(e){}paint()})})()</script>`

