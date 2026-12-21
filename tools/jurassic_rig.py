"""Rebuild the island GLBs from Vinish's CC BY 4.0 articulated models."""
import json
import struct
import math
from pathlib import Path
import requests

for name in "tyrannosaurus-rex velociraptor brachiosaurus triceratops parasaurolophus stegosaurus ankylosaurus pteranodon cycad".split():
    path = Path(".godot", "vinish-" + name + ".glb")
    if not path.exists():
        response = requests.get("https://models.vinish.dev/dinosaurs/" + name + ".glb",timeout=30)
        response.raise_for_status()
        path.write_bytes(response.content)
    raw = path.read_bytes()
    end = 20 + struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:end])
    blob = bytearray(raw[end+8:])
    nodes = doc["nodes"]
    if name == "cycad":
        Path("jurassic", name+".glb").write_bytes(raw)
        continue

    def append(data, count, kind, size):
        doc["bufferViews"].append(dict(buffer=0, byteOffset=len(blob), byteLength=len(data)))
        blob.extend(data)
        doc["accessors"].append(dict(bufferView=len(doc["bufferViews"])-1,
                                    componentType=kind, count=count, type=size))
        return len(doc["accessors"])-1

    # Each mesh was authored in its joint's local frame. Identity bind matrices
    # retain those local coordinates while the skin supplies the animated pose.
    count = len(nodes)
    identity = struct.pack("<16f", *(int(i % 5 == 0) for i in range(16)))
    doc["skins"] = [dict(joints=list(range(count)), skeleton=0,
                         inverseBindMatrices=append(identity*count, count, 5126, "MAT4"))]
    primitives = []
    for i, node in enumerate(nodes):
        if "mesh" not in node:
            continue
        for prim in doc["meshes"][node.pop("mesh")]["primitives"]:
            attrs = prim["attributes"]
            n = doc["accessors"][attrs["POSITION"]]["count"]
            attrs["JOINTS_0"] = append(bytes([i,0,0,0])*n, n, 5121, "VEC4")
            attrs["WEIGHTS_0"] = append(struct.pack("<4f",1,0,0,0)*n, n, 5126, "VEC4")
            primitives.append(prim)
    # Additional joint clips for this arena. +Z is forward. Impact at 0.61 s.
    def clip(label, times, tracks):
        keys = append(struct.pack("<%df" % len(times), *times), len(times), 5126, "SCALAR")
        doc["accessors"][keys].update(min=[0], max=[times[-1]])
        anim = dict(name=label, channels=[], samplers=[])
        for joint, axis, angles in tracks:
            idx = next((i for i,n in enumerate(nodes) if n["name"] == joint), None)
            if idx is None:
                continue
            data = bytearray()
            for theta in angles:
                quat = [0.,0.,0.,math.cos(theta/2)]
                quat[axis] = math.sin(theta/2)
                data.extend(struct.pack("<4f",*quat))
            anim["channels"].append(dict(sampler=len(anim["samplers"]),target=dict(node=idx,path="rotation")))
            anim["samplers"].append(dict(input=keys,output=append(data,len(times),5126,"VEC4")))
        doc["animations"].append(anim)

    root = nodes[0]["name"]
    clip("Death", [0,.24,.83,1.27], [(root,2,[0,-.07,1.42,1.53]),("Neck",0,[0,-.2,.4,.27]),
                                      ("Tail_1",1,[0,.43,-.16,.08]),("Jaw",0,[0,.4,.17,.08])])
    if name != "pteranodon":
        tail = name in ["stegosaurus","ankylosaurus"]
        clip("Attack", [0,.35,.61,.79,1.1], [
            ("Tail_1",1,[0,.95,-.64,-.98,0] if tail else [0,.17,-.24,-.11,0]),
            ("Neck",0,[0,-.28,.46,.34,0] if not tail else [0,.1,.02,0,0]),
            ("Jaw",0,[0,.6,.05,.04,0] if not tail else [0,.1,.05,.04,0]),
            ("Head",0,[0,.12,.16,-.14,0])])
        clip("Graze",[0,1.8,3.,4.5,6.], [("Neck",0,[0,.72,.74,.66,0]),
            ("Head",0,[0,.28,.17,.35,0]),("Jaw",0,[0,.09,0,.15,0])])
    doc["meshes"] = [dict(primitives=primitives)]
    nodes.append(dict(mesh=0,skin=0,name="Hide"))
    doc["scenes"][0]["nodes"].append(count)
    doc["buffers"][0]["byteLength"] = len(blob)
    data = json.dumps(doc,separators=(",",":")).encode()
    data += b" " * (-len(data)%4)
    Path("jurassic",name+".glb").write_bytes(struct.pack("<4sIII4s",b"glTF",2,28+len(data)+len(blob),
        len(data),b"JSON")+data+struct.pack("<I4s",len(blob),b"BIN\0")+blob)
