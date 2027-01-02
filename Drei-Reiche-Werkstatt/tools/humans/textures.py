import os,json,glob
import numpy as np
from PIL import Image,ImageFilter

OUT='/workspace/human-assets/generated'
os.makedirs(OUT+'/textures',exist_ok=True)
S='/workspace/human-assets/system'

# culture, index, sex, age, skin, hair, hair color, height, eye color
variants=[]
spec={
'alpine':[
 ('male','young','caucasian','short02',(69,48,32),1.84,'blue'),
 ('female','young','asian','braid01',(40,30,25),1.75,'brown'),
 ('male','old','caucasian','short04',(145,139,130),1.79,'grey'),
 ('female','middleage','african','afro01',(29,23,21),1.77,'brown')],
'highland':[
 ('male','middleage','caucasian','short01',(112,58,32),1.88,'green'),
 ('female','young','caucasian','long01',(126,65,35),1.76,'blue'),
 ('male','old','asian','short03',(132,126,116),1.80,'brown'),
 ('female','old','caucasian','bob02',(156,151,143),1.75,'grey')],
'river':[
 ('male','young','african','afro01',(27,22,19),1.86,'brown'),
 ('female','middleage','caucasian','ponytail01',(65,42,28),1.78,'green'),
 ('male','old','african','short04',(151,145,136),1.81,'brown'),
 ('female','young','asian','long01',(31,26,25),1.75,'brown')]
}
for c,rows in spec.items():
 for i,(sex,age,eth,hair,hc,h,eye) in enumerate(rows):
  key=f'{c}_{i}'
  skin=f'{age}_{eth}_{sex}'
  if age=='middleage' and not os.path.exists(f'{S}/skins/{skin}'):skin=f'young_{eth}_{sex}'
  src=glob.glob(f'{S}/skins/{skin}/*diffuse*')[0]
  im=Image.open(src).convert('RGB').resize((1024,1024),Image.Resampling.LANCZOS)
  im.save(f'{OUT}/textures/{key}_skin.jpg',quality=90)
  hp=f'{S}/hair/{hair}/{hair}_diffuse.png'
  if not os.path.exists(hp):hp=glob.glob(f'{S}/hair/{hair}/*diffuse*.png')[0]
  a=np.asarray(Image.open(hp).convert('RGBA').resize((512,512),Image.Resampling.LANCZOS)).astype(float)/255
  lum=a[:,:,:3].mean(2)
  mask=a[:,:,3]>.4
  med=np.median(lum[mask]) if mask.any() else .3
  shade=np.clip(.78+(lum-med)/max(med,.05)*.40,.38,1.45)
  rgb=np.clip(np.array(hc)[None,None,:]/255*shade[:,:,None],0,1)
  Image.fromarray(np.uint8(np.dstack([rgb,a[:,:,3]])*255),'RGBA').save(f'{OUT}/textures/{key}_hair.png',optimize=True)
  variants.append(dict(key=key,culture=c,index=i,sex=sex,age=age,eth=eth,hair=hair,hair_color=hc,height=h,eye=eye))
  brow='eyebrow001' if sex=='male' else 'eyebrow003'
  variants[-1]['brow']=brow

for eye in ['blue','brown','green','grey']:
 Image.open(f'{S}/eyes/materials/{eye}_eye.png').convert('RGB').resize((256,256),Image.Resampling.LANCZOS).save(f'{OUT}/textures/eye_{eye}.jpg',quality=91)
for b in ['eyebrow001','eyebrow003']:
 p=glob.glob(f'{S}/eyebrows/{b}/*diffuse*.png')+[p for p in glob.glob(f'{S}/eyebrows/{b}/*.png') if 'normal' not in p]
 im=Image.open(p[0]).convert('RGBA').resize((256,256),Image.Resampling.LANCZOS)
 a=np.array(im);a[:,:,:3]=[65,45,32]
 Image.fromarray(a).save(f'{OUT}/textures/{b}.png')

# Shared atlas: linen, plain wool, leather, tartan wool.
N=512
rng=np.random.default_rng(12)
y,x=np.mgrid[0:N,0:N].astype(float)
def noise(scale):
 small=rng.random((scale,scale)).astype(np.float32)
 # tile by wrapping
 arr=np.asarray(Image.fromarray(np.uint8(small*255)).resize((N,N),Image.Resampling.BICUBIC)).astype(float)/255-.5
 return arr
fine=rng.random((N,N))-.5
mid=noise(32);broad=noise(8)
weave=np.sin(x*np.pi/2)*np.sin(y*np.pi/2)
linen=.88+.035*np.sin(x*np.pi/2)+.035*np.sin(y*np.pi/2)+.055*fine+.06*mid+.05*broad
wool=.84+.07*np.sin((x+y)*np.pi/3)+.09*fine+.10*mid+.08*broad
leather=.78+.08*mid+.09*broad+.035*fine+.025*np.sin(x*.09+3*mid)*np.sin(y*.08+3*broad)
stripes=((x//64)%2==0).astype(float)+((y//64)%2==0).astype(float)
thin=((x%128)<8).astype(float)+((y%128)<8).astype(float)
tartan=wool*(.63+.16*stripes)+.12*thin
tiles=[linen,wool,leather,tartan]
atlas=np.ones((N*2,N*2,3))
normal=np.zeros((N*2,N*2,3))
rough=np.ones((N*2,N*2,3))
for k,t in enumerate(tiles):
 ox=(k%2)*N;oy=(k//2)*N
 t=np.clip(t,0,1)
 atlas[oy:oy+N,ox:ox+N]=t[:,:,None]
 h=(.35 if k!=2 else .6)*t
 dx=(np.roll(h,-1,1)-np.roll(h,1,1))*1.5
 dy=(np.roll(h,-1,0)-np.roll(h,1,0))*1.5
 n=np.dstack([-dx,dy,np.ones_like(h)]);n/=np.linalg.norm(n,axis=2)[:,:,None]
 normal[oy:oy+N,ox:ox+N]=n*.5+.5
 rr=[.88,.94,.62,.94][k]
 rough[oy:oy+N,ox:ox+N]=np.clip(rr+.06*mid,-0,1)[:,:,None]
Image.fromarray(np.uint8(atlas*255)).save(OUT+'/textures/cloth_diff.jpg',quality=91)
Image.fromarray(np.uint8(np.clip(normal,0,1)*255)).save(OUT+'/textures/cloth_nor.png',optimize=True)
Image.fromarray(np.uint8(np.clip(rough,0,1)*255)).resize((512,512)).save(OUT+'/textures/cloth_rough.png',optimize=True)

# Fine shared skin normal detail.
a=np.asarray(Image.open(f'{S}/skins/young_caucasian_male/young_lightskinned_male_diffuse.png').convert('L').resize((1024,1024),Image.Resampling.LANCZOS)).astype(float)/255
blur=np.asarray(Image.fromarray(np.uint8(a*255)).filter(ImageFilter.GaussianBlur(3))).astype(float)/255
h=(a-blur)*.65+(rng.random((1024,1024))-.5)*.012
dx=(np.roll(h,-1,1)-np.roll(h,1,1))
dy=(np.roll(h,-1,0)-np.roll(h,1,0))
n=np.dstack([-dx,dy,np.ones_like(h)]);n/=np.linalg.norm(n,axis=2)[:,:,None]
Image.fromarray(np.uint8((n*.5+.5)*255)).save(OUT+'/textures/skin_nor.jpg',quality=92)
json.dump(variants,open(OUT+'/variants.json','w'),indent=2)
print('textures done',len(variants))
