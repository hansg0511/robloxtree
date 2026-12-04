-- Studio-only local weapon VFX preview. Real Tool assemblies with
-- explicit hand grip joints, kept outside Backpack/Character inventory.
-- Never invokes combat/forge remotes or damages a live tree.
local RunService=game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local TweenService=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Workspace=game:GetService("Workspace")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local KeyframeProvider=game:GetService("KeyframeSequenceProvider")
-- Geometry/equip must not depend on any animation module loading.
local Geometry=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MaterialGeometry"))
local DaggerCombo,DaggerAttacks,AxeAttacks
local HammerPose,hammerRig
local function getAttackModule(className)
	local cached=if className=="Axe" then AxeAttacks else DaggerAttacks
	if cached then return cached end
	local name=if className=="Axe" then "DevAxeAttacks" else "DevDaggerAttacks"
	local module=ReplicatedStorage.Shared:FindFirstChild(name)
	if not module then return nil,"Missing "..name end
	local ok,result=pcall(require,module)
	if not ok then return nil,tostring(result) end
	if className=="Axe" then AxeAttacks=result else DaggerAttacks=result end
	return result
end
local player=Players.LocalPlayer
local gui=Instance.new("ScreenGui");gui.Name="WeaponArenaControls";gui.ResetOnSpawn=false;gui.DisplayOrder=999;gui.Parent=player:WaitForChild("PlayerGui")
local panel=Instance.new("Frame");panel.Size=UDim2.fromOffset(300,390);panel.Position=UDim2.new(0,14,1,-404)
panel.BackgroundColor3=Color3.fromRGB(29,39,36);panel.BackgroundTransparency=0.06;panel.BorderSizePixel=0;panel.Visible=false;panel.Parent=gui
local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(0,9);corner.Parent=panel
local function label(text,x,y,w,h,size)
	local l=Instance.new("TextLabel");l.BackgroundTransparency=1;l.Position=UDim2.fromOffset(x,y);l.Size=UDim2.fromOffset(w,h)
	l.Font=Enum.Font.Gotham;l.Text=text;l.TextColor3=Color3.fromRGB(244,242,229);l.TextSize=size;l.TextWrapped=true;l.Parent=panel;return l
end
local function button(text,x,y,w,h,fn)
	local b=Instance.new("TextButton");b.Position=UDim2.fromOffset(x,y);b.Size=UDim2.fromOffset(w,h)
	b.Font=Enum.Font.GothamBold;b.Text=text;b.TextColor3=Color3.fromRGB(244,242,229);b.TextSize=12
	b.BackgroundColor3=Color3.fromRGB(62,91,72);b.BorderSizePixel=0;b.Parent=panel
	local c=Instance.new("UICorner");c.CornerRadius=UDim.new(0,5);c.Parent=b
	b.Activated:Connect(fn);return b
end
label("WEAPON VFX ARENA",8,6,184,22,15)
local status=label("Choose a class and stage.",8,325,284,35,12)
label("F normal · G special · preview only",8,364,284,18,11)
local clipLabel=label("Original combo",8,229,284,20,11)
local sizeLabel=label("Weapon scale",8,114,284,20,12)
local classes={"Dagger","Axe","Battlehammer"}
local rarity={"I","II","III","IV","V","VI"}
local class,stage="Axe",3
local arena,root,waist,restWaist
local playbackRate=1
local nextNormal="Right"
local speedPresets={0.5,1,1.5,2,3,4}
local speedPresetIndex=2
local specialButton
local swingButton,speedButton,previousClipButton,nextClipButton
local selectedClip=nil
local manuallySelectedClip=false
local activeSwing=nil
local importedTrack,importedAnimation
local function clips()
	local result={}
	local catalog=ReplicatedStorage:FindFirstChild("DevFreeAnimationClips")
	local character=player.Character
	local humanoid=character and character:FindFirstChildOfClass("Humanoid")
	local rig=humanoid and humanoid.RigType.Name or "Unknown"
	if catalog then
		for _,source in ipairs(catalog:GetChildren()) do
			for _,clip in ipairs(source:GetChildren()) do
				local clipRig=clip:GetAttribute("Rig")
				if not clip:GetAttribute("DaggerAttackKind") and not clip:GetAttribute("AxeAttackKind") and (clip:IsA("Animation") or clip:IsA("KeyframeSequence")) and (clipRig=="Unknown" or clipRig==rig) then
					table.insert(result,clip)
				end
			end
		end
	end
	table.sort(result,function(a,b) return a.Parent.Name..a.Name < b.Parent.Name..b.Name end)
	return result,catalog
end
local function updateClipLabel()
	local available,catalog=clips()
	if class=="Battlehammer" then
		clipLabel.Text="Two-handed hammer · diagonal / overhead"
		clipLabel.TextSize=11
		return
	end
	if class=="Axe" then
		clipLabel.Text=("Axe final · %.2fs interval"):format((AxeAttacks and AxeAttacks.BaseInterval or 0.90)/playbackRate)
		clipLabel.TextSize=11
		return
	end
	if not manuallySelectedClip then
		selectedClip=nil
		clipLabel.Text=("Single attacks · %.2fs interval · next %s"):format((DaggerAttacks and DaggerAttacks.BaseInterval or 0.69)/playbackRate,nextNormal)
		clipLabel.TextSize=11
		return
	end
	local index=selectedClip and table.find(available,selectedClip)
	if not index then selectedClip=nil end
	if selectedClip then
		clipLabel.Text=("%d/%d · %s / %s"):format(index,#available,selectedClip.Parent.Name,selectedClip.Name)
		clipLabel.TextSize=10
	else
		clipLabel.TextSize=11
		local state=if not catalog or catalog:GetAttribute("Status")=="Loading" then "loading free clips" elseif #available==0 then "no compatible clips (see Output)" else ("%d free clips"):format(#available)
		clipLabel.Text="Original combo · "..state
	end
end
local function cycleClip(direction)
	if activeSwing then return end
	local available=clips()
	local index=selectedClip and table.find(available,selectedClip) or 0
	index=(index+direction)%(#available+1)
	selectedClip=if index==0 then nil else available[index]
	manuallySelectedClip=index~=0
	updateClipLabel()
end
local previewFolder=Instance.new("Folder");previewFolder.Name="LocalArenaToolPreviews";previewFolder.Parent=Workspace
local held={}
local scalePresets={Geometry.WEAPON_MIN_SCALE,1,1.5,2,Geometry.WEAPON_MAX_SCALE}
local scaleIndex=2
local energy=Color3.fromRGB(255,119,187)
local classButtons,stageButtons,scaleButtons={},{},{}
local configs={
	Dagger={Duration=0.38,Trail=0.14,BaseScale=0.34},
	Axe={Duration=0.58,Trail=0.22,BaseScale=0.44},
	Battlehammer={Duration=0.78,Trail=0.28,BaseScale=0.44},
}
local function restoreArm(item)
	if item.Shoulder and item.Shoulder.Parent and item.RestShoulder then
		item.Shoulder.C0=item.RestShoulder
	end
	if item.Elbow and item.Elbow.Parent and item.RestElbow then item.Elbow.C0=item.RestElbow end
	-- Restore the animation layer only if this combo actually owned it.
	if item.SavedTransforms then
		for joint,transform in pairs(item.SavedTransforms) do
			if joint.Parent then joint.Transform=transform end
		end
		item.SavedTransforms=nil
	end
end
local function stopSwing()
	if importedTrack then importedTrack:Stop(0.08);importedTrack:Destroy();importedTrack=nil end
	if importedAnimation then importedAnimation:Destroy();importedAnimation=nil end
	for _,item in ipairs(held) do
		for _,trail in ipairs(item.Trails) do trail.Enabled=false end
		restoreArm(item)
		item.StrikeId=nil;item.PreviousA=nil;item.PreviousB=nil
	end
	if waist and waist.Parent and restWaist then waist.C0=restWaist end
	activeSwing=nil
end
local function clear()
	stopSwing()
	if hammerRig then
		for motor,transform in pairs(hammerRig.RestTransforms) do
			if motor.Parent then motor.Transform=transform end
		end
		hammerRig=nil
	end
	for _,item in ipairs(held) do
		item.GripJoint:Destroy()
		item.Tool:Destroy()
	end
	table.clear(held);root=nil;waist=nil;restWaist=nil
end
local function findArena()
	local gallery=Workspace:FindFirstChild("DevTreeGallery")
	local lab=gallery and gallery:FindFirstChild("ModularWeaponLab")
	local a=lab and lab:FindFirstChild("WeaponTestArena")
	if not a or a:GetAttribute("BuildStatus")~="Ready" or a:GetAttribute("DevGalleryOwner")~="Weapons" then return nil end
	local character=player.Character
	local r=character and character:FindFirstChild("HumanoidRootPart")
	local center=a:GetAttribute("ArenaCenter")
	if not r or typeof(center)~="Vector3" then return nil end
	local offset=r.Position-center
	if math.abs(offset.X)>65 or math.abs(offset.Z)>49 or offset.Y< -5 or offset.Y>25 then return nil end
	return a
end
-- Fixed hand-space grip calibration. All classes use the same
-- palm/shaft direction, not the avatar root or current world pose.
-- Authored weapon +Y is the shaft toward the head; +X is the
-- axe edge / hammer barrel direction / dagger bend direction.
local function handSocket(hand,sideName)
	local attachment=hand:FindFirstChild(sideName.."GripAttachment")
	if attachment and attachment:IsA("Attachment") then return attachment.CFrame end
	local offset=if hand.Name==sideName.." Arm" then -hand.Size.Y*0.40 else 0
	return CFrame.new(0,offset,0)
end
local SHAFT_IN_HAND=Vector3.new(0,0,-1)
local DOWN_IN_HAND=Vector3.new(0,-1,0)
-- The avatar's visible fist is tilted relative to the part axes.
-- Correct the shared shaft pitch only, retaining the approved class
-- rolls. A +20-degree hand-local X pitch lifts the forward shaft.
local PALM_PITCH_DEGREES=20
local PALM_ALIGNED=CFrame.Angles(math.rad(PALM_PITCH_DEGREES),0,0)
	*CFrame.fromMatrix(Vector3.zero,DOWN_IN_HAND,SHAFT_IN_HAND,DOWN_IN_HAND:Cross(SHAFT_IN_HAND))
-- Roll only about authored local Y. A 180-degree roll reverses
-- both broad faces and the curved side, without reversing the tip.
local GRIP_ROTATIONS={
	Dagger=PALM_ALIGNED*CFrame.Angles(0,math.pi,0),
	Axe=PALM_ALIGNED,
	Battlehammer=PALM_ALIGNED,
}
local function gripInHand(socket,className)
	-- The socket supplies the palm location. The fixed class basis is
	-- expressed in the hand part's local axes, independent of the
	-- attachment's rotation and the arm's current animation.
	local handleInHand=CFrame.new(socket.Position)*assert(GRIP_ROTATIONS[className])
	-- Hand * socket = Handle * Tool.Grip. No guessed Euler signs:
	-- solve C1 directly from the authored handle frame.
	local grip=handleInHand:ToObjectSpace(socket)
	return handleInHand,grip
end
local function swingArm(item,t)
	local shoulder=item.Shoulder
	if not shoulder or not shoulder.Parent or not shoulder.Part0 or not item.RestShoulder then return end
	local rest=item.RestShoulder
	local motion=math.sin(math.pi*t)
	local yaw=if class=="Axe" then math.rad(-80+160*t) elseif class=="Dagger" then item.Side*math.rad(-48+96*t) else 0
	local pitch=if class=="Battlehammer" then math.rad(-105+155*t) else math.rad(-60+90*t)
	local delta=root.CFrame.Rotation*CFrame.Angles(pitch*motion,yaw*motion,item.Side*math.rad(14)*motion)*root.CFrame.Rotation:Inverse()
	local p=shoulder.Part0.CFrame.Rotation
	shoulder.C0=CFrame.new(rest.Position)*(p:Inverse()*delta*p)*rest.Rotation
end
-- Body-space joint delta: preserve each joint's authored pivot and
-- convert the desired body rotation into its actual Part0 basis.
local function applyBodyRotation(motor,rest,pitch,yaw,roll)
	if not motor or not motor.Parent or not motor.Part0 or not rest or not root then return end
	local body=root.CFrame.Rotation
	local delta=body*CFrame.Angles(math.rad(pitch),math.rad(yaw),math.rad(roll))*body:Inverse()
	local p=motor.Part0.CFrame.Rotation
	motor.C0=CFrame.new(rest.Position)*(p:Inverse()*delta*p)*rest.Rotation
end
-- Aim a bone without translating either joint. Predict the full chain
-- analytically; Motor6D.Transform is applied in the PreSimulation batch.
local function alignAxis(rotation,localAxis,worldAxis)
	local from=rotation:VectorToWorldSpace(localAxis.Unit)
	local to=worldAxis.Unit
	local dot=math.clamp(from:Dot(to),-1,1)
	local cross=from:Cross(to)
	if cross.Magnitude>1e-5 then
		return CFrame.fromAxisAngle(cross.Unit,math.acos(dot))*rotation
	elseif dot<0 then
		local axis=from:Cross(Vector3.yAxis)
		if axis.Magnitude<1e-5 then axis=from:Cross(Vector3.xAxis) end
		return CFrame.fromAxisAngle(axis.Unit,math.pi)*rotation
	end
	return rotation
end
local function basis(first,second)
	local x=first.Unit
	local projected=second-x*x:Dot(second)
	if projected.Magnitude<1e-5 then
		projected=Vector3.zAxis-x*x:Dot(Vector3.zAxis)
		if projected.Magnitude<1e-5 then projected=Vector3.xAxis-x*x:Dot(Vector3.xAxis) end
	end
	local y=projected.Unit
	return CFrame.fromMatrix(Vector3.zero,x,y,x:Cross(y))
end
local function solveJoint(joint,parentFrame,jointPosition,rotation)
	local childFrame=CFrame.new(jointPosition-rotation:VectorToWorldSpace(joint.C1.Position))*rotation
	joint.Transform=joint.C0:Inverse()*parentFrame:ToObjectSpace(childFrame*joint.C1)
	return childFrame
end
-- Blend an authored grip pose toward a physically extended wrist.
-- Keep the hand's distal axis within a useful angle of its forearm,
-- and choose only corrections that preserve palm direction and keep
-- the blade aimed into the space in front of the player.
local function extendedWrist(item,desiredHand,forearm,up,forward,pose)
	local distal=item.Socket.Position-item.Wrist.C1.Position
	if distal.Magnitude<0.05 then distal=Vector3.new(0,-1,0) end
	distal=distal.Unit
	local palmLocal=Vector3.new(-item.Side,0,0)
	local wantedPalm=if pose.Palm>=0 then up else -up
	local shaft=item.HandleInHand.UpVector
	local axis=forearm.Unit
	-- The actual palm centre should extend away from the elbow.
	-- Search a small blend toward straight wrist alignment rather
	-- than forcing an arbitrary wrist Euler rotation.
	local straight=basis(axis,wantedPalm)*basis(distal,palmLocal):Inverse()
	local best=desiredHand
	local bestScore=-math.huge
	for i=0,12 do
		local alpha=i/12*0.85*pose.Weight
		local candidate=desiredHand:Lerp(straight,alpha)
		local d=candidate:VectorToWorldSpace(distal)
		local p=candidate:VectorToWorldSpace(palmLocal)
		local blade=candidate:VectorToWorldSpace(shaft)
		local extension=d:Dot(axis)
		local palmAgreement=p:Dot(wantedPalm)
		local bladeForward=blade:Dot(forward)
		-- Prefer natural extension while refusing an inward/backward
		-- blade or a palm that flips during a fully authored pose.
		local score=2.8*extension+0.7*palmAgreement+0.6*blade:Dot(desiredHand:VectorToWorldSpace(shaft))
		if pose.Weight>0.8 then
			if bladeForward<0.25 then score-=12*(0.25-bladeForward) end
			if palmAgreement<0.15 then score-=8*(0.15-palmAgreement) end
		end
		if score>bestScore then bestScore=score;best=candidate end
	end
	return best
end
local function poseDagger(item,t)
	local shoulder,elbow,wrist=item.Shoulder,item.Elbow,item.Wrist
	if not shoulder or not shoulder.Part0 or not shoulder.Part1 or not item.SavedTransforms then return end
	local side=item.Side
	local pose=DaggerCombo.Pose(side==1 and "Right" or "Left",t)
	local parent=shoulder.Part0.CFrame
	local shoulderPoint=(parent*shoulder.C0).Position
	local body=root.CFrame.Rotation
	local sideAxis=body:VectorToWorldSpace(Vector3.xAxis)
	local up=body:VectorToWorldSpace(Vector3.yAxis)
	local forward=root.CFrame.LookVector
	local shoulderWidth=math.max(0.65,math.abs((shoulderPoint-root.Position):Dot(sideAxis)))
	local targetBlade=body:VectorToWorldSpace(Vector3.new(side*pose.Blade.X,pose.Blade.Y,pose.Blade.Z))
	-- The grip never changes. Orient the hand using the actual fixed
	-- shaft axis and anatomical palm normal. First two releases are
	-- supinated (palm up); the two-blade release is pronated (down).
	local shaftLocal=item.HandleInHand.UpVector
	local palmLocal=Vector3.new(-side,0,0)
	local upRotation=basis(targetBlade,up)*basis(shaftLocal,palmLocal):Inverse()
	local downRotation=basis(targetBlade,-up)*basis(shaftLocal,palmLocal):Inverse()
	local desiredHand=upRotation:Lerp(downRotation,math.clamp((1-pose.Palm)*0.5,0,1))
	local restHandRotation=body*item.ReadyHandRotation
	desiredHand=restHandRotation:Lerp(desiredHand,pose.Weight)
	if elbow and wrist and elbow.Part0==shoulder.Part1 and wrist.Part0==elbow.Part1 and wrist.Part1==item.Hand then
		local upperAxis=elbow.C0.Position-shoulder.C1.Position
		local lowerAxis=wrist.C0.Position-elbow.C1.Position
		local l1,l2=upperAxis.Magnitude,lowerAxis.Magnitude
		if l1<0.05 or l2<0.05 then return end
		local reach=l1+l2
		local target=shoulderPoint+sideAxis*(side*(pose.X*shoulderWidth-shoulderWidth))
			+up*(pose.Y*reach)+forward*(-pose.Z*reach)
		local ready=root.CFrame:PointToWorldSpace(item.ReadyWrist)
		-- Crossed wrists must be held in front of the ribcage, not
		-- pulled against it. The extra depth also opens the elbows.
		if t>=0.78 and t<=1.24 then
			local clearance=(target-root.Position):Dot(forward)
			local minClearance=math.max(0.68,reach*0.60)
			target+=forward*math.max(0,minClearance-clearance)
		end
		target=ready:Lerp(target,pose.Weight)
		local delta=target-shoulderPoint
		local distance=math.clamp(delta.Magnitude,math.abs(l1-l2)+0.002,reach-0.002)
		local direction=if delta.Magnitude>0.001 then delta.Unit else forward
		-- Elbow pole points outward and down. The hand crosses the
		-- chest while the elbow stays on its own side where possible.
		local pole=sideAxis*side-up*0.55+forward*0.20
		local bend=pole-direction*pole:Dot(direction)
		if bend.Magnitude<1e-4 then bend=up-direction*up:Dot(direction) end
		if bend.Magnitude<1e-4 then bend=sideAxis-direction*sideAxis:Dot(direction) end
		bend=bend.Unit
		local along=(l1*l1-l2*l2+distance*distance)/(2*distance)
		local height=math.sqrt(math.max(0,l1*l1-along*along))
		local elbowPoint=shoulderPoint+direction*along+bend*height
		local wristPoint=shoulderPoint+direction*distance
		local upperRest=(parent*shoulder.C0*shoulder.C1:Inverse()).Rotation
		local upperRotation=alignAxis(upperRest,upperAxis,elbowPoint-shoulderPoint)
		local upperFrame=solveJoint(shoulder,parent,shoulderPoint,upperRotation)
		local lowerRest=(upperFrame*elbow.C0*elbow.C1:Inverse()).Rotation
		local lowerRotation=alignAxis(lowerRest,lowerAxis,wristPoint-elbowPoint)
		local lowerFrame=solveJoint(elbow,upperFrame,elbowPoint,lowerRotation)
		local handRotation=extendedWrist(item,desiredHand,wristPoint-elbowPoint,up,forward,pose)
		solveJoint(wrist,lowerFrame,wristPoint,handRotation)
	else
		-- R6 has no separate forearm/wrist. Aim its rigid arm at the
		-- same across-body targets and approximate palm roll around it.
		local localEnd=item.Socket.Position-shoulder.C1.Position
		if localEnd.Magnitude<0.05 then return end
		local target=shoulderPoint+sideAxis*(side*(pose.X*shoulderWidth-shoulderWidth))
			+up*(pose.Y*localEnd.Magnitude)+forward*(-pose.Z*localEnd.Magnitude)
		target=root.CFrame:PointToWorldSpace(item.ReadyWrist):Lerp(target,pose.Weight)
		local delta=target-shoulderPoint
		if delta.Magnitude<0.001 then return end
		local rot=basis(delta,desiredHand:VectorToWorldSpace(palmLocal))*basis(localEnd,palmLocal):Inverse()
		solveJoint(shoulder,parent,shoulderPoint,rot)
	end
end
local function addTrail(anchor,a,b,secondary)
	local at0=Instance.new("Attachment");at0.Position=a;at0.Parent=anchor
	local at1=Instance.new("Attachment");at1.Position=b;at1.Parent=anchor
	local t=Instance.new("Trail");t.Name=if secondary then "OuterEnergyTrail" else "SwingTrail"
	t.Attachment0=at0;t.Attachment1=at1;t.Enabled=false;t.FaceCamera=true;t.MinLength=0.035
	t.Lifetime=configs[class].Trail*(if secondary then 1.35 else 0.70+stage*0.13)
	t.LightEmission=if stage>=4 then 0.85 else 0.30
	t.Color=ColorSequence.new(if secondary then energy else Color3.fromRGB(255,242,220),if stage>=3 then energy else Color3.fromRGB(213,223,230))
	t.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,if secondary then 0.58 elseif stage==2 then 0.65 else 0.19),NumberSequenceKeypoint.new(0.55,0.57),NumberSequenceKeypoint.new(1,1)})
	t.WidthScale=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(1,0.12)})
	t.Parent=anchor;return t
end
local function makeHeld(source,grip,character,side)
	local sideName=if side==1 then "Right" else "Left"
	local hand=character:FindFirstChild(sideName.."Hand") or character:FindFirstChild(sideName.." Arm")
	if not hand or not hand:IsA("BasePart") then return nil end
	local shoulder,elbow,wrist
	for _,p in ipairs(character:GetDescendants()) do
		if p:IsA("Motor6D") then
			if p.Name==sideName.."Shoulder" or p.Name==sideName.." Shoulder" then shoulder=p
			elseif p.Name==sideName.."Elbow" then elbow=p
			elseif p.Name==sideName.."Wrist" then wrist=p end
		end
	end
	local item={Hand=hand,Side=side,Shoulder=shoulder,RestShoulder=shoulder and shoulder.C0 or nil,
		Elbow=elbow,RestElbow=elbow and elbow.C0 or nil,Wrist=wrist,Trails={}}
	local geometry=source:Clone();geometry.Name="WeaponGeometry"
	-- Scale the complete visual assembly around the authored grip
	-- before converting the model to a native Tool + Handle.
	local handle=Instance.new("Part");handle.Name="Handle";handle.Size=Vector3.new(0.12,0.12,0.12)
	handle.Transparency=1;handle.Anchored=true;handle.CanCollide=false;handle.CanTouch=false;handle.CanQuery=false
	handle.CastShadow=false;handle.Massless=true;handle.CFrame=grip;handle.Parent=geometry
	geometry.PrimaryPart=handle
	local scale=configs[class].BaseScale*scalePresets[scaleIndex]
	geometry:ScaleTo(scale)
	local tool=Instance.new("Tool");tool.Name="Arena_"..class.."_"..sideName
	tool.RequiresHandle=true;tool.CanBeDropped=false;tool.ManualActivationOnly=true;tool.Enabled=false
	tool:SetAttribute("DevOnly",true);tool:SetAttribute("ArenaPreview",true)
	tool:SetAttribute("WeaponClass",class);tool:SetAttribute("VisualStage",stage)
	tool:SetAttribute("PreviewScale",scalePresets[scaleIndex])
	-- One physical assembly, with each visible part welded to Handle.
	-- Set all parts massless/noncolliding before parenting to Workspace.
	local parts={}
	for _,p in ipairs(geometry:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.Massless=true;p.Anchored=true
			if p~=handle then table.insert(parts,p) end
		elseif p:IsA("ParticleEmitter") or p:IsA("PointLight") then
			p.Enabled=p:GetAttribute("ArenaOriginalEnabled")==true
		end
	end
	local socket=handSocket(hand,sideName)
	local handleInHand,gripOffset=gripInHand(socket,class)
	if class=="Battlehammer" then
		-- Right hand grips the upper part of the handle, leaving the
		-- lower part for the left. One Tool, never two physical joints.
		item.HammerGripSpacing=0.36*(source:GetAttribute("AuthoredGripLength") or 2)*scale
		handleInHand=handleInHand*CFrame.new(0,-item.HammerGripSpacing,0)
		gripOffset=handleInHand:ToObjectSpace(socket)
	end
	item.Scale=scale
	item.Socket=socket;item.HandleInHand=handleInHand
	geometry:PivotTo(hand.CFrame*handleInHand)
	-- Same offset for either hand; the left hand's own local frame
	-- and grip socket position automatically follow its arm.
	tool.Grip=gripOffset
	tool:SetAttribute("ArenaHandleInHand",handleInHand)
	tool:SetAttribute("ArenaGripRollDegrees",if class=="Dagger" then 180 else 0)
	tool:SetAttribute("ArenaGripPitchDegrees",PALM_PITCH_DEGREES)
	handle.Parent=tool
	geometry.Parent=tool
	for _,p in ipairs(parts) do
		local weld=Instance.new("WeldConstraint");weld.Name="ArenaToolAssemblyWeld"
		weld.Part0=handle;weld.Part1=p;weld.Parent=handle
	end
	item.Tool=tool;item.Anchor=handle
	-- Shape progression is independent of effect rarity. Read the
	-- authored geometry stage from the gallery clone, not the rarity.
	local shape=source:GetAttribute("GeometryStage") or stage
	local a,b
	if class=="Dagger" then a=Vector3.new(0,2.45,0);b=Vector3.new((shape-1)*0.23,6.40+(shape-1)*0.32,0)
	elseif class=="Axe" then a=Vector3.new(0.65,4.175,0);b=Vector3.new(if shape==1 then 2.65 else 2.92+(shape-1)*0.20,4.175,0)
	else
		-- +X is the downward striking face after the grip roll.
		local half=source:GetAttribute("AuthoredHammerHalfWidth") or (2.45+(shape-1)*0.22)
		local radius=source:GetAttribute("AuthoredHammerRadius") or (1.34+(shape-1)*0.12)
		local headY=(source:GetAttribute("AuthoredHeadCenterY") or 9.40)-(source:GetAttribute("AuthoredGripLength") or 3.10)*0.5
		a=Vector3.new(half,headY-radius*0.70,0)
		b=Vector3.new(half,headY+radius*0.70,0)
	end
	item.ContactA=a*scale;item.ContactB=b*scale
	if stage>=2 then
		table.insert(item.Trails,addTrail(handle,item.ContactA,item.ContactB,false))
		if stage>=5 then
			table.insert(item.Trails,addTrail(handle,(a-Vector3.new(0.10,0.10,0))*scale,(b+Vector3.new(0.12,0.15,0))*scale,true))
		end
	end
	-- Explicit grip joints use native Tool grip semantics for BOTH hands.
	-- Do not put preview tools in Backpack or Character, or EquipTool:
	-- that could unequip a real inventory weapon. Client-only Tools and
	-- joints avoid live equip events and support the offhand dagger.
	local joint=Instance.new("Motor6D");joint.Name="Arena"..sideName.."Grip"
	joint.Part0=hand;joint.Part1=handle;joint.C0=socket;joint.C1=tool.Grip
	item.GripJoint=joint
	for _,p in ipairs(parts) do p.Anchored=false end
	handle.Anchored=false
	tool.Parent=previewFolder
	joint.Parent=hand
	return item
end
-- Two-arm IK solves both wrists against one shared weapon frame.
-- No weld to the offhand: that would create a closed joint cycle.
local function setupHammer(character,item)
	local humanoid=character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType~=Enum.HumanoidRigType.R15 then
		return nil,"Avatar is not R15"
	end
	-- Avatar Joint Upgrade uses AnimationConstraint instead of Motor6D.
	-- Both expose readable C0/C1 and Part0/Part1 plus writable Transform.
	-- Resolve by connected parts, not joint name or Explorer hierarchy.
	local joints={}
	for _,p in ipairs(character:GetDescendants()) do
		if p:IsA("Motor6D") or p:IsA("AnimationConstraint") then
			table.insert(joints,p)
		end
	end
	local function connect(parentName,childName)
		local parent=character:FindFirstChild(parentName)
		local child=character:FindFirstChild(childName)
		if not parent or not child then
			return nil,"Missing body part "..(if not parent then parentName else childName)
		end
		for _,joint in ipairs(joints) do
			if joint.Part0==parent and joint.Part1==child then return joint end
		end
		return nil,"Missing joint "..parentName.." -> "..childName
	end
	local function arm(side)
		local s,se=connect("UpperTorso",side.."UpperArm")
		local e,ee=connect(side.."UpperArm",side.."LowerArm")
		local w,we=connect(side.."LowerArm",side.."Hand")
		if not s or not e or not w then return nil,se or ee or we end
		local hand=w.Part1
		local upper=e.C0.Position-s.C1.Position
		local lower=w.C0.Position-e.C1.Position
		if upper.Magnitude<0.05 or lower.Magnitude<0.05 then
			return nil,side.." arm has degenerate joint spacing: "..tostring(upper.Magnitude)..", "..tostring(lower.Magnitude)
		end
		return {Shoulder=s,Elbow=e,Wrist=w,Upper=upper,Lower=lower,
			Socket=handSocket(hand,side),Side=if side=="Right" then 1 else -1}
	end
	local r,re=arm("Right")
	local l,le=arm("Left")
	local w,we=connect("LowerTorso","UpperTorso")
	if not r or not l or not w then return nil,re or le or we end
	local leftGrip=gripInHand(l.Socket,"Battlehammer")
	l.HandleInHand=leftGrip*CFrame.new(0,item.HammerGripSpacing,0)
	r.HandleInHand=item.HandleInHand
	local transforms={}
	for _,motor in ipairs({w,r.Shoulder,r.Elbow,r.Wrist,l.Shoulder,l.Elbow,l.Wrist}) do
		transforms[motor]=motor.Transform
	end
	return {Arms={r,l},Waist=w,RestTransforms=transforms,Humanoid=humanoid,Phase=0,Movement=0}
end
local function hammerWrist(arm,frame)
	local hand=frame*arm.HandleInHand:Inverse()
	return hand,(hand*arm.Wrist.C1).Position
end
local function solveHammerArm(arm,parent,frame)
	local s,e,w=arm.Shoulder,arm.Elbow,arm.Wrist
	local shoulderPoint=(parent*s.C0).Position
	local hand,target=hammerWrist(arm,frame)
	local l1,l2=arm.Upper.Magnitude,arm.Lower.Magnitude
	local delta=target-shoulderPoint
	local direction=if delta.Magnitude>1e-5 then delta.Unit else parent.LookVector
	local distance=math.clamp(delta.Magnitude,math.abs(l1-l2)+0.003,l1+l2-0.003)
	local pole=parent.RightVector*arm.Side-parent.UpVector*0.45+parent.LookVector*0.12
	local bend=pole-direction*pole:Dot(direction)
	if bend.Magnitude<1e-4 then bend=parent.UpVector-direction*parent.UpVector:Dot(direction) end
	if bend.Magnitude<1e-4 then bend=parent.RightVector-direction*parent.RightVector:Dot(direction) end
	local along=(l1*l1-l2*l2+distance*distance)/(2*distance)
	local elbowPoint=shoulderPoint+direction*along+bend.Unit*math.sqrt(math.max(0,l1*l1-along*along))
	local wristPoint=shoulderPoint+direction*distance
	local upperRest=(parent*s.C0*s.C1:Inverse()).Rotation
	local upperFrame=solveJoint(s,parent,shoulderPoint,alignAxis(upperRest,arm.Upper,elbowPoint-shoulderPoint))
	local lowerRest=(upperFrame*e.C0*e.C1:Inverse()).Rotation
	local lowerFrame=solveJoint(e,upperFrame,elbowPoint,alignAxis(lowerRest,arm.Lower,wristPoint-elbowPoint))
	solveJoint(w,lowerFrame,wristPoint,hand.Rotation)
end
local function poseHammer(dt)
	local rig,item=hammerRig,held[1]
	if not rig or not item or not root or not root.Parent or not rig.Waist.Parent then return end
	local moving=math.clamp(rig.Humanoid.MoveDirection.Magnitude*rig.Humanoid.WalkSpeed/16,0,1)
	rig.Movement+=(moving-rig.Movement)*math.min(1,dt*12)
	rig.Phase=(rig.Phase+dt*(2.2+rig.Movement*10))%(math.pi*4)
	local kind=activeSwing and activeSwing.HammerKind
	local t=if kind then (os.clock()-activeSwing.Start)*activeSwing.Rate else 0
	local localFrame,body=HammerPose.Sample(kind,t,rig.Phase,rig.Movement)
	local w=rig.Waist
	-- Override upper-body pose AFTER Animator has written the stock tracks.
	-- Root, hips, knees and feet keep default Roblox locomotion.
	w.Transform=CFrame.Angles(math.rad(-body.X),math.rad(body.Y),math.rad(body.Z))
	local torso=w.Part0.CFrame*w.C0*w.Transform*w.C1:Inverse()
	local frame=CFrame.new(torso.Position)*root.CFrame.Rotation*localFrame
	-- Keep the common grip within both arms' reach. Move the whole hammer,
	-- never independently slide either hand along the shaft.
	for _=1,10 do
		for _,arm in ipairs(rig.Arms) do
			local shoulderPoint=(torso*arm.Shoulder.C0).Position
			local _,target=hammerWrist(arm,frame)
			local delta=target-shoulderPoint
			local reach=arm.Upper.Magnitude+arm.Lower.Magnitude-0.02
			if delta.Magnitude>reach then
				frame=frame-delta.Unit*(delta.Magnitude-reach)
			end
		end
	end
	for _,arm in ipairs(rig.Arms) do solveHammerArm(arm,torso,frame) end
end
local lastEquipWarning=nil
local function equipInternal()
	clear()
	if not arena then return end
	local racks=arena:FindFirstChild("PreviewWeapons")
	local source=racks and racks:FindFirstChild(class.."_"..stage)
	local character=player.Character
	root=character and character:FindFirstChild("HumanoidRootPart")
	if not source or not root then
		status.Text=if not root then "Waiting for avatar root" else "Waiting for rack "..class.."_"..stage
		return
	end
	if not source:FindFirstChildWhichIsA("BasePart",true) then
		status.Text="Waiting for weapon geometry";return
	end
	if class=="Dagger" then
		for _,p in ipairs(character:GetDescendants()) do
			if p:IsA("Motor6D") and p.Name=="Waist" then waist=p;restWaist=p.C0;break end
		end
	end
	local grip=source:GetAttribute("ArenaGripFrame")
	if typeof(grip)~="CFrame" then status.Text="Missing preview grip.";return end
	for _,side in ipairs(if class=="Dagger" then {1,-1} else {1}) do
		local item=makeHeld(source,grip,character,side)
		if not item then clear();status.Text="Waiting for grip attachment.";return end
		table.insert(held,item)
	end
	if class=="Battlehammer" then
		HammerPose=HammerPose or require(script.Parent:WaitForChild("DevBattlehammerPose",5))
		local rig,reason=setupHammer(character,held[1])
		if not rig then error("Battlehammer rig: "..tostring(reason)) end
		hammerRig=rig
	end
	for name,bn in pairs(classButtons) do bn.BackgroundColor3=if name==class then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	for i,bn in pairs(stageButtons) do bn.BackgroundColor3=if i==stage then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	for i,bn in pairs(scaleButtons) do bn.BackgroundColor3=if i==scaleIndex then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	sizeLabel.Text=("Scale %.2fx · relative to normal"):format(scalePresets[scaleIndex])
	if swingButton then swingButton.Text=if class=="Dagger" then "ATTACK  [F]" else "SWING  [F]" end
	if specialButton then specialButton.Visible=true end
	if speedButton then speedButton.Visible=true end
	if previousClipButton then previousClipButton.Visible=class=="Dagger";nextClipButton.Visible=class=="Dagger" end
	clipLabel.Visible=true
	updateClipLabel()
	status.Text=(if class=="Dagger" then "Right · Left · Cross-slash" else class).." · Stage "..rarity[stage].." · "..(if stage==1 then "no trail" else "trail enabled")
end
local function equip()
	local ok,err=pcall(equipInternal)
	if not ok then
		clear()
		status.Text="Weapon equip failed · see Output"
		local message=tostring(err)
		if message~=lastEquipWarning then
			lastEquipWarning=message;warn("[WeaponArena] Equip "..class.."_"..stage..": "..message)
		end
	else
		lastEquipWarning=nil
	end
end
local function impact(position,ground)
	local p=Instance.new("Part");p.Name="LocalArenaImpact";p.Size=Vector3.new(0.1,0.1,0.1);p.CFrame=CFrame.new(position)
	p.Transparency=1;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.Parent=Workspace
	local function burst(name,texture,color,count,sz,speed,emission)
		local e=Instance.new("ParticleEmitter");e.Name=name;e.Enabled=false;e.Texture=texture;e.Color=ColorSequence.new(color)
		e.LightEmission=emission;e.Lifetime=NumberRange.new(0.20,0.60);e.Speed=speed;e.SpreadAngle=Vector2.new(160,160)
		e.Acceleration=Vector3.new(0,-10,0);e.Rotation=NumberRange.new(0,360);e.RotSpeed=NumberRange.new(-100,100)
		e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,sz),NumberSequenceKeypoint.new(1,0)})
		e.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0.05),NumberSequenceKeypoint.new(1,1)})
		e.Parent=p;e:Emit(count)
	end
	-- Native dust and wood-tinted particles even at the lowest rarity.
	burst("WoodDust","rbxasset://textures/particles/smoke_main.dds",Color3.fromRGB(174,132,82),if class=="Battlehammer" then 16 elseif class=="Axe" then 11 else 5,0.30,NumberRange.new(2,5),0)
	-- Small physical-looking wood fragments, local and time-bounded.
	local count=if class=="Battlehammer" then 9 elseif class=="Axe" then 7 else 3
	for i=1,count do
		local chip=Instance.new("WedgePart");chip.Name="LocalWoodChip"
		chip.Size=Vector3.new(0.09,0.12,0.22);chip.Color=Color3.fromRGB(169,116,65)
		chip.Material=Enum.Material.Wood;chip.Anchored=true;chip.CanCollide=false;chip.CanTouch=false;chip.CanQuery=false
		chip.CFrame=CFrame.new(position)*CFrame.Angles(i*1.7,i*0.8,i*2.4);chip.Parent=Workspace
		local angle=i*2.39996
		local endpoint=position+Vector3.new(math.cos(angle)*0.85,0.25+0.45*(i%3),math.sin(angle)*0.85)
		TweenService:Create(chip,TweenInfo.new(0.30,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
			{CFrame=CFrame.new(endpoint)*CFrame.Angles(i*2.2,i*1.6,i*3),Transparency=1}):Play()
		Debris:AddItem(chip,0.4)
	end
	if stage>=3 then
		burst("EnergyImpact","rbxasset://textures/particles/sparkles_main.dds",energy,6+stage*2,if class=="Dagger" then 0.24 else 0.37,NumberRange.new(3,8),0.90)
	end
	if class=="Battlehammer" and stage>=4 then
		local wave=Instance.new("Part");wave.Name="LocalHammerShockwave";wave.Shape=Enum.PartType.Cylinder
		wave.Anchored=true;wave.CanCollide=false;wave.CanTouch=false;wave.CanQuery=false;wave.CastShadow=false
		wave.Material=Enum.Material.Neon;wave.Color=energy;wave.Transparency=0.65;wave.Size=Vector3.new(0.06,0.9,0.9)
		wave.CFrame=CFrame.new(ground+Vector3.new(0,0.08,0))*CFrame.Angles(0,0,math.pi/2);wave.Parent=Workspace
		local diameter=if stage==6 then 8 else 5
		TweenService:Create(wave,TweenInfo.new(0.32,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Size=Vector3.new(0.06,diameter,diameter),Transparency=1}):Play()
		Debris:AddItem(wave,0.4)
	end
	Debris:AddItem(p,1.0)
end
local function tryHit(item)
	if not activeSwing or item.Hit or not arena then return end
	if activeSwing.SingleAttack and activeSwing.Hits>0 then return end
	local folder=arena:FindFirstChild("ArenaTargets")
	if not folder then return end
	local a=item.Anchor.CFrame:PointToWorldSpace(item.ContactA)
	local b=item.Anchor.CFrame:PointToWorldSpace(item.ContactB)
	local previousA,previousB=item.PreviousA or a,item.PreviousB or b
	item.PreviousA=a;item.PreviousB=b
	-- Sample between successive actual handle positions to avoid
	-- missing quick slashes merely because of a low frame rate.
	local swept=math.clamp(math.ceil(math.max((a-previousA).Magnitude,(b-previousB).Magnitude)/0.20),1,16)
	for _,dummy in ipairs(folder:GetChildren()) do
		local trunk=dummy:FindFirstChild("ContactTrunk")
		if not trunk or not trunk:GetAttribute("ArenaDummy") then continue end
		local c=trunk.Position
		-- Derive contact bounds from the scaled mesh segment instead of
		-- imposing a fixed range cap that breaks giant preview weapons.
		local flat=Vector3.new(c.X-root.Position.X,0,c.Z-root.Position.Z)
		if flat:Dot(root.CFrame.LookVector)<0.25 then continue end
		local hit
		local samples=math.max(8,math.ceil((b-a).Magnitude/0.25))
		for step=0,swept do
			local sa=previousA:Lerp(a,step/swept)
			local sb=previousB:Lerp(b,step/swept)
			for i=0,samples do
				local q=sa:Lerp(sb,i/samples)
				local horizontal=Vector3.new(q.X-c.X,0,q.Z-c.Z)
				if horizontal.Magnitude<=1.7 and math.abs(q.Y-c.Y)<=3.6 then hit=q;break end
			end
			if hit then break end
		end
		if hit then
			item.Hit=true;activeSwing.Hits+=1;impact(hit,Vector3.new(c.X,c.Y-3.5,c.Z))
			status.Text=class.." · contact! Stage "..rarity[stage]
			return
		end
	end
end
local function playImported(clip,kind)
	clip=clip or selectedClip
	if not clip or not clip.Parent then return false end
	local character=player.Character
	local humanoid=character and character:FindFirstChildOfClass("Humanoid")
	local animator=humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then status.Text="No Animator on avatar.";return false end
	local ok,err=pcall(function()
		importedAnimation=Instance.new("Animation")
		if clip:IsA("KeyframeSequence") then
			importedAnimation.AnimationId=KeyframeProvider:RegisterKeyframeSequence(clip)
		else importedAnimation.AnimationId=clip.AnimationId end
		importedTrack=animator:LoadAnimation(importedAnimation)
		importedTrack.Priority=Enum.AnimationPriority.Action4
		importedTrack.Looped=false
		local baseInterval=if class=="Axe" then AxeAttacks.BaseInterval elseif DaggerAttacks then DaggerAttacks.BaseInterval else 0.69
		local rate=if kind then clip:GetAttribute("AttackDuration")/(baseInterval/playbackRate) else playbackRate
		importedTrack:Play(math.min(0.03,0.03/rate),1,rate)
	end)
	if not ok then
		stopSwing();status.Text="Clip blocked / invalid. See Output."
		warn("[FreeAnimation] "..clip.Name..": "..tostring(err));return false
	end
	for _,item in ipairs(held) do
		item.Hit=false;item.PreviousA=nil;item.PreviousB=nil;item.StrikeId=nil
	end
	activeSwing={Imported=true,Start=os.clock(),Rate=playbackRate,SingleAttack=kind,Hits=0,PreviousTime=0,ActiveStart=clip:GetAttribute("ActiveStart"),ActiveEnd=clip:GetAttribute("ActiveEnd")}
	status.Text="Playing "..clip.Name
	return true
end
local function swing(forceSpecial)
	if not panel.Visible or #held==0 or activeSwing then return end
	if class=="Dagger" then
		updateClipLabel()
		if selectedClip and not forceSpecial then playImported();return end
		local attack,err=getAttackModule("Dagger")
		if not attack then status.Text="Dagger module unavailable";warn("[WeaponArena] "..tostring(err));return end
		local humanoid=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.RigType~=Enum.HumanoidRigType.R15 then
			status.Text="Dagger attacks require R15";return
		end
		local kind,following=DaggerAttacks.Choose(nextNormal,forceSpecial==true,false)
		local catalog=ReplicatedStorage:FindFirstChild("DevFreeAnimationClips")
		local folder=catalog and catalog:FindFirstChild("Dagger single attacks")
		local clip=folder and folder:FindFirstChild(DaggerAttacks.Specs[kind].Name)
		if not clip then status.Text="Dagger attacks not ready · check Output";return end
		if playImported(clip,kind) then nextNormal=following end
		return
	end
	if class=="Axe" then
		local attack,err=getAttackModule("Axe")
		if not attack then status.Text="Axe module unavailable";warn("[WeaponArena] "..tostring(err));return end
		local humanoid=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.RigType~=Enum.HumanoidRigType.R15 then status.Text="Axe attacks require R15";return end
		local kind=if forceSpecial==true then "Special" else "Normal"
		local catalog=ReplicatedStorage:FindFirstChild("DevFreeAnimationClips")
		local folder=catalog and catalog:FindFirstChild("Axe single attacks")
		local clip=folder and folder:FindFirstChild(AxeAttacks.Specs[kind].Name)
		if not clip then status.Text="Axe clips not ready · check Output";return end
		playImported(clip,kind);return
	end
	if class=="Battlehammer" then
		if not hammerRig then return end
		local kind=if forceSpecial then "Special" else "Normal"
		local item=held[1]
		item.Hit=false;item.PreviousA=nil;item.PreviousB=nil
		activeSwing={HammerKind=kind,Start=os.clock(),Rate=playbackRate,Hits=0,SingleAttack=kind,PreviousTime=0}
		status.Text=if forceSpecial then "Overhead ground smash" else "Two-handed diagonal chop"
		return
	end
	if forceSpecial then return end
	for _,item in ipairs(held) do
		if not item.Hand.Parent then return end
		item.Hit=false;item.StrikeId=nil;item.PreviousA=nil;item.PreviousB=nil
		if class=="Dagger" then
			item.SavedTransforms={}
			for _,joint in pairs({Shoulder=item.Shoulder,Elbow=item.Elbow,Wrist=item.Wrist}) do
				item.SavedTransforms[joint]=joint.Transform
			end
			item.ReadyHandRotation=root.CFrame.Rotation:Inverse()*item.Hand.CFrame.Rotation
			local point=if item.Wrist and item.Wrist.Part1==item.Hand
				then (item.Hand.CFrame*item.Wrist.C1).Position else (item.Hand.CFrame*item.Socket).Position
			item.ReadyWrist=root.CFrame:PointToObjectSpace(point)
		end
	end
	activeSwing={Start=os.clock(),Hits=0,Rate=if class=="Dagger" then playbackRate else 1,Beat=nil}
	status.Text=if class=="Dagger" then "Right slash" else "Swinging..."
end
for i,name in ipairs(classes) do classButtons[name]=button(name,8+(i-1)*96,35,92,32,function() class=name;equip() end) end
for i,name in ipairs(rarity) do stageButtons[i]=button(name,8+(i-1)*48,76,44,30,function() stage=i;equip() end) end
for i,value in ipairs(scalePresets) do
	scaleButtons[i]=button(("%.2gx"):format(value),8+(i-1)*57,140,53,29,function() scaleIndex=i;equip() end)
end
swingButton=button("ATTACK  [F]",8,183,190,43,function() swing(false) end)
specialButton=button("SPECIAL  [G] · simulate crit / proc",8,285,284,34,function() swing(true) end)
specialButton.Visible=false
speedButton=button("1x SPEED",202,6,90,23,function()
	if activeSwing then return end
	speedPresetIndex=speedPresetIndex%#speedPresets+1
	playbackRate=speedPresets[speedPresetIndex]
	speedButton.Text=("%gx SPEED"):format(playbackRate)
	updateClipLabel()
end)
speedButton.Visible=false
button("RESET",204,183,88,43,function() scaleIndex=2;equip() end)
previousClipButton=button("◀ PREV CLIP",8,251,138,29,function() cycleClip(-1) end)
nextClipButton=button("NEXT CLIP ▶",154,251,138,29,function() cycleClip(1) end)
previousClipButton.Visible=false;nextClipButton.Visible=false;clipLabel.Visible=false
local inputConnection=Input.InputBegan:Connect(function(input,processed)
	if processed or Input:GetFocusedTextBox() then return end
	if input.KeyCode==Enum.KeyCode.F then swing(false) elseif input.KeyCode==Enum.KeyCode.G then swing(true) end
end)
-- Animator writes Transform before PreSimulation; solve after it, then
-- let the engine apply the entire shoulder/elbow/wrist chain together.
local poseConnection=RunService.PreSimulation:Connect(function(dt)
	if class=="Battlehammer" and hammerRig then poseHammer(dt);return end
	if class~="Dagger" or not activeSwing or activeSwing.Imported or not root or not root.Parent then return end
	if not DaggerCombo then
		local module=script.Parent:FindFirstChild("DevDaggerCombo")
		if not module then stopSwing();return end
		local ok,result=pcall(require,module)
		if not ok then stopSwing();warn("[WeaponArena] "..tostring(result));return end
		DaggerCombo=result
	end
	local t=math.clamp((os.clock()-activeSwing.Start)*activeSwing.Rate,0,DaggerCombo.Duration)
	for _,item in ipairs(held) do
		if item.Hand.Parent then poseDagger(item,t) end
	end
end)
local lastCheck=0
local loggedArena=nil
local renderName="DevWeaponArenaGrip_"..player.UserId
RunService:BindToRenderStep(renderName,Enum.RenderPriority.Character.Value+1,function()
	local now=os.clock()
	if now-lastCheck>0.20 then
		lastCheck=now
		local found=findArena()
		if found~=arena then clear();arena=found;panel.Visible=found~=nil;if found then equip() end end
		if arena and loggedArena~=arena then
			loggedArena=arena
			local racks=arena:FindFirstChild("PreviewWeapons")
			print("[WeaponArena] Arena streamed; rack models: "..tostring(racks and #racks:GetChildren() or 0))
		end
		if arena and #held==0 then equip() end
		if arena and class=="Dagger" and not activeSwing then updateClipLabel() end
	end
	if #held==0 then return end
	if not arena or not root or not root.Parent then clear();return end
	for _,item in ipairs(held) do if not item.Hand.Parent then clear();return end end
	if activeSwing and activeSwing.Imported then
		local elapsed=now-activeSwing.Start
		if not importedTrack or (elapsed>5 and importedTrack.Length<=0) then
			stopSwing();status.Text="Animation unavailable / permission blocked. See Output."
			warn("[FreeAnimation] Clip did not load; check asset ownership and permissions.")
			return
		end
		if activeSwing.SingleAttack and importedTrack.Length>0 then
			local spec=(if class=="Axe" then AxeAttacks else DaggerAttacks).Specs[activeSwing.SingleAttack]
			local t=importedTrack.TimePosition
			local previous=activeSwing.PreviousTime
			local windowStart=activeSwing.ActiveStart or spec.ActiveStart
			local windowEnd=activeSwing.ActiveEnd or spec.ActiveEnd
			local inWindow=t>=windowStart and previous<=windowEnd and t>=previous
			for _,item in ipairs(held) do
				local eligible=spec.Side=="Both" or spec.Side==(if item.Side==1 then "Right" else "Left")
				local release=eligible and inWindow
				for _,trail in ipairs(item.Trails) do trail.Enabled=release and t<=windowEnd end
				if release then
					tryHit(item)
				else
					-- Seed swept endpoints before the active window; no
					-- damage or trails during windup/recovery.
					item.PreviousA=item.Anchor.CFrame:PointToWorldSpace(item.ContactA)
					item.PreviousB=item.Anchor.CFrame:PointToWorldSpace(item.ContactB)
				end
			end
			activeSwing.PreviousTime=t
		end
		if (importedTrack.Length>0 and not importedTrack.IsPlaying) or elapsed>65 then
			local single,hits=activeSwing.SingleAttack,activeSwing.Hits
			stopSwing()
			status.Text=if single then (if hits>0 then "Contact (1) · attack again" else "Miss · approach practice trunk")
				else "Preview finished · choose next clip or press F"
		end
		return
	end
	if activeSwing and activeSwing.HammerKind then
		local swingState=activeSwing
		local spec=HammerPose.Specs[swingState.HammerKind]
		local t=(now-swingState.Start)*swingState.Rate
		local item=held[1]
		local release=t>=spec.ActiveStart and swingState.PreviousTime<=spec.ActiveEnd
		for _,trail in ipairs(item.Trails) do trail.Enabled=release and t<=spec.ActiveEnd end
		if release then tryHit(item) else
			item.PreviousA=item.Anchor.CFrame:PointToWorldSpace(item.ContactA)
			item.PreviousB=item.Anchor.CFrame:PointToWorldSpace(item.ContactB)
		end
		-- Ground impact is a local visual preview, not damage. Only emit
		-- if the striking face actually reaches close to the arena floor.
		if swingState.HammerKind=="Special" and not swingState.GroundPlayed and t>=spec.Impact and swingState.PreviousTime<=spec.ActiveEnd then
			local a=item.Anchor.CFrame:PointToWorldSpace(item.ContactA)
			local b=item.Anchor.CFrame:PointToWorldSpace(item.ContactB)
			local q=if a.Y<b.Y then a else b
			local floorY=arena:GetAttribute("ArenaCenter").Y
			if q.Y<=floorY+0.75 and q.Y>=floorY-1.0 then
				swingState.GroundPlayed=true
				if swingState.Hits==0 then
					local ground=Vector3.new(q.X,floorY,q.Z)
					impact(ground,ground)
				end
			end
		end
		swingState.PreviousTime=t
		if t>=spec.Duration then
			local hit=swingState.Hits>0 or swingState.GroundPlayed
			stopSwing()
			status.Text=if hit then "Impact · swing again" else "Hammer ready · F chop / G smash"
		end
		return
	end
	if activeSwing then
		local elapsed=(now-activeSwing.Start)*activeSwing.Rate
		local finished
		if class=="Dagger" then
			if not DaggerCombo then return end
			local t=math.clamp(elapsed,0,DaggerCombo.Duration)
			finished=elapsed>=DaggerCombo.Duration
			local yaw,pitch=DaggerCombo.Body(t)
			applyBodyRotation(waist,restWaist,pitch,yaw,0)
			local beat=DaggerCombo.Beat(t)
			if activeSwing.Beat~=beat then activeSwing.Beat=beat;status.Text=beat end
			for _,item in ipairs(held) do
				local strike=DaggerCombo.Strike(item.Side==1 and "Right" or "Left",t)
				if strike~=item.StrikeId then
					item.StrikeId=strike;item.Hit=false
					item.PreviousA=nil;item.PreviousB=nil
				end
				for _,trail in ipairs(item.Trails) do trail.Enabled=strike~=nil end
				if strike then tryHit(item) end
			end
		else
			local t=math.clamp(elapsed/configs[class].Duration,0,1)
			finished=t>=1
			for _,item in ipairs(held) do
				if t>0 and t<1 then swingArm(item,t) else restoreArm(item) end
				local release=t>0.20 and t<0.83
				for _,trail in ipairs(item.Trails) do trail.Enabled=release end
				if release then tryHit(item) end
			end
		end
		if finished then
			local hits=activeSwing.Hits;stopSwing()
			status.Text=if hits>0 then ("Contact (%d) · swing again"):format(hits) else "Miss · move closer and face the trunk"
		end
	end
end)
local characterConnection=player.CharacterRemoving:Connect(function() clear();arena=nil;panel.Visible=false end)
script.Destroying:Connect(function()
	clear();poseConnection:Disconnect();inputConnection:Disconnect();RunService:UnbindFromRenderStep(renderName);characterConnection:Disconnect();previewFolder:Destroy();gui:Destroy()
end)
