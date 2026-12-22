import json,re,os,subprocess,sys
from PIL import Image
b=json.load(open('/home/claude/work/raw/ia_books.json'))
def norm(s):
    s=re.sub('[\u064B-\u065F\u0670\u0640]','',s)
    s=s.replace('أ','ا').replace('إ','ا').replace('آ','ا').replace('ى','ي').replace('ة','ه')
    return re.sub(r'[^\u0621-\u064A0-9 ]',' ',s).split()
CATS=[
 ('العقيدة والمنهج',['التوحيد','عقيده','عظمه الله','رساله اخويه','التبليغ','الفتن','الرضا','محبه الله','المجاهد']),
 ('السيرة والتراجم',['السيره','المصفي','الصديقه','الطاهره','حبيبات','امه في رجل','بلده طيبه']),
 ('الحديث',['القدسيه']),
 ('الفقه والعبادات',['صلاه','الصائمين','للصائمين','بيت الله العتيق','الدعاء','حرز']),
 ('القرآن وحفظه',['حافظ القران','الحفظ']),
 ('الخطب والمواعظ',['خطب','المواعظ','مواعظ','الخطيب']),
 ('الأسرة والمشاعر',['المشاعر','الاولاد','الوالدين','ولدي','النساء']),
 ('اللغة والأدب',['البلاغه','الترقيم','الاشعار','الامثال','التحفه السنيه','الكتابه','الجوال']),
 ('الفوائد والمنتقيات',['الفوائد','فوائد','الكنز','الخواطر','رسائل اخويه']),
 ('الآداب والأخلاق',['الصدر','السكينه','الاخوه','الحوار','ذوقيات','للقلوب','القلوب','التاج','الاخلاق','الاعتذار','الجوار','الضيافه','الارحام','الظلم','النظر','الاداب','التاجر','الابتلاء','نتوب','التوفيق','الملوك','واهم','الفراسه','الرجال']),
]
def cat(t):
    n=' '.join(norm(t))
    for c,keys in CATS:
        for k in keys:
            if k in n: return c
    return 'متفرقات'
seen={}
out=[]
os.makedirs('/home/claude/work/out/covers',exist_ok=True)
for x in b:
    f=f"/home/claude/work/raw/pdf/{x['i']:03d}.pdf"
    if not os.path.exists(f): continue
    t=x['title'].replace(' ،',':').replace(' – ',': ').replace('  ',' ').strip()
    t=re.sub(r'\s*:\s*',': ',t)
    key=' '.join(norm(x['title'])[:4])
    if 'فيض المشاعر' in x['title']: key='__tarjama'
    info=subprocess.run(['pdfinfo',f],capture_output=True,text=True).stdout
    m=re.search(r'Pages:\s+(\d+)',info); n=int(m.group(1)) if m else 0
    size=os.path.getsize(f)
    rec=dict(i=x['i'],t=t,c=cat(x['title']),n=n,z=size,u=x['pdf'][0],src=x['url'])
    if key in seen:
        old=seen[key]
        print('DUP',t,'|',old['t'],old['n'],n)
        if n>old['n']:  # keep the fuller copy, at the first one's place
            old.update(n=n,z=size,u=rec['u'],i=rec['i'],src=rec['src'])
        continue
    seen[key]=rec
    if key=='__tarjama': rec['tarjama']=1
    out.append(rec)
print(len(out))
from collections import Counter
print(Counter(r['c'] for r in out))
for r in out:
    if r['c']=='متفرقات': print('  misc:',r['t'])
json.dump(out,open('/home/claude/work/raw/books_stage.json','w'),ensure_ascii=False,indent=1)
