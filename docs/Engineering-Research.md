# Phantom Blade Zero Modding — Engineering Research

[简体中文](Engineering-Research-ZH.md)

The FeiXue character replacement mod tested skeletal adaptation, native material reuse, UE4SS runtime control, Niagara and Wwise integration, and IoStore packaging in Phantom Blade Zero. This report records the methods, failed experiments and evidence that carried through to the final release.

The archived Full-R2, Model-R1 and Installer Test02 builds passed in-game validation. The results describe the tested build and workflows. See the [source guide](Source-Guide.md) for the published scripts and their local inputs, or the [Chinese findings summary](Technical-Findings.md) for the key experiments.

## 1. Development Environment and Toolchain

### 1.1 Development Environment

- Windows 11
- Unreal Engine 5.7
- Blender
- Visual Studio 2022
- Steam version of Phantom Blade Zero

### 1.2 Tools

| Tool | Purpose |
|---|---|
| FModel | Game asset discovery, property inspection, and dependency analysis |
| UModel / UE Viewer | Skeletal mesh and skeleton extraction |
| UAssetGUI | Unreal Engine asset structure inspection |
| pbzexport | PBZ game asset extraction |
| retoc | IoStore container inspection and processing |
| UnrealPak | Pak and IoStore container construction |
| Unreal Automation Tool | Automated cooking, staging, and packaging |
| UE4SS | Runtime object access, event hooking, and Lua scripting |
| Blender MMD Tools | MMD model import and processing |
| Blender UE Tools | Unreal Engine model workflow assistance |
| Python | Model processing, editor automation, asset analysis, and build tooling |
| Lua | Runtime mod implementation |
| C++ | Custom Unreal Engine tooling and PSO research |
| PowerShell | Build automation, deployment, verification, and installation |

### 1.3 Important Compatibility Considerations

The target game's Unreal Engine environment should not be assumed to be identical to a stock Unreal Engine 5.7 installation.

Even when the engine versions appear to match, differences may exist in:

- Asset serialization.
- Shader binding.
- Uniform buffer layouts.
- Pipeline cache formats.
- Game-specific engine modifications.
- Custom plugins and asset types.

An asset that works correctly in the Unreal Editor may still fail when loaded by the target game.

Successful cooking does not establish runtime compatibility.

Editor validation, cooking validation, and in-game validation must be treated as separate stages.

## 2. Game Asset Extraction and Analysis

### 2.1 Asset Investigation

Game asset investigation should begin by identifying:

- The complete package path.
- Object name.
- Asset class.
- Parent asset.
- Direct and indirect dependencies.
- The asset version actually used at runtime.

FModel is particularly useful for inspecting asset properties and tracing references.

UModel is more suitable for extracting models and skeletons for use in Blender.

These tools complement each other and should not be treated as interchangeable.

### 2.2 Package Paths and Object Identity

Unreal Engine asset references depend on more than filenames. The complete package path and object name are essential to identifying an asset.

Examples:

    /Game/Mods/FeiXue/DA_FeiXue.DA_FeiXue

    /PBZVFXPack/VFX/A_Materials/Common/Blend_001/
    MI_FX_B1_Smoke_010_MT.MI_FX_B1_Smoke_010_MT

Mods that reference native game assets must preserve their exact asset identities.

Plugin mount points require particular attention.

Assets located inside a plugin's Content directory do not necessarily belong to the /Game namespace.

### 2.3 Asset Extraction Is Not Runtime Compatibility

Successfully extracting a model, texture, or asset property does not establish that the asset can be reconstructed, cooked, and loaded by the target game.

Asset extraction, editor reconstruction, cooking, and runtime loading are distinct stages and should be validated independently.

## 3. Character Model Replacement

### 3.1 Skeleton Compatibility

The primary challenge of character replacement is not simply importing a new mesh, but making that mesh compatible with the target character's existing animation system.

This project uses Hun's native skeleton as the foundation for the final animation-driven character model.

The general workflow is:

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

The original MMD skeleton is primarily used during model preparation.

The final game-ready model must remain compatible with the target skeleton, animations, and runtime components.

### 3.2 Body Proportion Adaptation

Characters frequently differ in more than overall height.

Individual anatomical regions may require separate adjustments, including:

- Overall height.
- Torso proportions.
- Shoulder width.
- Neck length.
- Upper arm and forearm lengths.
- Palm and finger proportions.
- Thigh and calf lengths.
- Foot geometry.
- Foot posture associated with high-heeled footwear.

Uniform scaling alone cannot resolve these differences.

Uncorrected proportional differences may produce:

- Shoulder and neck deformation.
- Arm stretching.
- Finger misalignment.
- Incorrect weapon grip.
- Foot deformation.
- Clothing clipping.

A more effective approach is to adapt individual mesh regions according to the target skeleton's joint positions, followed by iterative pose and animation testing.

### 3.3 Rest Pose and Skinning

Correct skeletal alignment and correct skin weights are separate requirements.

A mesh that appears correct in its rest pose may still deform severely during animation.

Particular attention should be given to:

- Shoulder and upper arm connections.
- Elbows and knees.
- Wrists.
- Finger joints.
- Hips.
- Ankles.
- Connections between clothing and body geometry.

Secondary geometry, such as fingernails, must also follow the appropriate bones.

Static visual inspection alone is insufficient to establish successful rigging.

### 3.4 Separate Head and Body Meshes

PBZ constructs its native character appearance using multiple skeletal mesh components.

Character replacement must therefore account for:

- Body meshes.
- Head meshes.
- Hair and accessory meshes.
- Native outfit components.
- Weapon components.
- Hidden or auxiliary components.

Replacing only one mesh may leave parts of the original character visible.

The final implementation combines outfit components with runtime visibility management to produce a complete character replacement.

### 3.5 Geometry and Animation Validation

Character validation should cover:

- Idle animations.
- Movement.
- Combat animations.
- Weapon switching.
- Outfit preview.
- Transformation.
- Save and reload.

Static model inspection is only the initial validation stage.

Actual in-game animation behavior remains the final acceptance criterion.

## 4. Outfit Registration and Dual-Form Architecture

### 4.1 Outfit Framework

This project uses the community-developed PBZ Outfit Framework to register custom outfits.

The framework provides a working extension mechanism through which custom characters can be loaded by the game's outfit system.

Relevant asset types include:

- Data Assets.
- Data Tables.
- Skeletal Meshes.
- Material Instances.
- Primary Asset Labels.
- Outfit Registry records.

The framework's internal outfit registration mechanism has not been fully reverse-engineered by this project.

Its implementation is therefore not presented as an original contribution of this project.

### 4.2 Outfit Data

Outfit registration requires more than a skeletal mesh. Correct outfit metadata and asset references are equally important.

Two independent outfit records are used for Phase 1 and Phase 2.

Relevant assets include:

    /Game/Mods/FeiXue/DA_FeiXue

    /Game/Mods/PBZOutfitSlots/DT_OutfitSlot_6085

    /Game/Mods/FeiXue/PBZOutfit_FeiXue_Label

The final asset organization must ensure that:

- Outfit records are recognized by the game.
- Both forms can be selected independently.
- Mesh and material references are correct.
- Required assets are cooked.
- Primary Asset Labels include the necessary release assets.

### 4.3 Runtime Transformation

The outfit selected by the native game system and the character's current runtime form are not necessarily the same state.

This project uses UE4SS Lua to control the target skeletal mesh and its associated materials at runtime.

The Full Edition implements the following behavior:

- Ultimate: alternates between Phase 1 and Phase 2.
- Restore: returns the character to Phase 1.
- Manual outfit selection remains available through the native outfit system.

Runtime transformation requires maintaining several related states:

- Target component.
- Current skeletal mesh.
- Current form.
- Native material state.
- Hidden component state.
- Weapon correction state.
- Active effects and delayed operations.

A single Boolean variable is insufficient to represent the complete runtime state.

### 4.4 State Consistency

The native outfit system may reapply meshes or materials without necessarily recreating the entire component.

Consequently:

    Component Is Still Valid

does not imply:

    Component State Is Still Correct

Runtime mods should inspect actual component properties and asset references to determine whether reinitialization or repair is necessary.

This issue was later demonstrated by the BUG01 material-loss investigation.

## 5. Native Material Reuse

### 5.1 Problem

Custom materials cooked using a stock Unreal Engine installation may exhibit compatibility problems in PBZ, including:

- Invisible materials.
- Gray or white character meshes.
- Black particle rectangles.
- Shader uniform buffer errors.
- Game crashes.

These symptoms do not necessarily share a common root cause.

By reusing native game materials, this project established a material compatibility workflow that was successfully validated in-game.

### 5.2 Native Parent Materials

Native character materials investigated during development include:

    /Game/PBZContent/Characters/Hero/Hun_New_V2b/Material/
    MI_ZeroHun_Head_b

    /Game/PBZContent/Characters/Hero/Hun_New_V2b/Material/
    MI_ZeroHun_Cloth_02_b

By creating material instances based on native materials and replacing the appropriate texture parameters, custom character textures can use the game's existing shader implementation.

FModel should be used to inspect:

- Parent materials.
- Texture parameters.
- Scalar parameters.
- Vector parameters.
- Static switch parameters.
- Virtual texture usage.

Material behavior should not be inferred solely from texture filenames.

### 5.3 Virtual Texture Compatibility

PBZ's native character materials make use of Virtual Textures.

If a native material expects a virtual texture sampler, substituting an incompatible conventional texture may prevent the material from functioning correctly.

Imported textures must therefore match the sampling requirements of the native material.

This project integrates custom character textures through parameters such as Layer0 and Albedo, based on inspection of the corresponding native materials.

These parameter names are specific to the investigated materials and should not be treated as a universal convention across PBZ.

### 5.4 Same-Path Placeholder Strategy

The same-path placeholder strategy is one of the most reusable techniques developed during this project.

Objective:

Allow custom Unreal Engine assets to reference existing native game materials without including reconstructed copies of those native materials in the released mod.

General workflow:

    Identify Native Asset
        → Create Same-Path Placeholder in Editor
        → Reference Placeholder from Custom Asset
        → Cook Project
        → Exclude Placeholder Package
        → Build Mod IoStore Container
        → Resolve Native Asset in Game

For example, the target game contains:

    /PBZVFXPack/VFX/A_Materials/Common/Blend_001/
    MI_FX_B1_Smoke_010_MT

A placeholder asset can be created in the development project using the same plugin mount point, package path, and object name.

The placeholder serves three purposes:

- Allowing the editor to establish an asset reference.
- Allowing the cooker to resolve the dependency.
- Preserving the custom asset's reference to the target package.

The placeholder does not need to reproduce the complete native shader graph.

However, the placeholder package itself must be excluded from the final mod container.

At runtime, the existing native game package supplies the actual resource.

### 5.5 Placeholder Filtering

The final mod container should retain:

- Custom meshes.
- Custom Niagara systems.
- Custom Blueprints.
- Required custom textures.
- References to native assets.

It should exclude:

- Locally reconstructed native material placeholders.
- Editor-only auxiliary materials.
- Native default assets that have been identified as unsafe to override.

The actual contents of the final container must be inspected.

Checking the editor's Content directory alone is insufficient.

### 5.6 Verified Applications

This strategy was successfully applied to:

- Character skin and clothing materials.
- Ice crystal static meshes.
- Niagara ice fragments.
- Restore FrostMist.
- BurstMist.
- RingMist.
- Buildup FrostMist.

### 5.7 Limitations

The success of native material reuse does not establish that PBZ is incapable of loading custom shaders.

Subsequent inline shader research demonstrated that certain custom shaders can be distributed successfully using an appropriate packaging configuration.

Native material reuse is a validated compatibility strategy, not a universal explanation for shader-related failures.

## 6. UE4SS Runtime Engineering

### 6.1 Runtime Object Discovery

UE4SS provides Lua access to runtime Unreal Engine objects.

Frequently used interfaces in this project include:

    FindAllOf(...)
    StaticFindObject(...)
    RegisterHook(...)
    ExecuteInGameThread(...)
    ExecuteWithDelay(...)

Runtime object discovery should combine relevant identification criteria:

- Asset path.
- Object class.
- Owner class.
- Component identity.
- Object validity.

Broad matching based on a single generic keyword can unintentionally affect unrelated game objects.

### 6.2 Object Lifecycle

Runtime UObject references may change during:

- Map loading.
- Character respawning.
- Save loading.
- Entering or leaving outfit preview.
- Outfit switching.
- Actor destruction.
- Garbage collection.

Cached references must be validated before use.

However, IsValid() only provides a basic validity check. It does not establish that an object remains in the appropriate lifecycle state for a particular operation.

Delayed operations should additionally verify:

- Whether the target still exists.
- Whether it still represents the current player character.
- Whether the operation has been cancelled.
- Whether the current character form still matches the expected state.

### 6.3 Game Thread

Operations involving UObject modification, actor spawning, and game state changes must respect the relevant game-thread requirements.

This project uses UE4SS's ExecuteInGameThread interface to schedule applicable operations on the game thread.

Delayed execution alone does not establish thread safety.

### 6.4 Event Detection and Hooking

Runtime object inspection and game event investigation were used to identify ultimate and bell-related actions.

Event detection must distinguish between:

- A persistent game state.
- A newly occurring state transition.
- Repeated observations of the same event.
- The actual beginning of a new event.

Triggering an effect every time a persistent state is observed may result in:

- Duplicate actor spawning.
- Repeated audio playback.
- Repeated transformation.
- Excessive delayed operations.
- Lifecycle conflicts.

The final implementation uses state tracking and event-trigger controls rather than treating persistent states as new events.

### 6.5 Delayed Operations

Visual effects, character transformation, and weapon correction have timing dependencies.

Delayed operations should support explicit cancellation and replacement.

When a new transformation or restore event occurs, obsolete operations must not continue modifying a character whose state has already changed.

The final implementation separates transformation scheduling from visual effect timing, preventing core character state changes from depending entirely on Niagara or Blueprint playback duration.

### 6.6 Lua Scope

Lua local variables use lexical scoping.

Function definition order and variable declaration order can affect which variables are captured by closures.

A local variable declared after a function definition may not be the variable referenced by that earlier function.

Shared runtime state should therefore:

- Be declared before dependent function definitions.
- Have clearly defined ownership.
- Avoid accidental mixing of local and global variables with identical names.
- Use consistent scheduling and cancellation logic.

Scope-related errors may manifest as missing functionality, incorrect task cancellation, or unexpected runtime behavior.

### 6.7 Error Handling

Lua's pcall can catch Lua-level errors.

It should not be treated as protection against every native engine failure, including:

- Native access violations.
- Invalid internal UObject access.
- Render-thread crashes.
- Shader binding failures.

These failures require investigation through logs, crash dumps, and controlled experiments.

## 7. Weapon Grip Correction

### 7.1 Problem

The replacement character's palm proportions and finger geometry differ from those of the native character.

Even after successful skeletal adaptation, native weapons may exhibit:

- Incorrect grip positions.
- Separation from the palm.
- Clipping through the hand.
- Incorrect grip orientation.
- Inconsistent behavior across weapon types.

### 7.2 Runtime Correction

This project uses UE4SS to identify the active weapon component and apply a correction profile corresponding to its weapon family.

Core workflow:

    Detect Player
        → Identify Active Weapon Component
        → Determine Weapon Family
        → Select Grip Profile
        → Calculate Corrected Transform
        → Apply Runtime Correction

Different weapon families require independent treatment.

A single fixed offset cannot reliably correct every weapon type.

### 7.3 Transforms and Coordinate Spaces

Weapon correction involves:

- Local transforms.
- Relative transforms.
- World transforms.
- Socket transforms.
- Rotation.
- Translation.

The affected component, coordinate space, and parent object must be identified before applying corrections.

Using an incorrect coordinate space may cause the weapon offset to behave incorrectly when the character rotates.

### 7.4 Interaction with Transformation

Character transformation may change:

- The current mesh.
- Weapon components.
- Animation state.
- Cached component references.

Weapon correction must not assume that its target remains unchanged throughout transformation.

The final implementation temporarily suspends relevant weapon detection and correction operations during selected transformation stages, then resumes them afterward.

This reduces the risk of interference between weapon operations, character state changes, and effect lifecycles.

The available evidence does not establish that weapon correction caused every earlier crash.

It should not be presented as a universal crash fix.

## 8. Custom VFX Integration

### 8.1 Separation of Design and Integration

Custom visual effects were initially developed in an independent Unreal Engine project before being migrated into the PBZ integration project.

The two projects serve different purposes:

- Design Project: visual development, Niagara configuration, and Blueprint animation.
- Integration Project: native material compatibility, runtime interfaces, cooking, and packaging.

This separation preserves the original visual baseline.

If compatibility modifications damage the intended appearance, the original design can be restored without reconstructing it from memory.

### 8.2 VFX Architecture

The visual effects combine Blueprints, static meshes, and Niagara systems.

Principal assets include:

    BP_FeiXue_Transformation
    BP_FeiXue_IceEruption
    BP_FeiXue_Restore

    NS_FeiXue_Buildup
    NS_FeiXue_RingMist
    NS_FeiXue_Burst
    NS_FeiXue_Restore

Their responsibilities are:

- Transformation: overall event coordination.
- IceEruption: ice crystal growth and destruction.
- Buildup: buildup particles surrounding the character.
- RingMist: circular frost mist.
- Burst: explosive fragments and mist.
- Restore: ice and snow effects associated with form restoration.

Blueprints manage the visual lifecycle.

Lua connects the effects to native game state, character transformation, and the audio system.

### 8.3 Native Ice Material

FModel investigation of native ice-related Niagara systems included:

    NS_HanSui_IceCyclinder_601
    NS_HanSui_IceCyclinderExplode_601

This investigation identified a reusable native ice material:

    MT_FX_HanSui_Ice_102

Its native parent material is:

    /PBZVFXPack/VFX/A_Materials/Template/Original/
    M_FX_Ice_001

The material was successfully reused for:

- Custom ice crystal static meshes.
- Niagara mesh renderers.
- Ice fragments generated during explosions.
- Buildup ice particles.

Tracing renderer material references from native Niagara systems is an effective method for identifying compatible materials.

Relevant properties to investigate include:

- Niagara mesh particle support.
- Particle Color.
- Vertex Color.
- Object Bounds.
- Compatibility with the intended rendering path.

### 8.4 DefaultSpriteMaterial Compatibility

Early Restore effects caused a shader uniform buffer crash.

Relevant error information included:

    Missing uniform buffer slot 0
    SF_Vertex

The investigation identified:

    /Niagara/DefaultAssets/DefaultSpriteMaterial

The development project had included its locally cooked version of Niagara's default sprite material in the mod container.

The target game already contained a native asset at the same path.

After excluding the locally cooked DefaultSpriteMaterial:

- The corresponding Restore crash was no longer reproduced.
- Snow particles rendered correctly.
- Redesigning the snow material was unnecessary.

Final approach:

    Keep Niagara Reference
        → Exclude Self-Cooked DefaultSpriteMaterial
        → Use Game-Native DefaultSpriteMaterial

This demonstrates an important compatibility risk associated with unintentionally overriding native default assets.

An asset belonging to the engine or a standard plugin should not automatically be assumed compatible with the target game's version.

This experiment does not establish that DefaultSpriteMaterial is responsible for every shader-related crash.

### 8.5 Native Smoke Materials

The original custom frost mist materials exhibited several problems in-game, including invisibility, black rectangles, and white rectangles.

The final implementation uses:

    /PBZVFXPack/VFX/A_Materials/Common/Blend_001/
    MI_FX_B1_Smoke_010_MT

Its visual appearance is adjusted through runtime Dynamic Material Instances.

Other native smoke materials were investigated, including:

    MI_FX_MV1_Smoke_102_B

Different smoke materials use different transparency, texture sampling, and color-processing mechanisms.

Successful rendering alone does not establish that a material can reproduce the intended visual appearance.

The final implementation uses a validated native material with separate MID configurations for the relevant effects.

### 8.6 Preserving the Original Niagara Design

During integration, extensive Niagara parameter changes were attempted to compensate for differences between native and original custom materials.

This approach significantly altered particle shapes and distributions while increasing lifecycle debugging complexity.

The final approach was to:

- Restore the original Niagara design.
- Preserve the intended particle motion and spatial distribution.
- Apply only necessary material compatibility changes.
- Adjust material appearance through MIDs.

Material compatibility and particle design should be treated as separate engineering problems.

### 8.7 Actor Attachment

The Buildup effect must follow character movement without inheriting unwanted overall rotation from the character's facing direction.

The final implementation uses a character component as the attachment target, together with Niagara attached spawning and absolute rotation settings.

The following concepts must be distinguished:

- Actor attachment.
- Component attachment.
- Niagara Local Space.
- World Space.
- Absolute location, rotation, and scale.

Local Space determines whether particles are simulated in the emitter's local coordinate system.

Attachment determines how a component inherits its parent's transform.

These mechanisms are related but are not equivalent.

### 8.8 VFX Lifecycle

The visible completion of a Niagara effect does not necessarily mean that its actors, components, and delayed operations have been destroyed.

Effects should have clearly defined stages:

- Spawn.
- Activate.
- Deactivate.
- Completion.
- Actor cleanup.

During ice crystal growth and destruction, components must not be destroyed prematurely while active ticks or delayed operations may still access them.

The final implementation combines a repeatedly tested Blueprint lifecycle with Lua scheduling to support successive ultimate and restore events.

## 9. Runtime Dynamic Material Instances

### 9.1 Motivation

Native materials provide a compatible rendering foundation, but their default colors, brightness, and transparency may not match the intended effect design.

Recooking the project for every material parameter adjustment would substantially increase iteration time.

This project therefore uses UE4SS to create and configure Dynamic Material Instances at runtime.

### 9.2 MIC and MID

A Material Instance Constant (MIC) is an existing material instance asset.

A Material Instance Dynamic (MID) allows runtime parameter modification.

The project does not directly modify the native MIC asset files.

General workflow:

    Load Native MIC
        → Create MID
        → Set Parameters
        → Assign MID to Target Renderer
        → Verify Assignment
        → Spawn Effect

### 9.3 Core APIs

Retrieve the material library:

    local lib = StaticFindObject(
        "/Script/Engine.Default__KismetMaterialLibrary"
    )

Create a Dynamic Material Instance:

    local mid = lib:CreateDynamicMaterialInstance(
        worldContext,
        nativeMaterial,
        FName("CustomRuntimeMaterial"),
        0
    )

Set parameters:

    mid:SetVectorParameterValue(parameterName, color)
    mid:SetScalarParameterValue(parameterName, value)

Read parameters:

    mid:K2_GetVectorParameterValue(parameterName)
    mid:K2_GetScalarParameterValue(parameterName)

Assign the MID to a Niagara renderer:

    renderer.Material = mid

These snippets illustrate the core interfaces.

They require a valid world context, native material object, and target renderer.

### 9.4 Renderer Discovery

The project locates NiagaraSpriteRendererProperties objects and filters them using the complete target Niagara asset path.

Unconditionally modifying every Niagara renderer in the game should be avoided.

Unexpected match counts should be treated as an indication that the target selection requires further investigation.

### 9.5 Verification

MID verification should be performed at three levels:

1. Parameter readback: confirm that the parameter values were written successfully.
2. Renderer readback: confirm that the renderer references the intended MID.
3. In-game visual verification: confirm that the rendered effect changes as expected.

Creating an MID or successfully setting its parameters does not establish that Niagara is actually rendering with that material.

### 9.6 Parameter Semantics

Native material parameter names do not necessarily correspond directly to standard physical or rendering quantities.

For example:

    Main_Color_1.A

does not necessarily represent final opacity.

It may instead participate in:

- Color blending.
- Masking.
- Dissolve calculations.
- Other internal shader operations.

Successful parameter readback does not establish that the active shader branch uses the parameter.

Native material structure and in-game visual behavior must both be considered.

### 9.7 MID Reuse

Unconditionally creating a new MID every time an effect is triggered introduces unnecessary object creation.

The final implementation checks whether the target renderer already references a valid MID and reuses it where possible.

Object validity and material bindings must be checked again when resources are reloaded.

### 9.8 Limitations

This project implements runtime material binding by modifying custom Niagara Renderer Properties.

If multiple instances share the same Renderer Properties, a modification may affect multiple instances.

The following areas have not been comprehensively validated:

- Material isolation between concurrent effect instances.
- Complete MID garbage collection behavior.
- Conflicts between multiple mods modifying the same renderer.

This is a successfully validated project-specific implementation, not a universal best practice for every Niagara system.

## 10. Wwise Audio Integration

### 10.1 Problem

SoundWave assets and Blueprint audio playback working in an independent Unreal Engine project do not establish compatibility with PBZ.

PBZ uses the Wwise audio system.

The final implementation therefore follows the target game's native audio event playback mechanism.

### 10.2 Audio Resource Architecture

The final implementation includes:

- Character voice lines for both forms.
- Bell sound effects.
- Ice growth sound effects.
- Ice destruction sound effects.
- Restore sound effects.

Audio resources are distributed through a separate IoStore container.

Native Wwise Event resource structures serve as the foundation for integrating custom audio.

Audio resource preparation involves:

- WEM files.
- Wwise Events.
- Associated resource references.
- Custom event mappings.
- IoStore container construction.

The final audio resources use 48 kHz Vorbis-encoded WEM files.

### 10.3 IoStore Tool Compatibility

Audio resource investigation required an adapted version of retoc.

The project encountered game-specific multipart resource handling and format compatibility requirements.

Relevant tool directory:

    Tools/retoc-multipart/

Relevant audio mapping file:

    AudioTest06A-AssetMap.json

A standard tool release should not be assumed capable of processing every PBZ audio resource correctly.

Reproducing the complete audio construction workflow requires further verification of:

- The retoc source modifications.
- The exact tool version.
- Native Wwise Event resource structures.
- Custom resource identifiers and reference handling.
- The final construction scripts.

### 10.4 Blueprint-to-Lua Audio Bridge

Blueprints define custom events that do not directly perform audio playback:

    Signal_PlayBell
    Signal_PlayVoice
    Signal_PlayIceGrowth
    Signal_PlayIceBroken
    Signal_PlayRestore

UE4SS Lua registers hooks for the corresponding events.

The runtime workflow is:

    Blueprint Signal
        → UE4SS Hook
        → Read Current Phase / Voice Index
        → Select Wwise Event
        → Play Audio at Runtime

This separates two responsibilities:

- Visual timing and sequencing within Blueprints.
- Integration with the native game audio system through Lua.

### 10.5 Asset Preloading

Early experiments involving synchronous audio asset loading inside event hooks caused the game to hang.

The final implementation uses the following approach:

- Wait until the required game environment is available.
- Preload audio assets.
- Preload Blueprint classes.
- Enable the relevant runtime logic after resource validation.
- Prefer already loaded objects inside hooks.
- Recover when cached resource references become invalid.

When required game objects are not yet available, delayed retries are used rather than forcing operations during early initialization.

### 10.6 Audio Playback

The project uses a native game audio interface:

    PBZPostEventAtLocation(...)

Audio events are played at the target location using the associated audio component.

Volume control is implemented through:

    AkComponent:SetOutputBusVolume(...)

During investigation, it became clear that parameter meanings cannot be reliably inferred from argument positions or numeric ranges.

Not every relevant parameter of PBZPostEventAtLocation controls volume.

Incorrect assumptions about parameter semantics may produce changes that have no intended effect.

### 10.7 Timing

Audio timing is coordinated through Blueprint signals and visual effect stages.

Voice lines, bell sounds, ice growth, ice destruction, and Restore have independent trigger points.

The final implementation avoids playing all audio simultaneously at the beginning of an ultimate event.

Audio-visual synchronization belongs to the presentation layer and should not be the sole dependency governing core character state.

### 10.8 Final Validation

The final Full Edition successfully supports:

- Automatic initialization.
- Audio playback without manual debug keybinds.
- Ultimate voice lines and sound effects.
- Ice growth and destruction audio.
- Restore audio.
- Repeated playback across successive transformations.

The final release Lua and audio container represent the accepted implementation.

## 11. Cooking and IoStore Packaging

### 11.1 Container Structure

The project distributes assets using Unreal Engine IoStore containers.

A typical file group consists of:

    .pak
    .utoc
    .ucas

Copying only one of these files should not be assumed sufficient to deploy the complete resource container.

The three files should be managed as a corresponding set of build artifacts.

### 11.2 Final Resource Separation

The final implementation separates resources into three containers:

| Container | Responsibility |
|---|---|
| Model Container | Character models, outfits, and material resources |
| VFX Container | Blueprints, Niagara systems, ice crystals, and related resources |
| Audio Container | Custom Wwise audio resources |

Chunk identifiers used during development:

- 7085: character resources.
- 7086: principal visual effects.
- 7087: final audio resources.

Separating models, effects, and audio provides several benefits:

- Functional isolation.
- Independent updates.
- Crash investigation.
- Performance research.
- Multiple release editions.

### 11.3 Cook Workflow

General workflow:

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

Unreal Automation Tool is used for cooking and packaging.

Relevant build options include:

    BuildCookRun
    -platform=Win64
    -clientconfig=Shipping
    -cook
    -stage
    -package
    -pak
    -iostore
    -compressed

The complete command should be generated according to the project location and validated build environment.

### 11.4 Response File Filtering

A standard cook may collect:

- Local placeholder assets.
- Default engine assets.
- Unnecessary native asset replacements.
- Historical experimental resources.
- Other indirect dependencies.

The project therefore processes the response files before constructing the final IoStore containers.

The principal objectives are to:

- Retain required custom assets.
- Exclude native assets that should not be overridden.
- Preserve correct asset references.
- Prevent unrelated experimental resources from entering the release container.

Relevant engineering scripts include:

    build_test29A_audio_timing.py
    fix_chunk_paths.py

### 11.5 Container Verification

Successful construction must be followed by inspection of the actual container contents.

Verification should include:

- Presence of required assets.
- Exclusion of placeholder packages.
- Absence of unintended native default asset overrides.
- Container chunk types.
- File sizes.
- SHA-256 hashes.
- Expected resource allocation.

File size is only a supporting indicator.

Two containers with identical sizes do not necessarily contain identical data.

### 11.6 Clean Cooking

Historical cook artifacts require particular attention when modifying:

- Shader packaging settings.
- Materials.
- Asset dependencies.
- Chunk assignments.
- Primary Asset Labels.

Previous cook results may contaminate new experiments.

Experiments investigating resource organization should use a clean cook and verify that the final container originates from the intended build.

## 12. P0 — Repeated Shader Compilation on Game Startup

### 12.1 Problem

After installing the custom VFX container, the game displayed shader compilation progress during every startup.

The same repeated behavior had not been observed with the unmodified game or the earlier model-only mod.

The research objective was to resolve the issue at the mod level without requiring players to:

- Modify graphics driver settings.
- Disable shader precaching.
- Disable game performance features.
- Manually clear caches before launching the game.

### 12.2 Cache Investigation

The initial investigation monitored:

- NVIDIA DXCache.
- Game PSO caches.
- Other startup-related cache files.

The experiments did not reveal evidence of substantial new shader cache accumulation during every launch.

The observed behavior therefore could not be explained simply as continuously accumulating cache files.

A startup screen displaying shader compilation progress does not necessarily establish that all shaders are being recompiled.

### 12.3 Container Isolation

Isolation experiments involving the model, VFX, and audio resources established an association between the repeated startup progress and the VFX container.

Further experiments isolated Pak files, IoStore resources, and independent shader archives.

Principal results:

| Experiment | Result |
|---|---|
| Remove VFX container | Repeated startup progress disappeared |
| Restore VFX container | Repeated startup progress returned |
| Remove independent shader archives | Repeated startup progress disappeared |
| Retain SM5 archive only | Original startup issue was not reproduced |
| Retain SM6 archive only | Original startup issue returned |

These experiments narrowed the investigation to independent shader archives, particularly SM6-related resources.

### 12.4 PSO Research

One investigated approach was to construct a mod-specific Pipeline State Object cache through runtime PSO recording and filtering.

General workflow:

    Record Runtime PSO Cache
        → Analyze Mod Shader Hashes
        → Match Recorded PSOs
        → Filter Relevant Entries
        → Generate Candidate Pipeline Cache
        → Validate Format and Reload

Experimental results:

- Recorded PSO entries: 79,680.
- Unique shader hashes in the custom SM6 archive: 193.
- Matching PSO entries: 140.

A dedicated Unreal Engine C++ commandlet project was created:

    FeiXuePSOTool

The experiments used native Unreal Engine pipeline cache reading and writing interfaces.

### 12.5 Pipeline Cache Version Incompatibility

The investigation identified the following format difference:

| Source | Pipeline Cache Version |
|---|---:|
| Stock Unreal Engine 5.7 | 29 |
| PBZ Recorded Pipeline Cache | 31 |

Versions 29 and 31 refer to the pipeline cache file format, not the shader archive format.

The filtered cache generated using stock Unreal Engine 5.7 tooling failed the subsequent reload validation.

Consequently, this approach did not produce a usable final solution.

Changing a version number in a binary file header cannot establish compatibility between different serialization formats.

Although unsuccessful as a fix, this investigation remains valuable because it demonstrates a concrete pipeline cache format difference between PBZ and the stock engine.

### 12.6 Community Reference

The investigation was informed by the PBZ Shader Pack developed by community contributor Fbthust.

The inspected container contained a substantial number of custom assets without independent ShaderCodeLibrary or ShaderCode chunks.

Observed container structure:

- 941 ExportBundleData chunks.
- 94 BulkData chunks.
- 1 ContainerHeader chunk.

This observation motivated further investigation into inline shader code.

The project did not copy the community mod's implementation or resolve the issue by installing that mod.

### 12.7 Unreal Engine Source Investigation

Relevant Unreal Engine source files included:

    ShaderLibraryCooking.cpp
    ShaderCodeLibrary.cpp
    ShaderPipelineCache.cpp
    PipelineFileCache.cpp

Source investigation established that material shader code organization is affected by the relevant packaging setting.

When shared material shader code is enabled, shader code can be organized through independent shader libraries.

When sharing is disabled, shader maps can serialize their shader code inline.

### 12.8 Final Solution — Inline Shader Code

Configure DefaultGame.ini:

    [/Script/UnrealEd.ProjectPackagingSettings]
    bShareMaterialShaderCode=False

Perform a clean cook.

Rebuild the VFX IoStore container using the previously validated resource filtering rules.

Final container structure:

| Chunk Type | Count |
|---|---:|
| ExportBundleData | 115 |
| BulkData | 83 |
| ContainerHeader | 1 |
| Independent Shader Chunks | 0 |

The absence of independent shader chunks does not mean that the assets contain no shader code.

The important change is how the shader code is organized and serialized.

### 12.9 Verification

The final ShaderTest07A implementation demonstrated:

- Successive game launches without the original repeated shader compilation progress.
- Correct ultimate visual effects.
- Correct Restore visual effects.
- No requirement for players to modify game or graphics driver settings.
- No reliance on disabling shader precaching to conceal the issue.

Accepted checkpoint:

    Checkpoint-ShaderTest07A-InlineShader-Success

### 12.10 Research Boundary

Experimentally established:

- Independent SM6 shader archives are associated with the repeated startup progress observed in this project.
- Inline shader packaging resolves the observed startup issue.

Not fully established:

- The exact internal PBZ function responsible for triggering the repeated compilation or precaching progress.
- The complete loading mechanism for independent mod shader archives.
- Whether every custom shader can use the same solution successfully.

The inline shader fix did not resolve the frame-rate degradation after leaving outfit preview.

That behavior was investigated as a separate performance issue.

## 13. P1 — Severe FPS Drop after Outfit Preview

### 13.1 Problem

The replacement character normally operated at approximately 82–89 FPS.

After leaving outfit preview, performance dropped to approximately 28–35 FPS and could remain degraded for around one minute.

The investigation was conducted using an NVIDIA GeForce RTX 3080.

Observed in-game performance:

| Scenario | Observed FPS |
|---|---:|
| Native Hun | 100–124 |
| FeiXue during normal gameplay | 82–89 |
| After leaving outfit preview | 28–35 |
| Equipment UI during the degraded state | Approximately 119 |

These values represent practical in-game observations rather than a standardized benchmark.

### 13.2 Initial Isolation

The initial investigation considered:

- Lua execution overhead.
- Shader compilation.
- GPU memory usage.
- Model complexity.
- Ray tracing.
- Cloth simulation.

The problem remained reproducible with Lua disabled.

Lua execution was therefore not a necessary condition for the observed performance degradation.

The problem also persisted after the P0 inline shader fix.

The two issues could not be treated as a single shader-related problem.

GPU monitoring did not reveal evidence of video memory exhaustion.

### 13.3 Ray Tracing Isolation

The following Unreal Engine skeletal mesh section API was investigated:

    SetSectionVisibleInRayTracing(...)

Ray tracing visibility was disabled for the relevant mesh sections in an isolated research project.

The experiment covered 138 sections.

After recooking and testing the modified assets in-game, the performance issue remained.

The experiment therefore did not establish section-level ray tracing visibility as the primary cause.

It does not rule out every possible ray tracing-related factor.

### 13.4 Cloth Simulation Investigation

Asset inspection revealed that an older body skeletal mesh contained multiple Clothing Assets.

Although the mesh could be hidden in the final character appearance, its runtime component remained present.

The investigation used native SkeletalMeshComponent interfaces:

    SuspendClothingSimulation()
    ResumeClothingSimulation()
    IsClothingSimulationSuspended()

Manually suspending cloth simulation on the target component restored performance.

This provided an effective runtime control variable for further investigation.

### 13.5 Target Component Identification

Relevant components were associated with:

    BP_Renewal_Hun_C
    BP_PreviewAppearance_Hun_C

Target skeletal mesh:

    /Game/Mods/FeiXue/GameMaterialTest/
    FeiXue_Body_Appearance_R4

Both the player character and the preview character required consideration.

Handling only the active player character would not necessarily cover the state of preview-related components.

### 13.6 Final Solution

The final UE4SS Lua implementation performs a periodic component check.

Core logic:

    For Each SkeletalMeshComponent:

        Validate Component

        Match Exact Target Skeletal Mesh

        Match Expected Owner Class

        If Clothing Simulation Is Not Suspended:

            SuspendClothingSimulation()

The check runs every 500 milliseconds.

It is restricted to the project's designated mesh and the corresponding player and preview component owners.

It does not globally disable cloth simulation for other characters in the game.

### 13.7 Verification

The final Test08C-R2 implementation demonstrated:

- The original severe frame-rate degradation was no longer reproduced after leaving outfit preview.
- Cloth simulation was successfully suspended on the targeted player and preview components.
- Ultimate visual effects remained functional.
- Restore remained functional.
- Character transformation remained functional.

Accepted checkpoint:

    Checkpoint-P1-ClothFix-Success

### 13.8 Engineering Finding

A hidden skeletal mesh is not necessarily computationally inactive.

The following properties and systems must be considered independently:

- Rendering visibility.
- Component ticking.
- Animation updates.
- Cloth simulation.
- Physics simulation.
- Component lifetime.

Character replacement mods involving multiple skeletal mesh components should investigate whether hidden components continue performing unnecessary simulation work.

### 13.9 Research Boundary

The project establishes that suspending cloth simulation on the identified components resolves the reproduced performance issue.

The following remain incompletely understood:

- The internal engine mechanism that triggers the degraded state when leaving outfit preview.
- Whether duplicate simulation, incorrect tick state, or another internal scheduling mechanism is involved.
- Whether other PBZ outfit preview performance problems share the same cause.

These findings should not be presented as a complete reverse-engineering analysis of Chaos Cloth internals.

## 14. P2 — Custom Outfit Icons and Data Table Automation

### 14.1 Native Asset Investigation

The original outfit icon investigated through FModel was:

    T_Icon_Appearance_ChuanCheng

Relevant package directory:

    /Game/PBZContent/UI/UINew/items/

Native asset properties:

- Texture2D.
- 256 × 256 resolution.
- BC7 compression.
- TEXTUREGROUP_UI.
- A single mip level.
- Transparency support.

Custom icons were imported using the native asset properties as a reference.

### 14.2 Data Table Modification

Unreal Engine Python was used to modify the following outfit Data Table field:

    AppearanceTexture

Each character form references its corresponding icon.

The Primary Asset Label was also updated to ensure that the new icons were cooked.

Relevant script:

    prepare_outfit_icons.py

### 14.3 Unreal Engine Python Execution Environment

Early attempts used:

    -run=pythonscript

Scripts involving asset import encountered path resolution problems and crashes associated with editor modules.

The following editor execution method was successfully validated:

    UnrealEditor-Cmd.exe
    <Project.uproject>
    -ExecutePythonScript=<Script.py>
    -RenderOffscreen
    -unattended
    -nullrhi
    -NoLoadStartupPackages
    -nosplash
    -nosound

Different Unreal Engine Python operations may depend on different editor modules.

Successful execution of a basic Python script does not establish that every asset import operation is supported by the same execution environment.

### 14.4 Data Table Serialization

The Data Table was exported to JSON through DataTableFunctionLibrary, modified, and imported again.

Relevant APIs:

    export_data_table_to_json_string(...)
    fill_data_table_from_json_string(...)

The investigation revealed that reimporting the Data Table changed the serialized representation of certain empty FText fields.

Original representation:

    ValueCache=""

Representation after reimport:

    ValueCache=NSLOCTEXT("Namespace", "Key", "")

The actual text content remained empty.

A direct string comparison incorrectly identified these representation changes as unintended data modifications.

The final verification process applied narrowly scoped normalization to empty FText representations before performing strict comparison.

Other Data Table differences were not ignored.

### 14.5 Engineering Finding

Automated asset modification should verify that:

- Intended fields were modified.
- Unrelated fields remain semantically equivalent.
- New resource references are valid.
- Required resources are included in the cook.

Unreal Engine serialization differences must be distinguished from actual changes in data semantics.

## 15. BUG01 — Material Loss after Transformation and Outfit Switching

### 15.1 Problem

Under a specific sequence of operations, the Phase 1 character appeared with entirely gray materials.

The reproducible sequence involved:

- Loading a save with the Phase 2 outfit selected.
- Triggering the bell Restore event.
- Selecting Phase 1 through the native outfit system.

Ordinary manual outfit switching did not necessarily reproduce the issue.

### 15.2 Investigation

The runtime Lua implementation already tracked the current mesh, material slots, and component state.

However, the native outfit system may reapply materials without changing:

- The skeletal mesh asset.
- Component identity.
- The state record maintained by Lua.

Consequently, the existing state detection logic could fail to recognize that the component's materials had changed.

This explanation is supported by the observed reproduction behavior and the successful repair.

The exact internal game function responsible for resetting the materials has not been fully traced.

### 15.3 Final Solution

A material consistency check was added to the existing runtime state maintenance logic.

Core workflow:

    Identify Target Phase 1 Component

    Read Expected Material

    Compare Current Material

    If Material State Is Incorrect:

        Restore Expected Material Slots

The repair uses the existing material slot records and expected material references.

It does not recreate the entire character.

It does not perform a global material refresh across unrelated game characters.

### 15.4 Verification

After applying the fix:

- The original reproduction sequence no longer produced an entirely gray character.
- Manual outfit switching remained functional.
- Ultimate transformation remained functional.
- Restore remained functional.
- Visual effect regression tests passed.

### 15.5 Limitation

The implementation uses one material slot as a sentinel for detecting an inconsistent material state.

This resolves the reproduced whole-character material loss issue.

It does not guarantee detection of arbitrary isolated material slot failures.

## 16. Crash Investigation and Runtime Stability

### 16.1 Separate Crash Categories

The crashes encountered during development should not be attributed to a single cause.

Principal investigation areas included:

- Shader uniform buffer errors.
- Unintended native default asset overrides.
- UObject lifecycle management.
- Delayed operations.
- Blueprint actor lifecycles.
- Interaction between weapon correction and transformation.
- Synchronous asset loading inside hooks.
- Functional regressions following Lua code cleanup.

Crash investigation should begin by identifying the functional stage during which the failure occurs.

### 16.2 Isolation Method

Recommended investigation workflow:

    Establish Reproducible Failure
        → Preserve Current Build
        → Isolate One Subsystem
        → Change One Major Variable
        → Reproduce
        → Compare Logs
        → Restore or Continue

Examples include:

- Temporarily isolating the VFX container.
- Temporarily isolating the audio container.
- Disabling a specific runtime feature.
- Substituting a known-compatible material.
- Restoring the original Niagara design.
- Comparing alternative lifecycle management strategies.

Changing multiple unrelated systems in a single experiment makes causal conclusions unreliable.

### 16.3 Repeated Execution Testing

A successful first execution does not establish runtime stability.

Particularly important test cases include:

- Two or more successive ultimate events.
- Alternating ultimate and restore events.
- Triggering a new event before an earlier effect has completed.
- Outfit switching.
- Leaving outfit preview.
- Save loading.
- Restarting the game.

Several issues encountered during development appeared only after an initially successful execution.

Repeated execution testing is therefore an essential part of release acceptance.

### 16.4 Aggressive Code Cleanup

Before release, an extensive cleanup of historical Lua logic and debugging code was attempted.

The script was reduced from approximately 130 KB to 86 KB.

During in-game testing, the second ultimate event caused a crash.

The cleanup was reverted.

The final approach removed only unnecessary debug keybinds while preserving the previously validated runtime logic.

The available evidence does not identify a particular removed code section as the sole cause of the crash.

### 16.5 Engineering Finding

Code cleanup is itself an engineering change.

This is especially important for mods that depend on complex runtime state and object lifecycles.

- Apparently unused logic may have implicit dependencies.
- Removing debugging code may alter execution behavior.
- Reduced code size does not establish improved stability.
- Cleanup changes require functional regression testing.

Release preparation should prioritize the stability of validated functionality.

## 17. Release Engineering

### 17.1 Release Variants

The project provides two independent release editions.

Model Edition:

- Dual-form character models.
- Manual switching through the native outfit system.
- Required material and weapon corrections.
- No automatic transformation effects or custom audio.

Full Edition:

- Character functionality provided by the Model Edition.
- Automatic transformation.
- Restore functionality.
- Custom Niagara visual effects.
- Wwise audio integration.

Both editions share the model resources but use their corresponding runtime Lua implementations.

### 17.2 Release Package Structure

General package structure:

    FeiXue-Edition-v1.0/
        Install.cmd
        Uninstall.cmd
        Installer.ps1
        README_CN.txt
        README_EN.txt
        PayloadManifest.csv
        Payload/
        Licenses/

The installer uses PowerShell for file management, with CMD scripts providing convenient entry points for players.

### 17.3 Game Root Detection

The installer does not depend on complex automatic Steam Library discovery.

Players locate the game directory through Steam's Browse Local Files function and place the complete release folder inside the game root.

The installer determines the target game directory from the parent directory of its own location.

Required game directories and files are checked before installation.

This approach reduces the risk of selecting an incorrect installation among multiple Steam Libraries or game locations.

### 17.4 Payload Manifest

The release package includes a manifest containing:

- Relative file paths.
- File sizes.
- SHA-256 hashes.

The manifest supports:

- Release integrity verification.
- Pre-installation validation.
- Post-installation validation.
- File conflict detection.
- Management of edition-specific differences.

Identical filenames do not establish that existing files contain identical data.

### 17.5 File Ownership

The installer must distinguish between:

- Mod-specific files.
- Shared dependencies.
- Pre-existing player files.
- Files belonging to other mods.

Uninstallation must not indiscriminately remove entire directories such as:

    ~mods

or:

    ue4ss

Doing so may break unrelated mods.

The project uses file-level management and preserves shared dependencies.

### 17.6 Shared Dependencies

UE4SS and the Outfit Framework may be shared by multiple mods.

Even if a dependency was initially installed by this mod, another mod may subsequently depend on it.

Default uninstallation therefore removes only this mod's owned resources and registration records while preserving shared dependencies.

### 17.7 mods.txt Management

The UE4SS registration file may contain entries for multiple mods.

The installer merges the required registration rather than overwriting the entire mods.txt file.

Uninstallation removes only the corresponding registration entry.

Other mods' registration states are preserved.

### 17.8 Conflict Detection

If a target path already contains a file with different contents, the installer should not overwrite it unconditionally.

The project uses file inspection to identify conflicts and abort installation when necessary.

Rollback mechanisms were designed to address installation failures.

A validated conflict experiment involved modifying an existing UE4SS DLL and attempting installation.

The installer preserved the conflicting file.

Not every possible filesystem failure has been exhaustively tested.

### 17.9 Edition Switching

Switching between the Full Edition and Model Edition requires management of:

- Shared model files.
- Edition-specific Lua scripts.
- Full Edition VFX containers.
- Full Edition audio containers.

Downgrading to the Model Edition must not leave Full Edition resources that the game would continue loading.

### 17.10 Installation Testing

The installer was initially tested using a simulated game directory.

Test cases included:

- Initial installation.
- Repeated installation.
- File integrity verification.
- Switching between Full and Model editions.
- Uninstallation.
- Preservation of unrelated mod files.
- mods.txt merging.
- File conflicts.

The original development environment was subsequently isolated, and the installer was tested using the actual game installation.

Simulated and real-game testing serve different purposes.

The former validates filesystem operations, while the latter validates the complete runtime environment and in-game functionality.

## 18. Third-Party References and Licensing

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

The container organization observed in the community-developed PBZ Shader Pack provided important inspiration for this project's inline shader investigation.

### 18.2 Unreal Engine Source References

Principal engine source files investigated during development:

    ShaderLibraryCooking.cpp
    ShaderCodeLibrary.cpp
    ShaderPipelineCache.cpp
    PipelineFileCache.cpp
    SkeletalMeshComponent.h

Relevant technical areas:

- Material shader code serialization.
- Shader library cooking.
- Pipeline cache serialization.
- Cloth simulation control.
- Skeletal mesh component lifecycles.

See [third-party notices](../THIRD_PARTY_NOTICES.md) for attribution, licensing and redistribution boundaries.

## 19. Remaining Research Directions

The following areas have not yet received complete underlying technical investigation.

### 19.1 Independent Outfit Registration

Investigate PBZ's native outfit registration mechanism to reduce dependency on third-party outfit frameworks.

### 19.2 PBZ Pipeline Cache Format

Investigate the structural differences between PBZ Pipeline Cache Version 31 and stock Unreal Engine 5.7 Pipeline Cache Version 29.

The objective is to establish reliable format compatibility tooling rather than simply modifying binary version headers.

### 19.3 Shader Library Loading Mechanism

Identify the internal mechanism through which loading independent mod shader archives triggers repeated startup progress in PBZ.

### 19.4 Cloth Simulation Lifecycle

Investigate why leaving outfit preview causes the identified hidden skeletal mesh components to enter a computationally expensive state.

An effective mitigation has been established, but the complete underlying mechanism remains unknown.

### 19.5 Niagara Runtime Material Isolation

Investigate component-level or Niagara User Parameter-based MID management to avoid potential state conflicts between instances sharing Renderer Properties.

### 19.6 Wwise Resource Tooling

Further document the relationships between custom Wwise Events, WEM resources, and PBZ-specific IoStore structures.

Develop more reusable audio resource construction tooling where practical.
