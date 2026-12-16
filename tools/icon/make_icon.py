"""앱 아이콘 만들기. 원본(source.png)의 둥근 흰 카드를 걷어 내고 그림만 뽑아
바탕이 끝까지 찬 일체형 아이콘으로 다시 만든다 (모양은 폰이 자른다).
실행: python tools/icon/make_icon.py"""
import os, re
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
BG = (252, 251, 250)
os.chdir(ROOT)

src = np.asarray(Image.open('tools/icon/source.png').convert('RGB')).astype(float)
src = src[205:1000, 215:1035]                      # 카드 안쪽, 그림이 있는 곳만
bg = np.array(BG, float)
a = ((bg - src) / bg).max(axis=2)
a = np.where(a < .012, 0, a)                       # 카드의 옅은 얼룩 지움
rgb = np.where(a[..., None] > 0, (src - bg * (1 - a[..., None])) / np.maximum(a[..., None], 1e-6), bg)
art = Image.fromarray(np.dstack([rgb.clip(0, 255), a * 255]).round().astype('uint8'), 'RGBA')
art = art.crop(art.getchannel('A').point(lambda v: 255 if v > 12 else 0).getbbox())


def icon(size, ratio, opaque=True):
    """ratio = 그림 폭 / 아이콘 폭"""
    w = round(size * ratio); h = round(art.height * w / art.width)
    im = Image.new('RGBA', (size, size), BG + (255 if opaque else 0,))
    im.alpha_composite(art.resize((w, h), Image.LANCZOS), ((size - w) // 2, (size - h) // 2))
    return im.convert('RGB') if opaque else im


def save(im, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, optimize=True)


FULL, ADAPTIVE = .72, .50   # 적응형은 108dp 가운데 66dp 원 안에 들어오게
save(icon(1024, FULL), 'assets/icon/app_icon.png')
save(icon(1024, ADAPTIVE, False), 'assets/icon/app_icon_foreground.png')
res = 'android/app/src/main/res'
for d, k in dict(mdpi=1, hdpi=1.5, xhdpi=2, xxhdpi=3, xxxhdpi=4).items():
    save(icon(int(48 * k), FULL), f'{res}/mipmap-{d}/ic_launcher.png')
    save(icon(int(108 * k), ADAPTIVE, False), f'{res}/drawable-{d}/ic_launcher_foreground.png')
os.makedirs(f'{res}/mipmap-anydpi-v26', exist_ok=True)
open(f'{res}/mipmap-anydpi-v26/ic_launcher.xml', 'w', encoding='utf-8', newline='\n').write(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
    '</adaptive-icon>\n')
open(f'{res}/values/colors.xml', 'w', encoding='utf-8', newline='\n').write(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
    '    <color name="ic_launcher_background">#%02X%02X%02X</color>\n</resources>\n' % BG)
for n in (192, 512):
    save(icon(n, FULL), f'web/icons/Icon-{n}.png')
    save(icon(n, .62), f'web/icons/Icon-maskable-{n}.png')
save(icon(64, .86), 'web/favicon.png')
ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for f in os.listdir(ios):
    if f.endswith('.png'):
        save(icon(Image.open(f'{ios}/{f}').width, FULL), f'{ios}/{f}')
