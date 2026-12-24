import cv2,numpy as np,sys
from lib import sal,keep,vib,fill
HU="""goldenthroat|White-tailed goldenthroat|0118 empress-brilliant|Empress brilliant|0134 golden-bellied-starfrontlet|Golden-bellied starfrontlet|0142 goulds-jewelfront|Gould’s jewelfront|0198 goulds-inca|Gould’s inca|0214 blue-tufted-starthroat|Blue-tufted starthroat|0250 green-firecrown|Green-backed firecrown|0258 fernandez-firecrown|Juan Fernández firecrown|0266 golden-puffleg|Golden-breasted puffleg|0294 emerald-puffleg|Emerald-bellied puffleg|0318"""
OR="""percivals-cattleya|Percival’s cattleya|0019 slipper-orchid|Sander’s slipper orchid|0023 dows-cattleya|Dow’s cattleya|0031 lawrences-cattleya|Lawrence’s cattleya|0061 nun-orchid|Madagascar nun orchid|0083 tulip-cattleya|Tulip cattleya|0095 pencil-orchid|Pencil orchid|0125 white-nun|White nun orchid|0183 christmas-orchid|Christmas orchid|0207 orange-orchid|Orange orchid|0211"""
BU="""monarch|Monarch|0051 pipevine-swallowtail|Pipevine swallowtail|0039 zebra-swallowtail|Zebra swallowtail|0043 cloudless-sulphur|Cloudless sulphur|0047 queen-butterfly|Queen|0055 red-spotted-purple|Red-spotted purple|0067 question-mark|Question mark|0071 gulf-fritillary|Gulf fritillary|0075 polyphemus-moth|Polyphemus moth|0215 luna-moth|Luna moth|0219"""
PA="""scarlet-macaw|Scarlet macaw|0025 yellow-cockatoo|Yellow-crested cockatoo|0019 pink-cockatoo|Pink cockatoo|0021 blue-yellow-macaw|Blue-and-yellow macaw|0027 lears-macaw|Lear’s macaw|0029 pale-headed-rosella|Pale-headed rosella|0049 red-capped-parrot|Red-capped parrot|0053 eastern-rosella|Eastern rosella|0057 cockatiels|Cockatiels|0065 red-collared-lorikeet|Red-collared lorikeet|0079"""
FI="""john-dory|John Dory|0083 plaice|Plaice|0085 red-mullet|Red mullet|0115 gurnard|Gurnard|0121 thornback-ray|Thornback ray|0167 anglerfish|Anglerfish|0175 porpoise|Harbor porpoise|0185 salmon|Atlantic salmon|0197 wolffish|Wolffish|0149 sculpin|Fourhorn sculpin|0217"""
MU="""plums-and-custard|Plums and custard|0121 scarlet-elf-cup|Scarlet elf cup|0085 chanterelle|Chanterelle|0151 peppery-bolete|Peppery bolete|0127 horn-of-plenty|Horn of plenty|0207 rustgill|Spectacular rustgill|0213 copper-spike|Copper spike|0269 orange-bolete|Orange bolete|0279 herald-of-winter|Herald of winter|0075 scaly-tooth|Scaly tooth|0205"""
CROP={'gould4':(.03,.90,.03,.975),'reich':(.03,.955,.03,.97),'abbot':(.05,.89,.09,.94),'lear':(.02,.985,.02,.98),'bloch':(.03,.97,.02,.98),'fungi':(.03,.90,.0,.985)}
FEW={'empress-brilliant':.5,'peppery-bolete':.02,'orange-bolete':.5}
LOW={'scaly-tooth':.5,'copper-spike':.55}
def items():
    import re;o=[]
    for n,(g,s,k) in enumerate((('birds',HU,'gould4'),('flowers',OR,'reich'),('butterflies',BU,'abbot'),('birds',PA,'lear'),('sea',FI,'bloch'),('mushrooms',MU,'fungi')),1):
        for m in re.finditer(r'([\w-]+)\|([^|]+)\|(\d{4})',s):o.append(dict(id=m[1],name=m[2].strip(),group=g,book=k,scan=m[3],month=n))
    return o
def do(t):
    k=t['book'];i=cv2.imread(f"pl/{k}_{t['scan']}.jpg");h,w=i.shape[:2];a,b,c,d=CROP[k];i=i[int(h*a):int(h*b),int(w*c):int(w*d)];h,w=i.shape[:2]
    if k in('abbot','fungi','bloch','lear'):
        sm=cv2.resize(i,(w//8,h//8),interpolation=cv2.INTER_AREA);n=61 if k!='bloch' else 101
        if k in('abbot',):
            bg=cv2.morphologyEx(sm,cv2.MORPH_CLOSE,np.ones((n,n),np.uint8));bg=cv2.GaussianBlur(cv2.medianBlur(bg,31),(0,0),20);bg=cv2.resize(bg,(w,h)).astype(np.float32)
        else:bg=np.percentile(sm.reshape(-1,3),80,axis=0)
    else:bg=np.percentile(i[::4,::4].reshape(-1,3),90,axis=0)
    x=np.clip(i/bg,0,1).astype(np.float32);y=vib(np.clip((x-.03)/.95,0,1),1.35,.88);s=sal((y*255).astype(np.uint8))
    if k in('abbot','fungi'):
        lab=cv2.cvtColor(x,cv2.COLOR_BGR2LAB);e=np.sqrt((100-lab[...,0])**2*.8+lab[...,1]**2*1.6+lab[...,2]**2*1.4)
        m=(cv2.GaussianBlur(e,(0,0),1.5)>(14 if t['id'] in('gulf-fritillary','pipevine-swallowtail','queen-butterfly') else 10 if k=='abbot' else 14)).astype(np.uint8);m=np.maximum(m,(s>.6).astype(np.uint8));m*=cv2.dilate((s>.25).astype(np.uint8),np.ones((141,141) if k=='abbot' and t['id']!='cloudless-sulphur' else (41,41)))
        m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,cv2.getStructuringElement(2,(9,9)))
        n,l,st,_=cv2.connectedComponentsWithStats(m);B=st[1:,4].max();K=[j for j in range(1,n) if st[j,4]>B*FEW.get(t['id'],.004) and s[l==j].mean()>.4 and not(t['id'] in LOW and st[j,1]>h*LOW[t['id']])];m=np.isin(l,K).astype(np.uint8)
        m=cv2.erode(fill(m,900 if k=='abbot' else 6000),np.ones((3,3)));al=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.1)
    else:
        m=keep((s>.4).astype(np.uint8),FEW.get(t['id'],.03),False);al=np.clip((s-.25)/.5,0,1)*cv2.dilate(m,np.ones((9,9)))
    ys,xs=np.where(al>.2);p=12;a0,a1,b0,b1=max(ys.min()-p,0),ys.max()+p,max(xs.min()-p,0),xs.max()+p
    o=np.dstack([y*255,al*255]).clip(0,255).astype(np.uint8)[a0:a1,b0:b1];f=1200/max(o.shape[:2])
    if f<1:o=cv2.resize(o,None,fx=f,fy=f,interpolation=cv2.INTER_AREA)
    from PIL import Image
    Image.fromarray(cv2.cvtColor(o,cv2.COLOR_BGRA2RGBA)).save(f"lib/{t['id']}.webp",quality=86,method=4);return t['id'],o.shape[:2]
def show(I,out):
    from PIL import Image,ImageDraw
    W=390;o=Image.new('RGB',(W*5,(W+20)*((len(I)+4)//5)));d=ImageDraw.Draw(o)
    for j,t in enumerate(I):
        m=Image.open(f"lib/{t['id']}.webp");m.thumbnail((W-8,W-8));x,y=j%5*W,j//5*(W+20);d.rectangle((x,y,x+W,y+W+20),fill=['#FFD3DA','#FFE3A3','#D4E4FF','#BFE7D3'][(j+j//5)%4]);o.paste(m,(x+4,y+4),m);d.text((x+5,y+W+4),t['name'].replace('’',"'"),fill='black')
    o.save(out)
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    I=items();w=sys.argv[1:]
    J=[t for t in I if not w or t['id'] in w or t['book'] in w]
    with ProcessPoolExecutor(4) as e:R=list(e.map(do,J))
    print(len(I),len(R),[r for r in R if max(r[1])<1000])
    for n in sorted({t['month'] for t in J}):show([t for t in I if t['month']==n],f'm{n}.jpg')
