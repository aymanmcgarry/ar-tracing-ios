import urllib.request,io,os
from concurrent.futures import ThreadPoolExecutor,ProcessPoolExecutor
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
B='https://bhl-open-data.s3.amazonaws.com/images/%s/%s_%04d.jp2'
S={'haeckel':('kunstformenderna00haec',554),'redoute':('mobot31753000795820',187),'gould':('monographTrochi1Goul',314),'gould4':('monographTrochi4Goul',340),'par':('monographParadi00Elli',208)}
def one(a):
    k,b,i=a;p='pl/%s_%04d.jpg'%(k,i)
    if os.path.exists(p):return 0
    try:
        d=urllib.request.urlopen(B%(b,b,i),timeout=60).read();im=Image.open(io.BytesIO(d));im.reduce=1 if max(im.size)<5000 else 2;im.load()
        im=im.convert('RGB');sat=im.resize((60,80)).convert('HSV').split()[1]
        im.thumbnail((1900,1900));im.save(p,quality=88)
    except Exception as e:return str(e)
    return 0
if __name__=='__main__':
    os.makedirs('pl',exist_ok=True);J=[(k,b,i) for k,(b,n) in S.items() for i in range(1,n+1)]
    with ProcessPoolExecutor(6) as ex:r=list(ex.map(one,J,chunksize=4))
    print([x for x in r if x][:5],len(J))
