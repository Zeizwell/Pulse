"""Готовая карта T1. Размеры берём из EQU вида, координаты в пикселях TS-Conf."""
from pathlib import Path
import re
import struct

build = Path(__file__).resolve().parents[1] / "build"
sym = dict((k,int(v,16)) for k,v in re.findall(r"^(\w+): EQU 0x(\w+)",(build/"view.sym").read_text(),re.M))
W,H = sym["TextCols"]*4, sym["TextRows"]*8
gap = sym["PanelGapInk"] & 15
img = [bytearray([gap])*W for _ in range(H)]
light, dark, mid = [sym[k]&15 for k in ("PanelLight","PanelShadow","PanelInset")]


def rect(x,y,r,b,a,z):
    assert 0 <= x < r < W and 0 <= y < b < H
    for row in img[y:b+1]:
        row[x],row[r] = a,z
    img[y][x:r+1] = bytes([a])*(r-x+1)
    img[b][x:r+1] = bytes([z])*(r-x+1)


def up(x,y,r,b):
    # Прозрачна только поверхность плитки. Под ней текстовая страница.
    for line in img[y:b+1]:
        line[x:r+1] = bytes(r-x+1)
    rect(x,y,r,b,light,dark)


def inset(x,y,r,b):
    rect(x,y,r,b,dark,mid)


# T1 pixels are twice as wide as text pixels. Reserve the whole glyph cell.
def bounds(name,width):
    row,col = divmod(sym[name]-sym["TextBase"],sym["TextStride"])
    return col*4,row*8,(col+width)*4,row*8+8


def field(name,width):
    x,y,r,b = bounds(name,width)
    inset(x-1,y-1,r,b)


def parameter_column():
    # Adjacent rows share a stepped recess. No horizontal edge crosses a digit.
    x,y,r,step = bounds("OrderValueAt",sym["OrderWidth"])
    px,py,narrow,sy = bounds("PatternValueAt",sym["HexWidth"])
    sx,second,sr,b = bounds("SpeedValueAt",sym["HexWidth"])
    assert x == px == sx and py == step and second == sy and sr == narrow
    inset(x-1,y-1,narrow,b)
    img[y-1][narrow:r+1] = bytes([dark])*(r+1-narrow)
    for line in img[y:step]:
        line[narrow],line[r] = 0,mid
    img[step][narrow:r+1] = bytes([mid])*(r+1-narrow)


left,right = sym["PanelX"]*4, sym["FilePanelX"]*4-1
files,end = sym["FileX"]*4,W-1
sidebar = right+1+sym["PanelGapX"]
space = sym["PanelGapY"]
join = sym["HeaderEnd"]
top = join+space
header = sym["HeaderTop"]
first = sym["FileY"]*8
bottom = first + sym["FileRows"]*8
up(left,header,right,join-1)
up(sidebar,header,end,join-1)
upper = bounds("GsInfoAt",1)[1]
lower = bounds("ChipInfoAt",1)[3]
assert upper-header == join-lower > 0
assert sym["LOGO_X"]*2 + sym["LogoWidth"] == left+right+1
up(left,top,right,(sym["PanelY"]+sym["PanelH"])*8-1)
# Один общий паз для соседних строк, без полосы через текст.
x,y,r,_ = bounds("SongValueAt",sym["SongWidth"])
ix,iy,ir,b = bounds("InfoValueAt",sym["InfoWidth"])
assert ix == x and ir == r and iy == y+8
inset(x-1,y-1,r,b)
parameter_column()
field("TimeAt",sym["TimeWidth"])
bar = sym["ProgressAt"]-sym["TextBase"]
x,y = (bar%256)*4,(bar//256)*8
inset(x-1,y+1,x+sym["ProgressWidth"]*4,y+6)
assert all(img[top][i] == light for i in range(left,right))
up(sidebar,top,end,first-3-space)
path = sym["PathY"]*8
inset(files,path-1,files+sym["PathWidth"]*4-1,path+8)
assert top < path-1 and sym["DriveY"]*8+8 < first-3-space
up(sidebar,first-2,end,bottom+1)
inset(files-1,first-1,(sym["ScrollX"]+1)*4,bottom)
up(sidebar,bottom+2+space,end,H-5)
# Строка сообщений в промежутке должна оставаться видимой под T1.
message = (sym["PanelY"]+sym["PanelH"])*8
deck = sym["DeckY"]*8-1
for row in img[message:deck]:
    row[left:right+1] = bytes(right-left+1)
up(left,deck,right,sym["BandY"]*8-4-space)
# One recessed surface, shared by all player layouts.
x = sym["PatternX"]*4
r = x + sym["PatternWidth"]*4 - 1
y = sym["PatternY"]*8-1
b = (sym["FlagsY"]+1)*8-1
inset(x-1,y,r+1,b)
up(left,sym["BandY"]*8-4,right,H-5)
inset(x-1,sym["BandY"]*8-1,r+1,(sym["BandY"]+4)*8)

# Верхние 36 строк карты. Нижние 24 строки той же страницы — графика 4bpp.
# Reject any T1 overlap, including the first and last scanlines of digits.
for key,size in (("SongValueAt","SongWidth"),("InfoValueAt","InfoWidth"),("OrderValueAt","OrderWidth"),
                 ("PatternValueAt","HexWidth"),("SpeedValueAt","HexWidth"),
                 ("TimeAt","TimeWidth")):
    x,y,r,b = bounds(key,sym[size])
    assert not any(any(line[x:r]) for line in img[y:b]), key
def buttons(active):
    y = sym["DriveY"]*8
    for i,name in enumerate(("Drive","Filter"),1):
        x = sym[name+"X"]*4
        r = x+sym[name+"Width"]*4-1
        a,z = sym["EdgeLight"] & 15,sym["EdgeShade"] & 15
        rect(x,y-1,r,y+8,*( (z,a) if active==i else (a,z) ))


buttons(0)
assert all(all(k==gap for k in line[right+1:sidebar]) for line in img)
page = bytearray(16384)
tiles = {}
def tile(x,y):
    key = bytes(row[i]*16+row[i+1] for row in img[y:y+8] for i in range(x,x+8,2))
    if not any(key):
        return 0
    t = tiles.setdefault(key,5*64+len(tiles))
    assert t < 512
    for j in range(8):
        off = (t//64*8+j)*256+(t%64)*4
        page[off:off+4] = key[j*4:j*4+4]
    return t | ((sym["TR_PALETTE"]&3)<<12)


for y in range(0,H,8):
    for x in range(0,W,8):
        struct.pack_into("<H",page,(y//8)*256+128+x//4,tile(x,y))

# В байтах 0..127 нет видимой карты T1. 128..255 — активная карта.
# Two versions of the last pattern row, outside the visible map.
edge = sym["EdgeRow"]
span = sym["EdgeBytes"]
offset = edge*256
page[offset:offset+span] = page[offset+128:offset+128+span]
line = img[edge*8+7]
for x in range(sym["PatternLeft"],sym["PatternRight"]+1):
    line[x] = sym["ChannelDivider"] & 15
for dx in range(0,span,2):
    struct.pack_into("<H",page,offset+span+dx,tile(dx*4,edge*8))

width = sym["MenuTileBytes"]
for state in range(3):
    buttons(state)
    for row in range(sym["MenuTileY"],sym["MenuTileY"]+3):
        for dx in range(0,width,2):
            x = (sym["MenuTileX"]+dx)*4
            struct.pack_into("<H",page,row*256+state*width+dx,tile(x,row*8))
(build/"panels.bin").write_bytes(page)
print("T1:",len(tiles),"tiles")
