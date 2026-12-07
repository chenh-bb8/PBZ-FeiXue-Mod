
import json
import os
from pathlib import Path
import unreal as u

root = Path(__file__).resolve().parent
a = u.EditorAssetLibrary
dt = u.DataTableFunctionLibrary

image_dir = Path(os.environ["FEIXUE_ICON_DIR"]).resolve()
dest_dir = "/Game/Mods/FeiXue/UI"

table_path = "/Game/Mods/PBZOutfitSlots/DT_OutfitSlot_6085"
label_path = "/Game/Mods/FeiXue/PBZOutfit_FeiXue_Label"

mapping = {
    "PBZ_OutFit_FeiXue": "T_Icon_FeiXue_Phase1",
    "PBZ_OutFit_FeiXue_Phase2": "T_Icon_FeiXue_Phase2"
}

# Validate source files and existing assets.
table = a.load_asset(table_path)
label = a.load_asset(label_path)

assert table, "Outfit Data Table not found"
assert label, "PrimaryAssetLabel not found"

rows = json.loads(dt.export_data_table_to_json_string(table))

for row_name, texture_name in mapping.items():
    assert (image_dir / (texture_name + ".png")).is_file()
    assert sum(r["Name"] == row_name for r in rows) == 1

original_rows = json.loads(json.dumps(rows))

(root / "P2_OriginalOutfitTable.json").write_text(
    json.dumps(original_rows, ensure_ascii=False, indent=2),
    encoding="utf-8"
)

# Import the two outfit icons.
textures = {}

a.make_directory(dest_dir)

for row_name, texture_name in mapping.items():
    task = u.AssetImportTask()
    task.filename = str(image_dir / (texture_name + ".png"))
    task.destination_path = dest_dir
    task.destination_name = texture_name
    task.automated = True
    task.replace_existing = True
    task.save = False

    u.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])

    tex = a.load_asset(dest_dir + "/" + texture_name)

    assert isinstance(tex, u.Texture2D), texture_name

    # Match the original PBZ outfit icon settings.
    settings = {
        "compression_settings": u.TextureCompressionSettings.TC_BC7,
        "lod_group": u.TextureGroup.TEXTUREGROUP_UI,
        "mip_gen_settings": u.TextureMipGenSettings.TMGS_NO_MIPMAPS,
        "srgb": True,
        "virtual_texture_streaming": False,
        "compression_no_alpha": False,
        "never_stream": True
    }

    for key, value in settings.items():
        tex.set_editor_property(key, value)

    for key, value in settings.items():
        assert tex.get_editor_property(key) == value, key

    assert tex.blueprint_get_size_x() == 256
    assert tex.blueprint_get_size_y() == 256

    assert a.save_loaded_asset(tex, False)

    textures[row_name] = tex

    u.log("[P2] Imported: " + tex.get_path_name())

# Change only the AppearanceTexture field.
for row in rows:
    row_name = row["Name"]

    if row_name in textures:
        row["AppearanceTexture"] = textures[row_name].get_path_name()

assert dt.fill_data_table_from_json_string(
    table,
    json.dumps(rows, ensure_ascii=False)
)

# Verify all rows and fields.
verified_rows = json.loads(
    dt.export_data_table_to_json_string(table)
)

expected = {r["Name"]: r for r in rows}
actual = {r["Name"]: r for r in verified_rows}

assert expected == actual, "Unexpected Data Table changes"

# Register the new textures in the existing asset label.
assets = list(label.get_editor_property("explicit_assets"))

for tex in textures.values():
    if tex not in assets:
        assets.append(tex)

label.set_editor_property("explicit_assets", assets)

verified_assets = list(
    label.get_editor_property("explicit_assets")
)

for tex in textures.values():
    assert tex in verified_assets

assert a.save_loaded_asset(table, False)
assert a.save_loaded_asset(label, False)

# Save the verification report.
report = {
    "table": table.get_path_name(),
    "label": label.get_path_name(),
    "row_count": len(verified_rows),
    "icons": {
        row_name: tex.get_path_name()
        for row_name, tex in textures.items()
    }
}

(root / "P2_IconVerification.json").write_text(
    json.dumps(report, ensure_ascii=False, indent=2),
    encoding="utf-8"
)

u.log("P2_OUTFIT_ICONS_READY")
