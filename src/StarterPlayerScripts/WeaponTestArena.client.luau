-- Studio-only local weapon VFX preview. Never creates a Tool, invokes
-- a combat/forge remote, changes inventory, or damages a live tree.
local RunService=game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local TweenService=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Workspace=game:GetService("Workspace")
local player=Players.LocalPlayer
local gui=Instance.new("ScreenGui");gui.Name="WeaponArenaControls";gui.ResetOnSpawn=false;gui.DisplayOrder=999;gui.Parent=player:WaitForChild("PlayerGui")
local panel=Instance.new("Frame");panel.Size=UDim2.fromOffset(280,238);panel.Position=UDim2.new(0,14,1,-252)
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
label("WEAPON VFX ARENA",8,6,264,22,15)
local status=label("Choose a class and stage.",8,172,264,38,12)
label("F or SWING · preview only",8,211,264,18,11)
local classes={"Dagger","Axe","Battlehammer"}
local rarity={"I","II","III","IV","V","VI"}
local class,stage="Axe",1
local arena,weapon,trail,trail2,root,hand,shoulder,originalC0
local activeSwing=nil
local scale=0.44
local energy=Color3.fromRGB(255,119,187)
local classButtons,stageButtons={},{}
local configs={
	Dagger={Duration=0.32,Reach=3.5,Trail=0.14,Width=0.58},
	Axe={Duration=0.58,Reach=4.3,Trail=0.22,Width=0.85},
	Battlehammer={Duration=0.78,Reach=4.7,Trail=0.28,Width=1.10},
}
local function stopSwing()
	if trail then trail.Enabled=false end
	if trail2 then trail2.Enabled=false end
	if shoulder and shoulder.Parent and originalC0 then shoulder.C0=originalC0 end
	originalC0=nil;activeSwing=nil
end
local function clear()
	stopSwing()
	if weapon then weapon:Destroy() end
	weapon=nil;trail=nil;trail2=nil;hand=nil;shoulder=nil;root=nil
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
local function heldFrame(t)
	-- Anchor the grip at the actual hand, but author the swing direction
	-- in player-root coordinates. This keeps the blade aimed forward
	-- regardless of R6/R15 hand joint conventions.
	local axis,edge
	if t==nil then
		axis=Vector3.new(0.08,0.96,-0.27)
		edge=Vector3.new(0,0,-1)
	elseif class=="Battlehammer" then
		local angle=math.rad(-35+155*t)
		axis=Vector3.new(0,math.cos(angle),-math.sin(angle))
		edge=Vector3.new(0,-math.sin(angle),-math.cos(angle))
	else
		local angle=math.rad(if class=="Axe" then 95-190*t else 50-100*t)
		axis=Vector3.new(math.sin(angle),if class=="Axe" then 0.24 else 0.10,-math.cos(angle))
		edge=Vector3.new(-math.cos(angle),0,-math.sin(angle))
	end
	local y=root.CFrame:VectorToWorldSpace(axis.Unit)
	local x=root.CFrame:VectorToWorldSpace(edge)
	x=(x-y*x:Dot(y)).Unit
	local gripPosition=hand.CFrame:PointToWorldSpace(Vector3.new(0,-0.12,-0.04))
	return CFrame.fromMatrix(gripPosition,x,y,x:Cross(y))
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
local function equip()
	clear()
	if not arena then return end
	local racks=arena:FindFirstChild("PreviewWeapons")
	local source=racks and racks:FindFirstChild(class.."_"..stage)
	local character=player.Character
	hand=character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	root=character and character:FindFirstChild("HumanoidRootPart")
	if not source or not hand or not root then status.Text="Preview not ready.";return end
	for _,p in ipairs(character:GetDescendants()) do
		if p:IsA("Motor6D") and (p.Name=="RightShoulder" or p.Name=="Right Shoulder") then shoulder=p;break end
	end
	local grip=source:GetAttribute("ArenaGripFrame")
	if typeof(grip)~="CFrame" then status.Text="Missing preview grip.";return end
	weapon=source:Clone();weapon.Name="LocalArenaWeapon";weapon.WorldPivot=grip
	for _,p in ipairs(weapon:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false
		elseif p:IsA("ParticleEmitter") or p:IsA("PointLight") then p.Enabled=p:GetAttribute("ArenaOriginalEnabled")==true end
	end
	weapon:ScaleTo(scale)
	local anchor=Instance.new("Part");anchor.Name="TrailAnchor";anchor.Size=Vector3.new(0.1,0.1,0.1)
	anchor.Transparency=1;anchor.Anchored=true;anchor.CanCollide=false;anchor.CanTouch=false;anchor.CanQuery=false;anchor.CFrame=grip;anchor.Parent=weapon
	-- Real blade positions relative to grip, scaled with the held mesh.
	local a,b
	if class=="Dagger" then a=Vector3.new(0,2.45,0);b=Vector3.new((stage-1)*0.23,6.40+(stage-1)*0.32,0)
	elseif class=="Axe" then a=Vector3.new(0.65,4.175,0);b=Vector3.new(if stage==1 then 2.65 else 2.92+(stage-1)*0.20,4.175,0)
	else a=Vector3.new(1.25,4.5,0);b=Vector3.new(2.50+(stage-1)*0.19,4.5,0) end
	-- The helper stores local contact sites even for Stage I (no trail).
	anchor:SetAttribute("ContactA",a*scale);anchor:SetAttribute("ContactB",b*scale)
	if stage>=2 then
		trail=addTrail(anchor,a*scale,b*scale,false)
		if stage>=5 then trail2=addTrail(anchor,(a-Vector3.new(0.10,0.10,0))*scale,(b+Vector3.new(0.12,0.15,0))*scale,true) end
	end
	weapon:PivotTo(heldFrame());weapon.Parent=Workspace
	for name,bn in pairs(classButtons) do bn.BackgroundColor3=if name==class then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	for i,bn in pairs(stageButtons) do bn.BackgroundColor3=if i==stage then Color3.fromRGB(83,137,93) else Color3.fromRGB(62,91,72) end
	status.Text=class.." · Stage "..rarity[stage].." · "..(if stage==1 then "physical impact only" else "swing trail enabled")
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
local function tryHit()
	if not activeSwing or activeSwing.Hit or not weapon or not arena then return end
	local folder=arena:FindFirstChild("ArenaTargets")
	local anchor=weapon:FindFirstChild("TrailAnchor")
	if not folder or not anchor then return end
	local a=anchor.CFrame:PointToWorldSpace(anchor:GetAttribute("ContactA"))
	local b=anchor.CFrame:PointToWorldSpace(anchor:GetAttribute("ContactB"))
	for _,dummy in ipairs(folder:GetChildren()) do
		local trunk=dummy:FindFirstChild("ContactTrunk")
		if not trunk or not trunk:GetAttribute("ArenaDummy") then continue end
		local c=trunk.Position
		local offset=c-root.Position
		-- Preview-only contact envelope in front of player, not a live
		-- damage calculation. Also sample the actual swept blade segment.
		local flat=Vector3.new(offset.X,0,offset.Z)
		if flat.Magnitude>configs[class].Reach+1.4 or flat:Dot(root.CFrame.LookVector)<0.25 then continue end
		local hit
		for i=0,8 do
			local q=a:Lerp(b,i/8)
			local horizontal=Vector3.new(q.X-c.X,0,q.Z-c.Z)
			if horizontal.Magnitude<=1.7 and math.abs(q.Y-c.Y)<=3.6 then hit=q;break end
		end
		if hit then
			activeSwing.Hit=true;impact(hit,Vector3.new(c.X,c.Y-3.5,c.Z))
			status.Text=class.." · contact! Stage "..rarity[stage]
			return
		end
	end
end
local function swing()
	if not panel.Visible or not weapon or activeSwing or not hand or not hand.Parent then return end
	originalC0=shoulder and shoulder.C0 or nil
	activeSwing={Start=os.clock(),Hit=false};status.Text="Swinging..."
end
for i,name in ipairs(classes) do classButtons[name]=button(name,8+(i-1)*89,35,85,32,function() class=name;equip() end) end
for i,name in ipairs(rarity) do stageButtons[i]=button(name,8+(i-1)*44,76,40,30,function() stage=i;equip() end) end
button("SWING  [F]",8,119,176,43,swing)
button("RESET",190,119,82,43,function() equip() end)
local inputConnection=Input.InputBegan:Connect(function(input,processed)
	if not processed and input.KeyCode==Enum.KeyCode.F and not Input:GetFocusedTextBox() then swing() end
end)
local lastCheck=0
local renderConnection=RunService.RenderStepped:Connect(function()
	local now=os.clock()
	if now-lastCheck>0.20 then
		lastCheck=now
		local found=findArena()
		if found~=arena then clear();arena=found;panel.Visible=found~=nil;if found then equip() end end
		if arena and not weapon then equip() end
	end
	if not weapon then return end
	if not arena or not hand or not hand.Parent or not root or not root.Parent then clear();return end
	if activeSwing then
		local t=math.clamp((now-activeSwing.Start)/configs[class].Duration,0,1)
		local motion=math.sin(math.pi*t)
		-- Different local procedural windup/release arcs. These are
		-- placeholders, not uploaded character animation assets.
		local yaw=if class=="Axe" then math.rad(-80+160*t) else math.rad(-25+50*t)
		local pitch=if class=="Battlehammer" then math.rad(-125+175*t) else math.rad(-65+95*t)
		if shoulder and originalC0 then
			shoulder.C0=originalC0*CFrame.Angles(pitch*motion,yaw*motion,math.rad(18)*motion)
		end
		weapon:PivotTo(heldFrame(t))
		local release=t>0.20 and t<0.83
		if trail then trail.Enabled=release end
		if trail2 then trail2.Enabled=release end
		if release then tryHit() end
		if t>=1 then
			local hit=activeSwing.Hit;stopSwing()
			status.Text=if hit then "Contact · swing again" else "Miss · move closer and face the trunk"
		end
	else weapon:PivotTo(heldFrame()) end
end)
local characterConnection=player.CharacterRemoving:Connect(function() clear();arena=nil;panel.Visible=false end)
script.Destroying:Connect(function()
	clear();inputConnection:Disconnect();renderConnection:Disconnect();characterConnection:Disconnect();gui:Destroy()
end)
