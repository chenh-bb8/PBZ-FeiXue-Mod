"""Repair UE's ANSI chunk-manifest output in a Unicode workspace; no asset edits."""
from pathlib import Path
root=Path(__file__).resolve().parent
cooked=root/'ProjectPBZ/Saved/Cooked/Windows'
directory=cooked/'ProjectPBZ/Metadata/ChunkManifest'
count=0
for manifest in directory.glob('pakchunk[0-9]*.txt'):
    rows=manifest.read_text(encoding='utf-8-sig').splitlines()
    fixed=[]
    for line in rows:
        prefix,sep,relative=line.partition('\\Saved\\Cooked\\Windows\\')
        assert sep,(manifest,line)
        path=cooked/Path(relative)
        assert path.is_file() or path.with_suffix('.uasset').is_file() or path.with_suffix('.umap').is_file(),str(path)
        fixed.append(str(path));count+=1
    manifest.write_text('\n'.join(fixed)+'\n',encoding='utf-8-sig')
print('Verified and repaired chunk paths:',count)
