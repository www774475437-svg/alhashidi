"""Makes what the sheikh's site shows from what the app carries: the lists of the books and the durar, the covers
as pictures any messenger shows, the letters, and the picture of a shared link. Run after the data changes."""
import json, pathlib, io
from PIL import Image, ImageDraw, ImageFont
from fontTools import subset
from fontTools.ttLib import TTFont

root = pathlib.Path(__file__).resolve().parent.parent
out = root / 'cloudflare/books'
pub = out / 'public'
books = json.loads((root / 'assets/data/books.json').read_text())['books']
posts = json.loads((root / 'assets/data/posts.json').read_text())['posts']
cat = [{k: b[k] for k in ('id', 't', 's', 'c', 'n')} for b in books]
(out / 'src/catalog.json').write_text(json.dumps(cat, ensure_ascii=False))
(out / 'src/durar.json').write_text(json.dumps(
    [{'id': p['id'], 'h': p.get('h', ''), 't': p['t'], 'b': p.get('b', ''), 'p': p.get('p', 0), 'o': p.get('o', 0)} for p in posts if p['k'] == 'q'], ensure_ascii=False))

# the articles: their names in the service, and the words of each in a file of its own
arts = [p for p in posts if p['k'] == 'a']
name = lambda p: p.get('h') or ' '.join(p['t'].split()[:9]) + '…'
(out / 'src/articles.json').write_text(json.dumps([{'id': p['id'], 'h': name(p), 'd': p.get('d', ''), 'o': p.get('o', 0)} for p in arts], ensure_ascii=False))
(pub / 'a').mkdir(exist_ok=True)
for p in arts: (pub / 'a' / f"{p['id']}.txt").write_text(p['t'])

TONE = {'العقيدة والمنهج': '7A4B2A', 'السيرة والحديث': '2F6B5E', 'الفقه والعبادات': '2C5E8C', 'القرآن وحفظه': '1F6F54', 'الخطب والمواعظ': '8C2F39',
        'الآداب والأخلاق': '8A5E24', 'الأسرة والمشاعر': '9A4F6B', 'اللغة والأدب': '5B4B8A', 'الفوائد والمنتقيات': '5C6B2E'}
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
mix = lambda a, b, k: tuple(round(x + (y - x) * k) for x, y in zip(a, b))
F = root / 'assets/fonts'
font = lambda n, s: ImageFont.truetype(str(F / n), s, layout_engine=ImageFont.Layout.RAQM)


def grad(w, h, a, b):
    g = Image.linear_gradient('L').resize((w, h)).rotate(0)
    return Image.composite(Image.new('RGB', (w, h), b), Image.new('RGB', (w, h), a), g)


def lines(d, words, f, wide):
    rows, cur = [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if d.textlength(t, font=f, direction='rtl') > wide and cur:
            rows.append(cur)
            cur = w
        else:
            cur = t
    return rows + [cur]


def drawn(b, W=480):
    H = round(W * 1.43)
    c = rgb(TONE.get(b['c'], '48484A'))
    im = grad(W, H, mix(c, (255, 255, 255), .08), mix(c, (0, 0, 0), .3))
    d = ImageDraw.Draw(im)
    gold = (230, 207, 154)
    d.rounded_rectangle((36, 36, W - 60, H - 36), 18, outline=gold, width=3)
    d.rounded_rectangle((50, 50, W - 74, H - 50), 12, outline=mix(c, gold, .5), width=2)
    n = len(b['t'])
    f = font('ArefRuqaa-Bold.ttf', 52 if n > 30 else 62 if n > 18 else 78)
    rows = lines(d, b['t'].split(), f, W - 170)
    step = f.size * 1.5
    y = H * .46 - step * (len(rows) - 1) / 2
    x = (W - 24) / 2
    for r in rows:
        d.text((x, y), r, font=f, fill=(247, 235, 207), anchor='mm', direction='rtl')
        y += step
    d.line((x - 46, H - 150, x + 46, H - 150), fill=gold, width=2)
    d.text((x, H - 112), 'فيصل الحاشدي', font=font('Tajawal-Bold.ttf', 36), fill=gold, anchor='mm', direction='rtl')
    return im


for b in books:
    src = root / f"assets/covers/{b['id']}.webp"
    im = Image.open(src).convert('RGB') if b.get('k') and src.exists() else drawn(b)
    if im.width > 480:
        im = im.resize((480, round(im.height * 480 / im.width)), Image.LANCZOS)
    im.save(pub / f"c/{b['id']}.jpg", quality=84, optimize=True, progressive=True)

icon = Image.open(root / 'assets/images/icon.png').convert('RGB')
icon.resize((256, 256), Image.LANCZOS).save(pub / 'i/icon.png')
# the picture of the site's own link: his name, and a row of his books
W, H = 1200, 630
im = grad(W, H, (139, 90, 39), (92, 44, 32))
d = ImageDraw.Draw(im)
d.text((W / 2, 118), 'الشيخ فيصل الحاشدي', font=font('ArefRuqaa-Bold.ttf', 92), fill=(250, 240, 218), anchor='mm', direction='rtl')
d.text((W / 2, 212), 'كتبه، وترجمته، ودرره', font=font('Tajawal-Bold.ttf', 40), fill=(230, 207, 154), anchor='mm', direction='rtl')
row = [b['id'] for b in books if b.get('k')][3:9]
w = 164
gap = (W - 80 - w * len(row)) // (len(row) - 1)
for i, k in enumerate(row):
    c = Image.open(pub / f'c/{k}.jpg').resize((w, round(w * 1.43)), Image.LANCZOS)
    im.paste(c, (40 + i * (w + gap), 320))
im.save(pub / 'i/share.jpg', quality=86)

for name, to in (('Tajawal-Medium.ttf', 't5'), ('Tajawal-ExtraBold.ttf', 't8'), ('Amiri-Regular.ttf', 'a')):
    f = TTFont(F / name)
    f.flavor = 'woff2'
    f.save(pub / f'i/{to}.woff2')
print(len(cat), 'books;', sum(1 for p in posts if p['k'] == 'q'), 'durar')
