# 影之刃零绯雪 Mod 工程研究

[English](Engineering-Research.md)

本文通过绯雪角色替换 Mod 记录《影之刃零》（PBZ）的骨骼适配、原生材质复用、UE4SS 运行时控制、Niagara 与 Wwise 接入，以及 IoStore 打包。保留可复用的方法、失败实验和实机证据。

归档中的 Full-R2、Model-R1 和 Installer Test02 已通过实机验收。结论适用于文中测试过的构建和流程。公开源码的输入与依赖见[源码使用说明](Source-Guide.md)，关键实验见[专项研究](Technical-Findings.md)。

## 1. 开发环境与工具链

### 1.1 Development Environment

- Windows 11
- Unreal Engine 5.7
- Blender
- Visual Studio 2022
- Steam version of Phantom Blade Zero

### 1.2 Tools

| Tool | Purpose |
|---|---|
| FModel | 游戏资产搜索、属性分析、资源引用追踪 |
| UModel / UE Viewer | Skeletal Mesh、Skeleton 等模型资源提取 |
| UAssetGUI | Unreal Engine 资产结构分析 |
| pbzexport | PBZ 游戏资源提取 |
| retoc | IoStore 容器分析与处理 |
| UnrealPak | Pak 与 IoStore 容器构建 |
| Unreal Automation Tool | Cook、Stage、Package 自动化 |
| UE4SS | 游戏运行时对象访问、事件 Hook 与 Lua 脚本 |
| Blender MMD Tools | MMD 模型导入与处理 |
| Blender UE Tools | Unreal Engine 模型工作流辅助 |
| Python | 模型处理、UE Editor 自动化、资源分析与构建工具 |
| Lua | 游戏运行时 Mod 逻辑 |
| C++ | Unreal Engine 扩展工具及 PSO 研究 |
| PowerShell | 自动化构建、部署、验证与安装器 |

### 1.3 Important Compatibility Considerations

目标游戏使用的 Unreal Engine 环境不能简单视为公开发行版 UE5.7。

即使使用相同或接近的引擎版本，也可能存在以下差异：

- Asset Serialization（资产序列化）
- Shader Binding（着色器绑定）
- Uniform Buffer Layout（一致性缓冲区布局）
- Pipeline Cache Format（管线缓存格式）
- 游戏自定义引擎功能
- 游戏专用插件与资源类型

Editor 中正常运行的资产，并不一定能够在目标游戏中正常运行。

Cook 成功也不代表 Runtime Compatibility（运行时兼容性）已经得到验证。

## 2. 游戏资产提取与分析

### 2.1 Asset Investigation

游戏资源研究应首先确定：

- 目标资产的完整 Package Path。
- Object Name。
- Asset Class。
- Parent Asset。
- 直接与间接资源依赖。
- 游戏运行时实际使用的资源版本。

FModel 适合分析资产属性和引用关系。

UModel 更适合提取可供 Blender 使用的模型与骨骼资源。

两者应配合使用，而不是仅依赖其中一个工具。

### 2.2 Package Path and Object Identity

Unreal Engine 的资产引用不仅取决于文件名称，还取决于完整 Package Path 与 Object Name。

例如：

    /Game/Mods/FeiXue/DA_FeiXue.DA_FeiXue

以及：

    /PBZVFXPack/VFX/A_Materials/Common/Blend_001/
    MI_FX_B1_Smoke_010_MT.MI_FX_B1_Smoke_010_MT

对于需要引用游戏原生资产的 Mod，必须保留准确的资源路径。

插件资源尤其需要注意 Mount Point（挂载点）。

位于插件 Content 目录中的资源不一定属于 /Game 路径。

### 2.3 Asset Extraction Is Not Runtime Compatibility

能够成功提取模型、纹理或资产属性，并不意味着这些资源可以直接重新导入、Cook 并在游戏中使用。

资源提取、编辑器重建、Cook 和游戏加载属于不同阶段，应分别验证。

## 3. 角色模型替换

### 3.1 Skeleton Compatibility

角色替换的核心并不是将新模型简单导入游戏，而是使新模型能够兼容目标角色现有的动画系统。

本项目采用目标游戏角色 Hun 的原生骨骼作为最终动画驱动基础。

基本工作流程：

    Extract Native Character and Skeleton
        → Import Replacement Character
        → Analyze Body Proportions
        → Align Rest Pose
        → Adapt Mesh Geometry
        → Transfer or Rebuild Skin Weights
        → Bind to Native Skeleton
        → Export Skeletal Mesh
        → Import into Unreal Engine
        → Validate in Game

原始 MMD 骨骼主要用于模型处理阶段。

最终游戏模型应与目标角色骨骼、动画和运行时组件保持兼容。

### 3.2 Body Proportion Adaptation

不同角色之间通常存在明显的体型差异。

需要分别处理：

- 身高。
- 躯干比例。
- 肩宽。
- 颈部长度。
- 上臂与前臂长度。
- 手掌与手指比例。
- 大腿与小腿长度。
- 脚部形状。
- 高跟鞋导致的脚部姿态差异。

仅对整个模型进行统一缩放无法解决这些问题。

局部比例差异会在游戏动画中表现为：

- 肩颈扭曲。
- 手臂拉伸。
- 手指错位。
- 武器握持异常。
- 脚部变形。
- 衣物穿模。

更有效的方式是根据目标骨骼的关节位置，对不同身体区域进行分段几何适配，并结合姿态测试逐步修正。

### 3.3 Rest Pose and Skinning

骨骼位置匹配与 Mesh Weight（蒙皮权重）正确是两个不同的问题。

即使模型在静止姿态中完全正常，也可能在动画中出现严重变形。

应重点检查：

- 肩部与上臂连接区域。
- 肘部与膝部。
- 手腕。
- 手指关节。
- 髋部。
- 脚踝。
- 衣物与身体连接区域。

手指甲等附属几何体也必须随正确骨骼运动。

不能仅根据模型静态外观判断绑定已经完成。

### 3.4 Separate Head and Body Meshes

PBZ 原生角色采用多个 Skeletal Mesh Component 组合显示角色。

因此角色替换需要考虑：

- 身体 Mesh。
- 头部 Mesh。
- 头发及附属 Mesh。
- 原生服装组件。
- 武器组件。
- 可能存在的隐藏或辅助组件。

仅替换其中一个 Mesh，可能导致原生身体、头部或其他几何体仍然显示。

本项目最终结合服装组件与运行时可见性管理，实现完整角色显示。

### 3.5 Geometry and Animation Validation

模型验证应覆盖：

- Idle。
- Movement。
- Combat Animation。
- Weapon Switching。
- Outfit Preview。
- Transformation。
- Save and Reload。

静态模型检查只是第一阶段。

最终判断标准应当是游戏实际动画表现。

## 4. 服装注册与双形态架构

### 4.1 Outfit Framework

本项目使用社区提供的 PBZ Outfit Framework 实现自定义服装注册。

该 Framework 提供了一条可用的服装扩展路线，使自定义角色能够通过游戏服装系统加载。

相关资源涉及：

- Data Asset。
- Data Table。
- Skeletal Mesh。
- Material Instance。
- Primary Asset Label。
- Outfit Registry。

本项目没有完整逆向 Framework 的内部服装注册机制。

因此不将 Framework 的实现描述为本项目独立开发成果。

### 4.2 Outfit Data

服装注册不仅需要 Skeletal Mesh，还需要正确的服装数据与资源引用。

本项目使用两套独立的服装记录对应 Phase1 和 Phase2。

相关资产包括：

    /Game/Mods/FeiXue/DA_FeiXue

    /Game/Mods/PBZOutfitSlots/DT_OutfitSlot_6085

    /Game/Mods/FeiXue/PBZOutfit_FeiXue_Label

最终资源组织应保证：

- 服装记录可被游戏识别。
- 两套形态能够独立选择。
- Mesh 与 Material 引用正确。
- 必要资源被 Cook。
- Primary Asset Label 包含需要发布的资源。

### 4.3 Runtime Transformation

游戏服装记录与运行时角色形态不是完全相同的状态。

本项目使用 UE4SS Lua 在运行时控制目标 Skeletal Mesh 和对应材质，实现双形态切换。

完整版本的行为：

- Ultimate：Phase1 与 Phase2 交替切换。
- Restore：恢复 Phase1。
- 手动服装选择仍由游戏原生服装系统提供。

形态切换过程中需要维护：

- 当前目标组件。
- 当前 Skeletal Mesh。
- 当前形态。
- 原生材质状态。
- 隐藏组件状态。
- 武器修正状态。
- 正在执行的特效与延迟任务。

不能仅使用一个布尔变量代表全部游戏状态。

### 4.4 State Consistency

游戏原生服装系统可能重新应用 Mesh 或 Material，而不一定重新创建整个组件。

因此：

    Component Is Still Valid

并不意味着：

    Component State Is Still Correct

运行时 Mod 应根据实际资产与组件属性判断状态是否需要重新初始化或修复。

这一问题后来在 BUG01 中得到具体验证。

## 5. 游戏原生材质复用

### 5.1 Problem

使用公开版 Unreal Engine Cook 的自定义材质，在 PBZ 中可能出现：

- 材质不可见。
- 灰色或白色模型。
- 黑色粒子方块。
- Shader Uniform Buffer 错误。
- 游戏崩溃。

这些问题不能全部归因于同一个原因。

本项目通过复用游戏原生材质，建立了一条经过实机验证的兼容路线。

### 5.2 Native Parent Materials

人物材质研究中使用的原生资源包括：

    /Game/PBZContent/Characters/Hero/Hun_New_V2b/Material/
    MI_ZeroHun_Head_b

    /Game/PBZContent/Characters/Hero/Hun_New_V2b/Material/
    MI_ZeroHun_Cloth_02_b

通过 Material Instance 继承原生材质，并替换对应纹理参数，可以利用游戏已有的 Shader 实现。

需要通过 FModel 检查：

- Parent Material。
- Texture Parameters。
- Scalar Parameters。
- Vector Parameters。
- Static Switch Parameters。
- Virtual Texture 使用方式。

不能仅根据纹理名称推测材质结构。

### 5.3 Virtual Texture Compatibility

PBZ 原生人物材质涉及 Virtual Texture（虚拟纹理）。

如果原生材质参数要求 Virtual Texture，而替换纹理使用普通 Texture Sampling，可能导致材质无法正确工作。

因此纹理导入时应与原生材质的实际采样方式保持兼容。

本项目通过原生材质参数分析，将自定义角色纹理接入对应的 Layer0、Albedo 等参数。

具体参数取决于所选择的原生材质，不应将本项目的参数名称视为所有 PBZ 材质的统一规范。

### 5.4 Same-Path Placeholder Strategy

这是本项目最重要的可复用技术之一。

目标：

在不将游戏原生资产重新发布到 Mod 容器的情况下，使自定义 UE 资产引用游戏已有材质。

基本流程：

    Identify Native Asset
        → Create Same-Path Placeholder in Editor
        → Reference Placeholder from Custom Asset
        → Cook Project
        → Exclude Placeholder Package
        → Build Mod IoStore Container
        → Resolve Native Asset in Game

例如，目标游戏存在：

    /PBZVFXPack/VFX/A_Materials/Common/Blend_001/
    MI_FX_B1_Smoke_010_MT

可以在工作工程中创建具有相同插件 Mount Point、Package Path 和 Object Name 的占位资源。

占位资源的作用是：

- 允许 Editor 建立资产引用。
- 允许 Cook 解析依赖。
- 保留自定义资产对目标路径的引用。

占位资源不需要完整复刻原生 Shader Graph。

最终打包时，必须将占位资源自身排除。

游戏运行时由原生 Package 提供实际资源。

### 5.5 Placeholder Filtering

最终 Mod 容器应保留：

- 自定义 Mesh。
- 自定义 Niagara。
- 自定义 Blueprint。
- 必要的自定义 Texture。
- 对原生资源的引用。

应排除：

- 本地构造的原生材质 Placeholder。
- 仅用于 Editor 的辅助材质。
- 已经确认不应覆盖的游戏原生默认资源。

必须检查最终容器内容，而不是只检查 Editor 工程目录。

### 5.6 Verified Applications

该策略在本项目中成功应用于：

- 人物皮肤与衣物材质。
- 冰晶 Static Mesh。
- Niagara 冰晶碎片。
- Restore FrostMist。
- BurstMist。
- RingMist。
- Buildup FrostMist。

### 5.7 Limitations

该方案不意味着 PBZ 无法使用任何自定义 Shader。

后续 Inline Shader 研究证明，部分自定义 Shader 可以通过合适的资源组织方式正常发布。

原生材质复用是一条有效的兼容方案，而不是对所有 Shader 问题的唯一解释。

## 6. UE4SS 运行时工程

### 6.1 Runtime Object Discovery

UE4SS 允许通过 Lua 查找并操作游戏运行时 UObject。

本项目主要使用：

    FindAllOf(...)
    StaticFindObject(...)
    RegisterHook(...)
    ExecuteInGameThread(...)
    ExecuteWithDelay(...)

运行时对象查找应尽量结合：

- Asset Path。
- Object Class。
- Owner Class。
- Component Identity。
- Object Validity。

不应仅根据对象名称中的一个通用关键词操作所有匹配对象。

### 6.2 Object Lifecycle

游戏中的 UObject 可能在以下情况下发生变化：

- 地图加载。
- 角色重新生成。
- 读取存档。
- 进入或退出服装预览。
- 切换服装。
- Actor Destroy。
- Garbage Collection。

缓存的对象引用必须在使用前检查有效性。

但 IsValid() 只能提供基础有效性判断，不能证明对象仍然处于适合当前操作的生命周期阶段。

对于延迟任务，还应确认：

- 目标是否仍然存在。
- 目标是否仍然是当前玩家角色。
- 当前操作是否已经被取消。
- 当前形态是否仍然符合预期。

### 6.3 Game Thread

涉及 UObject 修改、Actor 生成和其他游戏状态操作时，应遵守 Game Thread（游戏线程）要求。

本项目使用 UE4SS 提供的 ExecuteInGameThread 将相关操作安排到游戏线程。

延迟执行不等于自动满足线程安全要求。

### 6.4 Event Detection and Hooking

本项目通过运行时对象与游戏事件研究，识别大招及铃铛相关行为。

事件检测需要区分：

- 游戏状态持续存在。
- 状态刚刚发生变化。
- 同一个事件被重复观察。
- 新一次事件真正开始。

如果每次轮询发现目标状态就触发特效，可能导致：

- 重复生成 Actor。
- 重复播放音频。
- 重复切换形态。
- 大量延迟任务。
- 生命周期冲突。

最终实现使用状态记录与事件触发控制，避免将持续状态直接当作新的事件。

### 6.5 Delayed Operations

特效、形态切换及武器修正之间存在时间依赖。

延迟操作应具有明确的取消与替换机制。

当新的变身或恢复事件发生时，需要避免旧任务继续修改已经变化的角色状态。

本项目将形态切换调度与特效视觉时间分离，使核心形态逻辑不再完全依赖 Niagara 或 Blueprint 的视觉播放长度。

### 6.6 Lua Scope

Lua 的 Local Variable（局部变量）具有词法作用域。

函数定义位置和变量声明顺序会影响闭包访问的变量。

如果局部变量在函数定义之后才声明，早期函数不一定引用预期的局部变量。

对于跨函数共享的运行时状态，应：

- 在相关函数定义前声明。
- 明确状态所有权。
- 避免同名全局变量与局部变量混用。
- 对调度状态进行统一管理。

这类问题可能表现为功能失效、错误的任务取消或异常的运行时行为。

### 6.7 Error Handling

Lua 的 pcall 可以捕获 Lua 层错误。

但它不能被视为对所有原生引擎崩溃的保护机制。

例如：

- Native Access Violation。
- 无效 UObject 内部访问。
- Render Thread 崩溃。
- Shader Binding 错误。

这些问题仍然需要通过日志、Crash Dump 和控制变量实验进行排查。

## 7. 武器握持修正

### 7.1 Problem

替换角色的手掌比例、手指形状与目标角色不同。

即使新模型已经正确绑定目标骨骼，原生武器仍可能出现：

- 握持位置偏移。
- 武器与手掌分离。
- 武器穿过手掌。
- 握持方向异常。
- 不同武器类型表现不一致。

### 7.2 Runtime Correction

本项目通过 UE4SS 识别当前武器组件，并根据武器类型应用相应握持修正。

核心流程：

    Detect Player
        → Identify Active Weapon Component
        → Determine Weapon Family
        → Select Grip Profile
        → Calculate Corrected Transform
        → Apply Runtime Correction

不同武器类型需要独立处理。

单一固定偏移无法可靠适用于所有武器。

### 7.3 Transform and Coordinate Space

武器修正涉及：

- Local Transform。
- Relative Transform。
- World Transform。
- Socket Transform。
- Rotation。
- Translation。

应首先明确修改的是哪个组件、哪个坐标空间以及相对于哪个父对象。

错误的坐标空间可能导致角色旋转后武器偏移方向发生异常。

### 7.4 Interaction with Transformation

形态切换可能改变：

- 当前 Mesh。
- 武器组件。
- 动画状态。
- 已缓存的组件引用。

因此武器修正不能假设其目标始终不变。

本项目在特定变身阶段暂停相关武器检测与修正，并在形态切换后重新恢复。

这一设计降低了武器操作与角色、特效生命周期之间的冲突风险。

尚未证明所有早期崩溃均由武器修正引起，因此不将该机制描述为所有崩溃的唯一修复。

## 8. 自定义 VFX 接入

### 8.1 Separation of Design and Integration

自定义特效首先在独立 Unreal Engine 工程中完成视觉设计，再迁移到 PBZ 实装工程。

两个工程承担不同职责：

- Design Project：视觉设计、Niagara 参数、Blueprint 动画。
- Integration Project：原生材质兼容、游戏运行时接口、Cook 与打包。

这种分离允许在实装过程中保留原始设计基准。

当兼容性修改破坏视觉效果时，可以从原始工程恢复，而不必依赖记忆重新构建。

### 8.2 VFX Architecture

本项目使用 Blueprint、Static Mesh 和 Niagara 组合实现特效。

主要资源：

    BP_FeiXue_Transformation
    BP_FeiXue_IceEruption
    BP_FeiXue_Restore

    NS_FeiXue_Buildup
    NS_FeiXue_RingMist
    NS_FeiXue_Burst
    NS_FeiXue_Restore

基本职责：

- Transformation：整体事件协调。
- IceEruption：冰晶生长与爆裂。
- Buildup：角色周围的蓄力粒子。
- RingMist：环形寒雾。
- Burst：爆裂碎片与寒雾。
- Restore：恢复形态时的冰雪特效。

Blueprint 负责视觉生命周期。

Lua 负责与目标游戏状态、形态切换及音频系统连接。

### 8.3 Native Ice Material

通过 FModel 分析游戏原生冰系 Niagara：

    NS_HanSui_IceCyclinder_601
    NS_HanSui_IceCyclinderExplode_601

发现可复用的冰晶材质：

    MT_FX_HanSui_Ice_102

其原生 Parent Material：

    /PBZVFXPack/VFX/A_Materials/Template/Original/
    M_FX_Ice_001

该材质在本项目中成功用于：

- 自定义冰晶 Static Mesh。
- Niagara Mesh Renderer。
- 爆裂冰晶碎片。
- Buildup 冰晶粒子。

通过原生 Niagara 反向追踪 Renderer Material，是寻找兼容材质的有效方法。

需要检查原生材质是否支持：

- Niagara Mesh Particles。
- Particle Color。
- Vertex Color。
- Object Bounds。
- 对应渲染路径。

### 8.4 DefaultSpriteMaterial Compatibility

早期 Restore 特效触发时出现 Shader Uniform Buffer 崩溃。

相关错误：

    Missing uniform buffer slot 0
    SF_Vertex

排查指向：

    /Niagara/DefaultAssets/DefaultSpriteMaterial

工作工程 Cook 时将本地版本的 Niagara 默认 Sprite Material 收集进 Mod。

目标游戏已经拥有同路径原生资源。

排除本地 Cook 的 DefaultSpriteMaterial 后：

- 对应 Restore 崩溃停止出现。
- Snow 粒子正常显示。
- 无需重新设计 Snow 材质。

最终处理方式：

    Keep Niagara Reference
        → Exclude Self-Cooked DefaultSpriteMaterial
        → Use Game-Native DefaultSpriteMaterial

这是原生默认资产被意外覆盖所带来的重要兼容性风险。

不能因为资产属于 Engine 或默认插件，就假设其自 Cook 版本与目标游戏完全兼容。

该实验不代表所有 Shader 崩溃都由 DefaultSpriteMaterial 引起。

### 8.5 Native Smoke Materials

原始自定义寒雾材质在游戏中曾出现不可见、黑色方块或白色方块。

最终采用原生烟雾材质：

    /PBZVFXPack/VFX/A_Materials/Common/Blend_001/
    MI_FX_B1_Smoke_010_MT

并通过运行时 Dynamic Material Instance 调整视觉效果。

早期还研究过其他原生烟雾材质，包括：

    MI_FX_MV1_Smoke_102_B

但不同烟雾材质的透明度、纹理采样及颜色处理方式存在差异。

能够显示不代表能够达到目标视觉效果。

最终统一使用已经验证兼容的原生材质，并分别为不同特效建立 MID。

### 8.6 Preserve Original Niagara Design

实装过程中曾尝试通过大幅调整 Niagara 粒子参数弥补原生材质与原始材质之间的视觉差异。

该路线导致特效形状、分布与原始设计产生明显偏差，并增加了生命周期调试复杂度。

最终采用：

- 恢复原始 Niagara 设计。
- 保留原始粒子运动和空间分布。
- 只进行必要的材质兼容修改。
- 使用 MID 调整材质表现。

应将 Material Compatibility 与 Particle Design 视为两个独立问题。

### 8.7 Actor Attachment

Buildup 特效需要跟随角色移动，但不应随角色朝向产生不必要的整体旋转。

最终使用角色组件作为 Attachment Target，通过 Niagara Attached Spawn 和 Absolute Rotation 等设置实现所需行为。

需要区分：

- Actor Attachment。
- Component Attachment。
- Niagara Local Space。
- World Space。
- Absolute Location / Rotation / Scale。

Local Space 决定粒子是否在发射器局部坐标系中模拟。

Attachment 决定组件如何继承父对象 Transform。

两者不是同一个机制。

### 8.8 VFX Lifecycle

Niagara System 的视觉播放结束，不一定意味着所有 Actor、Component 和延迟任务已经销毁。

特效应具有明确的：

- Spawn。
- Activate。
- Deactivate。
- Completion。
- Actor Cleanup。

对于冰晶生长与爆裂，应避免在仍有 Tick 或延迟逻辑访问组件时提前销毁对象。

本项目最终采用经过多次实机验证的 Blueprint 生命周期，并配合 Lua 调度完成重复大招及 Restore。

## 9. 运行时动态材质实例

### 9.1 Motivation

原生材质具有游戏兼容性，但其默认颜色、亮度和透明度不一定符合自定义特效设计。

如果每次修改材质参数都重新 Cook，会显著增加迭代成本。

因此本项目使用 UE4SS 在游戏运行时创建 Dynamic Material Instance（MID）。

### 9.2 MIC and MID

Material Instance Constant（MIC）是已有的材质实例资产。

Material Instance Dynamic（MID）用于运行时参数修改。

本项目不直接修改游戏原生 MIC 文件。

基本流程：

    Load Native MIC
        → Create MID
        → Set Parameters
        → Assign MID to Target Renderer
        → Verify Assignment
        → Spawn Effect

### 9.3 Core APIs

获取材质库：

    local lib = StaticFindObject(
        "/Script/Engine.Default__KismetMaterialLibrary"
    )

创建 MID：

    local mid = lib:CreateDynamicMaterialInstance(
        worldContext,
        nativeMaterial,
        FName("CustomRuntimeMaterial"),
        0
    )

设置参数：

    mid:SetVectorParameterValue(parameterName, color)
    mid:SetScalarParameterValue(parameterName, value)

读取参数：

    mid:K2_GetVectorParameterValue(parameterName)
    mid:K2_GetScalarParameterValue(parameterName)

绑定 Niagara Renderer：

    renderer.Material = mid

以上为核心 API 示意，依赖有效的 World Context、原生材质对象和目标 Renderer。

### 9.4 Renderer Discovery

本项目通过查找 NiagaraSpriteRendererProperties，并根据完整 Niagara 资产路径筛选目标 Renderer。

应避免对游戏全部 Niagara Renderer 进行无条件修改。

当匹配数量不符合预期时，应停止修改并记录异常。

### 9.5 Verification

MID 验证应分为三个层次：

1. Parameter Readback：确认参数写入成功。
2. Renderer Readback：确认 Renderer 实际引用 MID。
3. In-Game Visual Verification：确认游戏内视觉发生预期变化。

仅创建 MID 或成功设置参数，不代表 Niagara 已经使用该材质。

### 9.6 Parameter Semantics

原生材质参数名称不一定直接对应标准物理意义。

例如：

    Main_Color_1.A

不一定直接等于最终 Opacity。

它也可能参与：

- 颜色混合。
- 遮罩。
- 溶解。
- 其他 Shader 内部计算。

参数能够成功回读，也不代表当前 Shader 分支实际使用该参数。

必须结合原生材质结构和游戏内视觉验证。

### 9.7 MID Reuse

每次释放特效时无条件创建新 MID，会产生不必要的对象。

本项目检查目标 Renderer 是否已经绑定有效 MID，并在可能的情况下复用。

资源重新加载后，需要重新验证对象有效性和绑定状态。

### 9.8 Limitations

本项目通过修改自定义 Niagara Renderer Properties 实现材质绑定。

如果多个实例共享同一个 Renderer Properties，修改可能影响多个实例。

尚未全面验证：

- 并发实例之间的材质隔离。
- MID 的完整 Garbage Collection 行为。
- 多 Mod 同时修改相同 Renderer 时的冲突。

因此该方法是本项目验证成功的运行时方案，而不是所有 Niagara 场景的通用最佳实践。

## 10. Wwise 音频接入

### 10.1 Problem

独立 UE 工程中正常工作的 SoundWave 与 Blueprint 音频播放方式，不能直接证明在 PBZ 中具有相同兼容性。

PBZ 使用 Wwise 音频系统。

本项目最终采用与目标游戏原生音频系统一致的事件播放路线。

### 10.2 Audio Resource Architecture

最终实现包括：

- 两套形态对应的角色语音。
- 铃铛音效。
- 冰晶生长音效。
- 冰晶爆裂音效。
- Restore 音效。

音频资源通过独立 IoStore 容器发布。

本项目使用游戏原生 Wwise Event 资源结构作为自定义音频接入的基础。

音频资源准备涉及：

- WEM。
- Wwise Event。
- 对应资源引用。
- 自定义事件映射。
- IoStore 容器构建。

最终音频使用 48 kHz Vorbis 编码的 WEM 资源。

### 10.3 IoStore Tool Compatibility

音频资源研究使用了经过适配的 retoc 工具。

本项目涉及目标游戏特定的 multipart 资源处理及版本兼容问题。

相关工具工作目录：

    Tools/retoc-multipart/

相关音频映射文件：

    AudioTest06A-AssetMap.json

不能假设标准工具发行版一定能够正确处理 PBZ 的全部音频资源。

如需公开复现完整音频构建流程，应进一步核对：

- retoc 修改源码。
- 实际工具版本。
- 原生 Wwise Event 资源结构。
- 自定义资源 ID 与引用处理方式。
- 最终构建脚本。

### 10.4 Blueprint-to-Lua Audio Bridge

Blueprint 中定义不承担实际音频播放的自定义事件：

    Signal_PlayBell
    Signal_PlayVoice
    Signal_PlayIceGrowth
    Signal_PlayIceBroken
    Signal_PlayRestore

UE4SS Lua 注册对应 Hook。

事件触发时：

    Blueprint Signal
        → UE4SS Hook
        → Read Current Phase / Voice Index
        → Select Wwise Event
        → Play Audio at Runtime

这种设计将：

- Blueprint 的视觉时间控制。
- Lua 的游戏音频系统接入。

分离为两个相对独立的模块。

### 10.5 Asset Preloading

早期实验在 Hook 内部同步加载音频资源，曾导致游戏卡死。

最终采用：

- 游戏运行环境就绪后预加载音频资源。
- 预加载 Blueprint Class。
- 确认资源有效后注册或启用相关逻辑。
- Hook 中尽量使用已经加载的对象。
- 资源失效时执行恢复逻辑。

对于尚未就绪的游戏对象，采用延迟重试，而不是在游戏初始化早期强行调用。

### 10.6 Audio Playback

本项目使用游戏原生音频接口：

    PBZPostEventAtLocation(...)

音频事件通过目标位置与对应音频组件播放。

音量控制最终使用：

    AkComponent:SetOutputBusVolume(...)

研究过程中发现，不能仅根据函数参数位置或数值范围推测其含义。

PBZPostEventAtLocation 的相关参数并不都用于音量控制。

错误理解参数可能导致修改没有预期效果。

### 10.7 Timing

音频时间由 Blueprint Signal 与特效阶段协调。

语音、铃铛、冰晶生长、爆裂及 Restore 具有独立触发节点。

最终实现避免将所有音频都集中在大招开始时播放。

视觉与音频同步属于表现层逻辑，不应成为核心角色状态正确性的唯一依赖。

### 10.8 Final Validation

最终完整版本成功实现：

- 自动初始化。
- 无需手动调试快捷键启用音频。
- 大招语音与音效播放。
- 冰晶生长与爆裂音效。
- Restore 音效。
- 多次形态切换后的重复播放。

正式实现以最终发布 Lua 和音频容器为准。

## 11. Cook 与 IoStore 打包

### 11.1 Container Structure

本项目使用 Unreal Engine IoStore 容器发布资源。

典型文件组合：

    .pak
    .utoc
    .ucas

不能仅复制其中一个文件，就假设完整资源已经部署。

三类文件应作为对应容器的一组构建产物管理。

### 11.2 Final Resource Separation

最终工程将资源分为：

| Container | Responsibility |
|---|---|
| Model Container | 角色模型、服装及材质资源 |
| VFX Container | Blueprint、Niagara、冰晶及相关资源 |
| Audio Container | 自定义 Wwise 音频资源 |

历史构建中使用的 Chunk 编号：

- 7085：人物资源。
- 7086：主要 VFX。
- 7087：最终音频资源。

将模型、VFX 与音频分离，便于：

- 功能隔离。
- 独立更新。
- 崩溃排查。
- 性能研究。
- 双版本发布。

### 11.3 Cook Workflow

基本流程：

    Prepare Unreal Project
        → Configure Primary Asset Labels
        → Cook
        → Stage
        → Generate Response Files
        → Filter Unwanted Packages
        → Build IoStore Containers
        → Verify Container Contents
        → Deploy
        → Test in Game

本项目使用 Unreal Automation Tool 执行 Cook 与 Package。

主要构建选项涉及：

    BuildCookRun
    -platform=Win64
    -clientconfig=Shipping
    -cook
    -stage
    -package
    -pak
    -iostore
    -compressed

具体命令应根据工程路径及已验证构建环境生成。

### 11.4 Response File Filtering

标准 Cook 可能收集：

- 本地 Placeholder。
- 默认 Engine 资产。
- 不需要的原生资源替代品。
- 历史实验资源。
- 其他间接依赖。

因此本项目在最终 IoStore 构建前处理 Response File。

主要目标是：

- 保留必要的自定义资产。
- 排除已经确认不应覆盖的游戏原生资产。
- 保留正确的资产引用。
- 避免将无关历史实验带入发布容器。

相关工程脚本：

    build_test29A_audio_timing.py
    fix_chunk_paths.py

### 11.5 Container Verification

构建成功后，应检查实际容器内容。

验证内容包括：

- 必要资产是否存在。
- Placeholder 是否被排除。
- 默认资源是否被意外覆盖。
- 容器 Chunk 类型。
- 文件大小。
- SHA-256。
- 资源分配是否符合预期。

文件大小只能作为辅助信息。

两个大小相同的容器不一定具有相同内容。

### 11.6 Clean Cook

修改以下内容时，应特别注意历史 Cook 产物：

- Shader Packaging Settings。
- Material。
- Asset Dependencies。
- Chunk Assignment。
- Primary Asset Label。

旧 Cook 结果可能污染新实验。

对于需要验证资源组织方式的实验，应使用干净 Cook，并确保最终容器来自本次构建。

## 12. P0 · 启动时重复出现 Shader 编译进度

### 12.1 Problem

安装自定义 VFX 容器后，游戏每次启动都会出现 Shader Compilation 进度。

原版游戏及此前模型 Mod 未出现相同的重复现象。

研究目标：

在 Mod 层面解决问题，而不是要求玩家：

- 修改显卡设置。
- 关闭游戏 Shader Precache。
- 禁用游戏性能功能。
- 每次手动清理缓存。

### 12.2 Cache Investigation

首先监控：

- NVIDIA DXCache。
- 游戏 PSO Cache。
- 游戏启动相关缓存文件。

实验没有发现每次启动都产生大量新增 Shader Cache 文件的证据。

因此不能简单将现象解释为缓存持续堆积。

启动界面显示 Shader Compilation，也不一定证明全部 Shader 都在重新编译。

### 12.3 Container Isolation

通过隔离模型、VFX 与音频资源，确认重复启动进度与 VFX 容器有关。

进一步对 Pak、IoStore 和 Shader Archive 进行隔离实验。

主要结果：

| Experiment | Result |
|---|---|
| Remove VFX container | 重复启动进度消失 |
| Restore VFX container | 重复启动进度重新出现 |
| Remove independent shader archives | 重复启动进度消失 |
| Retain SM5 archive only | 未复现原启动问题 |
| Retain SM6 archive only | 重新出现启动问题 |

这些实验将研究范围缩小到独立 Shader Archive，尤其是 SM6 相关资源。

### 12.4 PSO Research

研究过程中尝试通过 PSO Recording（管线状态对象录制）和过滤构建针对 Mod 的 Pipeline Cache。

主要流程：

    Record Runtime PSO Cache
        → Analyze Mod Shader Hashes
        → Match Recorded PSOs
        → Filter Relevant Entries
        → Generate Candidate Pipeline Cache
        → Validate Format and Reload

实验结果：

- 录制 PSO 条目：79,680。
- 自定义 SM6 Shader Archive 唯一 Shader Hash：193。
- 匹配相关 PSO 条目：140。

为处理 Pipeline Cache，建立了独立 UE C++ Commandlet 工程：

    FeiXuePSOTool

使用 Unreal Engine 原生 Pipeline Cache 读写接口进行实验。

### 12.5 Pipeline Cache Version Incompatibility

研究发现：

| Source | Pipeline Cache Version |
|---|---:|
| Stock Unreal Engine 5.7 | 29 |
| PBZ Recorded Pipeline Cache | 31 |

注意：这里的 29 与 31 指 Pipeline Cache 文件格式版本，不应与 Shader Archive 格式版本混淆。

标准 UE5.7 工具生成的过滤缓存无法通过目标格式的重新加载验证。

因此该路线未形成可用的最终修复。

不能仅修改文件头中的版本号，就假设两个二进制格式已经兼容。

该研究仍然具有价值，因为它证明目标游戏的 Pipeline Cache 与公开版引擎存在实际格式差异。

### 12.6 Community Reference

研究参考了社区开发者 Fbthust 的 PBZ Shader Pack。

该作品的容器包含大量自定义资产，但没有独立 ShaderCodeLibrary 或 ShaderCode Chunk。

观察到的容器结构：

- 941 ExportBundleData。
- 94 BulkData。
- 1 ContainerHeader。

这一发现启发了对 Inline Shader Code 的进一步研究。

本项目没有直接复制该社区作品的实现，也没有通过安装该作品解决问题。

### 12.7 Unreal Engine Source Investigation

相关 Unreal Engine 源代码研究涉及：

    ShaderLibraryCooking.cpp
    ShaderCodeLibrary.cpp
    ShaderPipelineCache.cpp
    PipelineFileCache.cpp

研究发现 Material Shader Code 的保存方式受到 Packaging Setting 控制。

当共享材质着色器代码启用时，Shader Code 可以通过独立 Shader Library 组织。

关闭共享后，Shader Map 可以采用 Inline Code 方式序列化。

### 12.8 Final Solution — Inline Shader Code

在 DefaultGame.ini 中配置：

    [/Script/UnrealEd.ProjectPackagingSettings]
    bShareMaterialShaderCode=False

执行干净 Cook。

沿用已经验证的资源过滤规则，构建新的 VFX IoStore 容器。

最终容器结构：

| Chunk Type | Count |
|---|---:|
| ExportBundleData | 115 |
| BulkData | 83 |
| ContainerHeader | 1 |
| Independent Shader Chunks | 0 |

没有独立 Shader Chunk 不代表资产不包含 Shader Code。

其关键变化是 Shader Code 的资源组织方式。

### 12.9 Verification

最终版本 ShaderTest07A：

- 连续启动游戏，不再出现原重复 Shader Compilation 进度。
- 大招特效正常。
- Restore 特效正常。
- 未要求玩家修改游戏或显卡设置。
- 未通过关闭 Shader Precache 掩盖问题。

正式检查点：

    Checkpoint-ShaderTest07A-InlineShader-Success

### 12.10 Research Boundary

已经验证：

- 独立 SM6 Shader Archive 与重复启动进度存在实验关联。
- Inline Shader 方案能够解决本项目的重复启动问题。

尚未完全证明：

- PBZ 内部触发重复编译或预缓存进度的具体函数。
- 独立 Shader Archive 的完整加载机制。
- 所有自定义 Shader 是否都适用该方案。

该修复没有解决服装预览退出后的帧率下降。

后者属于独立性能问题。

## 13. P1 · 退出换装预览后帧率下降

### 13.1 Problem

自定义角色正常运行时帧率约为 82–89 FPS。

退出服装预览后，帧率下降至约 28–35 FPS，并可能持续约一分钟。

实验环境使用 NVIDIA GeForce RTX 3080。

历史实机观察：

| Scenario | Observed FPS |
|---|---:|
| Native Hun | 100–124 |
| FeiXue Normal Gameplay | 82–89 |
| After Outfit Preview | 28–35 |
| Equipment UI During Abnormal State | Approximately 119 |

这些数据为实际观察记录，不是标准化 Benchmark。

### 13.2 Initial Isolation

首先排查：

- Lua 执行开销。
- Shader Compilation。
- GPU 显存占用。
- 模型复杂度。
- Ray Tracing。
- Cloth Simulation。

禁用 Lua 后，问题仍然存在。

说明 Lua 执行并不是该问题出现的必要条件。

P0 Inline Shader 修复后，问题仍然存在。

因此不能将两种现象归为同一个 Shader 问题。

GPU 监控也没有发现显存耗尽的证据。

### 13.3 Ray Tracing Isolation

通过 Unreal Engine Skeletal Mesh Section API：

    SetSectionVisibleInRayTracing(...)

在独立研究工程中关闭相关模型 Section 的 Ray Tracing 可见性。

实验涉及 138 个 Section。

重新 Cook 并进行实机测试后，问题仍然存在。

因此该实验未能证明 Section Ray Tracing 可见性是主要原因。

该结果不代表所有 Ray Tracing 相关因素都已经被完全排除。

### 13.4 Cloth Simulation Investigation

资产调查发现，旧身体 Skeletal Mesh 包含多个 Clothing Asset。

虽然该 Mesh 在最终显示结构中可能被隐藏，但它仍然存在于运行时组件中。

研究使用 SkeletalMeshComponent 原生接口：

    SuspendClothingSimulation()
    ResumeClothingSimulation()
    IsClothingSimulationSuspended()

手动暂停目标组件的 Cloth Simulation 后，异常帧率恢复。

这一实验提供了有效的运行时控制变量。

### 13.5 Target Component Identification

相关组件分别存在于：

    BP_Renewal_Hun_C
    BP_PreviewAppearance_Hun_C

目标 Skeletal Mesh：

    /Game/Mods/FeiXue/GameMaterialTest/
    FeiXue_Body_Appearance_R4

玩家角色与预览角色都需要考虑。

仅处理当前玩家角色，不一定能够覆盖预览组件相关状态。

### 13.6 Final Solution

最终在 UE4SS Lua 中加入周期性检查。

核心逻辑：

    For Each SkeletalMeshComponent:

        Validate Component

        Match Exact Target Skeletal Mesh

        Match Expected Owner Class

        If Clothing Simulation Is Not Suspended:

            SuspendClothingSimulation()

检查周期为 500ms。

仅处理本项目指定 Mesh 和对应玩家、预览组件。

不会对游戏所有角色全局关闭 Cloth Simulation。

### 13.7 Verification

最终版本 Test08C-R2：

- 退出服装预览后不再出现原严重帧率下降。
- 玩家角色与预览角色的目标布料模拟成功暂停。
- 大招特效正常。
- Restore 正常。
- 形态切换正常。

正式检查点：

    Checkpoint-P1-ClothFix-Success

### 13.8 Engineering Finding

Hidden Mesh（隐藏模型）不等于停止模拟计算。

以下状态需要分别考虑：

- Rendering Visibility。
- Component Tick。
- Animation Update。
- Cloth Simulation。
- Physics Simulation。
- Component Lifetime。

对于具有多个 Skeletal Mesh Component 的角色替换 Mod，应检查隐藏组件是否仍然承担不必要的计算。

### 13.9 Research Boundary

本项目证明了暂停指定 Cloth Simulation 可以解决实际复现的性能问题。

尚未完全确认：

- 服装预览退出时触发异常的内部引擎机制。
- 是否存在重复模拟、错误 Tick 状态或其他内部调度问题。
- 所有 PBZ 服装预览性能问题是否具有相同原因。

不能将本项目结果描述为对 Chaos Cloth 内部机制的完整逆向结论。

## 14. P2 · 自定义服装图标与数据表自动化

### 14.1 Native Asset Investigation

通过 FModel 分析原版服装图标：

    T_Icon_Appearance_ChuanCheng

相关路径：

    /Game/PBZContent/UI/UINew/items/

原生资源属性：

- Texture2D。
- 256 × 256。
- BC7。
- TEXTUREGROUP_UI。
- 单级 Mip。
- 支持透明背景。

自定义图标参考原生资源属性进行导入。

### 14.2 Data Table Modification

本项目通过 UE Python 修改服装 Data Table 中的：

    AppearanceTexture

两套形态分别引用对应图标。

同时更新 Primary Asset Label，确保图标被 Cook。

相关脚本：

    prepare_outfit_icons.py

### 14.3 UE Python Execution Environment

早期使用：

    -run=pythonscript

执行涉及资产导入的脚本时，遇到路径解析问题及编辑器模块相关崩溃。

最终采用经过验证的编辑器执行方式：

    UnrealEditor-Cmd.exe
    <Project.uproject>
    -ExecutePythonScript=<Script.py>
    -RenderOffscreen
    -unattended
    -nullrhi
    -NoLoadStartupPackages
    -nosplash
    -nosound

不同 UE Python 操作对编辑器模块的依赖可能不同。

能够执行普通 Python 脚本，不代表能够安全执行所有 Asset Import 操作。

### 14.4 Data Table Serialization

通过 DataTableFunctionLibrary 导出 Data Table 为 JSON，修改目标字段后重新导入。

相关 API：

    export_data_table_to_json_string(...)
    fill_data_table_from_json_string(...)

研究发现，重新导入后部分空 FText 字段的序列化形式发生变化。

原形式：

    ValueCache=""

重新导入后：

    ValueCache=NSLOCTEXT("Namespace", "Key", "")

实际文本仍为空。

如果直接比较序列化字符串，会将这些变化识别为非预期数据修改。

最终采用针对空 FText 的限定性标准化处理，再执行严格比较。

没有忽略所有 Data Table 差异。

### 14.5 Engineering Finding

自动化资产修改应验证：

- 目标字段确实发生变化。
- 非目标字段保持语义一致。
- 新资源引用有效。
- 必要资源被 Cook。

对于 Unreal Engine 的序列化结构，应区分文本表示差异与实际数据语义差异。

## 15. BUG01 · 形态切换与换装后的材质丢失

### 15.1 Problem

特定操作顺序下，Phase1 模型出现整体灰色材质。

可复现操作涉及：

- 从 Phase2 服装存档进入游戏。
- 使用铃铛 Restore。
- 再通过游戏原生服装系统选择 Phase1。

普通手动服装切换并不一定触发该问题。

### 15.2 Investigation

运行时 Lua 已经保存当前 Mesh、Material Slot 与组件状态。

但游戏原生服装操作可能重新应用材质，而不一定改变：

- Skeletal Mesh Asset。
- Component Identity。
- Lua 已保存的状态记录。

因此原有状态检测可能无法识别材质已经被改变。

这是根据复现行为与最终修复结果提出的解释，尚未完整追踪游戏内部材质重置函数。

### 15.3 Final Solution

在已有状态维护逻辑中加入材质一致性检查。

核心流程：

    Identify Target Phase1 Component

    Read Expected Material

    Compare Current Material

    If Material State Is Incorrect:

        Restore Expected Material Slots

使用原有记录的 Material Slot 与目标 Material 进行修复。

不重新生成整个角色。

不对所有游戏角色执行材质刷新。

### 15.4 Verification

修复后：

- 原复现操作不再导致整体灰色模型。
- 手动服装切换正常。
- 大招变身正常。
- Restore 正常。
- 全部特效回归测试通过。

### 15.5 Limitation

当前实现使用一个材质槽作为状态检查哨兵。

该方案能够解决本项目实际复现的整体材质丢失问题。

但不能保证检测任意单独材质槽的局部丢失。

## 16. 崩溃调查与运行稳定性

### 16.1 Separate Crash Categories

本项目遇到的崩溃不能全部归为同一个原因。

主要研究方向包括：

- Shader Uniform Buffer 错误。
- 原生默认资产覆盖。
- UObject 生命周期。
- 延迟任务。
- Blueprint Actor 生命周期。
- 武器修正与形态切换冲突。
- Hook 内同步加载。
- Lua 代码清理后的功能回归。

排查时应首先确定崩溃发生在哪个功能阶段。

### 16.2 Isolation Method

推荐研究流程：

    Establish Reproducible Failure
        → Preserve Current Build
        → Isolate One Subsystem
        → Change One Major Variable
        → Reproduce
        → Compare Logs
        → Restore or Continue

例如：

- 暂时隔离 VFX 容器。
- 暂时隔离音频容器。
- 禁用特定 Runtime 功能。
- 使用已知兼容材质。
- 恢复原始 Niagara。
- 比较不同生命周期控制方式。

不应在同一次实验中同时修改多个无关模块，然后直接推断根因。

### 16.3 Repeated Execution Testing

第一次触发成功不能证明运行时逻辑稳定。

尤其需要测试：

- 连续两次或多次大招。
- 大招与 Restore 交替执行。
- 特效尚未完全结束时触发新事件。
- 切换服装。
- 退出预览。
- 读取存档。
- 游戏重新启动。

本项目多次出现第一次运行正常、后续运行异常的情况。

因此重复执行测试是发布验收的重要部分。

### 16.4 Aggressive Code Cleanup

发布前曾尝试大幅清理 Lua 中的历史逻辑和调试代码。

脚本从约 130 KB 缩减至约 86 KB。

实机测试中，第二次大招发生游戏崩溃。

最终回退该方案，仅移除不需要的调试快捷键，保留已经验证稳定的运行逻辑。

没有充分证据确定被删除的哪一段代码单独导致崩溃。

### 16.5 Engineering Finding

Code Cleanup（代码清理）也是工程变更。

尤其对于依赖游戏运行时状态和复杂生命周期的 Mod：

- 看似无用的逻辑可能存在隐式依赖。
- 删除调试代码也可能改变执行行为。
- 代码体积减小不代表稳定性提高。
- 每次清理都需要重新进行功能回归。

发布前应优先保证已验证功能的稳定性。

## 17. 发布工程

### 17.1 Release Variants

本项目最终提供两种独立版本。

Model Edition：

- 双形态角色模型。
- 原生服装系统手动切换。
- 必要材质与武器修正。
- 不包含自动变身特效及自定义音频。

Full Edition：

- Model Edition 的角色功能。
- 自动形态切换。
- Restore。
- 自定义 Niagara 特效。
- Wwise 音频。

两种版本共享模型资源，但使用对应的运行时 Lua。

### 17.2 Release Package Structure

基本结构：

    FeiXue-Edition-v1.0/
        Install.cmd
        Uninstall.cmd
        Installer.ps1
        README_CN.txt
        README_EN.txt
        PayloadManifest.csv
        Payload/
        Licenses/

安装器使用 PowerShell 实现文件管理，CMD 提供普通用户入口。

### 17.3 Game Root Detection

本项目不采用复杂的 Steam Library 自动搜索。

用户通过 Steam 的 Browse Local Files 打开游戏目录，并将完整发布文件夹放入游戏根目录。

安装器根据自身所在目录的父目录确定目标游戏路径。

安装前检查必要游戏目录和文件。

这种设计降低了错误识别多个 Steam Library 或其他游戏安装位置的风险。

### 17.4 Payload Manifest

发布包使用文件清单记录：

- Relative Path。
- File Size。
- SHA-256。

用于：

- 发布文件验证。
- 安装前检查。
- 安装后检查。
- 文件冲突判断。
- 版本差异管理。

不能仅根据文件名判断现有文件是否与发布包一致。

### 17.5 File Ownership

安装器需要区分：

- Mod 专用文件。
- 公共依赖。
- 玩家原有文件。
- 其他 Mod 文件。

卸载时不应直接删除整个：

    ~mods

或：

    ue4ss

目录。

否则可能破坏其他 Mod。

本项目采用文件级管理，并保留公共依赖。

### 17.6 Shared Dependencies

UE4SS 与 Outfit Framework 可能被多个 Mod 共同使用。

即使某个依赖最初由本 Mod 安装，也可能在之后被其他 Mod 使用。

因此默认卸载仅移除本 Mod 所拥有的资源和注册记录，不自动清除公共依赖。

### 17.7 mods.txt Management

UE4SS Mod 注册文件可能包含多个 Mod。

安装器应合并本 Mod 注册，而不是直接覆盖整个 mods.txt。

卸载时只移除本 Mod 对应记录。

其他 Mod 的注册状态应保持不变。

### 17.8 Conflict Detection

如果目标路径已经存在内容不同的文件，安装器不应无条件覆盖。

本项目通过文件检查识别冲突，并在冲突情况下停止安装。

对于安装过程中出现的异常，设计了回滚机制。

已验证的冲突实验包括修改已有 UE4SS DLL 后尝试安装，安装器保留了原冲突文件。

尚未对所有可能的文件系统故障进行穷尽测试。

### 17.9 Edition Switching

Full Edition 与 Model Edition 之间切换时，需要管理：

- 共享模型文件。
- 不同版本的 Lua。
- Full Edition 专用 VFX 容器。
- Full Edition 专用音频容器。

降级到 Model Edition 时，不应留下仍然会被游戏加载的 Full Edition 专用资源。

### 17.10 Installation Testing

安装器首先在模拟游戏目录中测试。

测试内容包括：

- 首次安装。
- 重复安装。
- 文件完整性。
- Full 与 Model 版本切换。
- 卸载。
- 其他 Mod 文件保留。
- mods.txt 合并。
- 文件冲突。

随后在隔离原开发环境的真实游戏目录中进行实机验收。

模拟目录测试与真实游戏测试承担不同职责。

前者验证文件操作，后者验证完整运行环境与游戏功能。

## 18. 第三方参考与许可

### 18.1 Technical References

UE4SS:

https://github.com/UE4SS-RE/RE-UE4SS

FModel:

https://github.com/4sval/FModel

UModel / UE Viewer:

https://www.gildor.org/en/projects/umodel

UAssetGUI:

https://github.com/atenfyr/UAssetGUI

retoc:

https://github.com/trumank/retoc

Unreal Engine Documentation:

https://dev.epicgames.com/documentation/en-us/unreal-engine/

PBZ Shader Pack by Fbthust:

https://www.nexusmods.com/phantombladezero/mods/1517

该社区 Shader Pack 的容器组织方式为本项目 Inline Shader 研究提供了重要启发。

### 18.2 Unreal Engine Source References

本项目研究涉及的主要引擎源码：

    ShaderLibraryCooking.cpp
    ShaderCodeLibrary.cpp
    ShaderPipelineCache.cpp
    PipelineFileCache.cpp
    SkeletalMeshComponent.h

相关技术：

- Material Shader Code Serialization。
- Shader Library Cooking。
- Pipeline Cache Serialization。
- Cloth Simulation Control。
- Skeletal Mesh Component Lifecycle。

署名、许可和再分发范围见[第三方声明](../THIRD_PARTY_NOTICES.md)。

## 19. 后续研究方向

以下问题尚未完成完整底层研究。

### 19.1 Independent Outfit Registration

进一步研究 PBZ 原生服装注册机制，减少对第三方 Outfit Framework 的依赖。

### 19.2 PBZ Pipeline Cache Format

研究 Pipeline Cache Version 31 相对于公开版 UE5.7 Version 29 的具体结构差异。

目标是建立可靠的格式兼容工具，而不是简单修改版本号。

### 19.3 Shader Library Loading Mechanism

进一步确认 PBZ 加载 Mod 独立 Shader Archive 时，触发重复启动进度的具体内部机制。

### 19.4 Cloth Simulation Lifecycle

研究服装预览退出时，隐藏 Skeletal Mesh 的 Cloth Simulation 为什么进入异常高开销状态。

当前已经具有有效修复，但尚未获得完整内部机制解释。

### 19.5 Niagara Runtime Material Isolation

研究基于 Component 或 Niagara User Parameter 的独立 MID 管理，避免多个实例共享 Renderer Properties 时可能产生的状态冲突。

### 19.6 Wwise Resource Tooling

进一步整理自定义 Wwise Event、WEM 资源与 PBZ IoStore 格式之间的关系，并完善可复用音频构建工具。
