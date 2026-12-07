# 源码使用说明

| 路径 | 来源与要求 |
| --- | --- |
| `runtime/full/main.lua`、`runtime/model/main.lua` | Release-Candidate 的 Full-R2 和 Model-R1，按原字节保留。需要 UE4SS、服装框架以及对应的自备资产。 |
| `installer/` | Full v1.0 安装器，PowerShell 源码与 Model v1.0、Installer Test02 一致。需要同目录下的 `Payload/` 和 `PayloadManifest.csv`，以及正确的游戏根目录布局。 |
| `scripts/blender/` | Blender 内运行的肩部骨骼层级检查和可导入的脚踝几何适配函数。需要自备网格、骨架和对应骨骼命名。 |
| `scripts/unreal/` | Editor Python，需自备目标工程、插件和资产。脚本会修改或保存工程资产，应在测试工程操作。 |
| `scripts/packaging/` | 需要本地 UE 5.7 和已 Cook 的测试工程；Test29A 根据 Cook 响应文件过滤出新的 IoStore 容器。准备输入目录后从副本运行。 |
| `scripts/analysis/AudioTest06A-Build.py` | 历史 Wwise 实验，需要自备指定 legacy 模板与 WEM。脚本接受实验根目录参数，输出路径必须全新。结构偏移是该模板专用的。 |
| `tools/PSO-Research/` | UE 5.7 C++ Editor 项目。Commandlet 接受 `-Input=`、`-Hashes=`、`-Output=`，哈希文件每行一个 40 字符值。原实验断言 193 个哈希及 140 条匹配，适用于该研究样本。 |
| `tools/retoc/multipart.patch` | 对本地提交的源码 diff，基线 `885a8dae740cb1ce1e41ff2e74f67f9f0c118237`。在匹配的源码树用 `git apply --check` 检查后应用。 |

## 公开副本的路径设置

- `prepare_outfit_icons.py` 从环境变量 `FEIXUE_ICON_DIR` 读取图标输入目录。
- `Prepare_FeiXue_Game_Materials.py` 从 `FEIXUE_MATERIAL_REPORT` 读取材质分配 JSON，需有 `materials` 数组，并需要本地工程提供 `PBZModToolsLibrary`。
- `build_test29A_audio_timing.py` 从 `FEIXUE_UE_ENGINE` 读取 Engine 目录，可通过 `FEIXUE_VFX_WORKSPACE` 指定实验根目录。后者包含 `ProjectPBZ/Saved/Cooked/Windows`、`Release/PBZFeiXueVFX_P.pak` 和 `container-files.csv`。
- `prepare_phase2.py` 从脚本旁加载 `phase2_material_audit.json`，读取上一级 `phase2/textures` 中的纹理。另外需在同目录提供 Phase1 测试时使用的 Lua，按脚本中的 Phase1_Wear 相对路径放置。顶层键是材质路径，值是含 `name` 和 `texture` 的列表。
- `fix_chunk_paths.py` 在实验根目录中，从脚本旁的 `ProjectPBZ/Saved/Cooked/Windows` 定位并就地修复 chunk manifest 路径。请对副本操作。
- PSO 原始 `DefaultEngine.ini` 只有 Android 文件服务器设置并含安全令牌，公开项目省略该可选配置。

## Lua 原件校验

| 定版 | 字节 | SHA-256 |
| --- | ---: | --- |
| Full-R2 | 130619 | `62169886E971CCFD8588C21387C2FA84CBEA6C2B0DE4CAE0A967E8E5BA5A15B6` |
| Model-R1 | 130703 | `11DA14858372CD4F98B134BBAE481F97012230DB96C25EA9B057D8CC278D3128` |
