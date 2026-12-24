import cv2,numpy as np,os,sys,json
cv2.setNumThreads(1)
FL="""amaryllis|Amaryllis|0041 tiger-flower|Tiger flower|0060 crown-imperial|Crown imperial|0084 moss-rose|Moss rose|0112 striped-tulip|Striped tulip|0035 poppy|Poppy|0038 dahlia|Dahlia|0042 pansies|Pansies|0050 passion-flower|Passion flower|0065 peony|Peony|0064 carnations|Carnations|0026 daffodils|Daffodils|0033 pale-iris|Pale iris|0126 spanish-iris|Spanish iris|0116 magnolia|Magnolia|0129 camellia|Camellia|0034 hydrangea|Hydrangea|0142 blanket-flower|Blanket flower|0055 nasturtium|Nasturtium|0099 morning-glory|Morning glory|0143 lilac|Lilac|0134 blue-lotus|Blue lotus|0095 anemones|Anemones|0132 hibiscus|Hibiscus|0056 snapdragon|Snapdragon|0037 coreopsis|Golden coreopsis|0136 yellow-crown|Yellow crown imperial|0027 sweet-peas|Sweet peas|0054 geranium|Geranium|0078 hyacinth|Hyacinth|0036 gentian|Gentian|0122 marigold|Marigold|0124 yellow-rose|Yellow rose|0087 auricula|Auricula|0108 fuchsia|Fuchsia|0052 tulip-tree|Tulip tree|0109 oleander|Oleander|0076 honeysuckle|Honeysuckle|0148 red-peony|Red peony|0149 china-aster|China aster|0146"""
FR="""cherries|Cherries|redoute_0048 nectarines|Nectarines|redoute_0053 strawberries|Strawberries|pom2_0022 pear|Pear|pom1_0086 red-apple|Red apple|pom2_0026 figs|Figs|redoute_0067 pomegranate|Pomegranate|redoute_0107 pineapple|Pineapple|pom1_0013 black-grapes|Black grapes|pom2_0038 white-grapes|White grapes|pom1_0082 raspberries|Raspberries|pom1_0042 gooseberries|Gooseberries|pom1_0058 redcurrants|Redcurrants|redoute_0028 plum|Plum|pom1_0034 apricot|Apricot|pom1_0110 orange|Orange and blossom|redoute_0145 peach-half|Peach and half|pom2_0030 hazelnuts|Hazelnuts|pom2_0094 wild-strawberries|Strawberries in flower|redoute_0128 greengages|Greengages|redoute_0160 two-pears|Two pears|pom1_0174 apple-blossom|Apple and blossom|pom1_0146 green-apple|Green apple|pom1_0022 purple-plums|Purple plums|pom1_0142"""
BI="""greater-paradise|Greater bird-of-paradise|par_0048 king-paradise|King bird-of-paradise|par_0110 regent-bowerbird|Regent bowerbird|par_0158 swordbill|Sword-billed hummingbird|gould4_0130 green-catbird|Green catbird|par_0188 collared-inca|Collared inca|gould4_0202 raggiana|Raggiana bird-of-paradise|par_0054 red-paradise|Red bird-of-paradise|par_0064 trumpet-manucode|Trumpet manucode|par_0078 arfak-astrapia|Arfak astrapia|par_0082 western-parotia|Western parotia|par_0086 superb-paradise|Superb bird-of-paradise|par_0090 magnificent-paradise|Magnificent bird-of-paradise|par_0094 wilsons-paradise|Wilson’s bird-of-paradise|par_0102 masked-bowerbird|Masked bowerbird|par_0106 standardwing|Standardwing|par_0118 sicklebill|Black-billed sicklebill|par_0132 twelve-wired|Twelve-wired bird-of-paradise|par_0136 riflebird|Magnificent riflebird|par_0140 victorias-riflebird|Victoria’s riflebird|par_0152 satin-bowerbird|Satin bowerbird|par_0164 black-eared-catbird|Black-eared catbird|par_0192 white-eared-catbird|White-eared catbird|par_0196 vogelkop-bowerbird|Vogelkop bowerbird|par_0200 golden-starfrontlet|Golden starfrontlet|gould4_0146 brazilian-ruby|Brazilian ruby|gould4_0194 gorgeted-sunangel|Gorgeted sunangel|gould4_0170 black-inca|Black inca|gould4_0226 bronzy-inca|Bronzy inca|gould4_0218 stripe-starthroat|Stripe-breasted starthroat|gould4_0246 fawn-brilliant|Fawn-breasted brilliant|gould4_0274 blue-starfrontlet|Blue-throated starfrontlet|gould4_0138"""
SE="""octopus|Octopus|0267|.018,.605,.47,.915 starfish|Starfish|0191|.03,.635,.41,.895 honeycomb-boxfish|Honeycomb boxfish|0203|.0,.455,.345,.905 murex|Murex shell|0263|.225,.26,.77,.78 leatherback|Leatherback turtle|0441|.03,.06,.51,.30 compass-jelly|Compass jellyfish|0487|.022,.05,.335,.40 sea-star|Sea star|0191|.17,.25,.80,.70 cowfish|Longhorn cowfish|0203|.335,.055,.62,.69 fantail-boxfish|Fantail boxfish|0203|.66,.355,.935,.91 squid|Squid|0267|.03,.13,.405,.61 sunburst-shell|Sunburst shell|0263|.265,.06,.605,.26 turban-shell|Turban shell|0263|.0,.61,.415,.905 venus-comb|Venus comb shell|0263|.012,.235,.225,.635 giant-clam|Giant clam|0273|.028,.70,.475,.91 ammonite|Ammonite|0213|.475,.27,.91,.625 horseshoe-crab|Horseshoe crab|0227|.205,.315,.452,.685 swimming-crab|Swimming crab|0427|.035,.058,.36,.28 prawn|Prawn|0427|.54,.40,.942,.668 heart-cockle|Heart cockle|0273|.175,.25,.455,.455 hawksbill|Hawksbill turtle|0441|.46,.055,.935,.24 frilled-jelly|Frilled jellyfish|0437|.055,.255,.94,.70 moon-jelly|Flower jellyfish|0487|.295,.06,.69,.34 sand-dollar|Sand dollar|0145|.01,.09,.375,.335 crown-jelly|Crown jellyfish|0181|.10,.20,.90,.73"""
def items():
    o=[]
    for g,s,pre in(('flowers',FL,'redoute_'),('fruit',FR,''),('birds',BI,''),('sea',SE,'')):
        import re
        for m in re.finditer(r'([\w-]+)\|([^|]+)\|((?:\w+_)?\d{4})(?:\|([\d.,]+))?',s):o.append(dict(id=m[1],name=m[2],group=g,src=pre+m[3],box=m[4]))
    return o
S=None
def sal(i):
    global S
    if S is None:
        import onnxruntime as ort
        so=ort.SessionOptions();so.intra_op_num_threads=1;S=ort.InferenceSession('isnet-general-use.onnx',so)
    x=cv2.resize(i,(1024,1024),interpolation=cv2.INTER_AREA)[...,::-1].astype(np.float32)/255-.5
    o=S.run(None,{S.get_inputs()[0].name:x.transpose(2,0,1)[None].astype(np.float32)})[0][0,0];o=(o-o.min())/(o.max()-o.min());return cv2.resize(o,(i.shape[1],i.shape[0]))
def keep(m,fr,border=True):
    c,l,st,ct=cv2.connectedComponentsWithStats(m);
    if c<2:return m
    k=1+st[1:,4].argmax();h,w=m.shape;K=[k]
    for j in range(1,c):
        x,y,a,b,s=st[j];edge=x<=2 or y<=2 or x+a>=w-2 or y+b>=h-2
        if j!=k and s>st[k,4]*fr and not(border and edge):K.append(j)
    return np.isin(l,K).astype(np.uint8)
def fill(m,mx):
    c,l,st,_=cv2.connectedComponentsWithStats(1-m)
    for j in range(1,c):
        if st[j,4]<mx:m[l==j]=1
    return m
def vib(y,s=1.4,g=.86):
    H=cv2.cvtColor(np.clip(y,0,1).astype(np.float32),cv2.COLOR_BGR2HSV);H[...,1]=np.clip(H[...,1]*s,0,1);H[...,2]=np.clip(H[...,2]**g*1.03,0,1);return cv2.cvtColor(H,cv2.COLOR_HSV2BGR)
def do(t):
    g=t['group']
    if g=='sea':
        i=cv2.imread('hk/%s.jpg'%t['src']);h,w=i.shape[:2];b=[float(v) for v in t['box'].split(',')];i=i[int(h*b[1]):int(h*b[3]),int(w*b[0]):int(w*b[2])]
    else:i=cv2.imread('pl/%s.jpg'%t['src'])
    if t['id']=='pineapple':i=cv2.rotate(i,cv2.ROTATE_90_COUNTERCLOCKWISE)
    h,w=i.shape[:2]
    if g=='sea' and t['src']=='0441':
        m=(sal(i)>.5).astype(np.uint8);m=keep(m,.2,False);y=vib(i/255.,1.25,.9);al=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.2)
    elif g=='sea':
        q=cv2.GaussianBlur(i,(0,0),1.0).astype(np.float32);lab=cv2.cvtColor(q/255,cv2.COLOR_BGR2LAB)
        dark=t['src'] in('0263','0273','0213','0227','0427','0145')
        sm=lab.reshape(-1,3);H,_=np.histogram(sm[:,0],50,(0,100))
        if t['src'] in('0487','0437'):bg=np.array([np.median(lab[:12].reshape(-1,3)[:,c]) for c in range(3)])
        elif dark:bg=np.array([np.percentile(sm[:,0],4),0,0])
        else:
            F=cv2.cvtColor(cv2.resize(cv2.imread('hk/%s.jpg'%t['src']),(300,450),interpolation=cv2.INTER_AREA).astype(np.float32)/255,cv2.COLOR_BGR2LAB).reshape(-1,3);bg=np.median(F[F[:,0]>np.percentile(F[:,0],70)],axis=0)
        d=np.sqrt(((lab-bg)**2*[1,1.6,1.4]).sum(2));T={'0267':8,'0181':8,'0437':19,'0487':22}.get(t['src'],{'coconut-crab':50,'prawn':46}.get(t['id'],26) if dark else 11)
        r=5 if not dark else 7
        m=(d>T).astype(np.uint8);m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,cv2.getStructuringElement(2,(r,r)));m=keep(cv2.dilate(m,np.ones((3,3))),.3 if t['id'] in('horseshoe-crab','prawn') else .02);m=fill(m,h*w*(.004 if dark else .002) if t['id'] not in('octopus','squid','compass-jelly','sea-star','frilled-jelly','prawn','swimming-crab','coconut-crab','venus-comb') else 250);m=cv2.erode(m,np.ones((3,3)))
        if dark:m=cv2.erode(m,np.ones((3,3)))
        if t['id']=='octopus':m*=cv2.dilate((sal(i)>.3).astype(np.uint8),np.ones((15,15)))
        y=i/255.
        if dark:y=np.clip((y-.05)/.92,0,1)
        elif t['src'] not in('0437','0487'):y=np.clip(y/np.percentile(y.reshape(-1,3),97,axis=0),0,1)
        if dark and t['id']!='sand-dollar':
            A,B,C={'murex':('#4a1230','#ff8f7a','#fff4e6'),'sunburst-shell':('#3b1c5a','#f2a65e','#fff6dc'),'turban-shell':('#0f3d4c','#5cc2b0','#f6fff2'),'venus-comb':('#5a1f14','#f39a4e','#fff3dc'),'giant-clam':('#1a2a6c','#7fa8ff','#f7f7ff'),'ammonite':('#4a2410','#d98a3d','#fff0d2'),'horseshoe-crab':('#3a2a12','#b8913f','#fff3cf'),'swimming-crab':('#5a0f12','#f0583a','#ffe9d6'),'prawn':('#6b1626','#ff7f66','#fff0e6'),'heart-cockle':('#2a1c5e','#8a6be0','#f4ecff')}[t['id']]
            z=y.mean(2);L=np.arange(256)/255.;hx=lambda c:[int(c[k:k+2],16)/255 for k in(5,3,1)];lut=np.stack([np.interp(L,[0,.45,1],[a,b,c]) for a,b,c in zip(hx(A),hx(B),hx(C))],1);y=lut[(z*255).astype(np.uint8)]
        y=vib(y,1.5 if not dark else 1.2,.95);al=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.1)
    elif g=='birds' or t['id']=='pineapple':
        i=i[int(h*.03):int(h*.90),int(w*.03):int(w*.95)] if g=='birds' else i[int(h*.02):int(h*.98),int(w*.04):int(w*.96)];bg=np.percentile(i.reshape(-1,3),90,axis=0);y=vib(i/bg,1.4,.84);q=(y*255).astype(np.uint8)
        a=sal(q);m=keep((a>.4).astype(np.uint8),.04,False);al=np.clip((a-.25)/.5,0,1)*cv2.dilate(m,np.ones((9,9)))
    else:
        i=i[int(h*(.02 if 'pom' in t['src'] else .05)):int(h*(.935 if 'pom' in t['src'] else .885)),int(w*(.0 if 'pom' in t['src'] else .03)):int(w*(.985 if 'pom' in t['src'] else .965))];h,w=i.shape[:2]
        sm=cv2.resize(i,(w//8,h//8),interpolation=cv2.INTER_AREA);bg=cv2.morphologyEx(sm,cv2.MORPH_CLOSE,np.ones((61,61),np.uint8));bg=cv2.GaussianBlur(cv2.medianBlur(bg,31),(0,0),20);bg=cv2.resize(bg,(w,h)).astype(np.float32)
        x=np.clip(i/bg,0,1);lab=cv2.cvtColor(x.astype(np.float32),cv2.COLOR_BGR2LAB);d=np.sqrt((100-lab[...,0])**2*.8+lab[...,1]**2*1.6+lab[...,2]**2*1.4)
        pale=t['id'] in('pansies','magnolia','carnations','apple-blossom','orange','wild-strawberries','fuchsia');m=(cv2.GaussianBlur(d,(0,0),1.5)>(6.5 if pale else 9)).astype(np.uint8)
        y=vib(np.clip((x-.04)/.93,0,1));sa=sal((y*255).astype(np.uint8));m=np.maximum(m,((sa>.7)).astype(np.uint8));m*=cv2.dilate((sa>.2).astype(np.uint8),np.ones((41,41)))
        m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,cv2.getStructuringElement(2,(13,13)))
        # caption and specks: keep parts the saliency net agrees with
        c,l,st,_=cv2.connectedComponentsWithStats(m);big=1+st[1:,4].argmax();K=[j for j in range(1,c) if j==big or (st[j,4]>st[big,4]*.004 and sa[l==j].mean()>.35)];m=np.isin(l,K).astype(np.uint8)
        m=fill(m,9000 if t['id'] in('pansies','carnations','geranium') else 900);m=cv2.erode(m,np.ones((3,3)));al=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.1)
    ys,xs=np.where(al>.2);p=12;a0,a1,b0,b1=max(ys.min()-p,0),ys.max()+p,max(xs.min()-p,0),xs.max()+p
    o=np.dstack([y*255,al*255]).clip(0,255).astype(np.uint8)[a0:a1,b0:b1]
    f=1200/max(o.shape[:2]);
    if f<1:o=cv2.resize(o,None,fx=f,fy=f,interpolation=cv2.INTER_AREA)
    from PIL import Image
    Image.fromarray(cv2.cvtColor(o,cv2.COLOR_BGRA2RGBA)).save(f"lib/{t['id']}.webp",quality=86,method=4);return t['id'],o.shape[:2]
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    I=items();from collections import Counter;print(Counter(t['group'] for t in I),len({t['id'] for t in I}));w=sys.argv[1:]
    if w:I=[t for t in I if t['id'] in w or t['group'] in w]
    with ProcessPoolExecutor(4) as e:R=list(e.map(do,I))
    print(len(R),min(R,key=lambda r:max(r[1])))
