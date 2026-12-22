import json,urllib.request,urllib.parse,os,sys,time
UA={'User-Agent':'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/126 Safari/537.36'}
b=json.load(open('/home/claude/work/raw/ia_books.json'))
for x in b:
    if not x['pdf']: print('nopdf',x['i'],x['title']); continue
    u=x['pdf'][0]
    p=urllib.parse.urlsplit(u)
    u2=urllib.parse.urlunsplit((p.scheme,p.netloc,urllib.parse.quote(urllib.parse.unquote(p.path)),p.query,''))
    f=f"/home/claude/work/raw/pdf/{x['i']:03d}.pdf"
    if os.path.exists(f) and os.path.getsize(f)>1000: continue
    for k in range(3):
        try:
            d=urllib.request.urlopen(urllib.request.Request(u2,headers=UA),timeout=180).read()
            open(f,'wb').write(d); print(x['i'],len(d)//1024,'KB',flush=True); break
        except Exception as e:
            print('ERR',x['i'],e,flush=True); time.sleep(3)
print('done')
