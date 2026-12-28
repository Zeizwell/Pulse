"""Render every font on one captured Pulse Tracker frame. Run after a PULSE_SCREEN timing test."""
import os, sys, csv, html
from urllib.parse import quote
from pathlib import Path
from PIL import Image
import struct,re
os.chdir(Path(__file__).resolve().parents[1])
root=Path(sys.argv[1] if len(sys.argv)>1 else 'D:/Data/Speccy/Fonts')
out=Path('build/FontGalleryPixel')
out.mkdir(exist_ok=True)
def syms(name):return {n:int(a,16) for n,a in re.findall(r'^(\w+): EQU 0x(\w+)',Path('build/'+name+'.sym').read_text(),re.M)}
s=syms('view'); core=syms('pulse')
b=Path('build/view.bin').read_bytes()
v=Path('build/tracker-video.bin').read_bytes()
e=v[14336:]
f=Path('build/font.bin').read_bytes()
scr=v[:9216]
def rgb(v):return tuple((v>>n&31)*8 for n in (10,5,0))
ram=Path("build/core.bin").read_bytes()
p=list(map(rgb,struct.unpack_from('<16H',ram,core['TextPalette'])))
c=list(map(rgb,struct.unpack_from('<32H',ram,core['Tr_Colors'])))
palette=p+c
im=Image.new('P',(720,288))
im.putpalette(bytes(k for rgb_color in palette for k in rgb_color))
wave_y=s['TrackerWaveY']
wave_end=wave_y+s['TrackerWaveH']
cells=[]
for row in range(36):
 if wave_y<=row<wave_end: continue
 for col in range(90):
  pos=row*256+col
  if 32<scr[pos]<127:
   cells.append((scr[pos],scr[pos+128],(col*8,row*8)))
for y in range(288):
 for x in range(720):
  i=y//8*256+x//8
  if wave_y*8<=y<wave_end*8:
   a=9216+(y-wave_y*8)//16*2560
   i=a+((y//8-wave_y)%2)*256+x//8
   at=v[i+128]
   gp=v[a+512+v[i]*8+y%8]
  else:
   at=scr[i+128]
   gp=f[scr[i]*8+y%8]
  im.putpixel((x,y),at&15 if gp&(128>>(x%8)) else at>>4)
base=im
im=Image.new('P',base.size,255)
off=s['FrameTracker6']-16384
for yy,sh,xx,sw,t in struct.iter_unpack('<BBBBH',e[16384:]+b[off:off+s['FrameSize']]):
 if not sh&32:continue
 for i in range(((sw&14)+2)*4):
  for j in range(((sh&14)+2)*4):
   u=(t%64)*8+i;z=((t&4095)//64)*8+j
   k=(e[z*256+u//2]>>((u&1)*-4+4))&15
   if k:
    for dx in [0,1]:im.putpixel(((xx+256*(sw&1)+i)*2+dx,yy+j),16+k+16*((t>>12)-11))
tiles=bytearray(Path('build/panels.bin').read_bytes())
edge=s['EdgeRow']*256
span=s['EdgeBytes']
tiles[edge+128:edge+128+span]=tiles[edge+span:edge+2*span]
for y in range(288):
 for x in range(360):
  tile=struct.unpack_from('<H',tiles,(y//8)*256+128+(x//8)*2)[0]&4095
  if tile:
   k=tiles[(tile//64*8+y%8)*256+(x%8)//2+tile%64*4]>>(4-4*(x%2))&15
   if k:
    for d in (0,1):im.putpixel((x*2+d,y),16+k)

overlay=im
mask=overlay.point([255]*255+[0],'L')

def render(font):
    frame=base.copy()
    # The static bevel must not crop the first or last row of a font sample.
    for code,attr,xy in cells:
        x,y=xy
        frame.paste(attr>>4,(x,y,x+8,y+8))
    frame.paste(overlay,(0,0),mask)
    cache={}
    for code,attr,xy in cells:
        key=(code,attr)
        if key not in cache:
            glyph=font[(code-32)*8:(code-31)*8]
            cache[key]=Image.frombytes('P',(8,8),bytes(
                (attr&15) if line & (128>>x) else (attr>>4)
                for line in glyph for x in range(8)))
        # Preserve borders on unlit pixels and draw every foreground pixel.
        frame.paste(cache[key],xy,Image.frombytes("1",(8,8),font[(code-32)*8:(code-31)*8]))
    return frame.resize((1440,1152),Image.Resampling.NEAREST)

def decode(path):
    data=path.read_bytes()
    ext=path.suffix.lower()
    if ext=='.vdu':
        codes={data[n+1]:data[n+2:n+10] for n in range(0,len(data)-9,10)}
        return b''.join(codes.get(k,codes.get(k-32 if k>=97 else k,bytes(8))) for k in range(32,127))
    if ext=='.64c':
        data=data[2:]
    def index(k):
        if ext=='.64c':
            return k-64 if 64<=k<96 else k-96 if k>=96 else k
        if path.parent.name=='a8':
            return k-32 if k<96 else k
        if len(data) in (320,512,768,1792) or ext=='.ch8':
            return k-32
        return k
    def get(k):
        n=index(k)*8
        if n+8>len(data) and k>=97:
            n=index(k-32)*8
        return data[n:n+8].ljust(8,b'\0')
    return b''.join(get(k) for k in range(32,127))

files=sorted((p for p in root.rglob('*') if p.suffix.lower() in
              '.ch8 .fnt .64c .raw .bin .vdu .chr .specchr'.split()),
             key=lambda p:(p.suffix.lower()!='.ch8',str(p).lower()))
# Pass up to three or more font numbers for a preview without rebuilding the gallery.
selection=set(map(int,sys.argv[2:]))
if selection:
    for i,path in enumerate(files,1):
        if i in selection:
            target=out/f'{i:04d}.png'
            render(decode(path)).save(target)
            print(target,path.name)
    sys.exit()
print(len(files),flush=True)
with (out/'fonts.csv').open('w',encoding='utf-8-sig',newline='') as catalog, (out/'index.html').open('w',encoding='utf8') as page:
    writer=csv.writer(catalog)
    writer.writerow(['Number','Image','Source'])
    page.write("""<!doctype html><meta charset=utf-8><title>Pulse fonts</title>
<style>body{background:#10161c;color:#bde;font:16px monospace;margin:16px}a{color:inherit;text-decoration:none;display:block;width:max-content;margin:9px}img{display:block;width:1440px;height:1152px;image-rendering:pixelated}body.small img{width:720px;height:576px}button{position:sticky;top:0;padding:10px}a:hover{color:#4fc}</style><body><button onclick="document.body.classList.toggle('small')">1440 x 1152 / 720 x 576</button>""")
    for i,path in enumerate(files,1):
        name=f'{i:04d} - {path.stem[:82]}.png'
        image=render(decode(path))
        image.save(out/name,compress_level=1)
        writer.writerow([i,name,str(path)])
        url=quote(name)
        page.write(f'<a href="{url}" target="_blank">{i:04d} {html.escape(path.name)}<img loading="lazy" src="{url}"></a>\n')
        if i%100==0:
            page.flush()
            catalog.flush()
            print(i,flush=True)
print('Done',len(files))

