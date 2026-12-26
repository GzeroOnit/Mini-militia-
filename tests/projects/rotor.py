"""Generate the original Observatory rotor. No external GLB assets required."""
import json, math, struct
from pathlib import Path

data = bytearray()
views, accessors = [], []
def add(rows, width):
    offset = len(data)
    for row in rows:
        data.extend(struct.pack("<" + "f"*width, *row))
    views.append(dict(buffer=0, byteOffset=offset, byteLength=len(data)-offset))
    accessors.append(dict(bufferView=len(views)-1, componentType=5126, count=len(rows),
                          type={1:"SCALAR",3:"VEC3",4:"VEC4"}[width],
                          min=list(map(min,zip(*rows))), max=list(map(max,zip(*rows)))))
    return len(accessors)-1

def blade(index):
    positions, normals = [], []
    def vert(angle, radius, y):
        return (radius*math.cos(angle),y,radius*math.sin(angle))
    def face(a,b,c):
        u,v = tuple(x-y for x,y in zip(b,a)), tuple(x-y for x,y in zip(c,a))
        cross = tuple(u[j]*v[k]-u[k]*v[j] for j,k in ((1,2),(2,0),(0,1)))
        norm = tuple(x / math.sqrt(sum(y*y for y in cross)) for x in cross)
        positions.extend([a,b,c])
        normals.extend([norm]*3)
    for i in range(3):
        theta = (i + index/2)*math.tau/3
        points = [vert(theta+angle,radius,y) for angle,radius,y in
                  ((0,.17,0),(.22,1.66,-.2),(.75,1.87,.16),(.78,.87,.08))]
        top = vert(theta+.45,1,.32)
        bottom = vert(theta+.45,1,-.2)
        for j,point in enumerate(points):
            face(top,points[(j+1)%4],point)
            face(bottom,point,points[(j+1)%4])
    return dict(attributes={"POSITION":add(positions,3),"NORMAL":add(normals,3)},material=index)

geometry = [blade(0),blade(1)]
t = add([(i*0.75,) for i in range(5)],1)
q = add([(0,math.sin(math.pi*i/4),0,math.cos(math.pi*i/4)) for i in range(5)],4)
doc = dict(asset={"version":"2.0","generator":"Observatory"}, scene=0, scenes=[dict(nodes=[0])],
           nodes=[dict(name="Rotor",mesh=0)], meshes=[dict(name="Vanes",primitives=geometry)],
           materials=[dict(name=name,pbrMetallicRoughness=dict(baseColorFactor=color,metallicFactor=.35,roughnessFactor=.36))
                      for name,color in (("Lagoon",[0.04,.83,.79,1]),("Honey",[1,.4,.12,1]))],
           buffers=[dict(byteLength=len(data))], bufferViews=views, accessors=accessors,
           animations=[dict(name="Spin",samplers=[dict(input=t,output=q,interpolation="LINEAR")],
                            channels=[dict(sampler=0,target=dict(node=0,path="rotation"))])])
header = json.dumps(doc,separators=(",",":")).encode("ascii")
header += b" "*(-len(header)%4)
packet = struct.pack("<4sIIII",b"glTF",2,28+len(header)+len(data),len(header),0x4E4F534A)
packet += header + struct.pack("<II",len(data),0x004E4942) + data
(Path(__file__).resolve().parents[2]/"Examples/Observatory/rotor.glb").write_bytes(packet)
