import json,re
p=json.load(open('/home/claude/work/raw/tg_posts.json'))
books=json.load(open('/home/claude/work/out/books.json'))['books']
def norm(s):
    s=re.sub('[\u064B-\u065F\u0670\u0640]','',s)
    for a,b in (('أ','ا'),('إ','ا'),('آ','ا'),('ى','ي'),('ة','ه')): s=s.replace(a,b)
    return ' '.join(re.sub(r'[^\u0621-\u064A0-9 ]',' ',s).split())
bk={norm(b['t']):b['id'] for b in books}
def book_of(tags):
    for t in tags:
        n=norm(t.replace('_',' '))
        for k,v in bk.items():
            if len(n)>6 and (n==k or n.startswith(k) or k.startswith(n)): return v
    return ''
EMO=re.compile('[\U0001F000-\U0001FAFF\u2600-\u27BF\u2190-\u21FF\u2B00-\u2BFF\uFE0F\u200d\u23E9-\u23FA\u25A0-\u25FF\u2700-\u27BF⏺〰]')
DROP=re.compile(r'(t\.me/|whatsapp\.com|wa\.me|http|ساهم\.?\s?في|فالدال|انشر تؤجر|أنشر تؤجر|القناة على|قناة الشيخ ع|للاشتراك|اشترك معنا|أو تيليجرام|رابط القناة|قناة نشر العلم|تابعونا|مونتاج|لتحميل الكتاب|نكتفي بهذا|ونكمل في|ننصح الجميع|^تابع\b|^يتبع)')
SIGN=re.compile(r'الحاشدي')
out=[]
seen=set()
for x in p:
    if x['fwd'] or len(x['t'])<70: continue
    raw=x['t'].replace('\u200f','').replace('\u200e','')
    tags=re.findall(r'#([\w\u0600-\u06FF_]+)',raw)
    lines=[]
    for l in raw.split('\n'):
        l=EMO.sub('',l).replace('*','').replace('❝','').replace('《','«').replace('》','»')
        l=re.sub(r'#[\w\u0600-\u06FF_#]+','',l)
        l=re.sub(r'[ \t]+',' ',l).strip()
        if not l: lines.append(''); continue
        if DROP.search(l): continue
        if re.fullmatch(r'[\W_ـ]+',l): continue   # ornament lines
        lines.append(l)
    # trim empties
    while lines and not lines[0]: lines.pop(0)
    while lines and not lines[-1]: lines.pop()
    own=False
    # the signature at the end
    for _ in range(3):
        if lines and (SIGN.search(lines[-1]) and len(lines[-1])<70 or lines[-1] in('حفظه الله','حفظه الله تعالى','عفا الله عنه')):
            if SIGN.search(lines[-1]): own=True
            lines.pop()
            while lines and not lines[-1]: lines.pop()
    body=[]
    for l in lines:
        if l=='' and (not body or body[-1]==''): continue
        body.append(l)
    if not body: continue
    title=''
    if len(body)>2 and len(body[0])<=60 and not body[0].endswith(('.','،',':','؛')) or (len(body)>2 and len(body[0])<=60 and body[1]==''):
        title=body[0].strip(' :.-'); body=body[1:]
        while body and not body[0]: body.pop(0)
    text='\n'.join(body).strip()
    if len(text)<60 or len(text)>6000: continue
    key=norm(text)[:90]
    if key in seen: continue
    seen.add(key)
    if re.search(r'(للشيخ|قراءة الشيخ|من أجمل كتب|حمل|للتحميل)',title+' '+text[:80]) and len(text)<200: continue
    out.append(dict(id=x['id'],d=x['d'][:10],h=title,t=text,o=1 if own else 0,b=book_of(tags),k='q' if len(text)<=420 else 'a'))
own=[o for o in out if o['o']]
print(len(out),'own',len(own),'q',sum(1 for o in out if o['k']=='q'),'own q',sum(1 for o in own if o['k']=='q'),'with book',sum(1 for o in out if o['b']))
# keep: every signed post, and the newest of the rest up to a size
keep=own+[o for o in out if not o['o']][:260]
keep.sort(key=lambda o:-o['id'])
json.dump({'v':1,'posts':keep},open('/home/claude/work/out/posts.json','w'),ensure_ascii=False,separators=(',',':'))
import os
print(len(keep),os.path.getsize('/home/claude/work/out/posts.json')//1024,'KB')
for o in keep[:5]+own[40:44]:
    print('---',o['id'],o['k'],o['o'],o['b'],'|',o['h']); print(o['t'][:260])
