from PIL import Image, ImageFilter, ImageChops
import numpy as np
from scipy import ndimage
W,H=8*256,7*256
big=Image.new('RGB',(W,H))
for i,x in enumerate(range(3434,3442)):
  for j,y in enumerate(range(1909,1916)):
    big.paste(Image.open(f't12/{x}_{y}.png').convert('RGB'),(i*256,j*256))
X0=64; Y0=214*2-256
crop=big.crop((X0,Y0,X0+1920,Y0+1536))
a=np.asarray(crop).astype(np.int16); r,g,b=a[...,0],a[...,1],a[...,2]
water=((b-r)>25)&(b>190)
water=ndimage.binary_closing(water,iterations=5)
lab,n=ndimage.label(water); sizes=ndimage.sum(water,lab,range(1,n+1))
keep=np.isin(lab,1+np.where(sizes>20000)[0])
land=~keep
lab2,n2=ndimage.label(land); s2=ndimage.sum(land,lab2,range(1,n2+1))
land=np.isin(lab2,1+np.where(s2>300)[0])
sea=~land
m=Image.fromarray((sea*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2)).point(lambda v:255 if v>127 else 0)
green=((g-r)>12)&((g-b)>8)
green=ndimage.binary_opening(green,iterations=2); green=ndimage.binary_closing(green,iterations=6)
gm=Image.fromarray((green*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)).point(lambda v:255 if v>127 else 0)
def render(seac,landc,park,coast,fn):
  out=Image.new('RGB',m.size,landc)
  out.paste(Image.new('RGB',m.size,park),mask=gm)
  out.paste(Image.new('RGB',m.size,seac),mask=m)
  edge=ImageChops.subtract(m.filter(ImageFilter.MaxFilter(5)),m)
  out.paste(Image.new('RGB',m.size,coast),mask=edge)
  out.resize((1440,1152),Image.LANCZOS).save(fn,quality=86)
render((191,226,222),(241,237,226),(216,226,198),(110,132,120),'out/map-light.webp')
render((24,52,50),(43,40,34),(48,56,42),(92,110,100),'out/map-dark.webp')
a=Image.open('out/map-light.webp');b=Image.open('out/map-dark.webp')
o=Image.new('RGB',(1440,576));o.paste(a.resize((720,576)),(0,0));o.paste(b.resize((720,576)),(720,0));o.save('mapcheck.png')
