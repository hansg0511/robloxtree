-- Gallery-only second visual pass. Class + rarity shape geometry is
-- independent of the primary species palette. No gameplay changes.
local RunService=game:GetService("RunService")
local G=require(script.Parent.WeaponFinishGeometry)
local E={}
local IRON=Color3.fromRGB(132,148,167)
local EDGE=Color3.fromRGB(217,230,240)
local DARK=Color3.fromRGB(57,68,84)
local GOLD=Color3.fromRGB(224,179,102)
local PALE=Color3.fromRGB(255,238,201)
local FLOOR=Color3.fromRGB(51,50,65)
local STAND=Color3.fromRGB(85,81,102)
local PALETTES={
	Candybark={Base=Color3.fromRGB(194,61,111),Accent=Color3.fromRGB(255,226,186),Energy=Color3.fromRGB(255,119,187),Grip=Color3.fromRGB(101,48,78)},
	Oak={Base=Color3.fromRGB(130,80,47),Accent=Color3.fromRGB(228,188,113),Energy=Color3.fromRGB(255,181,78),Grip=Color3.fromRGB(75,48,37)},
	Bamboo={Base=Color3.fromRGB(68,144,94),Accent=Color3.fromRGB(180,224,138),Energy=Color3.fromRGB(111,255,199),Grip=Color3.fromRGB(36,75,63)},
}
local STAGES={{"I","COMMON / UNCOMMON"},{"II","RARE / EPIC"},{"III","LEGENDARY / MYTHICAL"},{"IV","ULTRA / DIVINE"},{"V","CELESTIAL / ETERNAL"},{"VI","PRIMORDIAL / TRANSCENDENT"}}
local CLASSES={"Dagger","Axe","Battlehammer"}
local function buildWeapon(model,class,stage,frame,species,H,cache)
	local s=H.Classes[class]
	local y,w,L,g=s.HeadY,s.Width,s.Length,s.Grip
	local P=assert(PALETTES[species])
	local prefix=class..":"..stage..":"
	local function loft(name,profile,cf,color,material,sides)
		return G.Loft(model,name,prefix..name,profile,frame*cf,color,material,cache,H,sides or 10)
	end
	local function ring(name,at,r,h,color,material)
		return loft(name,{{-h/2,r*0.82,r*0.82},{-h*0.30,r,r},{h*0.30,r,r},{h/2,r*0.82,r*0.82}},CFrame.new(0,at,0),color,material,12)
	end
	local function blade(name,rows,cf,color)
		return G.Blade(model,name,prefix..name,rows,frame*cf,color,cache,H.Plate)
	end
	local function crystal(name,x,py,z,r,color,glow)
		local p=loft(name,{{-r,0.018,0.018},{-r*0.25,r*0.48,r*0.35},{r*0.22,r*0.48,r*0.35},{r,0.018,0.018}},
			CFrame.new(x,py,z),color,if glow then Enum.Material.Neon else Enum.Material.Glass,6)
		if glow then p.CastShadow=false end
		return p
	end
	-- Continuous rounded shaft, narrow dark grip and species accents.
	-- Rarity never changes the grip socket or overall gameplay scale.
	local r=w*0.43
	loft("Shaft",{{0,r*0.82,r*0.82},{0.20,r,r},{g,r,r},{L-0.22,r*0.90,r*0.90},{L,r*0.72,r*0.72}},
		CFrame.new(),P.Base,Enum.Material.Plastic,12)
	loft("Grip",{{0,r*1.08,r*1.08},{0.16,r*1.17,r*1.17},{g-0.16,r*1.17,r*1.17},{g,r*1.08,r*1.08}},
		CFrame.new(),P.Grip,Enum.Material.Plastic,12)
	-- Slim bands rather than stacked square blocks. A single primary
	-- palette controls all species accents; mixed mapping is deferred.
	for i=1,3 do ring("GripRib"..i,g*i/4,r*1.20,0.075,P.Accent,Enum.Material.Plastic) end
	for i=1,3 do
		ring("ShaftInlay"..i,g+(L-g)*i/4,r*1.015,0.10,P.Accent,Enum.Material.Plastic)
	end
	local trim=if stage==1 then DARK else GOLD
	ring("GripBottom",0.08,r*1.30,0.20,trim,Enum.Material.Metal)
	ring("GripTop",g,r*1.30,0.20,trim,Enum.Material.Metal)
	ring("Socket",L-0.16,r*1.48,0.34,trim,Enum.Material.Metal)
	local pr=r*(1.28+stage*0.045)
	loft("Pommel",{{-0.67,0.02,0.02},{-0.42,pr,pr},{-0.12,pr*0.82,pr*0.82},{0,pr*0.50,pr*0.50}},CFrame.new(),trim,Enum.Material.Metal,10)
	if stage>=3 then crystal("PommelInset",0,-0.35,pr*0.84,0.32,P.Energy,stage>=5) end
	-- Neutral weapon shapes. Real bevels narrow to a tiny edge in depth.
	local effectSites={}
	if class=="Dagger" then
		local h=3.95+(stage-1)*0.28
		local bend=(stage-1)*0.19
		local rows={{0,-0.56,0.56,0.18},{h*0.18,-0.67,0.67,0.21},
			{h*0.48,-0.54,0.48,0.19},{h*0.74,bend*0.37-0.31,bend*0.37+0.31,0.12},
			{h*0.93,bend*0.83-0.10,bend*0.83+0.11,0.045},{h,bend-0.012,bend+0.012,0.012}}
		blade("DaggerBlade",rows,CFrame.new(0,y,0),IRON)
		if stage>=2 then
			blade("DaggerInlay",{{h*0.12,-0.13,0.13,0.028},{h*0.40,-0.16,0.16,0.028},{h*0.70,bend*0.34-0.07,bend*0.34+0.07,0.022},{h*0.87,bend*0.62-0.01,bend*0.62+0.01,0.009}},
				CFrame.new(0,y,0.205),P.Energy)
		end
		for _,sign in ipairs({-1,1}) do
			loft("GuardArm"..sign,{{0,0.32,0.29},{0.42,0.26,0.24},{0.92+stage*0.10,0.018,0.018}},
				CFrame.new(0,y,0)*CFrame.Angles(0,0,-sign*(math.pi/2-0.17)),trim,Enum.Material.Metal,8)
		end
		table.insert(effectSites,Vector3.new(bend*0.45,y+h*0.60,0.2))
		table.insert(effectSites,Vector3.new(bend,y+h-0.14,0))
	elseif class=="Axe" then
		local rx=2.65+(stage-1)*0.27
		local ry=1.72+(stage-1)*0.29
		loft("Eye",{{-0.65,0.48,0.44},{-0.42,0.63,0.57},{0.42,0.63,0.57},{0.65,0.48,0.44}},
			CFrame.new(0,y,0),DARK,Enum.Material.Metal,10)
		-- Smooth crescent row profile, pointed horns and thin metal edge.
		-- A slim bridge reaches the blade's inner edge at its midpoint.
		local rows={}
		for i=0,14 do
			local t=i/14
			local a=-math.pi*0.47+t*math.pi*0.94
			local outer=0.44+rx*math.cos(a)
			local width=0.025+(1.20+stage*0.065)*math.sin(math.pi*t)
			table.insert(rows,{ry*math.sin(a),outer-width,outer,0.018+0.24*math.sin(math.pi*t)})
		end
		blade("CrescentBlade",rows,CFrame.new(0,y,0),IRON)
		loft("AxeBridge",{{0,0.43,0.37},{0.55,0.45,0.38},{rx-0.65,0.56,0.22}},CFrame.new(0,y,0)*CFrame.Angles(0,0,-math.pi/2),IRON,Enum.Material.Metal,8)
		if stage>=2 then
			local inlay={}
			for i=2,12 do
				local a=rows[i];local width=a[3]-a[2]
				table.insert(inlay,{a[1],a[2]+width*0.45,a[2]+width*0.64,0.025})
			end
			blade("CrescentInlay",inlay,CFrame.new(0,y,0.24),P.Energy)
		end
		local hook=if stage>=3 then 1.15+(stage-3)*0.15 else 0.80
		blade("BackHook",{{-0.60,-hook,-0.35,0.08},{-0.20,-hook-0.40,-0.15,0.17},{0.28,-hook-0.18,-0.10,0.18},{0.80,-hook+0.10,-hook+0.125,0.012}},CFrame.new(0,y,0),IRON)
		table.insert(effectSites,Vector3.new(rx*0.80,y+ry*0.48,0.14))
		table.insert(effectSites,Vector3.new(rx*0.90,y-ry*0.30,0.14))
	else
		-- Keep blunt faces, but use round faceted barrels with tapered
		-- shoulders instead of giant rectangular bricks.
		local half=2.12+(stage-1)*0.17
		local radius=1.08+(stage-1)*0.075
		local hf=CFrame.new(0,y,0)*CFrame.Angles(0,0,-math.pi/2)
		loft("HammerBarrel",{{-half,radius*0.76,radius*0.73},{-half+0.24,radius,radius*0.88},{-0.68,radius*0.82,radius*0.76},{0.68,radius*0.82,radius*0.76},{half-0.24,radius,radius*0.88},{half,radius*0.76,radius*0.73}},hf,IRON,Enum.Material.Metal,10)
		for _,sign in ipairs({-1,1}) do
			local at=sign*(half-0.27)
			loft("StrikeRim"..sign,{{-0.24,radius*0.83,radius*0.76},{-0.14,radius*1.08,radius*0.95},{0.14,radius*1.08,radius*0.95},{0.24,radius*0.83,radius*0.76}},hf*CFrame.new(0,at,0),EDGE,Enum.Material.Metal,10)
			if stage>=2 then loft("Reinforcement"..sign,{{-0.10,radius*0.91,radius*0.83},{0.10,radius*0.91,radius*0.83}},hf*CFrame.new(0,sign*(half-0.73),0),trim,Enum.Material.Metal,10) end
			table.insert(effectSites,Vector3.new(sign*(half-0.45),y+radius*0.35,0.45))
		end
	end
	-- Shared metal motifs, rather than candy wrappers or huge peppermint
	-- medallions. The gem/inset is a replaceable species accent socket.
	if stage>=2 then
		local z=if class=="Battlehammer" then 0.98 else 0.60
		local size=0.30+stage*0.095
		for _,sign in ipairs({-1,1}) do
			loft("CoreMount"..sign,{{-size,0.02,0.02},{-size*0.22,size*0.75,size*0.26},{size*0.22,size*0.75,size*0.26},{size,0.02,0.02}},
				CFrame.new(0,y,sign*z),trim,Enum.Material.Metal,8)
			crystal("CoreGem"..sign,0,y,sign*(z+0.12),size*0.72,P.Energy,stage>=4)
		end
		if stage>=3 then
			for _,sign in ipairs({-1,1}) do
				local arm=0.84+(stage-3)*0.24
				-- Sharp swept metal fins close to the head, not floating.
				blade("GuardFin"..sign,{{0,-0.20,0.20,0.13},{0.36,-0.18,0.23,0.16},{arm,0.10,0.13,0.015}},
					CFrame.new(sign*0.31,y-0.10,0)*CFrame.Angles(0,0,-sign*0.96),trim)
				if stage>=5 then
					blade("UpperFin"..sign,{{0,-0.15,0.15,0.09},{0.38,-0.19,0.19,0.12},{arm*1.15,0.04,0.065,0.012}},
						CFrame.new(sign*0.40,y+0.22,-0.11)*CFrame.Angles(0,0,-sign*0.57),EDGE)
				end
			end
		end
	end
	-- Effects live on attachments at the actual blade/head. No halos,
	-- solid energy rings or permanent orbit geometry. Native particle
	-- emitters animate on the client automatically; no frame-update loop.
	if stage>=4 then
		local anchor=H.Block(model,"EffectAnchor",Vector3.new(0.12,0.12,0.12),frame*CFrame.new(0,y,0),P.Energy,false)
		anchor.Transparency=1;anchor.CastShadow=false
		local function attachment(name,localPos)
			local a=Instance.new("Attachment");a.Name=name
			a.Position=localPos-Vector3.new(0,y,0);a.Parent=anchor;return a
		end
		local core=attachment("CoreFX",Vector3.new(0,y,0))
		local light=Instance.new("PointLight")
		light.Color=P.Energy;light.Brightness=if stage==4 then 0.45 elseif stage==5 then 0.80 else 1.25
		light.Range=if stage==6 then 6 else 4;light.Shadows=false;light.Parent=core
		local function emit(at,name,texture,rate,size,speed,lifetime,transparency,emission)
			local e=Instance.new("ParticleEmitter")
			e.Name=name;e.Texture=texture;e.Color=ColorSequence.new(P.Energy,PALE)
			e.Rate=rate;e.LightEmission=emission;e.LightInfluence=0.15
			e.Lifetime=lifetime;e.Speed=speed;e.SpreadAngle=Vector2.new(28,28)
			e.EmissionDirection=Enum.NormalId.Top
			e.Rotation=NumberRange.new(0,360);e.RotSpeed=NumberRange.new(-35,35)
			e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,size*0.45),NumberSequenceKeypoint.new(0.4,size),NumberSequenceKeypoint.new(1,size*0.1)})
			e.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,transparency),NumberSequenceKeypoint.new(0.55,transparency+0.10),NumberSequenceKeypoint.new(1,1)})
			e.Parent=at
			return e
		end
		emit(core,"CoreShimmer","rbxasset://textures/particles/sparkles_main.dds",if stage==4 then 1.5 else 3,0.25,NumberRange.new(0.10,0.45),NumberRange.new(0.45,0.85),0.15,0.90)
		if stage>=5 then
			for i,pos in ipairs(effectSites) do
				local at=attachment("EdgeFX"..i,pos)
				emit(at,"EdgeGlints","rbxasset://textures/particles/sparkles_main.dds",if stage==5 then 2 else 3,if stage==5 then 0.24 else 0.34,NumberRange.new(0.25,0.75),NumberRange.new(0.45,1.0),0.12,0.95)
				if stage==6 then
					local mist=emit(at,"ArcaneSteam","rbxasset://textures/particles/smoke_main.dds",2,0.75,NumberRange.new(0.40,0.9),NumberRange.new(0.8,1.3),0.70,0.25)
					mist.Acceleration=Vector3.new(0,0.65,0);mist.Drag=1.1
					mist.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,0.18),NumberSequenceKeypoint.new(1,1.05)})
				end
			end
		end
	end
	model:SetAttribute("PremiumWeaponFinish",true)
	model:SetAttribute("PrimaryWood",species)
end
-- Both halls intentionally share weapon finish. The world comparison is
-- preserved; weapons are exempt from the environment's brick rule.
local function hall(parent,center,brick,cache,H)
	local model=Instance.new("Model")
	model.Name=if brick then "CandyEvolutionBrick" else "CandyEvolutionMesh"
	model.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	model:SetAttribute("DevGalleryOwner","Weapons");model:SetAttribute("BuildStatus","Building")
	H.Mark(model);model.Parent=parent
	local floor=H.Block(model,"WalkableWeaponFloor",Vector3.new(132,0.5,88),CFrame.new(center-Vector3.yAxis*0.25),FLOOR,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	local count,fallback=0,0
	for ci,class in ipairs(CLASSES) do
		local z=25-(ci-1)*27
		H.Sign(model,"ClassHeading",center+Vector3.new(-57,3,z),string.upper(class),14)
		for stage,labels in ipairs(STAGES) do
			local x=-45+(stage-1)*18
			local pos=center+Vector3.new(x,1.8,z)
			local weapon=Instance.new("Model");weapon.Name="Candybark_"..class.."_Stage"..stage
			weapon:SetAttribute("WeaponClass",class);weapon:SetAttribute("Metal","Iron")
			weapon:SetAttribute("VisualStage",stage);weapon:SetAttribute("RarityPair",labels[2])
			weapon:SetAttribute("SurfaceTreatment","PremiumFaceted")
			weapon:SetAttribute("WorldComparison",if brick then "Brick" else "Mesh")
			H.Mark(weapon);weapon.Parent=model
			H.Block(model,"StagePedestal",Vector3.new(13,0.7,8),CFrame.new(pos-Vector3.new(0,1.45,0)),STAND,false)
			buildWeapon(weapon,class,stage,CFrame.new(pos),"Candybark",H,cache)
			H.Sign(model,"RarityLabel",center+Vector3.new(x,1.1,z+4.3),labels[1].." · "..labels[2],15.6)
			count+=1;if weapon:GetAttribute("PremiumMeshFallback") then fallback+=1 end
		end
	end
	H.Sign(model,"HallTitle",center+Vector3.new(0,4.2,40),if brick then "CANDYBARK EVOLUTION · BRICK" else "CANDYBARK EVOLUTION · MESH",40)
	for _,v in ipairs({{-66,0,1,88},{66,0,1,88},{0,-44,132,1},{0,44,132,1}}) do
		local p=H.Block(model,"SafetyBoundary",Vector3.new(v[3],38,v[4]),CFrame.new(center+Vector3.new(v[1],19,v[2])),FLOOR,true)
		p.Transparency=1;p.CastShadow=false
	end
	model:SetAttribute("NavigationDestinationCFrame",CFrame.lookAt(center+Vector3.new(-9,3.5,39),center+Vector3.new(-9,3.5,25)))
	model:SetAttribute("NavigationFocusPosition",center+Vector3.new(0,5,25))
	model:SetAttribute("WeaponCount",count);model:SetAttribute("NativeFallbackCount",fallback)
	model:SetAttribute("BuildStatus","Ready")
	return model
end
function E.Build(parent,center,_,H)
	assert(RunService:IsStudio(),"Evolution is Studio-only")
	local cache={}
	local ok,a,b=pcall(function()
		return hall(parent,center,true,cache,H),hall(parent,center+Vector3.new(0,0,116),false,cache,H)
	end)
	G.Destroy(cache)
	if not ok then error(a,2) end
	return a,b
end
return E
