-- Automatically activate the accepted Phase 1 outfit while equipped.
local function objectName(value)
    if value == nil then return "<none>" end
    if not value:IsValid() then return "<none>" end
    return value:GetFullName()
end

local function readObject(getter)
    local ok, result = pcall(function() return objectName(getter()) end)
    if ok then return result end
    return "<unavailable>"
end

local gripTraceUntil=0
local gripTraceMark=0
-- Pure rigid mapping between anatomically corresponding grip frames.
local function solveGripFrame(sw,st,sm,tw,tt,tm,origin,bx,by,bz,scale,base,forward,right)
    local function add(a,b) return {X=a.X+b.X,Y=a.Y+b.Y,Z=a.Z+b.Z} end
    local function sub(a,b) return {X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z} end
    local function mul(a,s) return {X=a.X*s,Y=a.Y*s,Z=a.Z*s} end
    local function dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    local function cross(a,b) return {X=a.Y*b.Z-a.Z*b.Y,Y=a.Z*b.X-a.X*b.Z,Z=a.X*b.Y-a.Y*b.X} end
    local function unit(a)
        local length=math.sqrt(dot(a,a))
        if length<.1 then return nil end
        return mul(a,1/length)
    end
    local function frame(w,t,m)
        local center=mul(add(t,m),.5)
        local x=unit(sub(m,t))
        if not x then return nil end
        local towardsWrist=sub(w,center)
        local y=unit(sub(towardsWrist,mul(x,dot(towardsWrist,x))))
        if not y then return nil end
        return {x=x,y=y,z=cross(x,y),center=center}
    end
    local src,dst=frame(sw,st,sm),frame(tw,tt,tm)
    if not src or not dst then return nil end
    local function rotate(v)
        return add(add(mul(dst.x,dot(src.x,v)),mul(dst.y,dot(src.y,v))),mul(dst.z,dot(src.z,v)))
    end
    local function toWorldDirection(v) return add(add(mul(bx,v.X),mul(by,v.Y)),mul(bz,v.Z)) end
    local function toLocalDirection(v) return {X=dot(v,bx),Y=dot(v,by),Z=dot(v,bz)} end
    if math.min(math.abs(scale.X),math.abs(scale.Y),math.abs(scale.Z))<.001 then return nil end
    local oldOrigin=add(origin,toWorldDirection({X=base.X*scale.X,Y=base.Y*scale.Y,Z=base.Z*scale.Z}))
    local newOrigin=add(dst.center,rotate(sub(oldOrigin,src.center)))
    local displacement=sub(newOrigin,oldOrigin)
    if dot(displacement,displacement)>144 then return nil end
    local trace=rotate({X=1,Y=0,Z=0}).X+rotate({X=0,Y=1,Z=0}).Y+rotate({X=0,Y=0,Z=1}).Z
    local angle=math.deg(math.acos(math.max(-1,math.min(1,(trace-1)*.5))))
    if angle>60 then return nil end
    local p=toLocalDirection(sub(newOrigin,origin))
    return {
        pos={X=p.X/scale.X,Y=p.Y/scale.Y,Z=p.Z/scale.Z},
        forward=toLocalDirection(rotate(toWorldDirection(forward))),
        right=toLocalDirection(rotate(toWorldDirection(right))),
        angle=angle
    }
end

-- Socket-local corrections captured from the user's accepted stationary results.
-- Reuse across attacks/attachment changes; never recalibrate a known grip from a transient pose.
local gripProfiles={
    IronBlade={pos={X=-2.270154,Y=-5.916640,Z=-3.854020},rot={Pitch=-24.637000,Yaw=1.459000,Roll=-2.356000}},
    SnakeDual_Short={pos={X=-2.250741,Y=4.060005,Z=0.746689},rot={Pitch=-19.720799,Yaw=-1.473031,Roll=-3.882765}},
    JueYing_R={pos={X=2.085912,Y=-4.734184,Z=-1.340139},rot={Pitch=-25.215910,Yaw=-0.821650,Roll=1.370570}},
    JueYing_L={pos={X=-4.014490,Y=-5.866654,Z=-2.972567},rot={Pitch=22.818630,Yaw=0.079860,Roll=8.330140}},
    ChaosBlade={pos={X=0.922147,Y=-6.149813,Z=-4.556075},rot={Pitch=-24.637,Yaw=1.459,Roll=-2.356}},
    YanYueDao={pos={X=.8266,Y=-6.2864,Z=-1.4772},rot={Pitch=-.9291,Yaw=-.3659,Roll=-6.2669}}
}
-- Read-only reflection, once per weapon class. No speculative gameplay calls.
local weaponClassesSeen={}
local weaponFunctionsScanned=false
local function inspectWeaponClasses(driver)
    local function log(s) print('[FeiXueWeaponClass] '..s..'\n') end
    if not weaponFunctionsScanned then
        weaponFunctionsScanned=true
        local ok,err=pcall(function()
            for _,fn in ipairs(FindAllOf('Function') or {}) do
                local name=fn:GetFName():ToString()
                if name=='GetWeaponType' or name=='GetMainWeaponTableData' or name=='GetWeaponConfigWeapon' then
                    log('FUNCTION '..objectName(fn))
                    fn:ForEachProperty(function(p) log('PARAM '..p:GetFullName()) end)
                end
            end
        end)
        if not ok then log('FUNCTION_SCAN_ERROR '..tostring(err)) end
    end
    for i=0,driver:GetNumChildrenComponents()-1 do
        local root=driver:GetChildComponent(i)
        if objectName(root):find('BP_Weapon_Hun_',1,true) then
            local ok,err=pcall(function()
                local owner=root:GetOwner()
                local cls=owner:GetClass()
                local key=objectName(cls)
                if weaponClassesSeen[key] then return end
                weaponClassesSeen[key]=true
                log('WEAPON '..objectName(owner)..' socket='..root:GetAttachSocketName():ToString())
                for depth=1,16 do
                    if not cls or not cls:IsValid() then break end
                    log('CLASS '..depth..' '..objectName(cls))
                    cls:ForEachProperty(function(p)
                        local n=p:GetFName():ToString()
                        if n:find('Type') or n:find('Config') or n:find('Data') or n:find('Slot') then
                            log('PROPERTY '..p:GetFullName())
                        end
                    end)
                    cls=cls:GetSuperStruct()
                end
            end)
            if not ok then log('WEAPON_ERROR '..tostring(err)) end
        end
    end
end

-- Classify using observed storage sockets, not an invented class inheritance.
local weaponFamilyCache={}
local weaponFamilyReports={}
local storageFamilies={
    pt_tangblade_back_socket='Blade',
    pt_longblade_back_socket='GreatBlade',
    pt_doubleblade_r_back_socket='DoubleBlade',
    pt_doubleblade_l_back_socket='DoubleBlade',
    pt_chakram_r_back_socket='DoubleBlade',
    pt_chakram_l_back_socket='DoubleBlade',
}
local knownFamilies={ChaosBlade='Blade',YanYueDao='GreatBlade',JueYing_R='DoubleBlade',JueYing_L='DoubleBlade'}
local function resolveWeaponProfile(root,actualKind)
    local current=root:GetAttachSocketName():ToString():lower()
    local classKey=actualKind
    local family=knownFamilies[actualKind]
    local source=family and 'verified_weapon' or nil
    local armed,storage
    local ok,owner=pcall(function() return root:GetOwner() end)
    if ok and owner and owner:IsValid() then
        local classOk,key=pcall(function() return objectName(owner:GetClass()) end)
        if classOk then classKey=key end
        pcall(function() armed=owner.DisplayData.ArmedSocket:ToString():lower() end)
        pcall(function() storage=owner.DisplayData.UnarmedSocket:ToString():lower() end)
        if not family then
            family=storageFamilies[storage]; if family then source='DisplayData.UnarmedSocket' end
        end
    end
    if not family and storageFamilies[current] then family=storageFamilies[current]; source='observed_storage_socket' end
    if family then weaponFamilyCache[classKey]=family
    else family=weaponFamilyCache[classKey]; if family then source='cached_storage_socket' end end
    local report=classKey..':'..tostring(family)..':'..current
    if not weaponFamilyReports[report] then
        weaponFamilyReports[report]=true
        print('[FeiXueWeaponFamily] weapon='..tostring(actualKind)..' family='..tostring(family)..' source='..tostring(source)..' socket='..current..' armed='..tostring(armed)..' storage='..tostring(storage)..'\n')
    end
    -- Storage sockets are classification evidence only: never correct a sheathed mesh.
    if storageFamilies[current] or current==storage or current:find('back',1,true) then return nil end
    if current~='weapon_r_socket' and current~='weapon_l_socket' and (current~=armed or current=='none' or current=='') then return nil end
    if actualKind=='SnakeDual_Short' and current=='weapon_l_socket' then return 'SnakeDual_Short',current end
    if actualKind=='IronBlade' and current=='weapon_r_socket' then return 'IronBlade',current end
    local left=current=='weapon_l_socket' or (storage and storage:find('_l_',1,true))
    if family=='Blade' and not left then return 'ChaosBlade',current end
    if family=='GreatBlade' and not left then return 'YanYueDao',current end
    if family=='DoubleBlade' then return left and 'JueYing_L' or 'JueYing_R',current end
    return nil
end

local function weaponKindOf(root)
    local ok,kind=pcall(function()
        local owner=root:GetOwner()
        if not owner or not owner:IsValid() or not owner:IsA('/Script/PBZCombatAsset.WeaponActorBase_NoSkeletalMesh') then return nil end
        local name=owner:GetClass():GetFName():ToString()
        return name:match('^BP_Weapon_Hun_(.+)_C$') or name
    end)
    if ok and kind then return kind end
    return objectName(root):match('%.BP_Weapon_Hun_([%w_]+)_C_%d+%.')
end
local function selectWeaponMesh(root,actualKind)
    local function directMesh(c)
        return c and c:IsValid() and objectName(c:GetAttachParent())==objectName(root)
            and (c:IsA('/Script/Engine.SkeletalMeshComponent') or c:IsA('/Script/Engine.StaticMeshComponent'))
    end
    -- The game's dedicated weapon field is authoritative, regardless of component name.
    local ok,designated=pcall(function() return root:GetOwner().WeaponMesh end)
    if ok and designated then
        local valid,result=pcall(directMesh,designated)
        if valid and result then return designated end
    end
    local candidates={}
    for i=0,root:GetNumChildrenComponents()-1 do
        local c=root:GetChildComponent(i)
        local valid,result=pcall(directMesh,c)
        print('[FeiXueWeaponMesh] weapon='..actualKind..' child='..objectName(c)..' eligible='..tostring(valid and result)..'\n')
        if valid and result then
            local name=objectName(c):lower()
            if not name:find('scabbard',1,true) and not name:find('sheath',1,true) then candidates[#candidates+1]=c end
        end
    end
    if #candidates==1 then return candidates[1] end
    print('[FeiXueWeaponMesh] skipped weapon='..actualKind..' ambiguous_or_missing='..#candidates..' root='..objectName(root)..'\n')
end

local function startGripPreview(driver, native)
    local function vector(v)
        local x,y,z=v.X,v.Y,v.Z
        assert(type(x)=="number" and type(y)=="number" and type(z)=="number","incomplete vector")
        return {X=x,Y=y,Z=z}
    end
    local function rotation(r)
        local p,y,b=r.Pitch,r.Yaw,r.Roll
        assert(type(p)=="number" and type(y)=="number" and type(b)=="number","incomplete rotation")
        return {Pitch=p,Yaw=y,Roll=b}
    end
    local rules = {
        YanYueDao = {"weapon_r_socket","both"},
        ChaosBlade = {"weapon_r_socket","r"},
        IronBlade = {"weapon_r_socket","r"},
        JueYing_R = {"weapon_r_socket","r"},
        JueYing_L = {"weapon_l_socket","l"},
        SnakeDual_Short = {"weapon_l_socket","l"},
    }
    local weapons = {}
    local selectedMeshes={}
    for i = 0, driver:GetNumChildrenComponents()-1 do
        local root = driver:GetChildComponent(i)
        local actualKind=weaponKindOf(root)
        if actualKind then
            local kind,socket=resolveWeaponProfile(root,actualKind)
            local rule=rules[kind]
            if rule then
                local mesh=selectWeaponMesh(root,actualKind)
                if mesh and not selectedMeshes[objectName(mesh)] then
                    selectedMeshes[objectName(mesh)]=true
                    local v=vector(mesh.RelativeLocation)
                    local rot=rotation(mesh.RelativeRotation)
                    weapons[#weapons+1]={mesh=mesh,root=root,socket=socket,side=rule[2],
                        base={X=v.X,Y=v.Y,Z=v.Z},kind=kind,
                        rotation={Pitch=rot.Pitch,Yaw=rot.Yaw,Roll=rot.Roll},rotate=true}
                    print('[FeiXueWeaponMesh] selected weapon='..actualKind..' profile='..kind..' mesh='..objectName(mesh)..' socket='..socket..'\n')
                end
            end
        end
    end
    print("[FeiXueGripPreview] drawn meshes="..#weapons.."\n")
    local active = true
    local pending = true
    local previous = nil
    local stableSamples = 0
    local seenMontage = false
    local function nearVector(a,b,t)
        return math.abs(a.X-b.X)<=t and math.abs(a.Y-b.Y)<=t and math.abs(a.Z-b.Z)<=t
    end
    local function nearRotation(a,b,t)
        local function delta(x,y) return math.abs((x-y+180)%360-180) end
        return delta(a.Pitch,b.Pitch)<=t and delta(a.Yaw,b.Yaw)<=t and delta(a.Roll,b.Roll)<=t
    end
    local function ownsTransform(w)
        return w.applied and nearVector(vector(w.mesh.RelativeLocation),w.applied.pos,.01)
            and (not w.rotate or nearRotation(rotation(w.mesh.RelativeRotation),w.applied.rot,.01))
    end
    local function stop()
        if not active then return end
        active = false
        for _,w in ipairs(weapons) do
            if w.applied and w.mesh:IsValid() then
                local ok,err=pcall(function()
                    -- Restore only our last write; preserve a newer game-authored transform.
                    local pos=vector(w.mesh.RelativeLocation)
                    local rot=rotation(w.mesh.RelativeRotation)
                    local ownPos=nearVector(pos,w.applied.pos,.01)
                    local ownRot=nearRotation(rot,w.applied.rot,.01)
                    if w.rotate then
                        if ownPos or ownRot then
                            w.mesh:K2_SetRelativeLocationAndRotation(ownPos and w.base or pos,ownRot and w.rotation or rot,false,{},false)
                        end
                    elseif ownPos then
                        w.mesh:K2_SetRelativeLocation(w.base,false,{},false)
                    end
                end)
                if not ok then print("[FeiXueGripPreview] restore "..tostring(err).."\n") end
            end
        end
    end
    local bones = {}
    for _,s in ipairs({"l","r"}) do
        bones[s]={FName("hand_"..s),FName("middle_01_"..s),
                  FName("手首_"..s:upper()),FName("中指１_"..s:upper())}
    end
    local function combine(a,b,f)
        return {X=a.X+f*b.X,Y=a.Y+f*b.Y,Z=a.Z+f*b.Z}
    end
    local function dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    local function palms(s)
        local b=bones[s]
        local a,m=vector(driver:GetSocketLocation(b[1])),vector(driver:GetSocketLocation(b[2]))
        local c,n=vector(native:GetSocketLocation(b[3])),vector(native:GetSocketLocation(b[4]))
        return combine(a,combine(m,a,-1),.5),combine(c,combine(n,c,-1),.5)
    end
    local kismet=StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
    local gripBones={FName("thumb_03_r"),FName("middle_03_r"),FName("親指２_R"),FName("中指３_R")}
    local function fingerCenter(mesh, thumb, middle)
        local t=vector(mesh:GetSocketLocation(thumb))
        return combine(t,combine(vector(mesh:GetSocketLocation(middle)),t,-1),.5)
    end
    local function update()
        if not driver:IsValid() or not native:IsValid() or
           not readObject(function() return native:GetSkeletalMeshAsset() end):match("/NativeTest/SK_NativeMotionTest%.SK_NativeMotionTest$") then
            stop()
            return
        end
        local candidates={}
        for _,w in ipairs(weapons) do
            if not w.root:IsValid() or not w.mesh:IsValid() or w.root:GetAttachSocketName():ToString():lower()~=w.socket then
                stop()
                return
            end
            -- Capture the unmodified baseline when settled, not during initial attachment.
            if not w.changed and not w.preserveBase then
                w.base=vector(w.mesh.RelativeLocation)
                w.rotation=rotation(w.mesh.RelativeRotation)
            end
            local src,dst=palms(w.side=="l" and "l" or "r")
            local d=combine(dst,src,-1)
            local targetRotation=w.rotation
            local turn=0
            local x,y,z=vector(w.root:GetForwardVector()),vector(w.root:GetRightVector()),vector(w.root:GetUpVector())
            local scale=vector(w.root:K2_GetComponentScale())
            if math.min(math.abs(scale.X),math.abs(scale.Y),math.abs(scale.Z))<.001 then stop() return end
            if w.side=="both" then
                local left,goal=palms("l")
                -- Reproduce the reference grip inside the curled right fingers.
                src=fingerCenter(driver,gripBones[1],gripBones[2])
                dst=fingerCenter(native,gripBones[3],gripBones[4])
                local a,b=combine(src,left,-1),combine(dst,goal,-1)
                local center=combine(left,a,.5)
                d=combine(combine(goal,b,.5),center,-1)
                local axis={X=a.Y*b.Z-a.Z*b.Y,Y=a.Z*b.X-a.X*b.Z,Z=a.X*b.Y-a.Y*b.X}
                local length=math.sqrt(dot(axis,axis))
                if length>.001 and math.min(dot(a,a),dot(b,b))>225 then
                    turn=math.min(8,math.deg(math.atan(length,dot(a,b))))
                    axis={X=axis.X/length,Y=axis.Y/length,Z=axis.Z/length}
                    local localAxis={X=dot(axis,x),Y=dot(axis,y),Z=dot(axis,z)}
                    local q=rotation(kismet:RotatorFromAxisAndAngle(localAxis,turn))
                    targetRotation=rotation(kismet:ComposeRotators(w.rotation,q))
                    -- Rotate about the original midpoint, including mesh-origin travel.
                    local origin=vector(w.root:K2_GetComponentLocation())
                    origin=combine(combine(combine(origin,x,w.base.X*scale.X),y,w.base.Y*scale.Y),z,w.base.Z*scale.Z)
                    local arm=combine(origin,center,-1)
                    d=combine(d,combine(vector(kismet:RotateAngleAxis(arm,turn,axis)),arm,-1),1)
                end
            elseif w.kind=="ChaosBlade" or w.kind=="JueYing_R" or w.kind=="JueYing_L" then
                local side=w.side=="l" and "l" or "r"
                local sourceNames={FName("hand_"..side),FName("thumb_03_"..side),FName("middle_03_"..side)}
                local targetNames={FName("手首_"..side:upper()),FName("親指２_"..side:upper()),FName("中指３_"..side:upper())}
                local sourcePoints,targetPoints={},{}
                for i=1,3 do
                    if driver:GetBoneIndex(sourceNames[i])<0 or native:GetBoneIndex(targetNames[i])<0 then return end
                    sourcePoints[i]=vector(driver:GetSocketLocation(sourceNames[i]))
                    targetPoints[i]=vector(native:GetSocketLocation(targetNames[i]))
                end
                local solved=solveGripFrame(sourcePoints[1],sourcePoints[2],sourcePoints[3],
                    targetPoints[1],targetPoints[2],targetPoints[3],vector(w.root:K2_GetComponentLocation()),
                    x,y,z,scale,w.base,vector(kismet:GetForwardVector(w.rotation)),vector(kismet:GetRightVector(w.rotation)))
                if not solved then return end
                targetRotation=rotation(kismet:MakeRotFromXY(solved.forward,solved.right))
                local localDelta=combine(solved.pos,w.base,-1)
                d=combine(combine(combine({X=0,Y=0,Z=0},x,localDelta.X*scale.X),y,localDelta.Y*scale.Y),z,localDelta.Z*scale.Z)
                turn=solved.angle
            end
            -- Outside the recorded reach envelope (e.g. a pose transition), restore.
            if dot(d,d)>144 then return end
            local pos={X=w.base.X+dot(d,x)/scale.X,Y=w.base.Y+dot(d,y)/scale.Y,Z=w.base.Z+dot(d,z)/scale.Z}
            candidates[#candidates+1]={w=w,pos=pos,rot=targetRotation,angle=turn}
        end
        return candidates
    end
    local function profileFor(w)
        local profile=gripProfiles[w.kind]
        if not profile then return nil end
        return {w=w,pos=combine(w.base,profile.pos,1),
            rot=rotation(kismet:ComposeRotators(w.rotation,profile.rot))}
    end
    local function apply(c)
        local w=c.w
        if w.applied and nearVector(vector(w.mesh.RelativeLocation),c.pos,.01)
            and nearRotation(rotation(w.mesh.RelativeRotation),c.rot,.01) then return end
        w.mesh:K2_SetRelativeLocationAndRotation(c.pos,c.rot,false,{},false)
        w.applied={pos=c.pos,rot=c.rot}
        w.changed=true
        w.preserveBase=true
        print("[FeiXueGripPersistent] applied "..w.kind.."\n")
    end
    local function step()
        if not active or #weapons==0 then return end
        local ok,err=pcall(function()
            if not driver:IsValid() or not native:IsValid() then stop() return end
            local allKnown=true
            for _,w in ipairs(weapons) do
                if not w.mesh:IsValid() or not w.root:IsValid()
                    or w.root:GetAttachSocketName():ToString():lower()~=w.socket then stop() return end
                -- Freeze the original attachment baseline, not an attack's transient override.
                w.preserveBase=true
                local c=profileFor(w)
                if c then apply(c) else allKnown=false end
            end
            if allKnown then pending=false return end
            -- New dual grips: compare local solutions, even while the character moves.
            -- No velocity gate and no wait for a montage to finish.
            local candidates=update()
            if not candidates or #candidates~=#weapons then previous=nil stableSamples=0 return end
            local stable=previous and #previous==#candidates
            if stable then
                for i,c in ipairs(candidates) do
                    if not gripProfiles[c.w.kind] and (not nearVector(c.pos,previous[i].pos,.25)
                        or not nearRotation(c.rot,previous[i].rot,1)) then stable=false break end
                end
            end
            previous=candidates
            stableSamples=stable and stableSamples+1 or 1
            if stableSamples<2 then return end
            for _,c in ipairs(candidates) do
                local w=c.w
                if not gripProfiles[w.kind] then
                    -- Weapon meshes in the captured build use zero base rotation.
                    -- Do not silently treat an unexpected rotated baseline as identity.
                    if not nearRotation(w.rotation,{Pitch=0,Yaw=0,Roll=0},.01) then return end
                end
            end
            for _,c in ipairs(candidates) do
                local w=c.w
                if not gripProfiles[w.kind] then
                    gripProfiles[w.kind]={pos=combine(c.pos,w.base,-1),rot=c.rot}
                    print(string.format("[FeiXueGripPersistent] learned %s pos=(%.4f,%.4f,%.4f) rot=(%.4f,%.4f,%.4f)\n",w.kind,
                        c.pos.X-w.base.X,c.pos.Y-w.base.Y,c.pos.Z-w.base.Z,c.rot.Pitch,c.rot.Yaw,c.rot.Roll))
                    apply(c)
                end
            end
            pending=false
            previous=nil
            stableSamples=0
        end)
        if not ok then print("[FeiXueGripPersistent] stopped: "..tostring(err).."\n") stop() end
    end
    local function trace(reason)
        if os.time()>gripTraceUntil then return end
        local function v(getter)
            local ok,value=pcall(function()
                local a=vector(getter())
                return string.format("(%.4f,%.4f,%.4f)",a.X,a.Y,a.Z)
            end)
            return ok and value or "<unavailable>"
        end
        local function r(getter)
            local ok,value=pcall(function()
                local a=rotation(getter())
                return string.format("(%.4f,%.4f,%.4f)",a.Pitch,a.Yaw,a.Roll)
            end)
            return ok and value or "<unavailable>"
        end
        local head="[FeiXueGripTrace] mark="..gripTraceMark.." time="..os.date("%H:%M:%S").." reason="..reason
        print(head.." native="..objectName(native).." driver="..objectName(driver).." active="..tostring(active).." pending="..tostring(pending).." stable="..stableSamples.." montage="..readObject(function() return driver:GetAnimInstance():GetCurrentActiveMontage() end).."\n")
        for _,w in ipairs(weapons) do
            if w.mesh:IsValid() and w.root:IsValid() then
                print(head.." kind="..w.kind.." mesh="..objectName(w.mesh).." root="..objectName(w.root)
                    .." socket="..w.root:GetAttachSocketName():ToString()
                    .." base="..v(function() return w.base end).." baseRot="..r(function() return w.rotation end)
                    .." current="..v(function() return w.mesh.RelativeLocation end).." currentRot="..r(function() return w.mesh.RelativeRotation end)
                    .." applied="..v(function() return w.applied.pos end).." appliedRot="..r(function() return w.applied.rot end)
                    .." rootPos="..v(function() return w.root:K2_GetComponentLocation() end)
                    .." rootForward="..v(function() return w.root:GetForwardVector() end)
                    .." rootRight="..v(function() return w.root:GetRightVector() end)
                    .." rootScale="..v(function() return w.root:K2_GetComponentScale() end)
                    .." changed="..tostring(w.changed).." preserveBase="..tostring(w.preserveBase).."\n")
            end
        end
        for _,side in ipairs({"l","r"}) do
            local b=bones[side]
            print(head.." hand="..side.." sourceWrist="..v(function() return driver:GetSocketLocation(b[1]) end)
                .." sourceFinger="..v(function() return driver:GetSocketLocation(b[2]) end)
                .." targetWrist="..v(function() return native:GetSocketLocation(b[3]) end)
                .." targetFinger="..v(function() return native:GetSocketLocation(b[4]) end).."\n")
        end
    end
    return stop,step,trace
end

local nativeMaterials={
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Face01_D.MI_skin_Face01_D"]={"Face_","Face_Mouthin","Face_Mouthtooth","Face_Noseline","Face_Nevus","Face_Eyeshadow","Face_Eyebrow","Face_Eyelash","Face_Eyewhite"},
    ["/Game/Mods/FeiXue/Materials/Instances/MI_FeiXue_Face_Plus.MI_FeiXue_Face_Plus"]={"Face+"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Eye01_D.MI_skin_Eye01_D"]={"Eye_"},
    ["/Game/Mods/FeiXue/Materials/Instances/MI_FeiXue_Eye_Hi.MI_FeiXue_Eye_Hi"]={"Eye_Hi"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Bangs01_D.MI_cloth_Bangs01_D"]={"Hair_Bangs"},
    ["/Game/Mods/FeiXue/Materials/Instances/MI_FeiXue_Hair_Bangs_Plus.MI_FeiXue_Hair_Bangs_Plus"]={"Hair_Bangs+"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_FeiXue_BackHair_R3.MI_FeiXue_BackHair_R3"]={"Hair_Back"},
    ["/Game/Mods/FeiXue/Materials/Instances/MI_FeiXue_Hair_Back_Plus.MI_FeiXue_Hair_Back_Plus"]={"Hair_Back+"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Down01_D.MI_cloth_Down01_D"]={"Down_","Down_Dressin","Down_Les","Down_Belt","Down_Ear","Down_Hairpin","Down_Metal","Down_Flower","Down_LegBand"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Down01_D_R2.MI_skin_Down01_D_R2"]={"Down_Skin"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Up01_D.MI_cloth_Up01_D"]={"Up_Bandage","Up_Belt","Up_Bow","Up_Metal","Up_Waist","Up_Jewel","Up_Liusu","Up_Nail"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Up01_D.MI_skin_Up01_D"]={"Up_Nevus","Up_Skin"},
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Cloth01_D.MI_cloth_Cloth01_D"]={"Cloth_Hairpin","Cloth_Necklace","Cloth_Sleeve","Cloth_White","Cloth_ArmBow","Cloth_Les","UpperCloth"},
    ["/Game/Mods/FeiXue/Materials/Instances/MI_FeiXue_Facial.MI_FeiXue_Facial"]={"Facial"},
}
local phase2Materials={
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Face01_D.MI_skin_Face01_D"]="/Game/Mods/FeiXue/Phase2/Materials/MI_skin_Face01_D.MI_skin_Face01_D",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Eye01_D.MI_skin_Eye01_D"]="/Game/Mods/FeiXue/Phase2/Materials/MI_skin_Eye01_D.MI_skin_Eye01_D",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Bangs01_D.MI_cloth_Bangs01_D"]="/Game/Mods/FeiXue/Phase2/Materials/MI_cloth_Bangs01_D.MI_cloth_Bangs01_D",
    ["/Game/Mods/FeiXue/Materials/Instances/MI_FeiXue_Hair_Bangs_Plus.MI_FeiXue_Hair_Bangs_Plus"]="/Game/Mods/FeiXue/Phase2/Materials/MI_FeiXue_Hair_Bangs_Plus.MI_FeiXue_Hair_Bangs_Plus",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_FeiXue_BackHair_R3.MI_FeiXue_BackHair_R3"]="/Game/Mods/FeiXue/Phase2/Materials/MI_FeiXue_BackHair_R3.MI_FeiXue_BackHair_R3",
    ["/Game/Mods/FeiXue/Materials/Instances/MI_FeiXue_Hair_Back_Plus.MI_FeiXue_Hair_Back_Plus"]="/Game/Mods/FeiXue/Phase2/Materials/MI_FeiXue_Hair_Back_Plus.MI_FeiXue_Hair_Back_Plus",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Down01_D.MI_cloth_Down01_D"]="/Game/Mods/FeiXue/Phase2/Materials/MI_cloth_Down01_D.MI_cloth_Down01_D",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Down01_D_R2.MI_skin_Down01_D_R2"]="/Game/Mods/FeiXue/Phase2/Materials/MI_skin_Down01_D_R2.MI_skin_Down01_D_R2",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Up01_D.MI_cloth_Up01_D"]="/Game/Mods/FeiXue/Phase2/Materials/MI_cloth_Up01_D.MI_cloth_Up01_D",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_skin_Up01_D.MI_skin_Up01_D"]="/Game/Mods/FeiXue/Phase2/Materials/MI_skin_Up01_D.MI_skin_Up01_D",
    ["/Game/Mods/FeiXue/GameMaterialTest/Materials/MI_cloth_Cloth01_D.MI_cloth_Cloth01_D"]="/Game/Mods/FeiXue/Phase2/Materials/MI_cloth_Cloth01_D.MI_cloth_Cloth01_D",
}
-- Keep only the known animation driver/head out of rendering; never propagate to children.
local function guardHiddenMesh(mesh, label, hideVisibility, report)
    if not mesh or not mesh:IsValid() then return end
    local changed=false
    if mesh.bRenderInMainPass then mesh:SetRenderInMainPass(false); changed=true end
    if mesh.bRenderInDepthPass then mesh:SetRenderInDepthPass(false); changed=true end
    if hideVisibility and mesh:IsVisible() then mesh:SetVisibility(false,false); changed=true end
    if changed and report then
        print("[FeiXueVisibility] repaired "..label.." "..objectName(mesh).."\n")
    end
end

local function showNativeMaterials(driver,native,preview)
    local head
    for i=0,driver:GetNumChildrenComponents()-1 do
        local child=driver:GetChildComponent(i)
        if objectName(child):match("%.meshhead$") and
           readObject(function() return child:GetSkeletalMeshAsset() end):match("/FeiXue_Head_Appearance_R2%.FeiXue_Head_Appearance_R2$") then
            head=child
            break
        end
    end
    local originalAsset=readObject(function() return native:GetSkeletalMeshAsset() end)
    local headVisible=head and head:IsVisible()
    local headMain=head and head.bRenderInMainPass
    local headDepth=head and head.bRenderInDepthPass
    local changes={}
    for path,names in pairs(nativeMaterials) do
        local materialPath=path
        if readObject(function() return native:GetSkeletalMeshAsset() end):find("/Phase2/",1,true) then materialPath=phase2Materials[path] or path end
        local material=StaticFindObject(materialPath)
        if not material or not material:IsValid() then error("unloaded material "..path) end
        for _,name in ipairs(names) do
            local index=native:GetMaterialIndex(FName(name))
            if index<0 then error("missing slot "..name) end
            changes[#changes+1]={index=index,old=native:GetMaterial(index),new=material}
        end
    end
    local garment=objectName(native:GetSkeletalMeshAsset()):find("/NativeGarment/",1,true)
    local overlays={["Face+"]=1,Eye_Hi=11,["Hair_Bangs+"]=13,["Hair_Back+"]=15,Facial=garment and 43 or 47}
    local hidden={}
    local applied=0
    local function restore()
        if head and head:IsValid() then
            head:SetRenderInMainPass(headMain)
            head:SetRenderInDepthPass(headDepth)
            if not preview then head:SetVisibility(headVisible,false) end
        end
        if not native:IsValid() or readObject(function() return native:GetSkeletalMeshAsset() end)~=originalAsset then return end
        for _,entry in ipairs(hidden) do
            native:ShowMaterialSection(entry.index,entry.section,true,0)
        end
        for i=1,applied do
            local ch=changes[i]
            local old=ch.old
            if old and not old:IsValid() then old=nil end
            native:SetMaterial(ch.index,old)
        end
    end
    local ok,err=pcall(function()
        for i,ch in ipairs(changes) do
            native:SetMaterial(ch.index,ch.new)
            applied=i
            assert(objectName(native:GetMaterial(ch.index))==objectName(ch.new),"slot readback failed "..ch.index)
        end
        for name,section in pairs(overlays) do
            local index=native:GetMaterialIndex(FName(name))
            assert(index>=0,"missing overlay "..name)
            if native:IsMaterialSectionShown(index,0) then
                hidden[#hidden+1]={index=index,section=section}
                native:ShowMaterialSection(index,section,false,0)
            end
            assert(not native:IsMaterialSectionShown(index,0),"overlay still visible "..name)
        end
        guardHiddenMesh(head,"head",not preview,false)
    end)
    if not ok then restore() error(err) end
    print("[FeiXueAppearance] native material slots verified="..applied..", five overlay visibility checks passed\n")
    return restore,function()
        if native:IsValid() and readObject(function() return native:GetSkeletalMeshAsset() end)==originalAsset then
            guardHiddenMesh(head,"head",not preview,true)
            -- BUG01-Test01A BEGIN
            if not preview and originalAsset:find("/Cuff/NativeGarment/",1,true) then
                local first=changes[1]
                if first and first.new:IsValid() and objectName(native:GetMaterial(first.index))~=objectName(first.new) then
                    local repaired=0
                    for _,ch in ipairs(changes) do
                        if ch.new:IsValid() and objectName(native:GetMaterial(ch.index))~=objectName(ch.new) then
                            native:SetMaterial(ch.index,ch.new)
                            repaired=repaired+1
                        end
                    end
                    print("[BUG01] Phase1 material slots repaired="..repaired.."\n")
                end
            end
            -- BUG01-Test01A END
        end
    end
end

local states={}
local targets={
    ["/Game/Mods/FeiXue/Cuff/NativeGarment/NativeTest/SK_NativeMotionTest.SK_NativeMotionTest"]=true,
    ["/Game/Mods/FeiXue/Phase2/NativeGarment/NativeTest/SK_NativeMotionTest.SK_NativeMotionTest"]=true
}
local function asset(c)
    return readObject(function() return c:GetSkeletalMeshAsset() end)
end
local function supported(c)
    local name=asset(c)
    for path in pairs(targets) do
        if name:find(path,1,true) then return true end
    end
    return false
end
local function restore(state)
    if state.stopGrip then pcall(state.stopGrip) end
    pcall(state.restoreMaterials)
    if state.driver:IsValid() then
        state.driver.VisibilityBasedAnimTickOption=state.tick
        state.driver:SetRenderInMainPass(state.mainPass)
        state.driver:SetRenderInDepthPass(state.depthPass)
        if not state.preview then state.driver:SetVisibility(state.visible,false) end
    end
end
local function weaponSignature(driver)
    local result={}
    for i=0,driver:GetNumChildrenComponents()-1 do
        local c=driver:GetChildComponent(i)
        if weaponKindOf(c) then
            result[#result+1]=objectName(c).."@"..c:GetAttachSocketName():ToString()
        end
    end
    table.sort(result)
    return table.concat(result,"|")
end
local gripSuspendUntil=0
local iceSchedule={waiting=0,live={},generation=0}
local gripWasSuspended=false
local function poll()
    for key,state in pairs(states) do
        if not state.native:IsValid() or not state.driver:IsValid()
            or asset(state.native)~=state.assetName then
            restore(state)
            states[key]=nil
        end
    end
    for _,c in ipairs(FindAllOf("SkeletalMeshComponent") or {}) do
        local key=objectName(c)
        if not states[key] and supported(c) then
            local driver=c:GetAttachParent()
            if driver and driver:IsValid() and driver:IsA("/Script/Engine.SkeletalMeshComponent") then
                local preview=readObject(function() return c:GetOwner() end):match("^BP_PreviewAppearance_Hun_C ")~=nil
                local cleanup,guardHead=showNativeMaterials(driver,c,preview)
                local state={preview=preview,mainPass=driver.bRenderInMainPass,depthPass=driver.bRenderInDepthPass,native=c,driver=driver,assetName=asset(c),restoreMaterials=cleanup,guardHead=guardHead,
                    visible=driver:IsVisible(),tick=driver.VisibilityBasedAnimTickOption,
                    player=readObject(function() return c:GetOwner() end):match("^BP_Renewal_Hun_C ")~=nil}
                states[key]=state
                c:SetLeaderPoseComponent(nil,true,false)
                driver.VisibilityBasedAnimTickOption=0
                guardHiddenMesh(driver,"driver",not preview,false)
                print("[FeiXueWear] activated "..key.." owner="..readObject(function() return c:GetOwner() end).."\n")
            end
        end
    end
    for _,state in pairs(states) do
        if state.player then
            guardHiddenMesh(state.driver,"driver",true,true)
            if state.guardHead then state.guardHead() end
            if os.time() < gripSuspendUntil then
                gripWasSuspended=true
            else
                if gripWasSuspended then
                    gripWasSuspended=false
                    iceSchedule.waiting=0
                    iceSchedule.live={}
                    print("[FeiXueSchedule17] GRIP RESUMED\n")
                end
            local signature=weaponSignature(state.driver)
            if signature~=state.signature then
                pcall(inspectWeaponClasses,state.driver)
                if state.traceGrip then pcall(state.traceGrip,"before_attachment_restore") end
                if state.stopGrip then state.stopGrip() end
                if state.traceGrip then pcall(state.traceGrip,"after_attachment_restore") end
                state.signature=signature
                state.stopGrip,state.tickGrip,state.traceGrip=startGripPreview(state.driver,state.native)
                if state.traceGrip then pcall(state.traceGrip,"new_attachment") end
            end
            local traceNow=gripTraceUntil>=os.time() and state.lastGripTraceSecond~=os.time()
            if traceNow and state.traceGrip then pcall(state.traceGrip,"before_tick") end
            if state.tickGrip then state.tickGrip() end
            if traceNow and state.traceGrip then
                pcall(state.traceGrip,"after_tick")
                state.lastGripTraceSecond=os.time()
            end
            end -- TEST17 scheduling gate
        end
    end
end
local ultimateProbeTick
local ultimateAutoTick
local bellProbeTick
local bellAutoTick
local lastError
-- P1-Test08C-R2 BEGIN
local function P1SuspendLegacyCloth()
    for _, comp in ipairs(FindAllOf("SkeletalMeshComponent") or {}) do
        local ok, err = pcall(function()
            if not comp or not comp:IsValid() then return end
            local asset = comp:GetSkeletalMeshAsset()
            if not asset or not asset:IsValid() then return end
            if not asset:GetFullName():find("/Game/Mods/FeiXue/GameMaterialTest/FeiXue_Body_Appearance_R4.", 1, true) then return end
            local name = comp:GetFullName()
            if not name:find("BP_Renewal_Hun_C", 1, true) and not name:find("BP_PreviewAppearance_Hun_C", 1, true) then return end
            if not comp:IsClothingSimulationSuspended() then
                comp:SuspendClothingSimulation()
                print("[P1-Test08C] "..name.." suspended="..tostring(comp:IsClothingSimulationSuspended()).."\n")
            end
        end)
        if not ok then print("[P1-Test08C] ERROR: "..tostring(err).."\n") end
    end
end
-- P1-Test08C-R2 END
local function cycle()
    P1SuspendLegacyCloth()
    local ok,err=pcall(poll)
    if not ok and tostring(err)~=lastError then
        lastError=tostring(err)
        print("[FeiXueWear] retry "..lastError.."\n")
    elseif ok then lastError=nil end
    -- Model edition: ultimate automatic transformation disabled.
    -- Model edition: bell automatic restoration disabled.
    if bellProbeTick then bellProbeTick() end
    if ultimateProbeTick then
        local probeOk,probeErr=pcall(ultimateProbeTick)
        if not probeOk then print('[FeiXueUltimateProbe] tick error: '..tostring(probeErr)..'\n') end
    end
    ExecuteWithDelay(500,function() ExecuteInGameThread(cycle) end)
end
ExecuteWithDelay(1000,function() ExecuteInGameThread(cycle) end)

-- F6 tests the visible form while retaining the game's equipped outfit record.
local switchBusy=false
local phaseMeshes={
    "/Game/Mods/FeiXue/Cuff/NativeGarment/NativeTest/SK_NativeMotionTest.SK_NativeMotionTest",
    "/Game/Mods/FeiXue/Phase2/NativeGarment/NativeTest/SK_NativeMotionTest.SK_NativeMotionTest"
}
local function requireAsset(path)
    local obj=StaticFindObject(path)
    if not obj or not obj:IsValid() then
        local loaded,found,success=LoadAsset(path)
        print("[FeiXueSwitch] registry found="..tostring(found).." loaded="..tostring(success).." path="..path.."\n")
        obj=StaticFindObject(path)
        if not obj or not obj:IsValid() then
            local system=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
            assert(system and system:IsValid(),"KismetSystemLibrary unavailable")
            local softPath=system:MakeSoftObjectPath(path)
            print("[FeiXueSwitch] soft path created\n")
            local reference=system:Conv_SoftObjPathToSoftObjRef(softPath)
            print("[FeiXueSwitch] soft reference created\n")
            obj=system:LoadAsset_Blocking(reference)
            print("[FeiXueSwitch] direct result="..objectName(obj).."\n")
        end
    end
    assert(obj and obj:IsValid(),"asset unavailable: "..path)
    return obj
end
local function switchForm(requestedPhase)
    local selected,key
    for id,state in pairs(states) do
        if state.player and not state.preview and state.native:IsValid() and state.driver:IsValid()
            and asset(state.native)==state.assetName then
            assert(not selected,"multiple player outfits; switch aborted")
            selected,key=state,id
        end
    end
    if not selected then
        print("[FeiXueSwitch] Equip FeiXue Phase1 or Phase2 in the world first\n")
        return
    end
    local native=selected.native
    local original=native:GetSkeletalMeshAsset()
    local currentPhase=selected.assetName:find("/Phase2/",1,true) and 2 or 1
    local phase=requestedPhase or (3-currentPhase)
    assert(phase==1 or phase==2,"invalid target phase")
    if phase==currentPhase then return end
    local targetMesh=requireAsset(phaseMeshes[phase])
    -- Finish loading before touching the currently working appearance.
    for path in pairs(nativeMaterials) do
        requireAsset(phase==2 and (phase2Materials[path] or path) or path)
    end
    local changed=false
    local ok,err=pcall(function()
        restore(selected)
        states[key]=nil
        changed=true
        native:SetSkeletalMeshAsset(targetMesh)
        assert(asset(native):find(phaseMeshes[phase],1,true),"mesh readback failed")
        poll()
        assert(states[key] and states[key].assetName==asset(native),"appearance activation failed")
    end)
    if not ok then
        if changed and native:IsValid() then
            local rolled,rollbackError=pcall(function()
                if states[key] then restore(states[key]) end
                states[key]=nil
                native:SetSkeletalMeshAsset(original)
                poll()
            end)
            print("[FeiXueSwitch] rollback="..tostring(rolled).." "..tostring(rollbackError).."\n")
        end
        error(err)
    end
    print("[FeiXueSwitch] phase="..phase.." mesh and appearance verified\n")
end
-- Separate world-space performances. Blueprints own visuals/audio/lifespans;
-- this adapter only initializes them and commits the timed appearance change.
-- Bounded snapshots, plus one unplayed audio-component probe per session.
local vfxDiagnosticCount=0
local vfxAudioProbed=false
local function vfxDiagnostics(event)
    vfxDiagnosticCount=vfxDiagnosticCount+1
    if vfxDiagnosticCount>6 then return end
    local function value(label,fn)
        local ok,result=pcall(fn)
        print('[FeiXueVFXDiag] id='..event.id..' '..label..'='..(ok and tostring(result) or ('UNAVAILABLE '..tostring(result)))..'\n')
    end
    local function vec(v) return string.format('(%.3f,%.3f,%.3f)',v.X,v.Y,v.Z) end
    local function sound(label,s)
        value(label..'.object',function() return objectName(s) end)
        if not s or not s:IsValid() then return end
        for _,key in ipairs({'Duration','NumChannels','Volume','Pitch','SoundAssetCompressionType','bStreaming'}) do
            value(label..'.'..key,function()return s[key]end)
        end
        value(label..'.class',function()return objectName(s.SoundClassObject)end)
        if s.SoundClassObject and s.SoundClassObject:IsValid() then
            value(label..'.classVolume',function()return s.SoundClassObject.Properties.Volume end)
        end
    end
    local function snapshot(stage)
        value('stage',function()return stage end)
        value('controller',function()return objectName(event.actor)end)
        if not event.owner:IsValid() then return end
        if event.actor:IsValid() then
            value('controller.position',function()return vec(event.actor:K2_GetActorLocation())end)
            value('controller.age',function()return event.actor:GetGameTimeSinceCreation()end)
            value('buildupComponent',function()return objectName(event.actor.BuildupComponent)end)
            local c=event.actor.BuildupComponent
            if c and c:IsValid() then
                value('buildup.assetProperty',function()return objectName(c.Asset)end)
                value('buildup.assetFunction',function()return objectName(c:GetAsset())end)
                value('buildup.active',function()return c:IsActive()end)
                value('buildup.visible',function()return c:IsVisible()end)
                value('buildup.paused',function()return c:IsPaused()end)
                value('buildup.position',function()return vec(c:K2_GetComponentLocation())end)
            end
        end
        value('player.position',function()return vec(event.owner:K2_GetActorLocation())end)
        value('player.scale',function()return vec(event.owner:GetActorScale3D())end)
        value('player.capsuleHalfHeight',function()return event.owner.CapsuleComponent:GetScaledCapsuleHalfHeight()end)
        value('audio.listenerWithin1km',function()
            return StaticFindObject('/Script/Engine.Default__GameplayStatics'):AreAnyListenersWithinRange(
                event.owner,event.owner:K2_GetActorLocation(),100000)
        end)
        if stage=='immediate' and event.actor:IsValid() then
            if not vfxAudioProbed then
                vfxAudioProbed=true
                value('audio.createWithoutPlayback',function()
                    local wave
                    if objectName(event.actor):find('BP_FeiXue_Restore',1,true) then
                        wave=StaticFindObject('/Game/FeiXueVFX/Audio/Restore.Restore')
                    else wave=event.actor.SelectedVoice end
                    if not wave or not wave:IsValid() then return 'SKIPPED: sound unavailable' end
                    local c=StaticFindObject('/Script/Engine.Default__GameplayStatics'):
                        CreateSound2D(event.owner,wave,0,1,0,nil,false,false)
                    if not c or not c:IsValid() then return 'NO_AUDIO_COMPONENT' end
                    local name=objectName(c)
                    c:K2_DestroyComponent(event.owner)
                    return 'CREATED_AND_DESTROYED_UNPLAYED '..name
                end)
            end
            local sys=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
            for _,name in ipairs({'r.Substrate','r.Substrate.ProjectGBufferFormat','r.AllowStaticLighting','fx.Niagara','fx.Niagara.AllowRuntimeScalabilityChanges','au.DisableAudio','au.EnableAudioMixer'}) do
                value('cvar.'..name,function()return sys:GetConsoleVariableStringValue(name):ToString()end)
            end
            value('audio.listenerWithin100km',function()
                return StaticFindObject('/Script/Engine.Default__GameplayStatics'):AreAnyListenersWithinRange(
                    event.owner,event.owner:K2_GetActorLocation(),10000000)
            end)
            for _,name in ipairs({'NS_FeiXue_Buildup','NS_FeiXue_Burst','NS_FeiXue_Restore','NS_FeiXue_RingMist'})do
                value('loaded.'..name,function()return objectName(StaticFindObject('/Game/FeiXueVFX/Niagara/'..name..'.'..name))end)
            end
            value('selectedBell',function()sound('bell',event.actor.SelectedBell);return 'inspected'end)
            value('selectedVoice',function()sound('voice',event.actor.SelectedVoice);return 'inspected'end)
            for _,name in ipairs({'Restore','IceGrowth','IceBroken'}) do
                value(name,function()
                    sound(name,StaticFindObject('/Game/FeiXueVFX/Audio/'..name..'.'..name));return 'inspected'
                end)
            end
        end
        value('niagara.scan',function()
            local count=0
            for _,c in ipairs(FindAllOf('NiagaraComponent') or {}) do
                if c:IsValid() then
                    local ok,system=pcall(function()return c.Asset end)
                    if ok and objectName(system):find('/FeiXueVFX/',1,true) then
                        count=count+1
                        if count<=12 then
                            local tag='niagara.'..count
                            value(tag..'.object',function()return objectName(c)end)
                            value(tag..'.engineValid',function()
                                return StaticFindObject('/Script/Engine.Default__KismetSystemLibrary'):IsValid(c)
                            end)
                            value(tag..'.system',function()return objectName(system)end)
                            value(tag..'.position',function()return vec(c:K2_GetComponentLocation())end)
                            value(tag..'.active',function()return c:IsActive()end)
                            value(tag..'.activeProperty',function()return c.bIsActive end)
                            value(tag..'.visible',function()return c:IsVisible()end)
                            value(tag..'.visibleProperty',function()return c.bVisible end)
                            value(tag..'.paused',function()return c:IsPaused()end)
                        end
                    end
                end
            end
            return count
        end)
        value('ice.scan',function()
            local count=0
            for _,a in ipairs(FindAllOf('BP_FeiXue_IceEruption_C') or {}) do
                if a:IsValid() and count<6 then
                    count=count+1
                    local tag='ice.'..count
                    value(tag..'.object',function()return objectName(a)end)
                    value(tag..'.position',function()return vec(a:K2_GetActorLocation())end)
                    value(tag..'.age',function()return a:GetGameTimeSinceCreation()end)
                    value(tag..'.collision',function()return a:GetActorEnableCollision()end)
                    value(tag..'.meshes',function()
                        local root=a.RootComponent
                        local n=root:GetNumChildrenComponents()
                        for i=0,math.min(n-1,2) do
                            local c=root:GetChildComponent(i)
                            value(tag..'.mesh'..i,function()return objectName(c)end)
                            value(tag..'.material'..i,function()return objectName(c:GetMaterial(0))end)
                            value(tag..'.scale'..i,function()return vec(c:K2_GetComponentScale())end)
                        end
                        return n
                    end)
                end
            end
            return count
        end)
    end
    local function safeSnapshot(stage)
        local ok,err=pcall(snapshot,stage)
        if not ok then print('[FeiXueVFXDiag] snapshot error '..tostring(err)..'\n')end
    end
    safeSnapshot('immediate')
    for _,ms in ipairs({50,150,900,2200,4800,8000,12000})do
        ExecuteWithDelay(ms,function()ExecuteInGameThread(function()safeSnapshot('after_'..ms..'ms')end)end)
    end
end
-- F5 requires no ultimate and performs no loading, spawning, playback or setters.
local function vfxEnvironmentDiagnostic()
    local function field(label, fn)
        local ok,result=pcall(fn)
        print('[FeiXueVFXEnv] '..label..'='..(ok and tostring(result) or ('UNAVAILABLE '..tostring(result)))..'\n')
    end
    local function vec(v) return string.format('(%.3f,%.3f,%.3f)',v.X,v.Y,v.Z) end
    local sys=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
    field('version',function()return sys:GetEngineVersion():ToString()end)
    for _,name in ipairs({'r.Substrate','r.Substrate.ProjectGBufferFormat','r.AllowStaticLighting',
        'fx.Niagara','fx.Niagara.AllowRuntimeScalabilityChanges','au.DisableAudio','au.EnableAudioMixer'})do
        field('cvar.'..name,function()return sys:GetConsoleVariableStringValue(name):ToString()end)
    end
    local function component(tag,c)
        field(tag..'.object',function()return objectName(c)end)
        field(tag..'.activeProperty',function()return c.bIsActive end)
        field(tag..'.activeFunction',function()return c:IsActive()end)
        field(tag..'.visibleProperty',function()return c.bVisible end)
        field(tag..'.visibleFunction',function()return c:IsVisible()end)
        field(tag..'.position',function()return vec(c:K2_GetComponentLocation())end)
        field(tag..'.owner',function()return objectName(c:GetOwner())end)
    end
    for _,s in pairs(states)do
        if s.player and not s.preview and s.driver:IsValid() then
            local owner=s.driver:GetOwner()
            component('player.mesh',s.driver)
            component('player.capsule',owner.CapsuleComponent)
            field('listener',function()return StaticFindObject('/Script/Engine.Default__GameplayStatics'):
                AreAnyListenersWithinRange(owner,owner:K2_GetActorLocation(),10000000)end)
            break
        end
    end
    local active,inactive,custom,total=0,0,0,0
    for _,c in ipairs(FindAllOf('NiagaraComponent') or {})do
        if c:IsValid() then
            total=total+1
            local ok,a=pcall(function()return c.Asset end)
            local name=ok and objectName(a) or '<unreadable>'
            local isCustom=name:find('/FeiXueVFX/',1,true)
            local read,isActive=pcall(function()return c.bIsActive end)
            local tag
            if isCustom and custom<4 then custom=custom+1;tag='custom.'..custom
            elseif not isCustom and read and isActive and active<5 then active=active+1;tag='native.active.'..active
            elseif not isCustom and inactive<2 then inactive=inactive+1;tag='native.other.'..inactive end
            if tag then
                component(tag,c)
                field(tag..'.assetProperty',function()return name end)
                field(tag..'.assetFunction',function()return objectName(c:GetAsset())end)
            end
        end
    end
    field('niagara.total',function()return total end)
    field('audio.components',function()return #(FindAllOf('AudioComponent') or {})end)
    print('[FeiXueVFXEnv] END read-only capture\n')
end
;(function(...) end)(Key.F5,function()ExecuteInGameThread(function()
    local ok,err=pcall(vfxEnvironmentDiagnostic)
    if not ok then print('[FeiXueVFXEnv] ERROR '..tostring(err)..'\n')end
end)end)
print('[FeiXueVFXDiag] v4 legacy-material test; one unplayed audio probe; F5 remains read-only\n')

local vfx={pending={},serial=0,barrier=0,committed=0,running=false}
local function vfxLog(s) print('[FeiXueVFX] '..s..'\n') end
local function vfxPlayer()
    local found
    for _,s in pairs(states) do
        if s.player and not s.preview and s.native:IsValid() and s.driver:IsValid()
            and asset(s.native)==s.assetName then
            if found then return nil end
            found=s
        end
    end
    return found
end
local function vfxCancelPending(reason)
    vfx.barrier=vfx.serial
    vfxLog('pending switches cancelled: '..reason..'; existing visuals continue')
end
local function vfxTick()
    local remaining={}
    for _,event in ipairs(vfx.pending) do
        local keep=false
        local ok,err=pcall(function()
            if event.id<=vfx.barrier or event.id<=vfx.committed then return end
            if not event.actor:IsValid() or not event.owner:IsValid() then return end
            local s=vfxPlayer()
            if not s or objectName(s.driver:GetOwner())~=event.ownerName then return end
            if not event.native:IsValid() or objectName(s.native)~=event.nativeName then return end
            if event.health and event.health:IsValid() and event.health.Health.CurrentValue<=0 then return end
            local elapsed=event.actor:GetGameTimeSinceCreation()
            if elapsed<event.time then keep=true;return end
            if switchBusy then keep=true;return end
            -- Mark consumed before changing meshes, so callbacks cannot repeat it.
            vfx.committed=event.id
            switchBusy=true
            local done,why=pcall(switchForm,event.target)
            switchBusy=false
            if not done then error(why) end
            vfxLog('switch id='..event.id..' target='..event.target..' at='..elapsed)
        end)
        if not ok then vfxLog('switch error id='..event.id..' '..tostring(err)) end
        if keep then remaining[#remaining+1]=event end
    end
    vfx.pending=remaining
    if #remaining>0 then
        ExecuteWithDelay(50,function() ExecuteInGameThread(vfxTick) end)
    else vfx.running=false end
end
-- FeiXue Native Mist Test V11
-- Runtime-only material replacement.

local nativeMistPath =
    '/PBZVFXPack/VFX/A_Materials/Common/Blend_001/' ..
    'MI_FX_B1_Smoke_010_MT.MI_FX_B1_Smoke_010_MT'

local function mistMaterialProbe()
    local systemPath =
        '/Game/FeiXueVFX/Niagara/' ..
        'NS_FeiXue_Restore.NS_FeiXue_Restore'

    requireAsset(systemPath)

    local candidates = {}

    for _, r in ipairs(
        FindAllOf('NiagaraSpriteRendererProperties') or {}
    ) do
        if r:IsValid() then
            local name = objectName(r)

            if name:find(
                systemPath .. ':FrostMist', 1, true
            ) then
                candidates[#candidates + 1] = r
            end
        end
    end

    assert(
        #candidates == 1,
        'Expected one FrostMist renderer, found ' ..
        #candidates
    )

    local renderer = candidates[1]
    local original = objectName(renderer.Material)

    assert(
        original:find(
            '/Game/FeiXueVFX/Materials/M_FeiXue_FrostMist',
            1, true
        )
        or original:find(
            '/Niagara/DefaultAssets/DefaultSpriteMaterial',
            1, true
        )
        or original:find(
            '/Game/FeiXueVFX/MistTests/',
            1, true
        )
        or original:find(
            nativeMistPath, 1, true
        )
        or original:find('/Engine/Transient.FeiXueRestoreMist', 1, true),
        'Unexpected source material: ' .. original
    )

    print(
        '[FeiXueMistProbe] Loading native material: ' ..
        nativeMistPath .. '\n'
    )

    local material = requireAsset(nativeMistPath)

    assert(
        material and material:IsValid(),
        'Native smoke material unavailable'
    )

    -- Native Mist V2: use full texture UV.
    local oldX = renderer.SubImageSize.X
    local oldY = renderer.SubImageSize.Y

    print(
        '[FeiXueMistProbe] Original SubImageSize: ' ..
        tostring(oldX) .. ' x ' ..
        tostring(oldY) .. '\n'
    )

    renderer.SubImageSize.X = 1.0
    renderer.SubImageSize.Y = 1.0

    assert(
        renderer.SubImageSize.X == 1.0 and
        renderer.SubImageSize.Y == 1.0,
        'SubImageSize readback failed'
    )

    print(
        '[FeiXueMistProbe] SubImageSize: 1 x 1 VERIFIED\n'
    )

    -- Native Mist V3: independent dynamic material.
    -- Preserve the original native material as fallback.

    local nativeMaterial = material

    local ok, midOrError = pcall(function()

        local library = StaticFindObject(
            '/Script/Engine.Default__KismetMaterialLibrary'
        )

        assert(
            library and library:IsValid(),
            'KismetMaterialLibrary unavailable'
        )

        local worldContext = FindFirstOf('PlayerController')

        assert(
            worldContext and worldContext:IsValid(),
            'PlayerController unavailable'
        )

        local mid = library:CreateDynamicMaterialInstance(
            worldContext,
            nativeMaterial,
            FName('FeiXueRestoreMistV11'),
            0
        )

        assert(
            mid and mid:IsValid(),
            'Dynamic material creation failed'
        )

        mid:SetVectorParameterValue(
            FName('Main_Color_1'),
            {
                R = 0.85,
                G = 0.95,
                B = 1.0,
                A = 2.0
            }
        )

        local color = mid:K2_GetVectorParameterValue(
            FName('Main_Color_1')
        )

        assert(
            math.abs(color.R - 0.85) < 0.001 and
            math.abs(color.G - 0.95) < 0.001 and
            math.abs(color.B - 1.0) < 0.001 and
            math.abs(color.A - 2.0) < 0.001,
            'Main_Color_1 readback mismatch'
        )

        print(
            '[FeiXueMistProbe] V3 COLOR VERIFIED: ' ..
            tostring(color.R) .. ', ' ..
            tostring(color.G) .. ', ' ..
            tostring(color.B) .. ', ' ..
            tostring(color.A) .. '\n'
        )

        local parameter = FName('Emissive_Multiplier')

        local previousValue =
            mid:K2_GetScalarParameterValue(parameter)

        mid:SetScalarParameterValue(parameter, 5.0)

        -- V11: Native smoke texture density test.
        mid:SetScalarParameterValue(
            FName('Tex_Color_Pow'), 1.2
        )

        local texturePower =
            mid:K2_GetScalarParameterValue(
                FName('Tex_Color_Pow')
            )

        print(
            '[FeiXueMistProbe] V11 Tex_Color_Pow=' ..
            tostring(texturePower) .. '\n'
        )

        local currentValue =
            mid:K2_GetScalarParameterValue(parameter)

        assert(
            math.abs(currentValue - 5.0) < 0.001,
            'Emissive_Multiplier readback mismatch'
        )

        print(
            '[FeiXueMistProbe] V4 EMISSIVE VERIFIED: ' ..
            tostring(previousValue) .. ' -> ' ..
            tostring(currentValue) .. '\n'
        )

        return mid
    end)

    if ok then
        material = midOrError

        print(
            '[FeiXueMistProbe] V3 MID CREATED: ' ..
            objectName(material) .. '\n'
        )
    else
        material = nativeMaterial

        print(
            '[FeiXueMistProbe] V3 FAILED: ' ..
            tostring(midOrError) ..
            '; using V2 native material fallback\n'
        )
    end

    renderer.Material = material

    assert(
        objectName(renderer.Material) ==
        objectName(material),
        'Material assignment readback failed'
    )

    print(
        '[FeiXueMistProbe] NATIVE_SMOKE APPLIED' ..
        '\nRenderer: ' .. objectName(renderer) ..
        '\nPrevious: ' .. original ..
        '\nNew: ' .. objectName(material) ..
        '\nParticle attributes unchanged.\n'
    )
end

print(
    '[FeiXueMistProbe] Native Mist Test V11 ready\n'
)


-- Test 10A: bounded, read-only IceProbe diagnostics.
local function iceProbe10A()
    if true then return end -- Test 14: native material reference

    local prefix = '[FeiXueIceProbe10A] '

    local function log(message)
        print(prefix .. tostring(message) .. '\n')
    end

    local function value(label, fn)
        local ok, result = pcall(fn)

        if ok then
            log(label .. '=' .. tostring(result))
        else
            log(label .. '=UNAVAILABLE: ' .. tostring(result))
        end
    end

    local function vec(v)
        return string.format(
            '(%.2f, %.2f, %.2f)',
            v.X, v.Y, v.Z
        )
    end

    local function snapshot(ms)
        log('SNAPSHOT time=' .. ms .. 'ms')

        local actors = FindAllOf('BP_FeiXue_IceProbe_C')
        local count = 0

        if actors then
            for _, actor in ipairs(actors) do
                if actor and actor:IsValid() then
                    local name = objectName(actor)

                    if name:find('PersistentLevel.', 1, true)
                        and not name:find('Default__', 1, true)
                    then
                        count = count + 1

                        log('ACTOR=' .. name)

                        value('Actor.Location', function()
                            return vec(actor:K2_GetActorLocation())
                        end)

                        value('Actor.Scale', function()
                            return vec(actor:GetActorScale3D())
                        end)

                        value('Actor.Age', function()
                            return actor:GetGameTimeSinceCreation()
                        end)

                        value('Actor.Hidden', function()
                            return actor.bHidden
                        end)

                        local component = actor.ProbeCube

                        if component and component:IsValid() then
                            log('COMPONENT=' .. objectName(component))

                            -- Test 11: native material on one live cube.
                            local age = actor:GetGameTimeSinceCreation()

                            if age > 0.1 and age < 2.0
                                and objectName(component:GetMaterial(0)):find('BasicShapeMaterial', 1, true)
                            then
                                -- Test 11B: allow each new live cube.

                                local prefix = '[FeiXueIceProbe11B] '

                                local ok, err = pcall(function()

                                    print(prefix .. 'BEGIN\n')

                                    local old = objectName(
                                        component:GetMaterial(0)
                                    )

                                    print(prefix .. 'OLD=' .. old .. '\n')

                                    assert(
                                        old:find(
                                            'BasicShapeMaterial',
                                            1,
                                            true
                                        ),
                                        'Unexpected original material'
                                    )

                                    print(prefix .. 'LOAD BEGIN\n')

                                    local material = requireAsset(
                                        '/PBZVFXPack/VFX/BattleFX/HanSui/Assets/MT_FX_HanSui_Ice_102.MT_FX_HanSui_Ice_102'
                                    )

                                    assert(
                                        material and material:IsValid(),
                                        'Native material unavailable'
                                    )

                                    print(
                                        prefix .. 'LOAD OK=' ..
                                        objectName(material) .. '\n'
                                    )

                                    assert(
                                        actor:IsValid()
                                        and component:IsValid()
                                        and actor:GetGameTimeSinceCreation() > 0,
                                        'Actor no longer active'
                                    )

                                    print(prefix .. 'SET BEGIN\n')

                                    component:SetMaterial(0, material)

                                    print(prefix .. 'SET RETURNED\n')

                                    local current = objectName(
                                        component:GetMaterial(0)
                                    )

                                    assert(
                                        current == objectName(material),
                                        'Material readback mismatch'
                                    )

                                    print(
                                        prefix .. 'VERIFIED=' ..
                                        current .. '\n'
                                    )

                                end)

                                if not ok then
                                    print(
                                        prefix .. 'FAILED=' ..
                                        tostring(err) .. '\n'
                                    )
                                end
                            end


                            value('Cube.Mesh', function()
                                return objectName(component.StaticMesh)
                            end)

                            value('Cube.Material', function()
                                return objectName(component:GetMaterial(0))
                            end)

                            value('Cube.Location', function()
                                return vec(component:K2_GetComponentLocation())
                            end)

                            value('Cube.Scale', function()
                                return vec(component.RelativeScale3D)
                            end)

                            value('Cube.Visible', function()
                                return component.bVisible
                            end)

                            value('Cube.HiddenInGame', function()
                                return component.bHiddenInGame
                            end)
                        else
                            log('ProbeCube unavailable')
                        end
                    end
                end
            end
        end

        log('ACTOR_COUNT=' .. count)
    end

    log('BEGIN')

    for _, delay in ipairs({650, 800, 1000, 1500}) do
        local ms = delay

        ExecuteWithDelay(ms, function()
            ExecuteInGameThread(function()
                local ok, err = pcall(snapshot, ms)

                if not ok then
                    log('SNAPSHOT_FAILED=' .. tostring(err))
                end
            end)
        end)
    end
end

print('[FeiXueIceProbe10A] READY\n')
print('[FeiXueIceProbe11B] READY\n')

-- Test25C: validate actual renderer material
local function burstMistMaterialProbe()
    
    local systemPath =
        '/Game/FeiXueVFX/Niagara/' ..
        'NS_FeiXue_Burst.NS_FeiXue_Burst'

    requireAsset(systemPath)

    local candidates = {}

    for _, r in ipairs(
        FindAllOf('NiagaraSpriteRendererProperties') or {}
    ) do
        if r:IsValid() then
            local name = objectName(r)

            if name:find(
                systemPath .. ':BurstMist', 1, true
            ) then
                candidates[#candidates + 1] = r
            end
        end
    end

    assert(
        #candidates == 1,
        'Expected one BurstMist renderer, found ' ..
        #candidates
    )

    local renderer = candidates[1]
    local original = objectName(renderer.Material)
    if renderer.Material:IsValid() and original:find('/Engine/Transient.FeiXueBurstMistV11',1,true) then
        print('[FeiXueBurstMist] REUSE VERIFIED MID\n')
        return
    end

    assert(
        original:find(
            '/Game/FeiXueVFX/Materials/M_FeiXue_BurstMist',
            1, true
        )
        or original:find(
            '/Niagara/DefaultAssets/DefaultSpriteMaterial',
            1, true
        )
        or original:find(
            '/Game/FeiXueVFX/MistTests/',
            1, true
        )
        or original:find(
            nativeMistPath, 1, true
        )
        or original:find('/Engine/Transient.FeiXueBurstMist', 1, true),
        'Unexpected source material: ' .. original
    )

    print(
        '[FeiXueBurstMist] Loading native material: ' ..
        nativeMistPath .. '\n'
    )

    local material = requireAsset(nativeMistPath)

    assert(
        material and material:IsValid(),
        'Native smoke material unavailable'
    )

    -- Native Mist V2: use full texture UV.
    local oldX = renderer.SubImageSize.X
    local oldY = renderer.SubImageSize.Y

    print(
        '[FeiXueBurstMist] Original SubImageSize: ' ..
        tostring(oldX) .. ' x ' ..
        tostring(oldY) .. '\n'
    )

    renderer.SubImageSize.X = 1.0
    renderer.SubImageSize.Y = 1.0

    assert(
        renderer.SubImageSize.X == 1.0 and
        renderer.SubImageSize.Y == 1.0,
        'SubImageSize readback failed'
    )

    print(
        '[FeiXueBurstMist] SubImageSize: 1 x 1 VERIFIED\n'
    )

    -- Native Mist V3: independent dynamic material.
    -- Preserve the original native material as fallback.

    local nativeMaterial = material

    local ok, midOrError = pcall(function()

        local library = StaticFindObject(
            '/Script/Engine.Default__KismetMaterialLibrary'
        )

        assert(
            library and library:IsValid(),
            'KismetMaterialLibrary unavailable'
        )

        local worldContext = FindFirstOf('PlayerController')

        assert(
            worldContext and worldContext:IsValid(),
            'PlayerController unavailable'
        )

        local mid = library:CreateDynamicMaterialInstance(
            worldContext,
            nativeMaterial,
            FName('FeiXueBurstMistV11'),
            0
        )

        assert(
            mid and mid:IsValid(),
            'Dynamic material creation failed'
        )

        mid:SetVectorParameterValue(
            FName('Main_Color_1'),
            {
                R = 0.95,
                G = 0.98,
                B = 1.0,
                A = 0.65
            }
        )

        local color = mid:K2_GetVectorParameterValue(
            FName('Main_Color_1')
        )

        assert(
            math.abs(color.R - 0.95) < 0.001 and
            math.abs(color.G - 0.98) < 0.001 and
            math.abs(color.B - 1.0) < 0.001 and
            math.abs(color.A - 0.65) < 0.001,
            'Main_Color_1 readback mismatch'
        )

        print(
            '[FeiXueBurstMist] V3 COLOR VERIFIED: ' ..
            tostring(color.R) .. ', ' ..
            tostring(color.G) .. ', ' ..
            tostring(color.B) .. ', ' ..
            tostring(color.A) .. '\n'
        )

        local parameter = FName('Emissive_Multiplier')

        local previousValue =
            mid:K2_GetScalarParameterValue(parameter)

        mid:SetScalarParameterValue(parameter, 12.0)

        -- V11: Native smoke texture density test.
        mid:SetScalarParameterValue(
            FName('Tex_Color_Pow'), 2.2
        )

        local texturePower =
            mid:K2_GetScalarParameterValue(
                FName('Tex_Color_Pow')
            )

        print(
            '[FeiXueBurstMist] V11 Tex_Color_Pow=' ..
            tostring(texturePower) .. '\n'
        )

        local currentValue =
            mid:K2_GetScalarParameterValue(parameter)

        assert(
            math.abs(currentValue - 12.0) < 0.001,
            'Emissive_Multiplier readback mismatch'
        )

        print(
            '[FeiXueBurstMist] V4 EMISSIVE VERIFIED: ' ..
            tostring(previousValue) .. ' -> ' ..
            tostring(currentValue) .. '\n'
        )

        return mid
    end)

    if ok then
        material = midOrError

        print(
            '[FeiXueBurstMist] V3 MID CREATED: ' ..
            objectName(material) .. '\n'
        )
    else
        material = nativeMaterial

        print(
            '[FeiXueBurstMist] V3 FAILED: ' ..
            tostring(midOrError) ..
            '; using V2 native material fallback\n'
        )
    end

    if not ok then return end
    renderer.Material = material

    assert(
        objectName(renderer.Material) ==
        objectName(material),
        'Material assignment readback failed'
    )

    print(
        '[FeiXueBurstMist] NATIVE_SMOKE APPLIED' ..
        '\nRenderer: ' .. objectName(renderer) ..
        '\nPrevious: ' .. original ..
        '\nNew: ' .. objectName(material) ..
        '\nParticle attributes unchanged.\n'
    )
    
    print('[FeiXueBurstMist] TEST25E READY\n')
end

local function ringMistMaterialProbe(worldContext) local path="/PBZVFXPack/VFX/A_Materials/Common/Blend_001/MI_FX_B1_Smoke_010_MT.MI_FX_B1_Smoke_010_MT"; local system=requireAsset("/Game/FeiXueVFX/Niagara/NS_FeiXue_RingMist.NS_FeiXue_RingMist"); assert(system and system:IsValid(),"RingMist system unavailable"); local candidates={}; for _,r in ipairs(FindAllOf("NiagaraSpriteRendererProperties") or {}) do if r:IsValid() and objectName(r):find("/Game/FeiXueVFX/Niagara/NS_FeiXue_RingMist.",1,true) then candidates[#candidates+1]=r end end; assert(#candidates==1,"RingMist renderer count="..#candidates); local r=candidates[1]; if r.Material:IsValid() and objectName(r.Material):find("/Engine/Transient.FeiXueRingMist26I",1,true) then print("[FeiXueRingMist] REUSE MID\n"); return end; local native=requireAsset(path); assert(native and native:IsValid(),"Native RingMist unavailable"); local lib=StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"); assert(lib and lib:IsValid(),"Material library unavailable"); local mid=lib:CreateDynamicMaterialInstance(worldContext,native,FName("FeiXueRingMist26I"),0); assert(mid and mid:IsValid(),"MID creation failed"); mid:SetVectorParameterValue(FName("Main_Color_1"),{R=0.65,G=0.90,B=1.25,A=0.25}); local c=mid:K2_GetVectorParameterValue(FName("Main_Color_1")); print(string.format("[FeiXueRingMist] COLOR READBACK %.3f %.3f %.3f %.3f\n",c.R,c.G,c.B,c.A)); for _,v in ipairs({{"Emissive_Multiplier",4.0},{"Tex_Color_Pow",1.2}}) do local n=FName(v[1]); local old=mid:K2_GetScalarParameterValue(n); mid:SetScalarParameterValue(n,v[2]); print(string.format("[FeiXueRingMist] %s %.3f -> %.3f\n",v[1],old,mid:K2_GetScalarParameterValue(n))) end; r.Material=mid; assert(objectName(r.Material)==objectName(mid),"RingMist assignment failed"); print("[FeiXueRingMist] TEST26I APPLIED "..objectName(r.Material).."\n") end

local function buildupMistMaterialProbe(worldContext) local prefix="[FeiXueBuildupMist] "; local systemPath="/Game/FeiXueVFX/Niagara/NS_FeiXue_Buildup.NS_FeiXue_Buildup"; local system=requireAsset(systemPath); assert(system and system:IsValid(),"Buildup system unavailable"); local candidates={}; for _,r in ipairs(FindAllOf("NiagaraSpriteRendererProperties") or {}) do if r:IsValid() and objectName(r):find(systemPath..":FrostMist",1,true) then candidates[#candidates+1]=r end end; assert(#candidates==1,"FrostMist renderer count="..#candidates); local r=candidates[1]; if r.Material:IsValid() and objectName(r.Material):find("/Engine/Transient.FeiXueBuildupMist27A",1,true) then print(prefix.."REUSE MID\n"); return end; local native=requireAsset(nativeMistPath); assert(native and native:IsValid(),"Native smoke material unavailable"); local lib=StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"); assert(lib and lib:IsValid(),"Material library unavailable"); local mid=lib:CreateDynamicMaterialInstance(worldContext,native,FName("FeiXueBuildupMist27A"),0); assert(mid and mid:IsValid(),"MID creation failed"); mid:SetVectorParameterValue(FName("Main_Color_1"),{R=0.85,G=0.95,B=1.0,A=2.0}); local c=mid:K2_GetVectorParameterValue(FName("Main_Color_1")); assert(math.abs(c.R-0.85)<0.001 and math.abs(c.G-0.95)<0.001 and math.abs(c.B-1.0)<0.001 and math.abs(c.A-2.0)<0.001,"Color readback failed"); print(string.format(prefix.."COLOR READBACK %.3f %.3f %.3f %.3f\n",c.R,c.G,c.B,c.A)); for _,v in ipairs({{"Emissive_Multiplier",5.0},{"Tex_Color_Pow",1.2}}) do local n=FName(v[1]); mid:SetScalarParameterValue(n,v[2]); local actual=mid:K2_GetScalarParameterValue(n); assert(math.abs(actual-v[2])<0.001,"Scalar readback failed: "..v[1]); print(string.format(prefix.."%s VERIFIED %.3f\n",v[1],actual)) end; r.SubImageSize.X=1.0; r.SubImageSize.Y=1.0; assert(r.SubImageSize.X==1.0 and r.SubImageSize.Y==1.0,"SubImageSize readback failed"); r.Material=mid; assert(objectName(r.Material)==objectName(mid),"MID assignment failed"); print(prefix.."TEST27A APPLIED "..objectName(r.Material).."\n") end
local function vfxStart(kind,health)
    local s=vfxPlayer()
    if not s then return end
    local owner=s.driver:GetOwner()
    local phase=s.assetName:find('/Phase2/',1,true) and 2 or 1
    -- A bell invalidates older scheduled appearance changes, not their visuals.
    if kind=='restore' then vfxCancelPending('bell interaction') end
    if kind=='restore' and phase==1 then return end
    local target=kind=='restore' and 1 or (3-phase)
    if kind=="ultimate" then
        gripSuspendUntil=math.max(gripSuspendUntil,os.time()+12)
        iceSchedule.generation=iceSchedule.generation+1
        iceSchedule.waiting=iceSchedule.waiting+1
        print("[FeiXueSchedule17] GRIP SUSPENDED 12s\n")
    end
    local actor
    local ok,err=pcall(function()
        local bp=kind=='restore' and 'BP_FeiXue_Restore' or 'BP_FeiXue_Transformation'
        local class=requireAsset('/Game/FeiXueVFX/Blueprints/'..bp..'.'..bp..'_C')
        if kind~='restore' then
            local buildupOk,buildupErr=pcall(buildupMistMaterialProbe,owner); if not buildupOk then print("[FeiXueBuildupMist] FAILED "..tostring(buildupErr).."\n") end
            local burstOk,burstErr=pcall(burstMistMaterialProbe)
            if not burstOk then print('[FeiXueBurstMist] FAILED '..tostring(burstErr)..'\n') end
            local ringOk,ringErr=pcall(ringMistMaterialProbe,owner); if not ringOk then print("[FeiXueRingMist] FAILED "..tostring(ringErr).."\n") end
        end
        if kind=='restore' then
            local probeOk,probeErr=pcall(mistMaterialProbe)
            if not probeOk then print('[FeiXueMistProbe] FAILED '..tostring(probeErr)..'\n') end
        end
        local gameplay=StaticFindObject('/Script/Engine.Default__GameplayStatics')
        local mathlib=StaticFindObject('/Script/Engine.Default__KismetMathLibrary')
        assert(gameplay and gameplay:IsValid() and mathlib and mathlib:IsValid(),'spawn libraries unavailable')
        local center=owner:K2_GetActorLocation()
        local capsule=owner.CapsuleComponent
        assert(capsule and capsule:IsValid(),'player capsule unavailable')
        local feet={X=center.X,Y=center.Y,Z=center.Z-capsule:GetScaledCapsuleHalfHeight()}
        local rotation=owner:K2_GetActorRotation()
        local spawnYaw = rotation.Yaw + (kind == "ultimate" and 90.0 or 0.0)

        -- V7: shift Restore toward the camera.
        -- Preserve height, rotation and particle settings.

        if kind == 'restore' then
            local ok, err = pcall(function()

                local pc = FindFirstOf('PlayerController')

                assert(
                    pc and pc:IsValid(),
                    'PlayerController unavailable'
                )

                local camera = pc.PlayerCameraManager

                assert(
                    camera and camera:IsValid(),
                    'CameraManager unavailable'
                )

                local cam = camera:GetCameraLocation()

                local dx = cam.X - feet.X
                local dy = cam.Y - feet.Y

                local length = math.sqrt(
                    dx * dx + dy * dy
                )

                assert(
                    length > 0.01,
                    'Invalid camera direction'
                )

                local offset = 100.0

                local oldX = feet.X
                local oldY = feet.Y

                feet.X = oldX + dx / length * offset + 40.0
                feet.Y = oldY + dy / length * offset

                print(
                    '[FeiXueMistProbe] V11 CAMERA OFFSET: ' ..
                    tostring(oldX) .. ', ' ..
                    tostring(oldY) .. ' -> ' ..
                    tostring(feet.X) .. ', ' ..
                    tostring(feet.Y) ..
                    '; offset=100cm; worldX=+40cm; Z unchanged\n'
                )
            end)

            if not ok then
                print(
                    '[FeiXueMistProbe] V11 OFFSET FAILED: ' ..
                    tostring(err) .. '\n'
                )
            end
        end

        if kind == 'restore' then
            spawnYaw = 0.0

            print(
                '[FeiXueMistProbe] V6 ROTATION: playerYaw=' ..
                tostring(rotation.Yaw) ..
                '; restoreYaw=0\n'
            )
        end

        local transform=mathlib:MakeTransform(
            feet,
            {Pitch=0,Yaw=spawnYaw,Roll=0},
            {X=1,Y=1,Z=1}
        )
        -- AlwaysSpawn=1, MultiplyWithRoot=1. Initialize exposed fields BEFORE BeginPlay.
        actor=gameplay:BeginDeferredActorSpawnFromClass(owner,class,transform,1,owner,1)
        assert(actor and actor:IsValid(),'deferred spawn failed')
        if kind~='restore' then actor.CurrentPhase=phase;actor.RandomizeVoice=true end
        gameplay:FinishSpawningActor(actor,transform,1)
        assert(actor:IsValid(),'actor invalid after BeginPlay')

        -- Test 12: attach transformation to player.
        if kind == 'ultimate' then
            local followOk, followErr = pcall(function()

                local attached = actor:K2_AttachToActor(
                    owner,
                    FName("None"),
                    1,
                    1,
                    1,
                    false
                )

                print(
                    '[FeiXueFollow12] ATTACHED=' ..
                    tostring(attached) .. '\n'
                )

            end)

            if not followOk then
                print(
                    '[FeiXueFollow12] FAILED=' ..
                    tostring(followErr) .. '\n'
                )
            end
        end

        local delay
        if kind=='restore' then delay=actor.TransformTime
        else delay=0.8 end
        assert(type(delay)=='number' and delay==delay and delay>0 and delay<30,'invalid selected TransformTime')
        vfx.serial=vfx.serial+1
        local event={id=vfx.serial,actor=actor,owner=owner,ownerName=objectName(owner),native=s.native,
            nativeName=objectName(s.native),target=target,time=delay,health=health}
        vfx.pending[#vfx.pending+1]=event
        if kind == 'ultimate' then
            local probeOk, probeErr = pcall(iceProbe10A)
            if not probeOk then
                print('[FeiXueIceProbe10A] FAILED ' .. tostring(probeErr) .. '\n')
            end
        end
        local diagOk,diagErr=true,nil
        if kind~='ultimate' then
            diagOk,diagErr=pcall(vfxDiagnostics,event)
        else
            print('[FeiXueTest7] Ultimate diagnostics disabled\n')
        end
        if not diagOk then vfxLog('diagnostic error '..tostring(diagErr)) end
        vfxLog('start id='..event.id..' kind='..kind..' current='..phase..' target='..target
            ..' delay='..delay..' voice='..(kind=='restore' and '-' or tostring(actor.VoiceIndex))
            ..string.format(' position=(%.2f,%.2f,%.2f)',feet.X,feet.Y,feet.Z))
        if not vfx.running then
            vfx.running=true
            ExecuteWithDelay(50,function() ExecuteInGameThread(vfxTick) end)
        end
    end)
    if not ok then
        -- Keep the accepted gameplay working if a new VFX asset cannot load.
        -- Do not leave a half-created controller with a pending Blueprint timeline.
        if actor and actor:IsValid() then pcall(function() actor:K2_DestroyActor() end) end
        vfxLog('VFX FAILED; immediate form fallback: '..tostring(err))
        vfxCancelPending('VFX initialization failure')
        switchForm(target)
    end
end
vfxLog('world-space Blueprint integration; overlapping performances; game-time switch scheduling')

;(function(...) end)(Key.F6,function()
    ExecuteInGameThread(function()
        if switchBusy then return end
        switchBusy=true
        vfxCancelPending('manual F6')
        local ok,err=pcall(switchForm)
        if not ok then print("[FeiXueSwitch] failed: "..tostring(err).."\n") end
        ExecuteWithDelay(1000,function() ExecuteInGameThread(function() switchBusy=false end) end)
    end)
end)
print("[FeiXueSwitch] F6 ready; runtime form test v3 direct soft loading\n")

-- Common resource signal verified in ultimate-attributes-three-casts.log.
-- Count depletion triggers once; replenishment and first observations do not.
local ultimateAuto={}
local function ultimateAutoLog(message)
    print('[FeiXueUltimateAuto] '..message..'\n')
end
local function ultimateAutoReset()
    ultimateAuto={}
end
ultimateAutoTick=function()
    local ok,err=pcall(function()
        local selected
        for _,state in pairs(states) do
            if state.player and not state.preview and state.driver:IsValid() and state.native:IsValid()
                and asset(state.native)==state.assetName then
                if selected then ultimateAutoReset(); return end
                selected=state
            end
        end
        if not selected then ultimateAutoReset(); return end
        local owner=objectName(selected.driver:GetOwner())
        if ultimateAuto.owner~=owner then ultimateAutoReset(); ultimateAuto.owner=owner end
        if not ultimateAuto.attrs or not ultimateAuto.attrs:IsValid() then
            ultimateAuto.count=nil
            if ultimateAuto.nextDiscovery and os.time()<ultimateAuto.nextDiscovery then return end
            ultimateAuto.nextDiscovery=os.time()+2
            local path=owner:match('^%S+%s+(.+)$') or owner
            local found
            for _,candidate in ipairs(FindAllOf('BasicAttributeSet') or {}) do
                if candidate:IsValid() and objectName(candidate):find(path..'.',1,true) then
                    if found then error('multiple player attribute sets') end
                    found=candidate
                end
            end
            ultimateAuto.attrs=found
            if not found then return end
            ultimateAutoLog('bound '..objectName(found))
        end
        local attrs=ultimateAuto.attrs
        local count=attrs.UltimateChargeCount.CurrentValue
        local maximum=attrs.UltimateChargeCount_Max.CurrentValue
        local health=attrs.Health.CurrentValue
        assert(type(count)=='number' and count==count and count>=0 and count%1==0,'invalid ultimate count')
        assert(type(maximum)=='number' and count<=maximum,'invalid ultimate maximum')
        assert(type(health)=='number' and health==health,'invalid player health')
        local now=os.time()
        if health<=0 then ultimateAuto.count=nil; ultimateAuto.seen=nil; return end
        local previous=ultimateAuto.count
        local continuous=ultimateAuto.seen and now-ultimateAuto.seen<=2 and maximum==ultimateAuto.maximum
        -- Commit observation before switching: retries/appearance rebuilds cannot
        -- count the same energy spend twice, even if asset loading fails.
        ultimateAuto.count=count; ultimateAuto.maximum=maximum; ultimateAuto.seen=now
        if previous==nil or not continuous then
            ultimateAutoLog('baseline count='..count)
            return
        end
        if count==previous then return end
        ultimateAutoLog('resource '..previous..' -> '..count)
        if previous-count~=1 then return end
        if switchBusy then
            ultimateAutoLog('spend skipped: manual switch in progress')
            return
        end
        switchBusy=true
        local switched,problem=pcall(vfxStart,'ultimate',attrs)
        switchBusy=false
        if not switched then error('switch failed: '..tostring(problem)) end
        ultimateAutoLog('spend processed; performance requested')
    end)
    if not ok then
        local message=tostring(err)
        if ultimateAuto.lastError~=message then ultimateAutoLog('STOP/RETRY '..message) end
        ultimateAuto.lastError=message
        ultimateAuto.count=nil
    end
end
print('[FeiXueUltimateAuto] disabled in Model edition\n')


-- Verified combination: player InteractingActor + new DoInteractTime + the
-- bell's own CharacterInteractAnim playing on the player. Proximity is ignored.
local bellAuto={}
local function bellAutoLog(s) print('[FeiXueBellAuto] '..s..'\n') end
bellAutoTick=function()
    local ok,err=pcall(function()
        local selected
        for _,state in pairs(states) do
            if state.player and not state.preview and state.driver:IsValid() and state.native:IsValid()
                and asset(state.native)==state.assetName then
                if selected then bellAuto={};return end
                selected=state
            end
        end
        if not selected then bellAuto={};return end
        local owner=objectName(selected.driver:GetOwner())
        if bellAuto.owner~=owner then bellAuto={owner=owner} end
        if not bellAuto.component or not bellAuto.component:IsValid() then
            if bellAuto.retry and os.time()<bellAuto.retry then return end
            bellAuto.retry=os.time()+2
            local path=owner:match('^%S+%s+(.+)$') or owner
            local found
            for _,c in ipairs(FindAllOf('PBZInteractComponent') or {}) do
                if c:IsValid() and objectName(c):find(path..'.',1,true) then
                    assert(not found,'ambiguous player interaction component');found=c
                end
            end
            bellAuto.component=found;bellAuto.initialized=false;bellAuto.pending=nil
            if not found then return end
        end
        local c=bellAuto.component
        local stamp=c.DoInteractTime
        assert(type(stamp)=='number' and stamp==stamp,'invalid interaction timestamp')
        local actor=c.InteractingActor
        local name=actor and actor:IsValid() and objectName(actor) or '<none>'
        local now=os.time()
        if not bellAuto.initialized or (bellAuto.seen and now-bellAuto.seen>2) then
            bellAuto.initialized=true;bellAuto.stamp=stamp;bellAuto.name=name
            bellAuto.seen=now;bellAuto.pending=nil;return
        end
        bellAuto.seen=now
        if stamp~=bellAuto.stamp or name~=bellAuto.name then
            bellAuto.stamp=stamp;bellAuto.name=name;bellAuto.pending=nil
            if name~='<none>' then
                -- Discover only on an interaction transition, never poll every bell.
                for _,bell in ipairs(FindAllOf('MelodiousBell') or {}) do
                    if bell:IsValid() and objectName(bell)==name then
                        bellAuto.pending={actor=bell,name=name,stamp=stamp,deadline=now+3}
                        break
                    end
                end
            end
        end
        local pending=bellAuto.pending
        if not pending then return end
        if now>pending.deadline or name~=pending.name or stamp~=pending.stamp then bellAuto.pending=nil;return end
        local expected=pending.actor.CharacterInteractAnim
        local anim=selected.driver:GetAnimInstance()
        if not expected or not expected:IsValid() or not anim or not anim:IsValid() then return end
        local current=anim:GetCurrentActiveMontage()
        if not current or not current:IsValid() or objectName(current)~=objectName(expected) then return end
        if switchBusy then return end
        -- Consume before appearance rebuild, including the already-Phase1 case.
        bellAuto.pending=nil
        switchBusy=true
        local success,problem=pcall(vfxStart,'restore',ultimateAuto.attrs)
        switchBusy=false
        if not success then error(problem) end
        bellAutoLog('interaction confirmed; restoration requested')
    end)
    if not ok then
        local message=tostring(err)
        if bellAuto.error~=message then bellAutoLog('error='..message) end
        bellAuto.error=message;bellAuto.pending=nil
    end
end
print('[FeiXueBellAuto] disabled in Model edition\n')


-- Read-only bell discovery. No delegate binding or speculative gameplay calls.
local bellCapture={active=false}
local function bellLog(s) print('[FeiXueBellProbe] '..s..'\n') end
local function bellRead(fn)
    local ok,value=pcall(fn)
    if not ok then return '<unreadable>' end
    if value==nil then return '<nil>' end
    return tostring(value)
end
local function bellObject(fn)
    local ok,value=pcall(fn)
    if not ok or not value or not value:IsValid() then return '<none>' end
    return objectName(value)
end
local function bellSelected()
    local result
    for _,state in pairs(states) do
        if state.player and not state.preview and state.driver:IsValid() and state.native:IsValid()
            and asset(state.native)==state.assetName then
            assert(not result,'multiple players');result=state
        end
    end
    assert(result,'equip FeiXue in the world first')
    return result
end
local function bellCaptureBegin()
    bellCapture={active=false,last={},seen={},deadline=os.time()+90}
    local ok,err=pcall(function()
        local state=bellSelected()
        bellCapture.owner=objectName(state.driver:GetOwner())
        local path=bellCapture.owner:match('^%S+%s+(.+)$') or bellCapture.owner
        bellCapture.components={}
        for _,obj in ipairs(FindAllOf('PBZInteractComponent') or {}) do
            if obj:IsValid() and objectName(obj):find(path..'.',1,true) then
                bellCapture.components[#bellCapture.components+1]=obj
                bellLog('COMPONENT '..objectName(obj))
            end
        end
        bellCapture.managers={}
        for _,obj in ipairs(FindAllOf('BellManager') or {}) do
            if obj:IsValid() and not objectName(obj):find('Default__',1,true) then
                bellCapture.managers[#bellCapture.managers+1]=obj
            end
        end
        bellCapture.bells={}
        for _,obj in ipairs(FindAllOf('MelodiousBell') or {}) do
            if obj:IsValid() and not objectName(obj):find('Default__',1,true) then bellCapture.bells[objectName(obj)]=obj end
        end
        assert(#bellCapture.components>0,'player interaction component not found')
        bellCapture.active=true
        bellLog('BEGIN duration=90s owner='..bellCapture.owner..' components='..#bellCapture.components..' managers='..#bellCapture.managers)
    end)
    if not ok then bellLog('STOP discovery='..tostring(err)) end
end
bellProbeTick=function()
    if not bellCapture.active then return end
    if os.time()>=bellCapture.deadline then bellCapture.active=false;bellLog('END');return end
    local ok,err=pcall(function()
        local state=bellSelected()
        assert(objectName(state.driver:GetOwner())==bellCapture.owner,'player changed')
        local function changed(key,text)
            if bellCapture.last[key]~=text then
                bellCapture.last[key]=text
                bellLog('time='..os.date('%H:%M:%S')..' '..key..' '..text)
            end
        end
        changed('MONTAGE',bellObject(function() return state.driver:GetAnimInstance():GetCurrentActiveMontage() end))
        for i,c in ipairs(bellCapture.components) do
            assert(c:IsValid(),'interaction component invalid')
            local current=bellObject(function() return c.CurrentInteractActor end)
            local interacting=bellObject(function() return c.InteractingActor end)
            changed('INTERACT'..i,'target='..current..' interacting='..interacting..' time='..bellRead(function() return c.DoInteractTime end))
            for _,name in ipairs({current,interacting}) do
                local b=bellCapture.bells[name]
                if b then bellCapture.seen[name]=b end
            end
        end
        for name,b in pairs(bellCapture.seen) do
            if b:IsValid() then
                changed('BELL '..name,'id='..bellRead(function() return b.BellID:ToString() end)
                    ..' active='..bellRead(function() return b.bActive end)
                    ..' ui='..bellRead(function() return b.IsActiveUI end)
                    ..' ringSound='..bellRead(function() return b.bPlayedRingSound end)
                    ..' animation='..bellObject(function() return b.CharacterInteractAnim end))
            end
        end
        for i,m in ipairs(bellCapture.managers) do
            if m:IsValid() then
                changed('MANAGER'..i,'recent='..bellRead(function() return m.RecentlyInteractedBellID:ToString() end)
                    ..' save='..bellRead(function() return m.SaveBellID:ToString() end)
                    ..' triggerOnly='..bellRead(function() return m.bSavedFromTriggerBoxOnly end))
            end
        end
    end)
    if not ok then bellCapture.active=false;bellLog('STOP '..tostring(err)) end
end
print('[FeiXueBellProbe] F8 bell + resource capture ready; read-only\n')


-- Candidate attribute capture only. No gameplay calls, resource writes or switching.
-- Shares the existing 500 ms game-thread cycle; discovery runs once per F8.
local probeActive=false
local probeSession=0
local probeDeadline=0
local probePlayer=nil
local probeSets={}
local probeMontage=nil
local probeFields={'UltimateChargeCount','UltimateChargeCount_Max','UltimateCharge','UltimateCharge_Max'}
local function probeLog(s)
    print('[FeiXueUltimateProbe] session='..probeSession..' '..s..'\n')
end
local function probeSelected()
    local selected
    for _,state in pairs(states) do
        if state.player and not state.preview and state.driver:IsValid()
            and state.native:IsValid() and asset(state.native)==state.assetName then
            assert(not selected,'multiple player components')
            selected=state
        end
    end
    assert(selected,'equip FeiXue in the world before recording')
    return selected
end
ultimateProbeTick=function()
    if not probeActive then return end
    if os.time()>=probeDeadline then
        probeActive=false; probeLog('END duration_limit=90s'); return
    end
    local ok,err=pcall(function()
        local state=probeSelected()
        assert(objectName(state.driver:GetOwner())==probePlayer,'player changed; restart F8')
        local anim=state.driver:GetAnimInstance()
        assert(anim and anim:IsValid(),'animation instance unavailable')
        local montage=objectName(anim:GetCurrentActiveMontage())
        local changed=montage~=probeMontage
        if changed then probeLog('time='..os.date('%H:%M:%S')..' montage='..montage); probeMontage=montage end
        local readable=0
        for _,record in ipairs(probeSets) do
            if not record.failed then
                local good,problem=pcall(function()
                    assert(record.obj:IsValid(),'attribute object invalid')
                    local current={}
                    local parts={}
                    local different=changed or not record.last
                    for _,field in ipairs(probeFields) do
                        local data=record.obj[field]
                        local value,base=data.CurrentValue,data.BaseValue
                        assert(type(value)=='number' and value==value and type(base)=='number',field..' unreadable')
                        current[field]=value
                        if record.last and value~=record.last[field] then different=true end
                        parts[#parts+1]=string.format('%s=%g base=%g',field,value,base)
                    end
                    if different then
                        local delta=record.last and current.UltimateChargeCount-record.last.UltimateChargeCount or 0
                        probeLog('ATTRIBUTE time='..os.date('%H:%M:%S')..' id='..record.id..' playerOwned='..tostring(record.owned)..' baseline='..tostring(not record.last)..' countDelta='..delta..' '..table.concat(parts,' ')..' montage='..montage)
                    end
                    record.last=current
                    readable=readable+1
                end)
                if not good then record.failed=true; probeLog('ATTRIBUTE_ERROR id='..record.id..' error='..tostring(problem)) end
            end
        end
        assert(readable>0,'no readable candidate attributes; do not spend energy for this capture')
    end)
    if not ok then probeActive=false; probeLog('STOP error='..tostring(err)) end
end
;(function(...) end)(Key.F8,function()
    ExecuteInGameThread(function()
        probeActive=false; probeSession=probeSession+1; probeSets={}; probeMontage=nil
        local ok,err=pcall(function()
            local state=probeSelected()
            probePlayer=objectName(state.driver:GetOwner())
            local playerPath=probePlayer:match('^%S+%s+(.+)$') or probePlayer
            local all,owned={},{}
            for _,obj in ipairs(FindAllOf('BasicAttributeSet') or {}) do
                if obj:IsValid() then
                    local name=objectName(obj)
                    if not name:find('Default__',1,true) then
                        local record={obj=obj,name=name,owned=name:find(playerPath..'.',1,true)~=nil}
                        all[#all+1]=record
                        if record.owned then owned[#owned+1]=record end
                    end
                end
            end
            -- If ownership cannot be established, record bounded candidates with
            -- explicit unverified ownership; never treat them as player signals.
            probeSets=#owned>0 and owned or all
            assert(#probeSets>0,'no BasicAttributeSet found')
            assert(#probeSets<=64,'too many unowned candidates; refusing broad polling')
            probeLog('BEGIN time='..os.date('%Y-%m-%d %H:%M:%S')..' duration=90s player='..probePlayer..' total='..#all..' owned='..#owned)
            for i,record in ipairs(probeSets) do
                record.id=i
                probeLog('CANDIDATE id='..i..' playerOwned='..tostring(record.owned)..' object='..record.name)
            end
            probeDeadline=os.time()+90; probeActive=true
            bellCaptureBegin()
        if bellProbeTick then bellProbeTick() end
        ultimateProbeTick()
        end)
        if not ok then probeActive=false; probeLog('STOP discovery='..tostring(err)) end
    end)
end)
print('[FeiXueUltimateProbe] v4 F8 ready; candidate BasicAttributeSet values; read-only 90s\n')

-- F7 only: capture the original player mesh even when no FeiXue state exists.
local function gripReferenceSnapshot()
    local prefix="[FeiXueGripReference] mark="..gripTraceMark.." "
    local function vec(v) return string.format("(%.5f,%.5f,%.5f)",v.X,v.Y,v.Z) end
    local function rot(v) return string.format("(%.5f,%.5f,%.5f)",v.Pitch,v.Yaw,v.Roll) end
    local function field(label,getter)
        local ok,value=pcall(getter)
        print(prefix..label.."="..(ok and tostring(value) or "<error:"..tostring(value)..">").."\n")
    end
    local drivers={}
    for _,c in ipairs(FindAllOf("SkeletalMeshComponent") or {}) do
        if objectName(c):match("%.CharacterMesh0$")
            and readObject(function() return c:GetOwner() end):match("^BP_Renewal_Hun_C ") then
            drivers[#drivers+1]=c
        end
    end
    assert(#drivers==1,"expected one world player driver, found "..#drivers)
    local driver=drivers[1]
    local function captureMesh(mesh,label,boneNames)
        field(label..".component",function() return objectName(mesh) end)
        field(label..".asset",function() return objectName(mesh:GetSkeletalMeshAsset()) end)
        field(label..".componentPos",function() return vec(mesh:K2_GetComponentLocation()) end)
        field(label..".componentRot",function() return rot(mesh:K2_GetComponentRotation()) end)
        field(label..".componentScale",function() return vec(mesh:K2_GetComponentScale()) end)
        for _,name in ipairs(boneNames) do
            field(label..".bone."..name,function()
                local bone=FName(name)
                local index=mesh:GetBoneIndex(bone)
                if index<0 then return "MISSING" end
                return "index="..index.." pos="..vec(mesh:GetSocketLocation(bone)).." rot="..rot(mesh:GetSocketRotation(bone))
            end)
        end
    end
    local sourceBones={}
    local targetBones={}
    for _,side in ipairs({"l","r"}) do
        for _,stem in ipairs({"upperarm_","lowerarm_","lowerarm_twist_01_","lowerarm_twist_02_","hand_","thumb_01_","thumb_02_","thumb_03_","middle_01_","middle_02_","middle_03_"}) do
            sourceBones[#sourceBones+1]=stem..side
        end
        for _,stem in ipairs({"腕_","腕捩_","腕捩1_","腕捩2_","腕捩3_","ひじ_","手捩_","手捩1_","手捩2_","手捩3_","手首_","親指０_","親指１_","親指２_","中指１_","中指２_","中指３_"}) do
            targetBones[#targetBones+1]=stem..side:upper()
        end
    end
    captureMesh(driver,"source",sourceBones)
    field("source.montage",function() return objectName(driver:GetAnimInstance():GetCurrentActiveMontage()) end)
    local targetsFound=0
    for _,state in pairs(states) do
        if state.player and not state.preview and state.native:IsValid() and objectName(state.driver)==objectName(driver) then
            targetsFound=targetsFound+1
            captureMesh(state.native,"target"..targetsFound,targetBones)
        end
    end
    field("targetCount",function() return targetsFound end)
    for i=0,driver:GetNumChildrenComponents()-1 do
        local root=driver:GetChildComponent(i)
        if weaponKindOf(root) then
            local label="weapon"..i
            field(label..".root",function() return objectName(root) end)
            field(label..".socket",function() return root:GetAttachSocketName():ToString() end)
            field(label..".rootWorldPos",function() return vec(root:K2_GetComponentLocation()) end)
            field(label..".rootWorldRot",function() return rot(root:K2_GetComponentRotation()) end)
            field(label..".rootLocalPos",function() return vec(root.RelativeLocation) end)
            field(label..".rootLocalRot",function() return rot(root.RelativeRotation) end)
            field(label..".rootWorldScale",function() return vec(root:K2_GetComponentScale()) end)
            for j=0,root:GetNumChildrenComponents()-1 do
                local mesh=root:GetChildComponent(j)
                if objectName(mesh):match("%.Weapon Mesh$") then
                    field(label..".mesh",function() return objectName(mesh) end)
                    field(label..".meshAsset",function() return objectName(mesh:GetSkeletalMeshAsset()) end)
                    field(label..".meshWorldPos",function() return vec(mesh:K2_GetComponentLocation()) end)
                    field(label..".meshWorldRot",function() return rot(mesh:K2_GetComponentRotation()) end)
                    field(label..".meshLocalPos",function() return vec(mesh.RelativeLocation) end)
                    field(label..".meshLocalRot",function() return rot(mesh.RelativeRotation) end)
                    field(label..".meshWorldScale",function() return vec(mesh:K2_GetComponentScale()) end)
                end
            end
        end
    end
    print(prefix.."END\n")
end

;(function(...) end)(Key.F7,function()
    ExecuteInGameThread(function()
        gripTraceMark=gripTraceMark+1
        gripTraceUntil=os.time()+90
        local refOk,refErr=pcall(gripReferenceSnapshot)
        if not refOk then print("[FeiXueGripReference] failed "..tostring(refErr).."\n") end
        print("[FeiXueGripTrace] MARK "..gripTraceMark.." capture_window=90s time="..os.date("%H:%M:%S").."\n")
        for _,state in pairs(states) do
            if state.player and not state.preview and state.traceGrip then
                local ok,err=pcall(state.traceGrip,"manual_marker")
                if not ok then print("[FeiXueGripTrace] snapshot failed "..tostring(err).."\n") end
            end
        end
    end)
end)
print("[FeiXueGripTrace] F7 ready; read-only snapshots; 90s window; F6/F8 unchanged\n")

-- TEST20B event-driven scheduling
if false then -- Model edition: no VFX lifecycle hooks
    local function capture(param,event)
        if os.time() >= gripSuspendUntil then return end
        local ok,err=pcall(function()
            local actor=param:get()
            if not actor or not actor:IsValid() then return end
            local name=actor:GetFullName()
            if not name:find("BP_FeiXue_IceEruption_Backup_Test20B_C ",1,true) then return end
            if event=="BEGIN" then
                if not iceSchedule.live[name] then
                    iceSchedule.live[name]=true
                    iceSchedule.waiting=math.max(0,iceSchedule.waiting-1)
                end
                print("[FeiXueSchedule20B] BEGIN "..name.."\n")
                local posOK,posErr=pcall(function() local loc=actor:K2_GetActorLocation(); print(string.format("[FeiXueRingPosition] %s %s X=%.3f Y=%.3f Z=%.3f\n",event,name,loc.X,loc.Y,loc.Z)) end); if not posOK then print("[FeiXueRingPosition] ERROR "..tostring(posErr).."\n") end
            elseif iceSchedule.live[name] then
                iceSchedule.live[name]=nil
                print("[FeiXueSchedule20B] END "..name.."\n")
                local posOK,posErr=pcall(function() local loc=actor:K2_GetActorLocation(); print(string.format("[FeiXueRingPosition] %s %s X=%.3f Y=%.3f Z=%.3f\n",event,name,loc.X,loc.Y,loc.Z)) end); if not posOK then print("[FeiXueRingPosition] ERROR "..tostring(posErr).."\n") end
                if iceSchedule.waiting==0 and next(iceSchedule.live)==nil then
                    local generation=iceSchedule.generation
                    ExecuteWithDelay(50,function()
                        ExecuteInGameThread(function()
                            if generation~=iceSchedule.generation then return end
                            if iceSchedule.waiting~=0 or next(iceSchedule.live)~=nil then return end
                            if gripSuspendUntil==0 then return end
                            gripSuspendUntil=0
                            print("[FeiXueSchedule23] EVENT RESUME - existing poll cycle\n")
                            -- TEST23: resume through existing poll cycle only
                        end)
                    end)
                end
            end
        end)
        if not ok then print("[FeiXueSchedule20B] ERROR "..tostring(err).."\n") end
    end
    RegisterBeginPlayPostHook(function(param) capture(param,"BEGIN") end)
    RegisterEndPlayPostHook(function(param) capture(param,"END") end)
    print("[FeiXueSchedule20B] READY\n")
end
-- END TEST20B

local FeiXueAudio06B_List = {{name="Feixue_Phase1_01",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase1_01__________.SFX_FeiXue_Feixue_Phase1_01__________"},{name="Feixue_Phase1_02",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase1_02__________.SFX_FeiXue_Feixue_Phase1_02__________"},{name="Feixue_Phase1_03",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase1_03__________.SFX_FeiXue_Feixue_Phase1_03__________"},{name="Feixue_Phase2_01",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase2_01__________.SFX_FeiXue_Feixue_Phase2_01__________"},{name="Feixue_Phase2_02",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase2_02__________.SFX_FeiXue_Feixue_Phase2_02__________"},{name="Feixue_Phase2_03",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase2_03__________.SFX_FeiXue_Feixue_Phase2_03__________"},{name="FeiXue_Phase1_Bell",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_FeiXue_Phase1_Bell________.SFX_FeiXue_FeiXue_Phase1_Bell________"},{name="FeiXue_Phase2_Bell",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_FeiXue_Phase2_Bell________.SFX_FeiXue_FeiXue_Phase2_Bell________"},{name="IceGrowth",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_IceGrowth_________________.SFX_FeiXue_IceGrowth_________________"},{name="IceBroken",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_IceBroken_________________.SFX_FeiXue_IceBroken_________________"},{name="Restore",path="/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Restore___________________.SFX_FeiXue_Restore___________________"}} local FeiXueAudio06B_Index = 1 ;(function(...) end)(Key.F8,function() ExecuteInGameThread(function() local ok,err=pcall(function() local item=FeiXueAudio06B_List[FeiXueAudio06B_Index]; print(string.format("[FeiXueAudio06B] TEST %02d/11 %s\n",FeiXueAudio06B_Index,item.name)); FeiXueAudio06B_Index=FeiXueAudio06B_Index%#FeiXueAudio06B_List+1; local sub=FindFirstOf("PBZSoundFXSubsystem"); assert(sub and sub:IsValid(),"Subsystem unavailable"); local pc=FindFirstOf("PlayerController"); assert(pc and pc:IsValid(),"PlayerController unavailable"); local pawn=pc.Pawn; assert(pawn and pawn:IsValid(),"Pawn unavailable"); local loc=pawn:K2_GetActorLocation(); local event=requireAsset(item.path); assert(event and event:IsValid(),"Audio event unavailable"); local component={}; local id=sub:PBZPostEventAtLocation(event,loc,component,nil,{Pitch=0,Yaw=0,Roll=0},0.0,1.0); print("[FeiXueAudio06B] "..item.name.." PLAYING ID "..tostring(id).."\n") end); if not ok then print("[FeiXueAudio06B] ERROR "..tostring(err).."\n") end end) end)

;(function(...) end)(Key.F9,function() ExecuteInGameThread(function() local ok,err=pcall(function() print("[FeiXueAudioNativeF9] BEGIN\n"); local sub=FindFirstOf("PBZSoundFXSubsystem"); assert(sub and sub:IsValid(),"Subsystem unavailable"); local pc=FindFirstOf("PlayerController"); assert(pc and pc:IsValid(),"PlayerController unavailable"); local pawn=pc.Pawn; assert(pawn and pawn:IsValid(),"Pawn unavailable"); local loc=pawn:K2_GetActorLocation(); print(string.format("[FeiXueAudioNativeF9] LOCATION %.2f %.2f %.2f\n",loc.X,loc.Y,loc.Z)); local event=requireAsset("/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_Combat_Hun_ShaQi_TanLang_Fireball.SFX_Combat_Hun_ShaQi_TanLang_Fireball"); assert(event and event:IsValid(),"Audio event unavailable"); local component={}; print("[FeiXueAudioNativeF9] CALL AT LOCATION\n"); local id=sub:PBZPostEventAtLocation(event,loc,component,nil,{Pitch=0,Yaw=0,Roll=0},0.0,1.0); print("[FeiXueAudioNativeF9] PLAYING ID "..tostring(id).."\n"); print("[FeiXueAudioNativeF9] END\n") end); if not ok then print("[FeiXueAudioNativeF9] ERROR "..tostring(err).."\n") end end) end)


-- FEIXUE_AUDIO_BRIDGE_30A
if false then -- Model edition: no audio initialization or hooks
local audioPaths = {
    ["Feixue_Phase1_01"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase1_01__________.SFX_FeiXue_Feixue_Phase1_01__________",
    ["Feixue_Phase1_02"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase1_02__________.SFX_FeiXue_Feixue_Phase1_02__________",
    ["Feixue_Phase1_03"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase1_03__________.SFX_FeiXue_Feixue_Phase1_03__________",
    ["Feixue_Phase2_01"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase2_01__________.SFX_FeiXue_Feixue_Phase2_01__________",
    ["Feixue_Phase2_02"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase2_02__________.SFX_FeiXue_Feixue_Phase2_02__________",
    ["Feixue_Phase2_03"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Feixue_Phase2_03__________.SFX_FeiXue_Feixue_Phase2_03__________",
    ["FeiXue_Phase1_Bell"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_FeiXue_Phase1_Bell________.SFX_FeiXue_FeiXue_Phase1_Bell________",
    ["FeiXue_Phase2_Bell"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_FeiXue_Phase2_Bell________.SFX_FeiXue_FeiXue_Phase2_Bell________",
    ["IceGrowth"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_IceGrowth_________________.SFX_FeiXue_IceGrowth_________________",
    ["IceBroken"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_IceBroken_________________.SFX_FeiXue_IceBroken_________________",
    ["Restore"] = "/Game/Wwise/Events/ShaQi_TanLang/TanLang/SFX_FeiXue_Restore___________________.SFX_FeiXue_Restore___________________",
}
local audioCache = {}
local registered = {}
local function log(message)
    print("[FeiXueAudio30A] "..message.."\n")
end
local function preloadAudio()
    local count = 0
    for name,path in pairs(audioPaths) do
        log("PRELOAD BEGIN "..name)
        local event = requireAsset(path)
        assert(event and event:IsValid(),"Preload failed: "..name)
        audioCache[name] = event
        count = count + 1
        log("PRELOAD OK "..name)
    end
    assert(count == 11,"Expected 11 cached events")
    log("PRELOAD COMPLETE 11/11")
end
local function playAudio(name,loc)
    log("DISPATCH "..name)
    local event = audioCache[name]
    local valid,alive=pcall(function() return event and event:IsValid() end)
    if not valid or not alive then
        log("CACHE INVALID "..name)
        audioCache[name]=nil
        log("RELOAD BEGIN "..name)
        event=requireAsset(audioPaths[name])
        assert(event and event:IsValid(),"Reload failed: "..name)
        audioCache[name]=event
        log("RELOAD OK "..name)
    end
    log("FIND SUBSYSTEM BEGIN")
    local sub = FindFirstOf("PBZSoundFXSubsystem")
    assert(sub and sub:IsValid(),"Audio subsystem unavailable")
    log("FIND SUBSYSTEM OK")
    local component = {}
    log("WWISE CALL BEGIN "..name)
    local id = sub:PBZPostEventAtLocation(event,loc,component,nil,{Pitch=0,Yaw=0,Roll=0},0.0,1.0)
    log("PLAY "..name.." ID="..tostring(id))
    log("VOLUME PROBE BEGIN "..name)
    local vok,verr=pcall(function()
        local found=nil
        for k,v in pairs(component) do
            log("COMPONENT OUT KEY="..tostring(k).." TYPE="..type(v))
            local valid,isValid=pcall(function() return v:IsValid() end)
            if valid and isValid then
                local nok,fullName=pcall(function() return v:GetFullName() end)
                if nok then
                    log("COMPONENT OUT OBJECT="..tostring(fullName))
                    if tostring(fullName):find("AkComponent",1,true) then found=v end
                end
            end
        end
        if not found then log("VOLUME SKIPPED - NO VALID AKCOMPONENT"); return end
        local volume=2.0
        if name:find("_Bell",1,true) then volume=12.0
        elseif name:find("Feixue_Phase",1,true) then volume=6.0
        elseif name=="IceGrowth" or name=="IceBroken" then volume=4.0 end
        log("SET BUS VOLUME BEGIN "..name.." "..tostring(volume))
        found:SetOutputBusVolume(volume)
        log("SET BUS VOLUME RETURNED "..name.." "..tostring(volume))
    end)
    if not vok then log("VOLUME ERROR "..tostring(verr)) end
end
local function phaseOf(actor)
    local phase = tonumber(actor.CurrentPhase)
    assert(phase == 1 or phase == 2,"Invalid CurrentPhase: "..tostring(phase))
    return phase
end
local specs = {
    {"BP_FeiXue_Transformation","Signal_PlayBell",function(a) return "FeiXue_Phase"..phaseOf(a).."_Bell" end},
    {"BP_FeiXue_Transformation","Signal_PlayVoice",function(a) local i=tonumber(a.VoiceIndex); assert(i and i>=0 and i<=2 and i%1==0,"Invalid VoiceIndex: "..tostring(i)); return string.format("Feixue_Phase%d_%02d",phaseOf(a),i+1) end},
    {"BP_FeiXue_IceEruption_Backup_Test20B","Signal_PlayIceGrowth",function(a) return "IceGrowth" end},
    {"BP_FeiXue_IceEruption_Backup_Test20B","Signal_PlayIceBroken",function(a) return "IceBroken" end},
    {"BP_FeiXue_Restore","Signal_PlayRestore",function(a) return "Restore" end},
}
local function installHook(spec)
    local bp,signal,resolve = spec[1],spec[2],spec[3]
    local path = "/Game/FeiXueVFX/Blueprints/"..bp.."."..bp.."_C:"..signal
    if registered[path] then return end
    local ok,err = pcall(function()
        RegisterHook(path,function(context)
            local success,message = pcall(function()
                log("SIGNAL "..signal)
                local actor = context:get()
                assert(actor and actor:IsValid(),"Invalid signal actor")
                local name = resolve(actor)
                log("RESOLVED "..name)
                log("LOCATION BEGIN")
                local p = actor:K2_GetActorLocation()
                local loc = {X=p.X,Y=p.Y,Z=p.Z}
                log("LOCATION OK")
                ExecuteWithDelay(20,function()
                    ExecuteInGameThread(function()
                        local played,why = pcall(playAudio,name,loc)
                        if not played then log("PLAY ERROR "..tostring(why)) end
                    end)
                end)
                log("QUEUED "..name)
            end)
            if not success then log("SIGNAL ERROR "..signal.." "..tostring(message)) end
            log("HOOK EXIT "..signal)
        end)
    end)
    if ok then registered[path]=true; log("HOOK OK "..path)
    else log("HOOK FAILED "..path.." "..tostring(err)) end
end
local function installAll()
    local ok,err = pcall(function()
        assert(type(ExecuteWithDelay)=="function","ExecuteWithDelay unavailable")
        preloadAudio()
        for _,spec in ipairs(specs) do
            local bp = spec[1]
            pcall(function() requireAsset("/Game/FeiXueVFX/Blueprints/"..bp.."."..bp.."_C") end)
            installHook(spec)
        end
        local count = 0
        for _ in pairs(registered) do count=count+1 end
        log("HOOKS REGISTERED "..count.."/5")
    end)
    if not ok then log("INIT ERROR "..tostring(err)) end
end
local autoInitDone=false
local autoInitAttempts=0
local function scheduleAudioInit(delay)
    ExecuteWithDelay(delay,function()
        ExecuteInGameThread(function()
            if autoInitDone then return end
            local ok,err=pcall(function()
                local sub=FindFirstOf("PBZSoundFXSubsystem")
                local pc=FindFirstOf("PlayerController")
                if not sub or not sub:IsValid() or not pc or not pc:IsValid() then scheduleAudioInit(1000); return end
                local pawn=pc.Pawn
                if not pawn or not pawn:IsValid() then scheduleAudioInit(1000); return end
                autoInitAttempts=autoInitAttempts+1
                log("AUTO INIT BEGIN attempt="..autoInitAttempts)
                installAll()
                local count=0
                for _ in pairs(registered) do count=count+1 end
                if count==5 then
                    autoInitDone=true
                    log("AUTO INIT SUCCESS - 5/5 HOOKS - NO F7 REQUIRED")
                else
                    log("AUTO INIT INCOMPLETE - RETRY")
                    scheduleAudioInit(3000)
                end
            end)
            if not ok then log("AUTO INIT ERROR "..tostring(err)); scheduleAudioInit(3000) end
        end)
    end)
end
scheduleAudioInit(1000)
log("BRIDGE READY - AUTOMATIC INITIALIZATION SCHEDULED")
end
-- END FEIXUE_AUDIO_BRIDGE_30A
