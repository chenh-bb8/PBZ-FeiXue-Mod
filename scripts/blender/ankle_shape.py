import math
from mathutils import Vector


def add_ankle_clearance(mesh,rig):
    basis=mesh.data.shape_keys.reference_key
    bones=rig.data.bones
    skirt={i for p in mesh.data.polygons
           if mesh.data.materials[p.material_index].name.split(".")[0] in {"Down_","Down_Dressin","Down_Les"}
           for i in p.vertices}
    hip=bones["足.R"].head_local
    feet={s:bones["足首D."+s].head_local.copy() for s in ("L","R")}
    knee=bones["ひざD.R"].head_local
    back=math.copysign(1,feet["R"].y-bones["つま先.R"].head_local.y)
    for side,foot in feet.items():
        sign=math.copysign(1,foot.x)
        for mode in ("Side","Back"):
            key=mesh.shape_key_add(name="FXClear"+mode+"_"+side,from_mix=False)
            key.value=0.
            for i in skirt:
                co=basis.data[i].co
                depth=smoothstep((hip.z-co.z)/(hip.z-knee.z))
                # Continuous across panels. A thin central strip keeps its silhouette.
                flank=smoothstep((sign*co.x+6)/20.)
                rear=smoothstep((back*(co.y-hip.y)+8)/17.)
                if mode=="Side":
                    f=depth*flank
                    delta=Vector((sign*25,back*(5*rear-2),8))*f
                else:
                    f=depth*rear*(.32+.68*flank)
                    delta=Vector((sign*3*flank,back*33,9))*f
                key.data[i].co=co+delta
            # Sample a swept lower leg, including the ankle. Compare penetrating
            # skirt vertices at identical poses before and after opening.
            lateral=mode=="Side"
            end=foot+Vector((sign*24 if lateral else 0,0 if lateral else back*30,4 if lateral else 14))
            top=knee.copy()
            top.x=sign*abs(top.x)+(sign*15 if lateral else 0)
            top.y+=0 if lateral else back*8
            segment=top-end
            def hits(weight):
                count=0
                for i in skirt:
                    co=basis.data[i].co.lerp(key.data[i].co,weight)
                    t=max(0.,min(1.,(co-end).dot(segment)/segment.length_squared))
                    if (co-end-t*segment).length<5.+1.2*t: count+=1
                return count
            before,after=hits(0.),hits(24/26 if lateral else 30/35)
            print("CLEARANCE_PROBE",side,mode,"penetrating vertices",before,after,flush=True)
            assert before==0 or after<before,(side,mode,before,after)
    print("CLEARANCE_MESH affected skirt vertices",len(skirt),"morph count",len(mesh.data.shape_keys.key_blocks)-1)
