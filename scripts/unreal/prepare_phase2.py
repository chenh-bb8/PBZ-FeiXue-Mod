import copy,json,re
from pathlib import Path
import unreal as u
root=Path(__file__).resolve().parent
a=u.EditorAssetLibrary
audit=json.loads((root/"phase2_material_audit.json").read_text())
texture_map={}
material_map={}
for path,params in audit.items():
 changes={}
 for param in params:
  old=param["texture"]
  if not old or "01_" not in old:continue
  name=old.split("/")[-1].split(".")[0].removeprefix("VT_").replace("01_","02_")
  file=root.parent/"phase2/textures"/(name+".png")
  assert file.exists(),file
  if old not in texture_map:
   dest="/Game/Mods/FeiXue/Phase2/Textures/"+old.split("/")[-1].split(".")[0].replace("01_","02_")
   src=u.load_asset(old)
   tex=a.load_asset(dest) if a.does_asset_exist(dest) else a.duplicate_asset(old.split(".")[0],dest)
   settings={k:src.get_editor_property(k) for k in ("srgb","virtual_texture_streaming","compression_settings","mip_gen_settings","lod_group")}
   task=u.AssetImportTask()
   task.filename=str(file);task.destination_path=dest.rsplit("/",1)[0];task.destination_name=dest.rsplit("/",1)[1]
   task.automated=True;task.replace_existing=True;task.save=True
   u.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
   tex=a.load_asset(dest)
   for k,v in settings.items():tex.set_editor_property(k,v)
   a.save_loaded_asset(tex,False)
   texture_map[old]=tex
  changes[param["name"]]=texture_map[old]
 if changes:
  dest="/Game/Mods/FeiXue/Phase2/Materials/"+path.split("/")[-1].split(".")[0]
  mat=a.load_asset(dest) if a.does_asset_exist(dest) else a.duplicate_asset(path.split(".")[0],dest)
  values=u.load_asset(path).get_editor_property("texture_parameter_values")
  for index,value in enumerate(values):
   name=str(value.parameter_info.name)
   if name in changes:value.parameter_value=changes[name]
   values[index]=value
  mat.set_editor_property("texture_parameter_values",values)
  assert all(any(str(v.parameter_info.name)==name and v.parameter_value==tex for v in values) for name,tex in changes.items())
  a.save_loaded_asset(mat,False)
  material_map[path]=mat.get_path_name()
source="/Game/Mods/FeiXue/Cuff/NativeGarment/NativeTest/SK_NativeMotionTest"
dest="/Game/Mods/FeiXue/Phase2/NativeGarment/NativeTest/SK_NativeMotionTest"
mesh=a.load_asset(dest) if a.does_asset_exist(dest) else a.duplicate_asset(source,dest)
assert mesh.skeleton==a.load_asset(source).skeleton
assert mesh.get_editor_property("post_process_anim_blueprint")==a.load_asset(source).get_editor_property("post_process_anim_blueprint")
slots=mesh.materials
lua=(root/"Phase1_Wear/platform/steam/ue4ss/Mods/FeiXuePoseInspect/Scripts/main.lua").read_text("utf-8-sig")
slot_materials={}
for old,names in re.findall(r'\["(/Game/[^"]+)"\]=\{([^}]+)\}',lua):
 for name in re.findall(r'"([^"]+)"',names):
  slot_materials[name]=u.load_asset(material_map.get(old,old))
for index,slot in enumerate(slots):
 name=str(slot.material_slot_name)
 if name in slot_materials:slot.material_interface=slot_materials[name]
 slots[index]=slot
mesh.materials=slots
assert sum("/Phase2/Materials/" in str(slot.material_interface.get_path_name()) for slot in mesh.materials if slot.material_interface)>30
a.save_loaded_asset(mesh,False)
dt=u.DataTableFunctionLibrary
table=a.load_asset("/Game/Mods/PBZOutfitSlots/DT_OutfitSlot_6085")
rows=json.loads(dt.export_data_table_to_json_string(table))
rows=[r for r in rows if r["Name"] not in ("FeiXue_Phase2Band","PBZ_OutFit_FeiXue_Phase2")]
band=copy.deepcopy(next(r for r in rows if r["Name"]=="FeiXue_NativeCheckBand"))
band.update(Name="FeiXue_Phase2Band",ItemId="FeiXue_Phase2Band",MeshBandAsset=mesh.get_path_name())
tile=copy.deepcopy(next(r for r in rows if r["Name"]=="PBZ_OutFit_FeiXue"))
tile.update(Name="PBZ_OutFit_FeiXue_Phase2",ItemId="PBZ_OutFit_FeiXue_Phase2",OutfitMeshBandItem=band["Name"])
tile["AppearanceName"]=dict(Namespace="",Key="",ValueCache="FeiXue-Phase2")
rows.extend([band,tile])
assert dt.fill_data_table_from_json_string(table,json.dumps(rows,ensure_ascii=False))
a.save_loaded_asset(table,False)
label=a.load_asset("/Game/Mods/FeiXue/PBZOutfit_FeiXue_Label")
assets=list(label.get_editor_property("explicit_assets"))
for obj in [mesh,*texture_map.values(),*(u.load_asset(p) for p in material_map.values())]:
 if obj not in assets:assets.append(obj)
label.set_editor_property("explicit_assets",assets)
a.save_loaded_asset(label,False)
(root/"phase2_material_map.json").write_text(json.dumps(material_map,indent=2),encoding="utf-8")
u.log("PHASE2_READY")
