"""Run in the open ProjectPBZ editor. Prepare two isolated runtime-material variants."""
import json
import os
from pathlib import Path

import unreal as ue


assets = ue.EditorAssetLibrary
tools = ue.AssetToolsHelpers.get_asset_tools()
editing = ue.MaterialEditingLibrary
layer_api = ue.PBZModToolsLibrary
mod = "/Game/Mods/FeiXue"
stage = mod + "/GameMaterialTest"
game_parents = "/Game/PBZContent/Characters/Hero/Hun_New_V2b/Material/"
report = Path(os.environ["FEIXUE_MATERIAL_REPORT"]).resolve()
rows = {row["slot"]: row for row in json.loads(report.read_text(encoding="utf-8-sig"))["materials"]}


def load(path):
    asset = assets.load_asset(path)
    if not asset:
        raise RuntimeError("Missing asset: " + path)
    return asset


def save(asset):
    if not assets.save_loaded_asset(asset, only_if_is_dirty=False):
        raise RuntimeError("Save failed: " + asset.get_path_name())


def copy(source, target):
    if assets.does_asset_exist(target):
        return load(target)
    asset = assets.duplicate_asset(source, target)
    if not asset:
        raise RuntimeError("Duplicate failed: " + target)
    return asset


def create_instance(path, parent):
    folder, name = path.rsplit("/", 1)
    instance = tools.create_asset(name, folder, ue.MaterialInstanceConstant,
                                  ue.MaterialInstanceConstantFactoryNew())
    if not instance:
        raise RuntimeError("Creation failed: " + path)
    editing.set_material_instance_parent(instance, parent)
    return instance


def parent_for(kind):
    name = "MI_ZeroHun_Head_b" if kind == "skin" else "MI_ZeroHun_Cloth_02_b"
    path = game_parents + name
    if assets.does_asset_exist(path):
        result = load(path)
        if not isinstance(result, ue.MaterialInstanceConstant):
            raise RuntimeError("Unexpected game parent type: " + path)
        return result
    # Editor-only stand-in. Exclude this game package from the distributed chunk.
    master = load("/Engine/EngineMaterials/DefaultMaterial")
    result = create_instance(path, master)
    save(result)
    return result


def run(include_leg_skin=False):
    if Path(ue.Paths.project_dir()).resolve().name.lower() != "projectpbz":
        raise RuntimeError("Open ProjectPBZ first")
    if not ue.SystemLibrary.get_console_variable_int_value("r.VirtualTextures"):
        raise RuntimeError("VT_DISABLED: enable virtual texture support in Project Settings, restart once, then rerun")
    mesh_names = ["FeiXue_Body_Phase1_Candidate", "FeiXue_Head_Slot0_Test"]
    planned = []
    for name in mesh_names:
        source = mod + "/Meshes/" + name
        slots = load(source).get_editor_property("materials")
        changes = []
        for i, slot in enumerate(slots):
            key = str(slot.material_slot_name)
            mi = slot.material_interface
            # Cloth-generated slots can have distinct slot names but reuse a render MI.
            row = rows.get(key)
            if not row and mi:
                row = next((r for r in rows.values() if r["instance"].split(".")[-1] == mi.get_name()), None)
            if not row:
                if key == "FeiXue_Head_Status_Dummy" or (mi and "Simulation" in mi.get_name()):
                    continue
                raise RuntimeError(f"Unmapped slot {name}[{i}]: {key}")
            # Preserve alpha and overlay behavior until matching game parents are verified.
            leg_skin = include_leg_skin and row["slot"] == "Down_Skin"
            if not leg_skin and row["category"] not in {"Opaque", "Skin", "Hair", "Eye"}:
                continue
            texture = Path(row["texture"]).stem
            load(mod + "/Textures/Base/" + texture)
            kind = "skin" if leg_skin or row["category"] == "Skin" or row["slot"].startswith(("Face_", "Eye_")) else "cloth"
            changes.append((i, kind, texture))
        if not changes:
            raise RuntimeError("No material matches: " + name)
        suffix = "_GameMat_R2" if include_leg_skin else "_GameMat"
        planned.append((source, stage + "/" + name + suffix, changes))

    parents = {kind: parent_for(kind) for kind in ("skin", "cloth")}
    replacements = {}
    for source, target, changes in planned:
        mesh = copy(source, target)
        slots = list(load(source).get_editor_property("materials"))
        for i, kind, name in changes:
            key = (kind, name)
            if key not in replacements:
                tex = copy(mod + "/Textures/Base/" + name, stage + "/Textures/VT_" + name)
                tex.set_editor_property("virtual_texture_streaming", True)
                if not tex.get_editor_property("virtual_texture_streaming"):
                    raise RuntimeError("VT conversion failed: " + name)
                save(tex)
                path = stage + "/Materials/MI_" + kind + "_" + name
                mi = load(path) if assets.does_asset_exist(path) else create_instance(path, parents[kind])
                if mi.get_editor_property("parent") != parents[kind]:
                    raise RuntimeError("Unexpected parent: " + path)
                layer_api.set_material_texture_parameter(mi, "Albedo", 1, 0, tex)
                editing.update_material_instance(mi)
                values = json.loads(layer_api.dump_material_instance_parameters(mi))
                # PBZ setter uses 1 for layer; dump serializes UE's LayerParameter enum (0).
                if not any(v["kind"] == "texture" and v["name"] == "Albedo" and v["assoc"] == 0 and v["index"] == 0
                           and v["value"] == tex.get_path_name() for v in values):
                    raise RuntimeError(f"Layer 0 readback failed: {path}; actual={values}")
                save(mi)
                replacements[key] = mi
            slots[i].set_editor_property("material_interface", replacements[key])
        mesh.set_editor_property("materials", slots)
        save(mesh)
        ue.log(f"GAME MAT MESH: {target} | {len(changes)}/{len(slots)} slots assigned")
    ue.log("GAME MAT READY: body and head variants saved")


if not globals().get("DEFER_PREPARATION", False):
    run()
