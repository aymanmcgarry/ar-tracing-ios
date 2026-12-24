import sys,glob
from PIL import Image,ImageDraw
from concurrent.futures import ThreadPoolExecutor
import numpy as np
k,mn=sys.argv[1],float(sys.argv[2])
def ld(f):
    im=Image.open(f);im.draft('RGB',(420,420));im=im.convert('RGB');im.thumbnail((196,270))
    a=np.asarray(im.convert('HSV').resize((60,80)));return f,im,(a[...,1]>90).mean()
with ThreadPoolExecutor(4) as e:F=[x for x in e.map(ld,sorted(glob.glob(f'pl/{k}_*.jpg'))) if x[2]>mn]
print(k,len(F))
for s in range(0,len(F),50):
    o=Image.new('RGB',(2000,1430),'white');d=ImageDraw.Draw(o)
    for j,(f,im,_) in enumerate(F[s:s+50]):
        o.paste(im,(j%10*200,j//10*286+12));d.text((j%10*200,j//10*286),f[-8:-4],fill='red')
    o.save(f'c2_{k}_{s//50}.jpg')
