import re,json,sys,time,urllib.request,html
UA={'User-Agent':'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/126 Safari/537.36'}
def get(u):
    for k in range(4):
        try:
            return urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=40).read().decode('utf-8','replace')
        except Exception as e:
            err=e; time.sleep(3)
    print('FAIL',u,err,file=sys.stderr); return None
posts={}
before=None
MAX=int(sys.argv[1]) if len(sys.argv)>1 else 60
for n in range(MAX):
    u='https://t.me/s/nnnnaan'+(f'?before={before}' if before else '')
    h=get(u)
    if not h: break
    blocks=re.split(r'<div class="tgme_widget_message_wrap',h)[1:]
    ids=[]
    for b in blocks:
        m=re.search(r'data-post="nnnnaan/(\d+)"',b)
        if not m: continue
        pid=int(m.group(1)); ids.append(pid)
        t=re.search(r'<div class="tgme_widget_message_text js-message_text"[^>]*>(.*?)</div>\s*(?:<div class="tgme_widget_message_(?:footer|reactions|link_preview)|<a class="tgme_widget_message_link_preview)',b,re.S)
        if not t:
            t=re.search(r'<div class="tgme_widget_message_text js-message_text"[^>]*>(.*?)</div>',b,re.S)
        txt=''
        if t:
            x=t.group(1)
            x=re.sub(r'<br\s*/?>','\n',x)
            x=re.sub(r'<blockquote[^>]*>','\n❝',x); x=x.replace('</blockquote>','\n')
            x=re.sub(r'<[^>]+>','',x)
            txt=html.unescape(x).strip()
        d=re.search(r'<time datetime="([^"]+)"',b)
        fwd='tgme_widget_message_forwarded_from' in b
        media=('photo' if 'tgme_widget_message_photo_wrap' in b else '')+(' doc' if 'tgme_widget_message_document' in b else '')+(' video' if 'tgme_widget_message_video' in b else '')+(' voice' if 'tgme_widget_message_voice' in b or 'tgme_widget_message_audio' in b else '')
        doc=re.search(r'tgme_widget_message_document_title[^>]*>([^<]+)<',b)
        posts[pid]=dict(id=pid,t=txt,d=d.group(1) if d else '',fwd=fwd,media=media.strip(),doc=html.unescape(doc.group(1)) if doc else '')
    if not ids: break
    before=min(ids)
    if before<=1: break
    time.sleep(0.5)
    if n%10==9:
        json.dump(sorted(posts.values(),key=lambda p:-p['id']),open('/home/claude/work/raw/tg_posts.json','w'),ensure_ascii=False)
        print(n,len(posts),before,flush=True)
json.dump(sorted(posts.values(),key=lambda p:-p['id']),open('/home/claude/work/raw/tg_posts.json','w'),ensure_ascii=False)
print('done',len(posts),before)
