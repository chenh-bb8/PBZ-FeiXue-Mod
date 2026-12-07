import pathlib, struct, hashlib, functools, json, shutil, sys
root=pathlib.Path(sys.argv[1])
src=root/"AudioTest04D-Legacy"
out=root/"AudioTest06A-Legacy"
assert not out.exists(), "Output already exists"
template=next(src.rglob("SFX_Combat_Hun_ShaQi_TanLang_BellTest.uasset"))
a0=template.read_bytes()
b0=template.with_suffix(".uexp").read_bytes()
assert len(a0)==1005 and len(b0)==51852
oldname=template.stem
names=["Feixue_Phase1_01","Feixue_Phase1_02","Feixue_Phase1_03","Feixue_Phase2_01","Feixue_Phase2_02","Feixue_Phase2_03","FeiXue_Phase1_Bell","FeiXue_Phase2_Bell","IceGrowth","IceBroken","Restore"]
samples=[48440,126942,133799,151130,172631,177174,68608,71492,56328,192000,111435]
fnv=lambda s:functools.reduce(lambda a,c:((a*16777619)^c)&0xffffffff,s.lower().encode(),2166136261)
u32=lambda b,o:struct.unpack_from("<I",b,o)[0]
pack=lambda n:struct.pack("<I",n)
used=set()
mapping={}
inputs=[]
for name in names:
    matches=list((root/"AudioTest03A-WEM").rglob(name+".wem"))
    assert len(matches)==1,(name,matches)
    inputs.append(matches[0])
shutil.copytree(src,out)
base=out/template.relative_to(src)
base.unlink()
base.with_suffix(".uexp").unlink()
for f in out.rglob("FeiXue_BellTest_ID_Map.json"): f.unlink()
for idx,(name,count,wp) in enumerate(zip(names,samples,inputs),1):
    newname=("SFX_FeiXue_"+name).ljust(len(oldname),"_")
    assert len(newname)==len(oldname)
    w=wp.read_bytes()
    assert w[:4]==b"RIFF" and w[8:12]==b"WAVE" and u32(w,4)+8==len(w)
    a=bytearray(a0.replace(oldname.encode(),newname.encode()))
    assert len(a)==1005 and oldname.encode() not in a
    b=bytearray(b0[:1202])
    ids={}
    pos=205
    for j in range(13):
        size=u32(b0,pos+1)
        old=u32(b0,pos+5)
        ids[old]=fnv(newname) if old==2057140864 else int.from_bytes(hashlib.sha256(f"{newname}_HIRC_{old}".encode()).digest()[:4],"little")
        pos+=5+size
    assert pos==1198 and len(ids)==13
    for off in (71,81,101):
        old=u32(b0,off)
        assert old not in ids
        ids[old]=int.from_bytes(hashlib.sha256(f"{newname}_Outer_{off}".encode()).digest()[:4],"little")
    assert len(set(ids.values()))==16 and not used.intersection(ids.values()) and not set(ids).intersection(ids.values()) and 0 not in ids.values()
    used.update(ids.values())
    for old,new in ids.items():
        refs=[i for i in range(len(b0[:1202])-3) if b0[i:i+4]==pack(old)]
        assert refs,(name,old)
        for off in refs: struct.pack_into("<I",b,off,new)
    struct.pack_into("<I",b,449,len(w))
    tail=bytearray(b0[-16:])
    duration=count/48000
    struct.pack_into("<ff",tail,0,duration,duration)
    export=bytes(b)+w+bytes(tail)
    for off,value in {279:len(a)+len(export),823:len(export),979:len(w),987:len(w)}.items(): struct.pack_into("<I",a,off,value)
    dest=base.with_name(newname+".uasset")
    dest.write_bytes(a)
    dest.with_suffix(".uexp").write_bytes(export)
    assert export[1202:-16]==w
    assert u32(a,823)==len(export) and u32(a,279)==len(a)+len(export)
    path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/"+newname+"."+newname
    mapping[name]={"asset":path,"event_id":fnv(newname),"duration":duration,"wem_bytes":len(w),"sha256":hashlib.sha256(w).hexdigest()}
    print(f"{idx:02d} | {name:20s} | {len(w):6d} bytes | {duration:.3f}s | Event {fnv(newname)}")
assert len(list(out.rglob("*.uasset")))==11 and len(list(out.rglob("*.uexp")))==11
assert len(used)==176
(root/"AudioTest06A-AssetMap.json").write_text(json.dumps(mapping,indent=2),encoding="utf-8")
print("11 ASSETS BUILT; 176 UNIQUE GENERATED IDS; WEM PAYLOADS VERIFIED")
