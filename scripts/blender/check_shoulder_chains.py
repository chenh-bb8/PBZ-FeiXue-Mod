import bpy
r=bpy.data.objects["FeiXue_Scaled_Source_Rig"]
for b in r.data.bones:
    if b.name in ("腕.L","肩.L","ひじ.L") or b.name.startswith(("BHair_","BHair_A_")) and b.name.endswith(".L") and not b.name.startswith(("BHair_B","BHair_C","BHair_D")):
        print(b.name,[round(x*r.scale.x*100,1) for x in b.head_local],b.parent.name if b.parent else None)
