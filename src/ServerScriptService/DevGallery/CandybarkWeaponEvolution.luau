-- Candybark rarity-stage visual prototypes, Studio only.
-- The original modular wood kit and class sockets are injected by the
-- parent lab; this module replaces only higher-stage striking geometry
-- and adds socket-aligned ornaments. No gameplay size/rarity changes.
local RunService=game:GetService("RunService")
local Evolution={}
local GOLD=Color3.fromRGB(244,181,78)
local PALE=Color3.fromRGB(255,225,158)
local PINK=Color3.fromRGB(221,66,136)
local LIGHT=Color3.fromRGB(255,156,209)
local CREAM=Color3.fromRGB(255,234,202)
local RUBY=Color3.fromRGB(150,38,94)
local VIOLET=Color3.fromRGB(117,65,145)
local IRON=Color3.fromRGB(112,125,141)
local EDGE=Color3.fromRGB(203,216,226)
local DARK=Color3.fromRGB(70,81,94)
local FLOOR=Color3.fromRGB(51,50,65)
local STAND=Color3.fromRGB(85,81,102)
local STAGES={
	{"I","COMMON / UNCOMMON"},
	{"II","RARE / EPIC"},
	{"III","LEGENDARY / MYTHICAL"},
	{"IV","ULTRA / DIVINE"},
	{"V","CELESTIAL / ETERNAL"},
	{"VI","PRIMORDIAL / TRANSCENDENT"},
}
local CLASSES={"Dagger","Axe","Battlehammer"}
local ROW={Primary="Candybark",Grip="Candybark",Pommel="Candybark"}
local function glowPart(p)
	p.Material=Enum.Material.Neon
	p.CastShadow=false
end
local function buildWeapon(model,class,stage,frame,brick,cache,H)
	local s=H.Classes[class]
	local y=s.HeadY
	local w=s.Width
	H.MakeWood(model,class,s,ROW,frame,brick,cache)
	if stage==1 then H.MakeHead(model,class,s,frame,cache);return end
	-- All geometry below uses display coordinates: positive local Y up,
	-- Z facing either side. Use convex triangles for arbitrary silhouettes.
	local function box(name,size,x,py,z,color,role,angle)
		return H.Piece(model,name,size,frame*CFrame.new(x,py,z)*CFrame.Angles(0,0,angle or 0),
			color,role or "Detail",brick and role~=nil,cache)
	end
	local function tri(name,a,b,c,z,thick,color,neon)
		local area=(b[1]-a[1])*(c[2]-a[2])-(b[2]-a[2])*(c[1]-a[1])
		if math.abs(area)<0.00001 then return end
		local p=H.Plate(model,name,{{a[1],-a[2]},{b[1],-b[2]},{c[1],-c[2]}},frame*CFrame.new(0,0,z),thick,color)
		if neon then for _,q in ipairs(p:GetDescendants()) do if q:IsA("BasePart") then glowPart(q) end end end
	end
	local function quad(name,a,b,c,d,z,thick,color,neon)
		tri(name,a,b,c,z,thick,color,neon);tri(name,a,c,d,z,thick,color,neon)
	end
	-- Thick faceted crescent: outer and inner rows meet at pointed tips.
	-- Metallic edge is structurally visible even on magical stages.
	local function crescent(name,cx,cy,rx,ry,depth,flip,thick,core,neon)
		local steps=if stage>=4 then 10 else 7
		local function sample(i)
			local t=i/steps
			local angle=-math.pi*0.46+t*math.pi*0.92
			local width=depth*math.sin(math.pi*t)
			return {cx+flip*rx*math.cos(angle),cy+ry*math.sin(angle)},
				{cx+flip*(rx*math.cos(angle)-width),cy+ry*math.sin(angle)}
		end
		for i=0,steps-1 do
			local a,d=sample(i)
			local b,c=sample(i+1)
			quad(name,a,b,c,d,0,thick,IRON,false)
			local function mix(p,q,t) return {p[1]+(q[1]-p[1])*t,p[2]+(q[2]-p[2])*t} end
			local ae,be=mix(a,d,0.22),mix(b,c,0.22)
			quad(name.."Edge",a,b,be,ae,0,thick+0.035,EDGE,false)
			local ai,bi=mix(a,d,0.34),mix(b,c,0.34)
			local di,ci=mix(a,d,0.86),mix(b,c,0.86)
			quad(name.."Inlay",ai,bi,ci,di,0,thick+0.055,core,neon)
		end
	end
	local body=if stage>=4 then PINK else RUBY
	if class=="Dagger" then
		-- Sweep and taper increase while the original grip length stays fixed.
		local height=4.15+(stage-2)*0.30
		local bend=0.17+(stage-2)*0.26
		local rows={{0,0,0.73},{height*0.26,-0.18,0.94+(stage-2)*0.09},
			{height*0.55,-0.12,0.66},{height*0.80,bend*0.40,0.45},{height,bend,0}}
		for i=1,#rows-1 do
			local a,b=rows[i],rows[i+1]
			local l1,r1={a[2]-a[3],y+a[1]},{a[2]+a[3],y+a[1]}
			local l2,r2={b[2]-b[3],y+b[1]},{b[2]+b[3],y+b[1]}
			quad("SweptIronBlade",l1,r1,r2,l2,0,0.43,IRON,false)
			local t=if stage>=3 then 0.55 else 0.34
			local cl1,cr1={a[2]-a[3]*t,y+a[1]},{a[2]+a[3]*t,y+a[1]}
			local cl2,cr2={b[2]-b[3]*t,y+b[1]},{b[2]+b[3]*t,y+b[1]}
			quad("BladeCandyChannel",cl1,cr1,cr2,cl2,0,0.48,body,stage>=5)
			quad("BrightEdgeL",l1,{a[2]-a[3]*0.77,y+a[1]},{b[2]-b[3]*0.77,y+b[1]},l2,0,0.46,EDGE,false)
			quad("BrightEdgeR",{a[2]+a[3]*0.77,y+a[1]},r1,r2,{b[2]+b[3]*0.77,y+b[1]},0,0.46,EDGE,false)
		end
		box("Guard",Vector3.new(2.25+stage*0.12,0.36,0.90),0,y,0,GOLD)
	elseif class=="Axe" then
		local rx=2.65+(stage-2)*0.29
		local ry=1.75+(stage-2)*0.33
		box("IronEye",Vector3.new(1.45,1.45,1.20),0,y,0,DARK)
		quad("HeadBridge",{0.2,y-0.56},{rx-0.23,y-0.58},{rx-0.23,y+0.58},{0.2,y+0.56},0,0.76,IRON,false)
		crescent("MainCrescent",0.43,y,rx,ry,1.21+(stage-2)*0.18,1,0.77,body,stage>=5)
		if stage>=3 then
			quad("BackHookNeck",{-0.14,y-0.36},{-1.40,y-0.4},{-1.40,y+0.42},{-0.14,y+0.36},0,0.66,DARK,false)
			crescent("BackHook",-0.21,y+0.11,1.36+(stage-3)*0.16,0.95+(stage-3)*0.17,0.60,-1,0.66,body,stage>=5)
		else box("BackPoll",Vector3.new(0.78,1.18,0.96),-0.92,y,0,IRON) end
	else
		-- A hammer remains a blunt hammer: the wing/crescent ornaments
		-- flank the head, while two solid strike faces stay readable.
		local half=2.25+(stage-2)*0.18
		local h=2.32+(stage-2)*0.17
		box("HammerBody",Vector3.new(half*2,h,1.93),0,y,0,IRON)
		box("HammerCandyInlay",Vector3.new(half*1.25,h*0.76,2.03),0,y,0,body)
		for _,sign in ipairs({-1,1}) do
			box("HammerGoldBand",Vector3.new(0.33,h+0.24,2.12),sign*(half-0.48),y,0,GOLD)
			box("HammerStrikeFace",Vector3.new(0.52,h+0.38,2.25),sign*half,y,0,EDGE)
			if stage>=3 then box("HammerSideGem",Vector3.new(0.21,h*0.51,0.78),sign*(half-0.79),y,1.09,LIGHT,nil,0.12*sign) end
			if stage>=5 then
				-- Upper and lower sweeping fins, offset inward of striking face.
				for _,v in ipairs({-1,1}) do
					tri("HammerCrownFin",{sign*(half-0.9),y+v*h*0.35},{sign*(half+0.16),y+v*(h*0.63+0.68)},{sign*(half-0.25),y+v*h*0.16},0,0.57,LIGHT,true)
				end
			end
		end
	end
	-- Stage II: gold fittings and one small faceted diamond. Higher
	-- stages replace the main emblem with a peppermint medallion.
	local emblemY=y
	local faceZ=if class=="Battlehammer" then 1.15 elseif class=="Axe" then 0.76 else 0.55
	local radius=if stage==2 then 0.38 elseif stage==3 then 0.67 elseif stage==4 then 0.86 elseif stage==5 then 0.99 else 1.10
	local function diamond(name,x,py,z,r,color,neon)
		local a,b,c,d={x,py+r},{x+r*0.63,py},{x,py-r},{x-r*0.63,py}
		quad(name,a,b,c,d,z,0.20,color,neon)
		tri(name.."Facet",a,{x,py},d,z+0.115,0.06,color:Lerp(CREAM,0.48),neon)
	end
	local function medallion(z)
		local N=12
		for i=0,N-1 do
			local a,b=2*math.pi*i/N,2*math.pi*(i+1)/N
			local function pt(r,t) return {r*math.cos(t),emblemY+r*math.sin(t)} end
			quad("MedallionRim",pt(radius,a),pt(radius,b),pt(radius*0.80,b),pt(radius*0.80,a),z,0.24,GOLD,false)
			-- Offset the centre of alternating wedges for a stylized
			-- peppermint pinwheel without a decal/texture dependency.
			local col=if i%2==0 then CREAM else PINK
			tri("PeppermintSwirl",{0,emblemY},pt(radius*0.80,a+0.20),pt(radius*0.80,b+0.20),z,0.26,col,stage>=5 and i%2==1)
		end
	end
	for _,sign in ipairs({-1,1}) do
		local z=sign*faceZ
		if stage==2 then
			diamond("GoldEmblem",0,emblemY,z,radius*1.24,GOLD,false)
			diamond("PinkEmblem",0,emblemY,z+sign*0.14,radius*0.83,PINK,false)
		else medallion(z) end
	end
	box("UpperGoldFitting",Vector3.new(s.Socket*1.13,0.31,s.Socket*1.13),0,s.Length-0.40,0,GOLD)
	box("LowerGoldFitting",Vector3.new(w*1.39,0.27,w*1.39),0,0.15,0,GOLD)
	if stage>=3 then
		-- Signature guard wings and ribbon folds: all above the hand.
		local wing=0.85+(stage-3)*0.35
		local wy=y-0.30
		for _,sign in ipairs({-1,1}) do
			local x=sign*(radius*0.57)
			tri("GoldGuardWing",{x,wy-0.30},{sign*(radius+wing),wy+0.52},{sign*(radius+wing*0.43),wy-0.58},0,0.36,GOLD,false)
			tri("CandyGuardWing",{x,wy-0.23},{sign*(radius+wing*0.84),wy+0.40},{sign*(radius+wing*0.37),wy-0.40},0,0.40,PINK,false)
			if stage>=4 then
				local ribbonY=math.max(s.Grip+0.25,y-0.95)
				tri("WrapperRibbon",{sign*0.17,ribbonY+0.34},{sign*(radius+0.36),ribbonY-0.14},{sign*(radius+0.12),math.max(s.Grip+0.12,ribbonY-0.92)},0,0.24,PINK,false)
				tri("WrapperRibbonFacet",{sign*0.17,ribbonY+0.34},{sign*(radius+0.36),ribbonY-0.14},{sign*0.52,ribbonY-0.17},0,0.27,LIGHT,false)
			end
			if stage>=5 then
				for j=1,3 do
					local d=j*0.22
					tri("CrystalWing",{sign*(radius*0.46),wy-0.12},{sign*(radius+wing+d),wy+0.40+d},{sign*(radius+wing*0.30),wy-0.47+d},-0.06*j,0.22,LIGHT:Lerp(CREAM,j*0.17),stage==6)
				end
			end
		end
		diamond("CollarGoldFrame",0,y-0.97,faceZ*0.65,0.38,GOLD,false)
		diamond("CollarCrystal",0,y-0.97,faceZ*0.65+0.13,0.25,LIGHT,stage>=5)
		diamond("PommelGoldFrame",0,-0.38,w*0.86,0.62,GOLD,false)
		diamond("PommelCrystal",0,-0.38,w*0.86+0.13,0.40,PINK,stage>=5)
	end
	if stage>=4 then
		local top=if class=="Dagger" then y+0.92 else y+1.06
		tri("HeroCrownSpike",{-0.38,top-0.30},{0,top+0.75+(stage-4)*0.20},{0.38,top-0.30},0,0.37,GOLD,false)
		for _,sign in ipairs({-1,1}) do
			tri("PommelWing",{sign*0.32,-0.36},{sign*(w+0.41),0.02},{sign*(w+0.19),-0.72},0,0.27,LIGHT,false)
		end
	end
	if stage>=5 then
		-- Bounded, static neon energy rails and a small actual animated
		-- sparkle emitter. No RunService loops or replicated animations.
		local function segment(name,a,b,thick,color)
			local d=b-a
			local p=H.Block(model,name,Vector3.new(thick,thick,d.Magnitude+0.025),
				frame*CFrame.lookAt((a+b)/2,b),color,false)
			glowPart(p);H.Mark(p)
		end
		local turns=if stage==5 then 1.05 else 1.60
		local n=if stage==5 then 18 else 28
		local low=s.Grip+0.20
		local high=math.max(low+0.15,y-0.70)
		local function helix(t)
			local angle=t*turns*math.pi*2
			local r=w*0.83+0.16
			return Vector3.new(r*math.cos(angle),low+(high-low)*t,r*math.sin(angle))
		end
		for i=0,n-1 do segment("EnergyRibbon",helix(i/n),helix((i+1)/n),0.055,LIGHT) end
		if stage==6 then
			local haloY=if class=="Dagger" then y+2.25 else y+0.35
			local rx=if class=="Dagger" then 2.30 elseif class=="Axe" then 4.35 else 4.0
			local ry=if class=="Dagger" then 3.0 else 3.0
			local function halo(t) local a=t*math.pi*2;return Vector3.new(rx*math.cos(a),haloY+ry*math.sin(a),-1.22) end
			for i=0,27 do segment("UltimateHalo",halo(i/28),halo((i+1)/28),0.065,PALE) end
			for i=0,5 do
				local p=halo((i+0.5)/6)
				diamond("FloatingHaloShard",p.X,p.Y,p.Z,0.28+0.06*(i%2),if i%2==0 then LIGHT else PALE,true)
			end
		end
		local anchor=H.Block(model,"MagicEmitter",Vector3.new(0.15,0.15,0.15),frame*CFrame.new(0,y,faceZ+0.2),PINK,false)
		anchor.Transparency=1;anchor.CastShadow=false;H.Mark(anchor)
		local e=Instance.new("ParticleEmitter")
		e.Name="CandySparkles";e.Texture="rbxasset://textures/particles/sparkles_main.dds"
		e.Color=ColorSequence.new(LIGHT,CREAM)
		e.LightEmission=0.85
		e.Rate=if stage==5 then 4 else 8
		e.Lifetime=NumberRange.new(0.65,1.25)
		e.Speed=NumberRange.new(0.45,1.4)
		e.SpreadAngle=Vector2.new(180,180)
		e.Rotation=NumberRange.new(0,360);e.RotSpeed=NumberRange.new(-45,45)
		e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,0.12),NumberSequenceKeypoint.new(0.45,0.24),NumberSequenceKeypoint.new(1,0)})
		e.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0.12),NumberSequenceKeypoint.new(1,1)})
		e.Parent=anchor
	end
end
local function hall(parent,center,brick,cache,H)
	local model=Instance.new("Model")
	model.Name=if brick then "CandyEvolutionBrick" else "CandyEvolutionMesh"
	model.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	model:SetAttribute("DevGalleryOwner","Weapons")
	model:SetAttribute("BuildStatus","Building")
	H.Mark(model);model.Parent=parent
	local floor=H.Block(model,"WalkableWeaponFloor",Vector3.new(132,0.5,88),CFrame.new(center-Vector3.yAxis*0.25),FLOOR,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	local count,fallback=0,0
	-- Three parallel rows, one per class. Left-to-right fixed stages.
	for ci,class in ipairs(CLASSES) do
		local z=25-(ci-1)*27
		H.Sign(model,"ClassHeading",center+Vector3.new(-57,3,z),string.upper(class),14)
		for stage,labels in ipairs(STAGES) do
			local x=-45+(stage-1)*18
			local pos=center+Vector3.new(x,1.8,z)
			local weapon=Instance.new("Model")
			weapon.Name="Candybark_"..class.."_Stage"..stage
			weapon:SetAttribute("WeaponClass",class)
			weapon:SetAttribute("PrimaryWood","Candybark")
			weapon:SetAttribute("Metal","Iron")
			weapon:SetAttribute("VisualStage",stage)
			weapon:SetAttribute("RarityPair",labels[2])
			weapon:SetAttribute("SurfaceTreatment",if brick then "Brick" else "MatteMesh")
			H.Mark(weapon);weapon.Parent=model
			H.Block(model,"StagePedestal",Vector3.new(13,0.7,8),CFrame.new(pos-Vector3.new(0,1.45,0)),STAND,false)
			buildWeapon(weapon,class,stage,CFrame.new(pos),brick,cache,H)
			H.Sign(model,"RarityLabel",center+Vector3.new(x,1.1,z+4.3),labels[1].." · "..labels[2],15.6)
			count+=1;if weapon:GetAttribute("NativeFallback") then fallback+=1 end
		end
	end
	H.Sign(model,"HallTitle",center+Vector3.new(0,4.2,40),if brick then "CANDYBARK EVOLUTION · BRICK" else "CANDYBARK EVOLUTION · MESH",40)
	for _,v in ipairs({{-66,0,1,88},{66,0,1,88},{0,-44,132,1},{0,44,132,1}}) do
		local p=H.Block(model,"SafetyBoundary",Vector3.new(v[3],38,v[4]),CFrame.new(center+Vector3.new(v[1],19,v[2])),FLOOR,true)
		p.Transparency=1;p.CastShadow=false
	end
	local dest=CFrame.lookAt(center+Vector3.new(-9,3.5,39),center+Vector3.new(-9,3.5,25))
	model:SetAttribute("NavigationDestinationCFrame",dest)
	model:SetAttribute("NavigationFocusPosition",center+Vector3.new(0,5,25))
	model:SetAttribute("WeaponCount",count)
	model:SetAttribute("NativeFallbackCount",fallback)
	model:SetAttribute("BuildStatus","Ready")
	return model
end
function Evolution.Build(parent,center,cache,H)
	assert(RunService:IsStudio(),"Candybark evolution is Studio-only")
	local brick=hall(parent,center,true,cache,H)
	local mesh=hall(parent,center+Vector3.new(0,0,116),false,cache,H)
	return brick,mesh
end
return Evolution
