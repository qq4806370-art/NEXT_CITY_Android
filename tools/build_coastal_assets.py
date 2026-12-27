#!/usr/bin/env python3
"""Generate original, modular NEXT CITY coastal-district GLB assets.

The geometry is deliberately authored as reusable game props, not size padding.
Outputs are standard glTF 2.0 binary files and a provenance/hash manifest.
"""
from __future__ import annotations
import argparse, hashlib, json, math, struct
from pathlib import Path

MATERIALS = [
    ("concrete", [0.43, 0.48, 0.50, 1.0], 0.86, 0.0),
    ("dark_metal", [0.055, 0.075, 0.09, 1.0], 0.42, 0.68),
    ("brushed_aluminium", [0.48, 0.56, 0.60, 1.0], 0.28, 0.72),
    ("blue_glass", [0.045, 0.22, 0.32, 1.0], 0.16, 0.38),
    ("warm_glass", [0.72, 0.78, 0.70, 1.0], 0.18, 0.25),
    ("road_paint", [0.92, 0.78, 0.30, 1.0], 0.72, 0.0),
    ("signal_red", [0.85, 0.025, 0.018, 1.0], 0.22, 0.15),
    ("signal_amber", [1.0, 0.42, 0.015, 1.0], 0.22, 0.15),
    ("signal_green", [0.025, 0.72, 0.18, 1.0], 0.22, 0.15),
    ("timber", [0.30, 0.16, 0.075, 1.0], 0.68, 0.0),
    ("foliage", [0.10, 0.29, 0.14, 1.0], 0.9, 0.0),
]
MAT = {m[0]: i for i, m in enumerate(MATERIALS)}

class Builder:
    def __init__(self):
        self.parts = {i: ([], [], []) for i in range(len(MATERIALS))}
    def face(self, material, points, normal):
        p, n, idx = self.parts[MAT[material]]
        base = len(p)
        p.extend(points); n.extend([normal] * len(points))
        idx.extend([base, base+1, base+2, base, base+2, base+3])
    def box(self, material, center, size):
        x,y,z = center; a,b,c = [v/2 for v in size]
        faces = [
            ([(x-a,y-b,z+c),(x+a,y-b,z+c),(x+a,y+b,z+c),(x-a,y+b,z+c)],(0,0,1)),
            ([(x+a,y-b,z-c),(x-a,y-b,z-c),(x-a,y+b,z-c),(x+a,y+b,z-c)],(0,0,-1)),
            ([(x+a,y-b,z+c),(x+a,y-b,z-c),(x+a,y+b,z-c),(x+a,y+b,z+c)],(1,0,0)),
            ([(x-a,y-b,z-c),(x-a,y-b,z+c),(x-a,y+b,z+c),(x-a,y+b,z-c)],(-1,0,0)),
            ([(x-a,y+b,z+c),(x+a,y+b,z+c),(x+a,y+b,z-c),(x-a,y+b,z-c)],(0,1,0)),
            ([(x-a,y-b,z-c),(x+a,y-b,z-c),(x+a,y-b,z+c),(x-a,y-b,z+c)],(0,-1,0)),
        ]
        for pts, normal in faces: self.face(material, pts, normal)
    def cylinder(self, material, center, radius, height, segments=16):
        x,y,z=center; y0=y-height/2; y1=y+height/2
        for i in range(segments):
            a=2*math.pi*i/segments; b=2*math.pi*(i+1)/segments
            p0=(x+radius*math.cos(a),y0,z+radius*math.sin(a))
            p1=(x+radius*math.cos(b),y0,z+radius*math.sin(b))
            p2=(x+radius*math.cos(b),y1,z+radius*math.sin(b))
            p3=(x+radius*math.cos(a),y1,z+radius*math.sin(a))
            mid=(a+b)/2; normal=(math.cos(mid),0,math.sin(mid))
            self.face(material,[p0,p1,p2,p3],normal)
            self.face(material,[(x,y1,z),p3,p2,(x,y1,z)],(0,1,0)) if False else None
    def glb(self, path, name):
        binary=bytearray(); views=[]; accessors=[]; primitives=[]
        def align4():
            while len(binary)%4: binary.append(0)
        def add(data, component, count, typ, target, bounds=None):
            align4(); offset=len(binary); binary.extend(data)
            view={"buffer":0,"byteOffset":offset,"byteLength":len(data)}
            if target: view["target"]=target
            vi=len(views); views.append(view)
            ac={"bufferView":vi,"componentType":component,"count":count,"type":typ}
            if bounds:
                ac["min"],ac["max"]=bounds
            ai=len(accessors); accessors.append(ac); return ai
        for mid,(positions,normals,indices) in self.parts.items():
            if not indices: continue
            flat=[v for xyz in positions for v in xyz]
            nflat=[v for xyz in normals for v in xyz]
            ib=struct.pack("<"+"I"*len(indices),*indices)
            mins=[min(p[k] for p in positions) for k in range(3)]
            maxs=[max(p[k] for p in positions) for k in range(3)]
            pa=add(struct.pack("<"+"f"*len(flat),*flat),5126,len(positions),"VEC3",34962,(mins,maxs))
            na=add(struct.pack("<"+"f"*len(nflat),*nflat),5126,len(normals),"VEC3",34962)
            ia=add(ib,5125,len(indices),"SCALAR",34963)
            primitives.append({"attributes":{"POSITION":pa,"NORMAL":na},"indices":ia,"material":mid,"mode":4})
        gltf={"asset":{"version":"2.0","generator":"NEXT CITY Original Asset Workshop"},"scene":0,
          "scenes":[{"nodes":[0]}],"nodes":[{"name":name,"mesh":0}],
          "meshes":[{"name":name,"primitives":primitives}],
          "materials":[{"name":n,"pbrMetallicRoughness":{"baseColorFactor":c,"metallicFactor":m,"roughnessFactor":r}} for n,c,r,m in MATERIALS],
          "buffers":[{"byteLength":len(binary)}],"bufferViews":views,"accessors":accessors}
        js=json.dumps(gltf,separators=(",",":"),ensure_ascii=False).encode()
        while len(js)%4: js+=b" "
        align4(); total=12+8+len(js)+8+len(binary)
        out=bytearray(struct.pack("<4sII",b"glTF",2,total))
        out.extend(struct.pack("<I4s",len(js),b"JSON")); out.extend(js)
        out.extend(struct.pack("<I4s",len(binary),b"BIN\x00")); out.extend(binary)
        path.write_bytes(out)

def build_tower(out):
    b=Builder()
    b.box("concrete",(0,1.2,0),(30,2.4,24))
    b.box("dark_metal",(0,3.0,0),(25,1.2,20))
    # 24-storey glazed tower with continuous mullions, spandrels and roof plant.
    for floor in range(24):
        y=4.0+floor*3.0
        b.box("blue_glass",(0,y,10.15),(23,2.35,0.18))
        b.box("blue_glass",(0,y,-10.15),(23,2.35,0.18))
        for x in [-11.45,-8.7,-5.8,-2.9,0,2.9,5.8,8.7,11.45]:
            b.box("brushed_aluminium",(x,y,0),(0.16,2.7,20.4))
        b.box("dark_metal",(0,y-1.35,0),(24,0.18,21))
        for z in [-9.9,9.9]:
            for x in [-10,-6,-2,2,6,10]:
                b.box("warm_glass",(x,y,z),(1.15,0.45,0.035))
    b.box("dark_metal",(0,77,0),(25,1.0,22))
    b.box("concrete",(0,79,0),(18,3,16))
    for x in [-6,6]:
        b.box("brushed_aluminium",(x,82,0),(0.6,3,0.6))
    for x in [-8,8]:
        b.box("concrete",(x,1.8,0),(2,3.6,22))
    b.glb(out/"coastal_residential_tower.glb","CoastalResidentialTower_24F")

def build_lamp(out):
    b=Builder(); b.cylinder("dark_metal",(0,3.5,0),0.13,7,20)
    b.cylinder("brushed_aluminium",(0,0.18,0),0.34,0.36)
    b.cylinder("dark_metal",(0,7,0.9),0.10,2.0,16)
    b.box("brushed_aluminium",(0,7.85,1.75),(0.9,0.16,0.45))
    b.box("warm_glass",(0,7.74,1.75),(0.68,0.07,0.28))
    b.glb(out/"coastal_street_lamp.glb","CoastalStreetLamp_LED")

def build_shelter(out):
    b=Builder()
    b.box("dark_metal",(0,2.5,0),(5.5,0.18,0.16))
    b.box("dark_metal",(0,3.8,0),(5.8,0.22,2.2))
    for x in [-2.7,2.7]:
        b.box("brushed_aluminium",(x,1.9,0),(0.12,3.8,2.1))
        b.box("blue_glass",(x,1.9,-0.9),(0.08,3.5,0.08))
    for x in [-1.8,0,1.8]:
        b.box("blue_glass",(x,1.9,-1.0),(1.7,3.5,0.045))
    b.box("timber",(0,0.65,-0.35),(3.9,0.22,0.75))
    for x in [-1.6,1.6]:
        b.box("dark_metal",(x,0.32,-0.35),(0.12,0.65,0.12))
    b.box("dark_metal",(-2.2,1.8,-1.12),(0.7,1.25,0.08))
    b.box("warm_glass",(-2.2,2.15,-1.06),(0.5,0.35,0.04))
    b.glb(out/"coastal_bus_shelter.glb","CoastalBusShelter_Glass")

def build_signal(out):
    b=Builder(); b.cylinder("dark_metal",(0,3.8,0),0.10,7.6,16)
    b.box("dark_metal",(0,6.6,0.45),(0.7,2.0,0.42))
    for i,m in enumerate(["signal_red","signal_amber","signal_green"]):
        b.cylinder(m,(0,7.2-i*0.58,0.69),0.19,0.10,20)
    b.box("brushed_aluminium",(0,7.9,0.45),(1.0,0.16,0.65))
    b.glb(out/"coastal_traffic_signal.glb","CoastalTrafficSignal_3Aspect")

def build_furniture(out):
    b=Builder()
    b.box("timber",(0,0.65,0),(2.4,0.16,0.65))
    b.box("timber",(0,1.2,-0.25),(2.4,0.75,0.16))
    for x in [-0.95,0.95]:
        b.box("dark_metal",(x,0.34,0),(0.12,0.68,0.52))
        b.cylinder("dark_metal",(x,0.8,0),0.06,0.9,12)
    # Three bollards are included as a reusable street-furniture cluster.
    for x in [-2.0,0,2.0]:
        b.cylinder("brushed_aluminium",(x,0.52,1.35),0.12,1.04,16)
        b.cylinder("dark_metal",(x,0.15,1.35),0.19,0.3,16)
    b.glb(out/"coastal_street_furniture.glb","CoastalBenchAndBollards")

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--output",required=True,type=Path)
    args=ap.parse_args(); out=args.output; out.mkdir(parents=True,exist_ok=True)
    for fn in [build_tower,build_lamp,build_shelter,build_signal,build_furniture]: fn(out)
    assets=[]
    for p in sorted(out.glob("*.glb")):
        assets.append({"path":p.name,"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),
          "license":"CC0-1.0","source":"Original procedural NEXT CITY geometry generated by tools/build_coastal_assets.py",
          "attribution":"NEXT CITY project","kind":"3d-model"})
    (out/"asset_manifest.json").write_text(json.dumps({"pack_id":"coastal_core","version":1,"assets":assets},indent=2)+"\n")
    print(json.dumps({"asset_count":len(assets),"installed_bytes":sum((out/a["path"]).stat().st_size for a in assets),
      "assets":[{"path":a["path"],"bytes":(out/a["path"]).stat().st_size,"sha256":a["sha256"]} for a in assets]},indent=2))
if __name__=="__main__": main()
