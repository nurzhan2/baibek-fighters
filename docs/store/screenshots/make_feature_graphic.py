"""Feature graphic Google Play 1024x500: HTML -> PNG через Playwright.
Берёт кадры android-phone/ru (сначала запустите make_screens.py), шрифт Oswald из mobile/assets/fonts.
Запуск: python docs/store/screenshots/make_feature_graphic.py
"""
import os
import pathlib

from PIL import Image
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
FONT = pathlib.Path(ROOT, 'mobile', 'assets', 'fonts', 'Oswald.ttf').as_posix()
A = pathlib.Path(HERE, 'android-phone', 'ru').as_posix()

HTML = f'''<!doctype html><meta charset="utf-8"><style>
@font-face {{ font-family: Oswald; src: url("file:///{FONT}"); font-weight: 200 700; }}
* {{ margin:0; box-sizing:border-box }}
body {{ width:1024px; height:500px; overflow:hidden; background:#000; position:relative; font-family: Oswald, sans-serif; }}
.glow {{ position:absolute; inset:0; background:
  radial-gradient(520px 340px at 18% 0%, #1A4210 0%, rgba(12,34,12,.7) 45%, transparent 100%),
  radial-gradient(420px 300px at 92% 100%, rgba(81,211,58,.22), transparent 70%); }}
.title {{ position:absolute; left:56px; top:96px; color:#fff; text-transform:uppercase; font-weight:700; line-height:.98; }}
.title .a {{ font-size:104px; letter-spacing:1px; display:block }}
.title .b {{ font-size:104px; letter-spacing:1px; display:block;
  background:linear-gradient(90deg,#98DE1E,#51D33A 55%,#05C754); -webkit-background-clip:text; color:transparent }}
.tag {{ position:absolute; left:60px; top:340px; color:#B9B9B9; font-size:25px; font-weight:400; letter-spacing:.5px; text-transform:uppercase }}
.tag i {{ color:#51D33A; font-style:normal; padding:0 8px }}
.bar {{ position:absolute; left:60px; top:394px; width:96px; height:6px; border-radius:3px; background:linear-gradient(90deg,#98DE1E,#05C754) }}
.ph {{ position:absolute; width:222px; border-radius:30px; border:3px solid #2A2A2A; overflow:hidden; box-shadow:0 14px 40px rgba(0,0,0,.7); background:#000 }}
.ph img {{ display:block; width:100% }}
.p1 {{ left:588px; top:46px; transform:rotate(-4deg) }}
.p2 {{ left:812px; top:92px; transform:rotate(3deg) }}
</style>
<div class="glow"></div>
<div class="title"><span class="a">Baibek</span><span class="b">Fighters</span></div>
<div class="tag">QR-вход<i>/</i>абонемент<i>/</i>стрик</div><div class="bar"></div>
<div class="ph p1"><img src="file:///{A}/01-home.png"></div>
<div class="ph p2"><img src="file:///{A}/04-plans.png"></div>
'''

if __name__ == '__main__':
    tmp = os.path.join(HERE, '_fg.html')
    open(tmp, 'w', encoding='utf-8').write(HTML)
    out = os.path.join(HERE, 'play-feature-graphic.png')
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--allow-file-access-from-files'])
        pg = b.new_page(viewport={'width': 1024, 'height': 500}, device_scale_factor=1)
        pg.goto('file:///' + pathlib.Path(tmp).as_posix())
        pg.wait_for_timeout(1000)
        pg.screenshot(path=out)
        b.close()
    os.remove(tmp)
    Image.open(out).convert('RGB').save(out)
    print('ok', Image.open(out).size)
