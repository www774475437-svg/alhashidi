import json,subprocess,os,glob
from PIL import Image
st=json.load(open('/home/claude/work/raw/books_stage.json'))
os.makedirs('/home/claude/work/raw/cov',exist_ok=True)
for r in st:
    src=f"/home/claude/work/raw/pdf/{r['i']:03d}.pdf"
    base=f"/home/claude/work/raw/cov/{r['i']:03d}"
    if not glob.glob(base+'*.png'):
        subprocess.run(['pdftoppm','-r','60','-f','1','-l','1','-png',src,base],capture_output=True)
fs=sorted(glob.glob('/home/claude/work/raw/cov/*.png'))
print(len(fs))
W,H=150,212
cols=10
rows=(len(fs)+cols-1)//cols
sh=Image.new('RGB',(W*cols,H*rows),(255,255,255))
for k,f in enumerate(fs):
    im=Image.open(f).convert('RGB'); im=im.resize((W-4,H-4))
    sh.paste(im,((k%cols)*W+2,(k//cols)*H+2))
sh.save('/home/claude/work/raw/cov_sheet.jpg',quality=80)
print(sh.size)
