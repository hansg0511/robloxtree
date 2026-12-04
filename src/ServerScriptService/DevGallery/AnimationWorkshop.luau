-- Command Bar utility, explicitly invoked in Studio EDIT mode.
-- Select an R15 rig, then require this module and call Equip.
-- No runtime scripts, gameplay equip events or asset purchases.
local RunService=game:GetService("RunService")
local Selection=game:GetService("Selection")
local Workshop={}
local SCALE={Dagger=0.34,Axe=0.44,Battlehammer=0.44}
local OWNER="DevAnimationWorkshop"
local function selectedRig()
	local selected=Selection:Get()
	assert(#selected==1,"Select exactly one R15 rig model in Explorer")
	local rig=selected[1]
	assert(rig:IsA("Model") and rig:IsDescendantOf(workspace),"Select the rig Model in Workspace")
	local humanoid=rig:FindFirstChildOfClass("Humanoid")
	assert(humanoid and humanoid.RigType==Enum.HumanoidRigType.R15,"Use a standard R15 rig")
	return rig
end
local function checkEdit()
	assert(RunService:IsStudio() and not RunService:IsRunning(),"Stop playtesting before using AnimationWorkshop")
end
local function clear(rig)
	-- The Blender-compatible grip is a direct child of RightHand.
	local hand=rig:FindFirstChild("RightHand")
	local joint=hand and hand:FindFirstChild("WorkshopGrip")
	if joint and joint:GetAttribute(OWNER)==true then joint:Destroy() end
	for _,child in ipairs(rig:GetChildren()) do
		if child:GetAttribute(OWNER)==true then child:Destroy() end
	end
end
function Workshop.Clear()
	checkEdit()
	clear(selectedRig())
end
function Workshop.Equip(class,stage,species,multiplier)
	checkEdit()
	class=class or "Dagger";stage=stage or 3;species=species or "Candybark";multiplier=multiplier or 1
	assert(SCALE[class],"Use Dagger, Axe or Battlehammer")
	assert(type(stage)=="number" and stage%1==0 and stage>=1 and stage<=6,"Stage must be 1 through 6")
	assert(type(multiplier)=="number" and multiplier>=0.75 and multiplier<=2.5,"Scale must be 0.75 to 2.5")
	local rig=selectedRig()
	local sides=if class=="Dagger" then {"Right","Left"} else {"Right"}
	for _,side in ipairs(sides) do
		local hand=rig:FindFirstChild(side.."Hand")
		assert(hand and hand:IsA("BasePart") and hand:FindFirstChild(side.."GripAttachment"),"Missing R15 hand/grip attachment: "..side)
	end
	-- Fresh module instance avoids stale class proportions after Rojo sync.
	local builder=script.Parent.ModularWeaponStudy:Clone()
	builder.Parent=script.Parent
	local built,template=pcall(function()
		return require(builder).BuildPreviewWeapon(class,stage,species)
	end)
	builder:Destroy()
	if not built then error(template,2) end
	local grip=template:GetAttribute("AuthoredGripFrame")
	assert(typeof(grip)=="CFrame","Missing authored grip")
	-- Match the approved WeaponTestArena grip exactly.
	local shaft=Vector3.new(0,0,-1)
	local down=Vector3.new(0,-1,0)
	local palm=CFrame.Angles(math.rad(20),0,0)*CFrame.fromMatrix(Vector3.zero,down,shaft,down:Cross(shaft))
	local rotation=if class=="Dagger" then palm*CFrame.Angles(0,math.pi,0) else palm
	local group=Instance.new("Model")
	group.Name="AnimationWorkshopWeapons";group:SetAttribute(OWNER,true)
	local hammerHandle,hammerJoint
	local ok,err=pcall(function()
		local handle=Instance.new("Part")
		handle.Name="Handle";handle.Size=Vector3.new(0.12,0.12,0.12);handle.Transparency=1
		handle.CFrame=grip;handle.Anchored=true;handle.Parent=template
		template.PrimaryPart=handle
		template:ScaleTo(SCALE[class]*multiplier)
		if class=="Battlehammer" then
			local shaftPart=template:FindFirstChild("Shaft",true)
			print(("[AnimationWorkshop] Hammer authored shaft end %.2f · head center %.2f · measured scaled shaft Y %s"):format(
				template:GetAttribute("AuthoredShaftEndY") or -1,
				template:GetAttribute("AuthoredHeadCenterY") or -1,
				if shaftPart and shaftPart:IsA("BasePart") then ("%.2f studs"):format(shaftPart.Size.Y) else "unavailable"))
		end
		for _,side in ipairs(sides) do
			local hand=rig:FindFirstChild(side.."Hand")
			local socket=hand:FindFirstChild(side.."GripAttachment")
			local weapon=template:Clone()
			weapon.Name=side..class
			weapon.Parent=group
			local anchor=weapon.PrimaryPart
			local offset=CFrame.new(socket.Position)*rotation
			if class=="Battlehammer" then
				-- Match the arena's upper right-hand grip exactly. The
				-- left hand is authored freely against the lower shaft.
				local gripLength=(template:GetAttribute("AuthoredGripLength") or 3.10)*SCALE[class]*multiplier
				-- Raise the hammer along its own shaft without altering
				-- the authored distance between the two palms.
				offset=offset*CFrame.new(0,-0.28*gripLength,0)
				local guide=Instance.new("Attachment")
				guide.Name="WorkshopLeftGripTarget"
				guide.Position=Vector3.new(0,-0.44*gripLength,0)
				guide.Parent=anchor
			end
			weapon:PivotTo(hand.CFrame*offset)
			for _,part in ipairs(weapon:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide=false;part.CanQuery=false;part.CanTouch=false;part.Massless=true
					if part~=anchor then
						local weld=Instance.new("WeldConstraint");weld.Part0=anchor;weld.Part1=part;weld.Parent=anchor
					end
					part.Anchored=false
				elseif part:IsA("ParticleEmitter") or part:IsA("PointLight") or part:IsA("Trail") then
					part.Enabled=false
				end
			end
			-- Give the battlehammer a real animated child of RightHand.
			-- C0 is the palm pivot, C1 is the same socket in Handle space.
			-- C0*C1^-1 is exactly the previous rigid hand-to-handle offset.
			-- Keep the existing WorkshopGrip name for older bake utilities.
			local joint=if class=="Battlehammer" then Instance.new("Motor6D") else Instance.new("Weld")
			joint.Name="WorkshopGrip";joint.Part0=hand;joint.Part1=anchor
			if class=="Battlehammer" then
				joint.C0=socket.CFrame
				joint.C1=offset:ToObjectSpace(socket.CFrame)
				joint.Transform=CFrame.identity
				assert((joint.C0*joint.C1:Inverse()).Position:FuzzyEq(offset.Position,0.0001),"Hammer rest grip moved")
				hammerHandle,hammerJoint=anchor,joint
				-- Selectable authoring proxy; visible mesh parts stay welded.
				anchor.Size=Vector3.new(0.45,0.45,0.45)
				anchor.Transparency=0.35
				anchor.Color=Color3.fromRGB(255,185,45)
				anchor.CanQuery=true -- Clip Editor viewport picking must see the animated part.
				anchor.Locked=false
				anchor.RootPriority=-127
				anchor:SetAttribute(OWNER,true)
				joint:SetAttribute(OWNER,true)
			else
				joint.C0=offset;joint.C1=CFrame.identity
			end
			joint.Parent=anchor
		end
	end)
	template:Destroy()
	if not ok then group:Destroy();error(err,2) end
	clear(rig)
	group.Parent=rig
	if hammerHandle then
		-- Flat rig part and parent-side Motor6D: the Blender exporter
		-- expects a directly traversable joint from Part0 to Part1.
		hammerHandle.Parent=rig
		hammerJoint.Parent=hammerJoint.Part0
		assert(rig:FindFirstChild("Handle")==hammerHandle,"Duplicate Handle on authoring rig")
		print("[AnimationWorkshop] Blender grip ready: Rig.RightHand.WorkshopGrip -> Rig.Handle (Motor6D)")
	end
	Selection:Set({rig})
	print(("[AnimationWorkshop] %s · %s · stage %d · %.2fx. Open Clip Editor on selected rig."):format(species,class,stage,multiplier))
	return group
end
-- Create a new editable clip without overwriting the user's original.
function Workshop.ImportDaggerCombo()
	checkEdit()
	local rig=selectedRig()
	local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
	assert(saves,"Save an animation on this rig first")
	local link=rig:FindFirstChild("AnimSaves")
	local folder=if link and link:IsA("ObjectValue") then link.Value else saves:FindFirstChild(rig.Name)
	assert(folder and folder:IsDescendantOf(saves),"Cannot resolve rig animation saves")
	local sequence=require(game.ReplicatedStorage.Shared.DevAuthoredDaggerCombo).BuildSequence()
	if folder:FindFirstChild(sequence.Name) then
		sequence:Destroy()
		error("Refined clip already exists; rename it before importing another copy")
	end
	sequence.Parent=folder
	print("[AnimationWorkshop] Imported "..sequence.Name.." into "..folder:GetFullName().."; reopen Animation Editor")
	return sequence
end
-- Import the impact revision as a separate clip. The current rig's
-- ObjectValue is authoritative even if its folder is hidden in Explorer.
function Workshop.ImportDaggerImpact()
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Cannot resolve rig animation saves; save a clip first")
	local source=game.ReplicatedStorage.Shared.DevDaggerImpactCombo
	local sequence=require(source:Clone()).BuildSequence()
	if folder:FindFirstChild(sequence.Name) then
		sequence:Destroy()
		error("Impact clip already exists; rename it before importing another copy")
	end
	sequence.Parent=folder
	print("[AnimationWorkshop] Imported "..sequence.Name.." into "..folder:GetFullName().."; reopen Clip Editor")
	return sequence
end
function Workshop.ImportAxeAttacks(requestedKind)
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Save an animation on this rig first")
	local A=require(game.ReplicatedStorage.Shared.DevAxeAttacks:Clone())
	assert(requestedKind==nil or A.Specs[requestedKind],"Use Normal or Special")
	local kinds=if requestedKind then {requestedKind} else {"Special","Normal"}
	for _,kind in ipairs(kinds) do
		local spec=A.Specs[kind]
		local override=nil
		if not game.ReplicatedStorage.Shared:FindFirstChild(spec.Source) then
			override=folder:FindFirstChild(spec.Name)
		end
		local ok,clip=pcall(A.BuildSequence,kind,override)
		if not ok then
			warn("[AnimationWorkshop] Skipped "..kind..": "..tostring(clip))
		elseif folder:FindFirstChild(clip.Name) then
			warn("[AnimationWorkshop] Existing clip retained: "..clip.Name);clip:Destroy()
		else
			clip.Parent=folder;print("[AnimationWorkshop] Imported "..clip.Name)
		end
	end
end
-- Select a saved clip only after checking that it contains real poses.
-- The editor's empty Automatic Save is not a valid animation export.
function Workshop.SelectHammerIdle()
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Save your named hammer_idle clip in Animation Editor first")
	local valid={}
	for _,clip in ipairs(folder:GetDescendants()) do
		if clip:IsA("KeyframeSequence") then
			local complete=false
			for _,key in ipairs(clip:GetKeyframes()) do
				local right,left=false,false
				for _,pose in ipairs(key:GetDescendants()) do
					if pose:IsA("Pose") then
						if pose.Name=="RightUpperArm" then right=true end
						if pose.Name=="LeftUpperArm" then left=true end
					end
				end
				if right and left then complete=true;break end
			end
			print(("[AnimationWorkshop] %s · %d keyframes · two-arm pose %s"):format(clip.Name,#clip:GetKeyframes(),tostring(complete)))
			if complete and string.lower(clip.Name)=="hammer_idle" then table.insert(valid,clip) end
		end
	end
	assert(#valid==1,"Expected exactly one named hammer_idle with both arms keyed; save the posed frame and retry")
	Selection:Set({valid[1]})
	print("[AnimationWorkshop] Valid hammer_idle selected. Save to File and overwrite assets/animations/hammer/hammer_idle.rbxm")
	return valid[1]
end
-- Seed both attack clips from the approved idle, not the retired IK.
-- Only the endpoints are authored here; the animator owns the motion.
function Workshop.ImportHammerAttacks()
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Save an animation on this rig first")
	local shared=game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	local source=shared and shared:FindFirstChild("DevHammerIdleSource")
	local original=source and (if source:IsA("KeyframeSequence") then source else source:FindFirstChildWhichIsA("KeyframeSequence",true))
	assert(original,"Missing synced DevHammerIdleSource; check Rojo")
	local keys=original:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	local idle
	for _,key in ipairs(keys) do
		local right,left=false,false
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") then
				if pose.Name=="RightUpperArm" then right=true end
				if pose.Name=="LeftUpperArm" then left=true end
			end
		end
		if right and left then idle=key;break end
	end
	assert(idle,"Idle master has no complete two-arm pose")
	for _,spec in ipairs({{Name="hammer_normal",Duration=1.10},{Name="hammer_special",Duration=1.50}}) do
		if folder:FindFirstChild(spec.Name) then
			warn("[AnimationWorkshop] Existing clip retained: "..spec.Name)
			continue
		end
		local clip=original:Clone()
		clip.Name=spec.Name
		clip.Loop=false
		clip.Priority=Enum.AnimationPriority.Action
		for _,key in ipairs(clip:GetKeyframes()) do key:Destroy() end
		for _,t in ipairs({0,spec.Duration}) do
			local key=idle:Clone()
			key.Name="Keyframe"
			key.Time=t
			for _,marker in ipairs(key:GetMarkers()) do marker:Destroy() end
			key.Parent=clip
		end
		clip.Parent=folder
		print(("[AnimationWorkshop] Created %s (%.2fs) from approved idle; edit between endpoints"):format(spec.Name,spec.Duration))
	end
end
-- Generate a separate editable completion of the committed normal draft.
function Workshop.CompleteHammerNormal()
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Save an animation on this rig first")
	local previous=assert(folder:FindFirstChild("hammer_normal_completed_v5"),"Keep your V5 in this rig's animation saves")
	assert(not folder:FindFirstChild("hammer_normal_completed_v6"),"Existing V6 retained; rename it before regenerating")
	local module=script.Parent.HammerAttackWorkshop:Clone()
	module.Parent=script.Parent
	local ok,clip=pcall(function() return require(module).BuildArcRevision(rig,previous) end)
	module:Destroy()
	if not ok then error(clip,2) end
	clip.Parent=folder
	Selection:Set({rig})
	print("[AnimationWorkshop] Created hammer_normal_completed_v6; reopen Animation Editor and select it")
	return clip
end
-- Use the committed user-edited V6 rather than an older local V6.
function Workshop.MatchHammerV6LeftHand()
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Save an animation on this rig first")
	assert(not folder:FindFirstChild("hammerv6_left_matched"),"Existing matched clip retained; rename it before regenerating")
	local module=script.Parent.HammerAttackWorkshop:Clone()
	module.Parent=script.Parent
	local ok,clip=pcall(function() return require(module).BuildV6Offhand(rig) end)
	module:Destroy()
	if not ok then error(clip,2) end
	clip.Parent=folder
	Selection:Set({rig})
	print("[AnimationWorkshop] Created hammerv6_left_matched; reopen Animation Editor and select it")
	return clip
end
-- Complete the committed V7 master, not an earlier local draft.
function Workshop.CompleteHammerV7()
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Save an animation on this rig first")
	assert(not folder:FindFirstChild("hammerv7_completed"),"Existing V7 completion retained; rename it before regenerating")
	local module=script.Parent.HammerAttackWorkshop:Clone()
	module.Parent=script.Parent
	local ok,clip=pcall(function() return require(module).BuildV7Completion(rig) end)
	module:Destroy()
	if not ok then error(clip,2) end
	clip.Parent=folder
	Selection:Set({rig})
	print("[AnimationWorkshop] Created hammerv7_completed; reopen Animation Editor and select it")
	return clip
end
-- Select the approved completed clip itself for Explorer Save to File.
-- Export directly into the Rojo-mounted Shared directory, not a draft.
function Workshop.SelectHammerNormalFinal()
	checkEdit()
	local rig=selectedRig()
	local link=rig:FindFirstChild("AnimSaves")
	local folder=link and link:IsA("ObjectValue") and link.Value
	if not folder then
		local saves=game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
		folder=saves and saves:FindFirstChild(rig.Name)
	end
	assert(folder,"Cannot locate rig's animation saves")
	local clip=assert(folder:FindFirstChild("hammerv7_completed"),"Missing approved hammerv7_completed")
	assert(clip:IsA("KeyframeSequence"),"Expected a KeyframeSequence, not Automatic Save")
	local keys=clip:GetKeyframes()
	local duration,impact=0,false
	for _,k in ipairs(keys) do
		duration=math.max(duration,k.Time)
		for _,m in ipairs(k:GetMarkers()) do
			if string.lower(m.Name)=="impact" then impact=true end
		end
	end
	assert(#keys>=2 and duration>=1.0 and impact,"Incomplete export: expected completed V7 with impact and recovery")
	Selection:Set({clip})
	print(("[AnimationWorkshop] Selected final hammer normal (%d keys, %.3fs). Save to File: src/ReplicatedStorage/Shared/DevHammerNormalSource.rbxm"):format(#keys,duration))
	return clip
end
-- Non-destructive inspection for Clip Editor / Blender rig binding.
function Workshop.DiagnoseHammerGrip()
	checkEdit()
	local rig=selectedRig()
	local hand=assert(rig:FindFirstChild("RightHand"),"Missing RightHand")
	local handle=assert(rig:FindFirstChild("Handle"),"Missing top-level Handle")
	local joint=assert(hand:FindFirstChild("WorkshopGrip"),"Missing WorkshopGrip")
	local motorCount,constraintCount=0,0
	for _,obj in ipairs(rig:GetDescendants()) do
		if obj:IsA("Motor6D") then motorCount+=1
		elseif obj:IsA("AnimationConstraint") then constraintCount+=1 end
	end
	print(("[HammerDiagnostic] %s enabled=%s active=%s; %s -> %s; Handle CanQuery=%s Locked=%s Anchored=%s; assembly root=%s; hand root=%s; Motor6D=%d AnimationConstraint=%d"):format(
		joint.ClassName,tostring(joint.Enabled),tostring(joint.Active),
		joint.Part0 and joint.Part0:GetFullName() or "nil",joint.Part1 and joint.Part1:GetFullName() or "nil",
		tostring(handle.CanQuery),tostring(handle.Locked),tostring(handle.Anchored),
		handle.AssemblyRootPart and handle.AssemblyRootPart:GetFullName() or "nil",
		hand.AssemblyRootPart and hand.AssemblyRootPart:GetFullName() or "nil",motorCount,constraintCount))
	for _,other in ipairs(handle:GetJoints()) do
		print("[HammerDiagnostic] Handle joint:",other.ClassName,other:GetFullName())
	end
	assert(joint:IsA("Motor6D") and joint.Part0==hand and joint.Part1==handle,"Incorrect grip binding")
	assert(not handle.Anchored and handle.CanQuery and not handle.Locked,"Handle is not selectable/unanchored")
	if constraintCount>0 then
		warn("[HammerDiagnostic] Mixed rig joint types; a separate Motor6D-only authoring rig may be needed for the Blender exporter.")
	end
	return joint
end
-- Isolate editor binding from the procedural weapon geometry and from
-- Avatar Joint Upgrade. Never change the user's source rig or its saves.
function Workshop.MakeHammerMotorTest()
	checkEdit()
	local source=selectedRig()
	local rig=source:Clone()
	rig.Name=source.Name.."_MotorTest"
	local saves=rig:FindFirstChild("AnimSaves")
	if saves then saves:Destroy() end
	clear(rig)
	local root=assert(rig:FindFirstChild("HumanoidRootPart"),"Missing HumanoidRootPart")
	local hand=assert(rig:FindFirstChild("RightHand"),"Missing RightHand")
	local converted=0
	-- Remove only duplicate physical articulation for converted joints.
	local pairsToConvert={}
	for _,obj in ipairs(rig:GetDescendants()) do
		if obj:IsA("AnimationConstraint") and obj.Part0 and obj.Part1 then
			table.insert(pairsToConvert,{Joint=obj,P0=obj.Part0,P1=obj.Part1,C0=obj.C0,C1=obj.C1})
		end
	end
	for _,entry in ipairs(pairsToConvert) do
		for _,obj in ipairs(rig:GetDescendants()) do
			if obj:IsA("BallSocketConstraint") and obj.Attachment0 and obj.Attachment1 then
				local a,b=obj.Attachment0.Parent,obj.Attachment1.Parent
				if (a==entry.P0 and b==entry.P1) or (a==entry.P1 and b==entry.P0) then obj:Destroy() end
			end
		end
		entry.Joint:Destroy()
		local motor=Instance.new("Motor6D")
		motor.Name=entry.P1.Name.."Motor"
		motor.Part0=entry.P0;motor.Part1=entry.P1
		motor.C0=entry.C0;motor.C1=entry.C1
		motor.Parent=entry.P0
		converted+=1
	end
	-- Leave just one anchored assembly root. No weapon meshes, welds,
	-- Tools, hidden handles, or inherited automatic animation saves.
	for _,part in ipairs(rig:GetDescendants()) do
		if part:IsA("BasePart") then part.Anchored=part==root end
	end
	rig.PrimaryPart=root
	root.RootPriority=127
	local probe=Instance.new("Part")
	probe.Name="WeaponProbe"
	probe.Size=Vector3.new(0.35,1.6,0.35)
	probe.Color=Color3.fromRGB(255,185,45)
	probe.CanCollide=false;probe.CanTouch=false;probe.CanQuery=true;probe.Massless=true
	probe.CFrame=hand.CFrame*CFrame.new(0,-0.8,-0.35)
	probe.Parent=rig
	local joint=Instance.new("Motor6D")
	joint.Name="WeaponProbeMotor"
	joint.Part0=hand;joint.Part1=probe
	joint.C0=hand.CFrame:ToObjectSpace(probe.CFrame)
	joint.C1=CFrame.identity
	joint.Parent=hand
	rig.Parent=workspace
	rig:PivotTo(source:GetPivot()*CFrame.new(5,0,0))
	Selection:Set({rig})
	print(("[HammerMotorTest] Created independent test rig; converted %d AnimationConstraints; probe=%s; active=%s; root=%s"):format(converted,probe:GetFullName(),tostring(joint.Active),tostring(probe.AssemblyRootPart)))
	return rig
end
return Workshop
