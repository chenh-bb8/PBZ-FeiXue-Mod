# 专项研究记录

此处汇总关键实验。完整工作流、实验边界与后续研究方向见[中文研究报告](Engineering-Research-ZH.md)。

## P0 · 启动 Shader 进度

隔离 VFX 容器后，重复启动进度消失。单独保留 SM6 shader archive 时复现，单独保留 SM5 时未复现。启动界面本身无法证明每次都完整重编译。

PSO 录制有 79,680 条记录。193 个唯一 shader hash 筛出 140 条匹配 PSO。公开 UE 工具链读写的 pipeline cache 版本为 29，PBZ 使用 31。这个数字属于 pipeline cache 格式。公开版 UE 5.7 工具生成的候选缓存未通过后续回读验证，因此未采用这条修复路线。

实机通过的路线是在 clean cook 中设置 `bShareMaterialShaderCode=False`，再用 Test29A 过滤打包。确认容器有 115 个 ExportBundleData、83 个 BulkData、1 个 header 和 0 个独立 shader chunk。该结论对应本次构建和隔离实验。

## P1 · 退出换装预览后的布料开销

退出预览后约 82–89 FPS 降至 28–35 FPS。禁用 Lua 时仍可复现，关闭 138 个 section 的光追可见性也未解决。实机通过的修复是针对旧的隐藏 Body R4 每 500 ms 检查一次，限定 owner 为 `BP_Renewal_Hun_C` 或 `BP_PreviewAppearance_Hun_C`，并在布料模拟仍开启时调用 `SuspendClothingSimulation`。定版 Lua 通过网格路径和 owner 类缩小匹配范围。

## P2 与 BUG01 · 服装数据与运行状态

P2 统一服装图标引用与空 `FText` 的序列化。BUG01 通过 Phase1 材质哨兵识别原生换装系统重新应用材质后的状态漂移。组件仍然有效时，运行时仍需检查它绑定的材质是否符合预期。

## VFX 与音频

原生材质引用通过同路径占位资产在编辑器和 Cook 阶段建立。打包排除占位 package 和 Niagara 的 `DefaultSpriteMaterial`，游戏运行时再用原生 package 解析引用。需要动态参数的材质通过 MID 绑定。Wwise 接入使用 Blueprint 信号与 UE4SS hook 预加载，具体行为可对照 Full-R2 Lua。实验验证范围是该 Mod 的实机流程。
