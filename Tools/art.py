"""Build two independent layered RGB PSD fixtures from vector primitives."""
from struct import pack
from pathlib import Path
from PIL import Image, ImageDraw

S = 4
W, H = 384, 448
ink, hair, light, shadow = '#21203D', '#266580', '#42ADBA', '#253957'
skin, cheek, gold, orange, white = '#FFD3A3', '#F28365', '#FFCA50', '#FA643B', '#FFF2D7'
layers = {}

def layer(name):
    global pen
    layers[name] = Image.new("RGBA",(W*S,H*S))
    pen = ImageDraw.Draw(layers[name])

def dot(x,y,a,b,c,stroke=0):
    pen.ellipse(((x-a)*S,(y-b)*S,(x+a)*S,(y+b)*S), c, ink if stroke else None, S*stroke)

def path(c, first, *moves, stroke=0, closed=True):
    points = [first]
    for move in moves:
        if len(move)==2:
            points.append(move)
        else:
            x,y=points[-1]
            a,b,d,e,u,v=move
            for i in range(1,25):
                t=i/24
                r=1-t
                points.append((x*r**3+3*a*r*r*t+3*d*r*t*t+u*t**3,
                               y*r**3+3*b*r*r*t+3*e*r*t*t+v*t**3))
    xy = [(round(x*S),round(y*S)) for x,y in points]
    if closed:
        pen.polygon(xy,c)
        if stroke:
            pen.line(xy + xy[:1],ink,stroke*S,joint='curve')
    else:
        pen.line(xy,c,stroke*S,joint='curve')

def line(c,stroke,*moves):
    path(c,*moves,stroke=stroke,closed=False)

def star(x,y,r,c):
    path(c,(x,y-r),(x+r*.3,y-r*.25),(x+r*.82,y),(x+r*.3,y+r*.25),
          (x,y+r),(x-r*.3,y+r*.25),(x-r*.82,y),(x-r*.3,y-r*.25))

def psd(name):
    def u(i): return pack('>H',i)
    def n(i): return pack('>I',i)
    def block(data): return n(len(data))+data
    records, pixels = b'', b''
    flat = Image.new("RGBA",(W,H))
    for label,art in layers.items():
        art=art.resize((W,H),Image.Resampling.LANCZOS)
        flat=Image.alpha_composite(flat,art)
        x,y,r,b=art.getbbox()
        channels = art.crop((x,y,r,b)).split()
        records += pack('>4iH',y,x,b,r,4)
        for k,channel in enumerate(channels):
            data = u(0)+channel.tobytes()
            records += pack('>hI',k if k<3 else -1,len(data))
            pixels += data
        label = bytes([len(label)])+label.encode('ascii')
        label += bytes((-len(label))%4)
        records += b'8BIMnorm'+bytes([255,0,0,0])+block(bytes(8)+label)
    body=pack('>h',-len(layers))+records+pixels
    body+=bytes(len(body)%2)
    header=b'8BPS'+u(1)+bytes(6)+u(4)+n(H)+n(W)+u(8)+u(3)
    (Path(__file__).resolve().parents[1] / 'Examples' / (name+'.psd')).write_bytes(
        header+bytes(8)+block(block(body)+n(0))+u(0)+b''.join(ch.tobytes() for ch in flat.split()))
    layers.clear()

layer('Hair back')
path(shadow,(55,225),(32,6,335,-5,330,209),(350,337,270,364,198,354),
     (86,365,28,294,55,225),stroke=6)
layer('Hair tail')
path(hair,(280,175),(350,161,352,247,360,300),(365,335,340,376,293,393),
     (320,349,304,305,288,288),(260,215,258,186,280,175),stroke=6)
path(light,(323,237),(351,287,360,334,320,362),(344,327,319,268,323,237))
layer('Neck')
path(skin,(160,282),(224,282),(227,373),(157,373),stroke=5)
path(cheek,(163,290),(221,290),(222,334),(163,347))
layer('Torso')
path(orange,(40,452),(47,370,99,380,135,349),(192,362),(247,349),
     (291,380,333,369,344,452),stroke=7)
path(gold,(47,441),(55,386,121,398,130,372),(148,392),(90,421),(85,450),(47,450))
path(shadow,(144,353),(241,353),(227,450),(150,450),stroke=5)
path(white,(132,327),(192,357),(252,327),(268,365),(192,405),(116,365),stroke=6)
path(gold,(131,351),(189,378),(189,397),(122,363))
line(ink,5,(192,357),(192,450))
star(267,413,19,white)
layer('Head')
path(skin,(80,183),(85,49,293,49,304,188),(310,262,251,310,192,315),
     (135,310,75,263,80,183),stroke=6)
layer('Face')
for x in (124,260):
    dot(x,248,19,9,'#F89976')
    for j in (-6,0,6): line(white,2,(x+j,246),(x+j-2,250))
path(cheek,(192,227),(187,236),(196,236))
for side,x in [('L',143),('R',241)]:
    layer('Eye '+side)
    dot(x,210,29,29,white)
    layer('Pupil '+side)
    dot(x,209,17,26,ink)
    dot(x,218,12,14,'#0FA5AC')
    dot(x,211,8,15,ink)
    dot(x-7,198,6,6,'white')
    dot(x+6,220,3,3,'white')
    layer('Lid '+side)
    line(ink,8,(x-30,209),(x-29,170,x+28,170,x+30,209))
    sign=1 if x>192 else -1
    path(ink,(x+sign*16,186),(x+sign*39,184),(x+sign*28,200))
    layer('Brow '+side)
    line(ink,6,(x-21,165),(x-9,155,x+8,155,x+20,164))
layer('Mouth')
dot(192,268,19,5,ink)
layer('Tongue')
dot(192,270,11,2,'#F76E7C')
layer('Hair fringe')
path(hair,(64,212),(34,15,300,-16,320,155),(313,218),(255,165,245,148,227,111),
     (202,141,171,151,142,151),(162,133),(132,151,100,162,92,219),stroke=6)
path(light,(83,142),(92,66,218,31,267,93),(225,78,164,112,153,127),(167,105),
     (120,118,122,117,83,142))
line('#8CE9D7',7,(117,106),(133,96),(132,105),(152,93))
layer('Headset')
for x in (78,306):
    dot(x,221,29,51,ink)
    dot(x,221,24,43,orange)
    dot(x,221,18,33,gold)
    star(x,221,16,white)
line(ink,22,(60,201),(44,2,340,2,324,201))
line(gold,12,(60,201),(44,2,340,2,324,201))
layer('Hair clip')
dot(264,128,20,20,ink)
star(264,128,20,gold)
psd('Nova')

layer('Planet')
dot(192,224,99,99,orange,6)
dot(161,196,25,25,gold)
dot(205,181,10,10,gold)
layer('Ring')
path(light,(95,229),(-105,385,465,201,281,185),(521,183,-151,414,95,229),stroke=4)
layer('Satellite')
star(294,117,28,gold)
psd('Orbit')
