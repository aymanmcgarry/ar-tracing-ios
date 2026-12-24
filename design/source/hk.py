import urllib.request,io
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
def one(i):
    b='kunstformenderna00haec';d=urllib.request.urlopen(f'https://bhl-open-data.s3.amazonaws.com/images/{b}/{b}_{i:04d}.jp2',timeout=60).read();im=Image.open(io.BytesIO(d)).convert('RGB');im.save(f'hk/{i:04d}.jpg',quality=94);return i,im.size
with ProcessPoolExecutor(4) as e:print(list(e.map(one,[47,181,191,203,267,263,273,213,227,427,437,441,487,145])))
