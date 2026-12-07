"""Test 14: rebuild IoStore without native asset placeholders."""

from pathlib import Path
import os
import subprocess
import shutil
import csv
import json

root = Path(os.environ.get("FEIXUE_VFX_WORKSPACE", Path(__file__).resolve().parent)).resolve()
engine = Path(os.environ["FEIXUE_UE_ENGINE"]).resolve()
exe = engine / 'Binaries/Win64/UnrealPak.exe'

out = root / 'Test29A-audio-timing'
out.mkdir(exist_ok=False)

cooked = root / 'ProjectPBZ/Saved/Cooked/Windows'
meta = cooked / 'ProjectPBZ/Metadata'

source = (
    engine /
    'Programs/AutomationTool/Saved/ResponseFiles/'
    'PakListIoStore_pakchunk7086-Windows.txt'
)

rows = source.read_text(encoding='utf-8-sig').splitlines()

default_sprite = (
    '../../../Engine/Plugins/FX/Niagara/Content/'
    'DefaultAssets/DefaultSpriteMaterial.'
)

placeholder_names = (
    'M_FeiXue_IcePlaceholder',
    'MT_FX_HanSui_Ice_102',
    'M_FeiXue_MistPlaceholder',
    'MI_FX_B1_Smoke_010_MT',
    'MI_FX_MV1_Smoke_102_B',
)

def is_placeholder(value):
    value = value.replace('\\', '/').lower()
    return (
        '/pbzvfxpack/' in value
        and any(
            name.lower() + '.' in value
            for name in placeholder_names
        )
    )

def excluded(value):
    return default_sprite in value or is_placeholder(value)

removed = [row for row in rows if excluded(row)]

assert sum(default_sprite in row for row in removed) == 1

response = out / 'Response.txt'
response.write_text(
    '\n'.join(row for row in rows if not excluded(row)) + '\n',
    encoding='utf-8-sig'
)

commands = out / 'Commands.txt'
commands.write_text(
    f'-Output="{out / "pakchunk7086-Windows_P.utoc"}" '
    f'-ContainerName=pakchunk7086-Windows '
    f'-ResponseFile="{response}"\n',
    encoding='utf-8-sig'
)

args = [
    str(exe),
    str(root / 'ProjectPBZ/ProjectPBZ.uproject'),
    f'-CreateGlobalContainer={out / "global.utoc"}',
    f'-PackageStoreManifest={meta / "packagestore.manifest"}',
    f'-CookedDirectory={cooked}',
    f'-Commands={commands}',
    f'-ScriptObjects={meta / "scriptobjects.bin"}',
    f'-cryptokeys={meta / "Crypto.json"}',
    '-platform=Windows',
    '-compressionformats=Oodle',
    '-compresslevel=4',
    '-compressmethod=Kraken',
    '-WriteBackMetadataToAssetRegistry=Disabled'
]

with (out / 'build.log').open('w', encoding='utf-8') as log:
    subprocess.run(
        args,
        stdout=log,
        stderr=subprocess.STDOUT,
        check=True
    )

pak = out / 'pakchunk7086-Windows_P.pak'

shutil.copy2(
    root / 'Release/PBZFeiXueVFX_P.pak',
    pak
)

with (out / 'list.log').open('w', encoding='utf-8') as log:
    subprocess.run(
        [
            str(exe),
            f'-ListContainer={out / "pakchunk7086-Windows_P.utoc"}',
            f'-Csv={out / "files.csv"}'
        ],
        stdout=log,
        stderr=subprocess.STDOUT,
        check=True
    )

def names(path):
    with path.open(encoding='utf-8-sig') as f:
        return {
            row['Filename'].strip()
            for row in csv.DictReader(f, skipinitialspace=True)
        }

before = names(root / 'container-files.csv')
after = names(out / 'files.csv')

expected = {name for name in before if excluded(name)}

assert default_sprite + 'uasset' in expected
for placeholder in placeholder_names:
    if placeholder == 'MI_FX_MV1_Smoke_102_B':
        continue
    assert any(name.lower().endswith('/' + placeholder.lower() + '.uasset') for name in expected), placeholder
assert before - after == expected, before - after
assert not after - before, after - before

assert not any(excluded(name) for name in after)

required = (
    'BP_FeiXue_IceEruption_Backup_Test20B.uasset',
    'BP_FeiXue_Transformation.uasset',
    'NS_FeiXue_Burst.uasset',
    'NS_FeiXue_RingMist.uasset',
    'SM_FeiXue_RingIce_07_V8_UV.uasset'
)

for asset in required:
    assert any(name.endswith('/' + asset) for name in after), asset

# Also inspect the companion legacy PAK.
result = subprocess.run(
    [str(exe), str(pak), '-List'],
    stdout=subprocess.PIPE,
    stderr=subprocess.STDOUT,
    encoding='utf-8',
    errors='replace',
    check=True
)

(out / 'pak-list.log').write_text(
    result.stdout,
    encoding='utf-8'
)

assert not any(
    name.lower() in result.stdout.lower()
    for name in placeholder_names
), 'Placeholder found in companion PAK'

assert 'DefaultSpriteMaterial.'.lower() not in result.stdout.lower()

report = {
    'removed': sorted(expected),
    'added': [],
    'placeholder_entries_remaining': [],
    'required_assets_verified': list(required),
    'installed': False
}

(out / 'verification.json').write_text(
    json.dumps(report, indent=2),
    encoding='utf-8'
)

print(json.dumps(report, indent=2))
print('TEST 29A CONTAINER VERIFIED')
