"""The store pictures of «الشيخ فيصل الحاشدي», in the manner of the pictures of «تبيان القرآن»: each page of the
app inside a tilted phone on a printed lattice, the app's mark above it, and a line of words.
usage: store_art.py <shots dir> <out dir> <prefix> <width> <height>      the tall pictures (store/art.json)
       store_art.py banner <phone shots dir> <out file>                   the wide picture of Google Play (1024x500)
"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

BOLD, HEAVY = 'assets/fonts/Tajawal-Bold.ttf', 'assets/fonts/Tajawal-ExtraBold.ttf'
ICON = 'assets/images/icon.png'
GOLD = (201, 158, 84)


def font(size, path=HEAVY):
    return ImageFont.truetype(path, size, layout_engine=ImageFont.Layout.RAQM)


def ar(d, xy, text, f, fill, anchor='ma'):
    d.text(xy, text, font=f, fill=fill, anchor=anchor, direction='rtl', language='ar')


def lattice(size, r, ink, width):
    """Crossing circles, fine and clear as a printed ornament."""
    W, H = size
    lay = Image.new('RGBA', size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    for row in range(-1, int(H / (r * 0.866)) + 3):
        for col in range(-1, W // r + 2):
            cx, cy = col * r + (r // 2 if row % 2 else 0), int(row * r * 0.866)
            ld.ellipse([cx - r, cy - r, cx + r, cy + r], outline=ink, width=width)
    return lay


def ground(W, H, dark):
    top, bot = ((44, 22, 24), (16, 8, 9)) if dark else ((252, 248, 240), (241, 231, 213))
    g = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(g)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    g = g.convert('RGBA')
    g.alpha_composite(lattice((W, H), W // 5, (214, 170, 90, 50) if dark else (150, 106, 50, 50), max(2, W // 480)))
    return g


def phone(shot, width, dark, pad=False):
    """The page inside a phone: dark edge, thin golden rim."""
    sw = width
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    b = int(sw * (0.022 if pad else 0.032))
    rad = int(sw * (0.045 if pad else 0.13))
    fw, fh = sw + 2 * b, sh + 2 * b
    S = 2
    body = Image.new('RGBA', (fw * S, fh * S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle([0, 0, fw * S - 1, fh * S - 1], (rad + b) * S, fill=(214, 170, 90, 255) if dark else (196, 152, 78, 255))
    e = max(3, int(sw * 0.006)) * S
    bd.rounded_rectangle([e, e, fw * S - 1 - e, fh * S - 1 - e], (rad + b) * S - e, fill=(22, 16, 14, 255))
    body = body.resize((fw, fh), Image.LANCZOS)
    mask = Image.new('L', (sw * S, sh * S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw * S - 1, sh * S - 1], rad * S, fill=255)
    body.paste(shot, (b, b), mask.resize((sw, sh), Image.LANCZOS))
    return body


def put(canvas, img, cx, cy, angle, depth=1.0):
    W = canvas.width
    r = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = int(cx - r.width / 2), int(cy - r.height / 2)
    sh = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    sh.paste((30, 14, 8, 255), (x + int(W / 60 * depth), y + int(W / 28 * depth)), r.split()[3].point(lambda v: int(v * 0.45)))
    canvas.alpha_composite(sh.filter(ImageFilter.GaussianBlur(W // 40)))
    canvas.paste(r, (x, y), r)


def mark(size):
    ic = Image.open(ICON).convert('RGBA').resize((size, size), Image.LANCZOS)
    m = Image.new('L', (size * 2, size * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size * 2 - 1, size * 2 - 1], int(size * 0.46), fill=255)
    ic.putalpha(m.resize((size, size), Image.LANCZOS))
    return ic


def fit(d, text, size, maxw, path=HEAVY):
    while size > 20 and d.textlength(text, font=font(size, path), direction='rtl', language='ar') > maxw:
        size -= 2
    return font(size, path)


def tall(SRC, OUT, PRE, W, H):
    pad = PRE.startswith('ipad')
    os.makedirs(OUT, exist_ok=True)
    n = 0
    for it in json.load(open('store/art.json', encoding='utf-8')):
        f = os.path.join(SRC, it['shot'] + '.png')
        if not os.path.exists(f):
            print('missing', f)
            continue
        dark = bool(it.get('dark'))
        c = ground(W, H, dark)
        d = ImageDraw.Draw(c)
        # a thin golden frame, as round a printed page
        m = int(W * 0.028)
        d.rounded_rectangle([m, m, W - m, H - m], int(W * 0.05), outline=GOLD + (150,), width=max(2, W // 430))
        isz = int(W * (0.10 if pad else 0.125))
        iy = int(H * 0.04)
        ic = mark(isz)
        c.alpha_composite(ic, ((W - isz) // 2, iy))
        y = iy + isz + int(H * 0.016)
        a, b = it['title']
        f1 = fit(d, a, int(W * (0.066 if pad else 0.082)), W * 0.84)
        ar(d, (W // 2, y), a, f1, (246, 236, 220) if dark else (58, 34, 22))
        y += int(f1.size * 1.42)
        f2 = fit(d, b, int(W * (0.066 if pad else 0.082)), W * 0.84)
        ar(d, (W // 2, y), b, f2, (228, 186, 110) if dark else (139, 84, 39))
        y += int(f2.size * 1.5)
        if it.get('sub'):
            f3 = fit(d, it['sub'], int(W * (0.030 if pad else 0.037)), W * 0.84, BOLD)
            ar(d, (W // 2, y), it['sub'], f3, (206, 190, 170) if dark else (122, 100, 80))
            y += int(f3.size * 1.9)
        pw = int(W * (0.58 if pad else 0.76))
        tilt = it.get('tilt', -6 if n % 2 == 0 else 6)
        main = phone(Image.open(f).convert('RGB'), pw, dark, pad)
        back = it.get('back')
        if back and os.path.exists(os.path.join(SRC, back + '.png')):
            bk = phone(Image.open(os.path.join(SRC, back + '.png')).convert('RGB'), int(pw * 0.9), dark, pad)
            side = -1 if tilt < 0 else 1
            put(c, bk, W // 2 + side * int(W * 0.42), y + int((H - y) * 0.66), tilt * 2.3, 0.7)
        put(c, main, W // 2, y + int(H * 0.03) + main.height // 2 + int(H * 0.012), tilt)
        n += 1
        c.convert('RGB').save(os.path.join(OUT, f'{PRE}{n:02d}.png'))
        print('made', PRE, n, it['shot'])


def banner(SRC, OUT):
    W, H, S = 1024, 500, 2
    c = Image.new('RGB', (W * S, H * S))
    d = ImageDraw.Draw(c)
    top, bot = (66, 26, 32), (20, 8, 10)
    for y in range(H * S):
        t = y / (H * S)
        d.line([(0, y), (W * S, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    c = c.convert('RGBA')
    glow = Image.new('RGBA', c.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([-80 * S, 40 * S, 620 * S, 640 * S], fill=(214, 150, 90, 64))
    c.alpha_composite(glow.filter(ImageFilter.GaussianBlur(90 * S)))
    c.alpha_composite(lattice(c.size, 96 * S, (214, 170, 90, 42), 2))
    d = ImageDraw.Draw(c)
    d.rounded_rectangle([14 * S, 14 * S, (W - 14) * S, (H - 14) * S], 22 * S, outline=GOLD + (120,), width=2)

    def ph(name, width):
        return phone(Image.open(os.path.join(SRC, name + '.png')).convert('RGB'), width, True)

    pw = 190 * S
    put(c, ph('02_lib', int(pw * 0.86)), 122 * S, 340 * S, 10, 0.5)
    put(c, ph('04_book', int(pw * 0.86)), 424 * S, 340 * S, -10, 0.5)
    put(c, ph('01_home', pw), 272 * S, 308 * S, 0, 0.5)
    cx = 776 * S
    isz = 112 * S
    ring = Image.new('RGBA', c.size, (0, 0, 0, 0))
    ImageDraw.Draw(ring).rounded_rectangle([cx - isz // 2 - 3 * S, 52 * S - 3 * S, cx + isz // 2 + 3 * S, 52 * S + isz + 3 * S], int(isz * 0.25), fill=GOLD + (255,))
    c.alpha_composite(ring)
    c.alpha_composite(mark(isz), (cx - isz // 2, 52 * S))
    d = ImageDraw.Draw(c)
    ar(d, (cx, 186 * S), 'الشيخ فيصل الحاشدي', fit(d, 'الشيخ فيصل الحاشدي', 50 * S, 440 * S), (250, 240, 226))
    ar(d, (cx, 266 * S), 'كتبه · ترجمته · درره', fit(d, 'كتبه · ترجمته · درره', 34 * S, 420 * S), (228, 186, 110))
    d.line([(cx - 120 * S, 330 * S), (cx + 120 * S, 330 * S)], fill=GOLD + (170,), width=S)
    ar(d, (cx, 346 * S), '80 كتابًا تُقرأ داخل التطبيق وبلا إنترنت', fit(d, '80 كتابًا تُقرأ داخل التطبيق وبلا إنترنت', 23 * S, 430 * S, BOLD), (220, 204, 184))
    ar(d, (cx, 394 * S), 'اسأل الشيخ · مقالات · مظهر ليلي', fit(d, 'اسأل الشيخ · مقالات · مظهر ليلي', 20 * S, 430 * S, BOLD), (178, 152, 124))
    c.convert('RGB').resize((W, H), Image.LANCZOS).save(OUT)
    print('made', OUT)


if __name__ == '__main__':
    if sys.argv[1] == 'banner':
        banner(sys.argv[2], sys.argv[3])
    else:
        tall(sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5]))
