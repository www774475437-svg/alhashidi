import re,json,sys,time,urllib.request,urllib.parse,html,os
UA={'User-Agent':'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/126 Safari/537.36'}
def get(u,binary=False):
    for k in range(3):
        try:
            r=urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=40)
            d=r.read()
            return d if binary else d.decode('utf-8','replace')
        except Exception as e:
            err=e; time.sleep(2)
    print('FAIL',u,err,file=sys.stderr); return None
out='/home/claude/work/raw/ia'
links=[]
for p in range(1,8):
    u='https://www.islamancient.com/author/252/' + ('' if p==1 else f'page/{p}/')
    h=get(u)
    if not h: break
    found=re.findall(r'<h\d[^>]*>\s*<a[^>]+href="(https://www\.islamancient\.com/[^"]+)"[^>]*>(.*?)</a>',h,re.S)
    new=[(a,html.unescape(re.sub('<.*?>','',t)).strip()) for a,t in found if '/author/' not in a and '/category/' not in a]
    new=[x for x in new if x not in links]
    if not new: break
    links+=new
print(len(links),'links')
books=[]
for i,(u,t) in enumerate(links):
    h=get(u)
    if not h: continue
    open(f'{out}/{i:03d}.html','w').write(h)
    og=re.search(r'property="og:image"\s+content="([^"]+)"',h)
    desc=re.search(r'property="og:description"\s+content="([^"]*)"',h)
    pdfs=list(dict.fromkeys(re.findall(r'href="([^"]+\.pdf[^"]*)"',h,re.I)))
    cats=[html.unescape(c) for c in re.findall(r'rel="category tag">([^<]+)<',h)]
    books.append(dict(i=i,url=u,title=t,img=og.group(1) if og else '',desc=html.unescape(desc.group(1)) if desc else '',pdf=pdfs,cats=list(dict.fromkeys(cats))))
    time.sleep(0.4)
json.dump(books,open('/home/claude/work/raw/ia_books.json','w'),ensure_ascii=False,indent=1)
print('done',len(books))
