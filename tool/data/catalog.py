import json,subprocess,os,glob
from PIL import Image, ImageStat
st=json.load(open('/home/claude/work/raw/books_stage.json'))
OUT='/home/claude/work/out'
os.makedirs(OUT+'/covers',exist_ok=True)
LIVING={29,63}
import re
FIX={'التاج المفقودة':'التاج المفقود','المنتقى من الأحاديث القدسية الصحيحية':'المنتقى من الأحاديث القدسية الصحيحة','كيف نتعامل مع نبع الحنان الوالدين ؟':'كيف نتعامل مع نبع الحنان: الوالدين؟','كيف تنال محبة الله ؟':'كيف تنال محبة الله؟','واهم!: وقفات من واقع الحياة':'واهم: وقفات من واقع الحياة','الصديقة -رضي الله عنها-':'الصديقة رضي الله عنها','الطاهرة -رضي الله عنها-':'الطاهرة رضي الله عنها','فاهم مفاتيح القلوب':'فاهم: مفاتيح القلوب','سقطرى جزيرة الأحلام':'سقطرى: جزيرة الأحلام','حسن الجوار خلق الأبرار':'حسن الجوار: خلق الأبرار','الاعتذار فن وذوق':'الاعتذار: فن وذوق','فتنة النظر أسبابها وعلاجها':'فتنة النظر: أسبابها وعلاجها','نزهة الأحباب شرح منظومة الآداب':'نزهة الأحباب: شرح منظومة الآداب','حبيبات المصطفى ﷺ أمهات المؤمنين':'حبيبات المصطفى ﷺ: أمهات المؤمنين','الصحيح من الأثر في خطب المنبر (4 أجزاء)':'الصحيح من الأثر في خطب المنبر: 4 أجزاء'}
def split(t):
    t=FIX.get(t,t)
    if ': ' in t:
        a,b=t.split(': ',1)
        return a.strip(), b.replace(': ','، ').strip()
    return t,''   # covers that draw eyes or birds: the app's own drawn cover is used instead
def trim(im):
    # white margins of a scanned cover, and the scanner's strip under it, are cut off: at most 9% a side
    g=im.convert('L'); w,h=g.size; px=g.load()
    def white_row(y): return sum(1 for x in range(0,w,3) if px[x,y]>232)/((w+2)//3)
    def white_col(x): return sum(1 for y in range(0,h,3) if px[x,y]>232)/((h+2)//3)
    t=0
    while t<h*0.09 and white_row(t)>0.80: t+=1
    b=h-1
    while b>h*0.91 and white_row(b)>0.80: b-=1
    l=0
    while l<w*0.09 and white_col(l)>0.80: l+=1
    r=w-1
    while r>w*0.91 and white_col(r)>0.80: r-=1
    return im.crop((l,t,r+1,b+1))
books=[]; k=0
for r in st:
    if r.get('tarjama'): continue
    k+=1
    bid=f'b{k:02d}'
    f=glob.glob(f"/home/claude/work/raw/cov/{r['i']:03d}*.png")[0]
    im=Image.open(f).convert('RGB')
    small=im.resize((60,84))
    px=[small.getpixel((x,y)) for x in range(60) for y in range(84)]
    nonwhite=sum(1 for p in px if min(p)<225)/len(px)
    has=nonwhite>0.2 and r['i'] not in LIVING
    if has:
        src=f"/home/claude/work/raw/pdf/{r['i']:03d}.pdf"
        tmp=f"/home/claude/work/raw/cov/hi{r['i']:03d}"
        if not glob.glob(tmp+'*.png'):
            subprocess.run(['pdftoppm','-r','72','-f','1','-l','1','-png',src,tmp],capture_output=True)
        hi=trim(Image.open(glob.glob(tmp+'*.png')[0]).convert('RGB'))
        w=320; h=int(hi.size[1]*w/hi.size[0]); h=min(h,int(w*1.5))
        hi=hi.resize((w,int(hi.size[1]*w/hi.size[0])),Image.LANCZOS).crop((0,0,w,h))
        hi.save(f'{OUT}/covers/{bid}.webp',quality=74,method=6)
    t,sub=split(r['t'])
    books.append(dict(id=bid,t=t,s=sub,c='السيرة والحديث' if r['c'] in('الحديث','السيرة والتراجم') else r['c'],n=r['n'],z=r['z'],u=r['u'],k=1 if has else 0))
    print(bid,round(nonwhite,2),has,r['t'])
# the same file twice under two names is one book: the first stays, and the numbers of the others do not move
seen=set(); keep=[]
for x in books:
    key=(x['n'],x['z'])
    if key in seen:
        print('same file twice:',x['id'],x['t']); 
        try: os.remove(f"{OUT}/covers/{x['id']}.webp")
        except OSError: pass
        continue
    seen.add(key); keep.append(x)
books=keep
json.dump({'v':1,'books':books},open(OUT+'/books.json','w'),ensure_ascii=False,separators=(',',':'))
print(len(books),sum(b['k'] for b in books),'covers')
