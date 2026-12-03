-- Studio-only local weapon VFX preview. Never creates a Tool, invokes
-- a combat/forge remote, changes inventory, or damages a live tree.
local RunService=game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local TweenService=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Workspace=game:GetService("Workspace")
local Geometry=require(game:GetService("ReplicatedStorage").Shared.MaterialGeometry)
local player=Players.LocalPlayer
local gui=Instance.new("ScreenGui");gui.Name="WeaponArenaControls";gui.ResetOnSpawn=false;gui.DisplayOrder=999;gui.Parent=player:WaitForChild("PlayerGui")
local panel=Instance.new("Frame");panel.Size=UDim2.fromOffset(300,302);panel.Position=UDim2.new(0,14,1,-316)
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
label("WEAPON VFX ARENA",8,6,284,22,15)
local status=label("Choose a class and stage.",8,235,284,39,12)
label("F or SWING · preview only",8,276,284,18,11)
local sizeLabel=label("Weapon scale",8,114,284,20,12)
local classes={"Dagger","Axe","Battlehammer"}
local rarity={"I","II","III","IV","V","VI"}
local class,stage="Axe",1
local arena,root
local held={}
local activeSwing=nil
local scalePresets={Geometry.WEAPON_MIN_SCALE,1,1.5,2,Geometry.WEAPON_MAX_SCALE}
local scaleIndex=2
local energy=Color3.fromRGB(255,119,187)
local classButtons,stageButtons,scaleButtons={},{},{}
local configs={
	Dagger={Duration=0.38,Trail=0.14,BaseScale=0.34},
	Axe={Duration=0.58,Trail=0.22,BaseScale=0.44},
	Battlehammer={Duration=0.78,Trail=0.28,BaseScale=0.44},
}
local function stopSwing()
	for _,item in ipairs(held) do
		for _,trail in ipairs(item.Trails) do trail.Enabled=false end
	end
	activeSwing=nil
end
local function clear()
	stopSwing()
	for _,item in ipairs(held) do
		-- Restore the entire arena pose, not just the swing pose.
		-- Original joints belong to the avatar/Animator.
		for motor,original in pairs(item.RestJoints) do
			if motor.Parent then motor.C0=original end
		end
		item.Weapon:Destroy()
	end
	table.clear(held);root=nil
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
-- Grip alignment: the avatar's grip frame and the weapon's grip frame
-- are different spaces. Weapon +Y follows the shaft, +X is the axe edge.
-- Native grip position stays authoritative; orient the wrist to the
-- weapon rather than rotating the model independently through the fist.
local function palmPosition(item)
	local attachment=item.GripAttachment
	if attachment and attachment.Parent==item.Hand then
		return attachment.WorldPosition
	end
	local hand=item.Hand
	local offset=if item.IsR6 then -hand.Size.Y*0.40 else 0
	return hand.CFrame:PointToWorldSpace(Vector3.new(0,offset,0))
end
local function orientation(axis,edge)
	local y=root.CFrame:VectorToWorldSpace(axis.Unit)
	local x=root.CFrame:VectorToWorldSpace(edge)
	local projected=x-y*x:Dot(y)
	if projected.Magnitude<0.001 then
		x=root.CFrame.RightVector;projected=x-y*x:Dot(y)
	end
	x=projected.Unit
	return CFrame.fromMatrix(Vector3.zero,x,y,x:Cross(y))
end
local function weaponRotation(item,t)
	local side=item.Side
	local size=scalePresets[scaleIndex]
	local big=math.clamp((size-1)/1.5,0,1)
	local axis,edge
	if class=="Dagger" then
		-- Matching forward grips: slightly raised tips, both away from
		-- the player. Large daggers flare out rather than crossing.
		if t==nil then
			axis=Vector3.new(side*(0.18+0.28*big),0.82-0.24*big,-0.57-0.12*big)
		else
			local angle=side*math.rad(65-130*t)
			axis=Vector3.new(math.sin(angle),0.36,-math.cos(angle))
		end
		edge=Vector3.new(side,0,0)
	elseif class=="Axe" then
		-- Ready pose leans forward and outward at a low diagonal.
		-- +X cutting edge projects forward/down, never back at the torso.
		if t==nil then
			axis=Vector3.new(0.38+0.18*big,0.66-0.35*big,-0.68)
		else
			local angle=math.rad(68-136*t)
			axis=Vector3.new(math.sin(angle)*0.88,0.42,-math.cos(angle)*0.82)
		end
		edge=Vector3.new(0,0,-1)
	else
		-- Carry a heavy hammer low and forward, with the striking
		-- barrel across the movement direction, not across the face.
		if t==nil then
			axis=Vector3.new(0.45+0.10*big,0.20-0.13*big,-0.89)
			edge=Vector3.new(1,0,0)
		else
			local angle=math.rad(-25+135*t)
			axis=Vector3.new(0.22,math.cos(angle),-math.sin(angle))
			edge=Vector3.new(1,0,0)
		end
	end
	return orientation(axis,edge)
end
local function setJointWorldRotation(motor,rest,desiredPart1)
	if not motor or not motor.Parent or not motor.Part0 or not motor.Part1 then return end
	-- Motor6D: Part0*C0*Transform = Part1*C1. Solve the rotational
	-- component while retaining the rig's original joint location.
	local localRotation=motor.Part0.CFrame.Rotation:Inverse()*desiredPart1.Rotation
		*motor.C1.Rotation*motor.Transform.Rotation:Inverse()
	motor.C0=CFrame.new(rest.Position)*localRotation
end
local function poseArm(item,t,rotation)
	local shoulder=item.Shoulder
	local elbow=item.Elbow
	local wrist=item.Wrist
	local side=item.Side
	local big=math.clamp((scalePresets[scaleIndex]-1)/1.5,0,1)
	-- Shift the resting arms away from the sides and slightly forward.
	-- This leaves actual room for the grip and pommel. Animate from
	-- this pose, not from the unarmed avatar's idle pose.
	local motion=if t then math.sin(math.pi*t) else 0
	local forward=if class=="Battlehammer" then -0.40 elseif class=="Dagger" then -0.32 else -0.35
	local yaw=if t then side*math.rad((if class=="Axe" then -65+130*t else -32+64*t))*motion else 0
	local pitch=if t then math.rad((if class=="Battlehammer" then -105+155*t else -60+90*t))*motion else 0
	if shoulder and shoulder.Parent then
		local rest=item.RestJoints[shoulder]
		-- Apply a body-space pose delta to the actual joint, preserving
		-- left/right rig joint conventions.
		local part0=shoulder.Part0
		if part0 then
			local delta=root.CFrame.Rotation*CFrame.Angles(forward+pitch,yaw,side*(0.14+0.16*big+0.10*motion))*root.CFrame.Rotation:Inverse()
			local localDelta=part0.CFrame.Rotation:Inverse()*delta*part0.CFrame.Rotation
			shoulder.C0=CFrame.new(rest.Position)*localDelta*rest.Rotation
		end
	end
	if elbow and elbow.Parent then
		local rest=item.RestJoints[elbow]
		-- Modest ready bend; no detached hands or translated joints.
		elbow.C0=rest*CFrame.Angles(math.rad(22+22*motion),0,0)
	end
	if wrist and wrist.Parent then
		local gripLocal=if item.GripAttachment then item.GripAttachment.CFrame.Rotation else CFrame.identity
		setJointWorldRotation(wrist,item.RestJoints[wrist],rotation*gripLocal:Inverse())
	elseif item.IsR6 and shoulder and shoulder.Part0 then
		-- R6 has no separate wrist. Retain the shoulder pose instead of
		-- rotating the entire arm unnaturally to force a grip.
	end
end
local function heldFrame(item,t)
	local rotation=weaponRotation(item,t)
	poseArm(item,t,rotation)
	return CFrame.new(palmPosition(item))*rotation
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
	local gripAttachment=hand:FindFirstChild(sideName.."GripAttachment")
	if not gripAttachment or not gripAttachment:IsA("Attachment") then gripAttachment=nil end
	local shoulder,elbow,wrist
	local restJoints={}
	for _,p in ipairs(character:GetDescendants()) do
		if p:IsA("Motor6D") then
			if p.Name==sideName.."Shoulder" or p.Name==sideName.." Shoulder" then shoulder=p;restJoints[p]=p.C0
			elseif p.Name==sideName.."Elbow" then elbow=p;restJoints[p]=p.C0
			elseif p.Name==sideName.."Wrist" then wrist=p;restJoints[p]=p.C0 end
		end
	end
	local item={Hand=hand,Side=side,GripAttachment=gripAttachment,IsR6=hand.Name==sideName.." Arm",
		Shoulder=shoulder,Elbow=elbow,Wrist=wrist,RestJoints=restJoints,Trails={}}
	local weapon=source:Clone();weapon.Name="LocalArenaWeapon_"..sideName
	-- An invisible PrimaryPart at the original grip is the authoritative
	-- pivot before scale or movement. Avoid depending on cloned
	-- WorldPivot offsets or a model bounding-box center.
	local anchor=Instance.new("Part");anchor.Name="GripPivot";anchor.Size=Vector3.new(0.1,0.1,0.1)
	anchor.Transparency=1;anchor.Anchored=true;anchor.CanCollide=false;anchor.CanTouch=false;anchor.CanQuery=false
	anchor.CastShadow=false;anchor.CFrame=grip;anchor.Parent=weapon
	weapon.PrimaryPart=anchor
	for _,p in ipairs(weapon:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false
		elseif p:IsA("ParticleEmitter") or p:IsA("PointLight") then p.Enabled=p:GetAttribute("ArenaOriginalEnabled")==true end
	end
	local scale=configs[class].BaseScale*scalePresets[scaleIndex]
	weapon:ScaleTo(scale)
	item.Weapon=weapon;item.Anchor=anchor
	local a,b
	if class=="Dagger" then a=Vector3.new(0,2.45,0);b=Vector3.new((stage-1)*0.23,6.40+(stage-1)*0.32,0)
	elseif class=="Axe" then a=Vector3.new(0.65,4.175,0);b=Vector3.new(if stage==1 then 2.65 else 2.92+(stage-1)*0.20,4.175,0)
	else a=Vector3.new(1.25,4.5,0);b=Vector3.new(2.50+(stage-1)*0.19,4.5,0) end
	item.ContactA=a*scale;item.ContactB=b*scale
	if stage>=2 then
		table.insert(item.Trails,addTrail(anchor,item.ContactA,item.ContactB,false))
		if stage>=5 then
			table.insert(item.Trails,addTrail(anchor,(a-Vector3.new(0.10,0.10,0))*scale,(b+Vector3.new(0.12,0.15,0))*scale,true))
		end
	end
	weapon:PivotTo(heldFrame(item));weapon.Parent=Workspace
	return item
end
local function equip()
	clear()
	if not arena then return end
	local racks=arena:FindFirstChild("PreviewWeapons")
	local source=racks and racks:FindFirstChild(class.."_"..stage)
	local character=player.Character
	root=character and character:FindFirstChild("HumanoidRootPart")
	if not source or not root then status.Text="Preview not ready.";return end
	local grip=source:GetAttribute("ArenaGripFrame")
	if typeof(grip)~="CFrame" then status.Text="Missing preview grip.";return end
	for _,side in ipairs(if class=="Dagger" then {1,-1} else {1}) do
		local item=makeHeld(source,grip,character,side)
		if not item then clear();status.Text="Waiting for grip attachment.";return end
		table.insert(held,item)
	end
	for name,bn in pairs(classButtons) do bn.BackgroundColor3=if name==class then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	for i,bn in pairs(stageButtons) do bn.BackgroundColor3=if i==stage then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	for i,bn in pairs(scaleButtons) do bn.BackgroundColor3=if i==scaleIndex then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	sizeLabel.Text=("Scale %.2fx · relative to normal"):format(scalePresets[scaleIndex])
	status.Text=(if class=="Dagger" then "Dual daggers" else class).." · Stage "..rarity[stage].." · "..(if stage==1 then "physical impact only" else "swing trail enabled")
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
	local folder=arena:FindFirstChild("ArenaTargets")
	if not folder then return end
	local a=item.Anchor.CFrame:PointToWorldSpace(item.ContactA)
	local b=item.Anchor.CFrame:PointToWorldSpace(item.ContactB)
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
		for i=0,samples do
			local q=a:Lerp(b,i/samples)
			local horizontal=Vector3.new(q.X-c.X,0,q.Z-c.Z)
			if horizontal.Magnitude<=1.7 and math.abs(q.Y-c.Y)<=3.6 then hit=q;break end
		end
		if hit then
			item.Hit=true;activeSwing.Hits+=1;impact(hit,Vector3.new(c.X,c.Y-3.5,c.Z))
			status.Text=class.." · contact! Stage "..rarity[stage]
			return
		end
	end
end
local function swing()
	if not panel.Visible or #held==0 or activeSwing then return end
	for _,item in ipairs(held) do
		if not item.Hand.Parent then return end
		item.Hit=false
	end
	activeSwing={Start=os.clock(),Hits=0};status.Text="Swinging..."
end
for i,name in ipairs(classes) do classButtons[name]=button(name,8+(i-1)*96,35,92,32,function() class=name;equip() end) end
for i,name in ipairs(rarity) do stageButtons[i]=button(name,8+(i-1)*48,76,44,30,function() stage=i;equip() end) end
for i,value in ipairs(scalePresets) do
	scaleButtons[i]=button(("%.2gx"):format(value),8+(i-1)*57,140,53,29,function() scaleIndex=i;equip() end)
end
button("SWING  [F]",8,183,190,43,swing)
button("RESET",204,183,88,43,function() scaleIndex=2;equip() end)
local inputConnection=Input.InputBegan:Connect(function(input,processed)
	if not processed and input.KeyCode==Enum.KeyCode.F and not Input:GetFocusedTextBox() then swing() end
end)
local lastCheck=0
local renderName="DevWeaponArenaGrip_"..player.UserId
RunService:BindToRenderStep(renderName,Enum.RenderPriority.Character.Value+1,function()
	local now=os.clock()
	if now-lastCheck>0.20 then
		lastCheck=now
		local found=findArena()
		if found~=arena then clear();arena=found;panel.Visible=found~=nil;if found then equip() end end
		if arena and #held==0 then equip() end
	end
	if #held==0 then return end
	if not arena or not root or not root.Parent then clear();return end
	for _,item in ipairs(held) do if not item.Hand.Parent then clear();return end end
	if activeSwing then
		local finished=true
		for _,item in ipairs(held) do
			local delay=if class=="Dagger" and item.Side==-1 then 0.10 else 0
			local t=math.clamp((now-activeSwing.Start-delay)/configs[class].Duration,0,1)
			if t<1 then finished=false end
			-- Both hands use the same class pose solver, with a staggered
			-- mirrored dagger swing. Return to the ready pose at the end.
			item.Weapon:PivotTo(heldFrame(item,if t>0 and t<1 then t else nil))
			local release=t>0.20 and t<0.83
			for _,trail in ipairs(item.Trails) do trail.Enabled=release end
			if release then tryHit(item) end
		end
		if finished then
			local hits=activeSwing.Hits;stopSwing()
			status.Text=if hits>0 then ("Contact (%d) · swing again"):format(hits) else "Miss · move closer and face the trunk"
		end
	else
		for _,item in ipairs(held) do item.Weapon:PivotTo(heldFrame(item)) end
	end
end)
local characterConnection=player.CharacterRemoving:Connect(function() clear();arena=nil;panel.Visible=false end)
script.Destroying:Connect(function()
	clear();inputConnection:Disconnect();RunService:UnbindFromRenderStep(renderName);characterConnection:Disconnect();gui:Destroy()
end)
