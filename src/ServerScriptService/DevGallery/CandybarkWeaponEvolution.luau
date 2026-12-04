-- Gallery-only fourth visual pass. Class + rarity shape geometry is
-- independent of the primary species palette. No gameplay changes.
local RunService=game:GetService("RunService")
local G=require(script.Parent.WeaponFinishGeometry)
local Appearance=require(script.Parent.WeaponAppearanceRoll)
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
	Oak={Base=Color3.fromRGB(130,80,47),Accent=Color3.fromRGB(228,188,113),Energy=Color3.fromRGB(255,181,78),Grip=Color3.fromRGB(75,48,37),Trim=Color3.fromRGB(181,125,64)},
	Bamboo={Base=Color3.fromRGB(68,144,94),Accent=Color3.fromRGB(180,224,138),Energy=Color3.fromRGB(111,255,199),Grip=Color3.fromRGB(36,75,63),Trim=Color3.fromRGB(190,211,169)},
	Sapwood={Base=Color3.fromRGB(176,119,66),Accent=Color3.fromRGB(224,185,113),Energy=Color3.fromRGB(157,240,105),Grip=Color3.fromRGB(95,69,40),Trim=Color3.fromRGB(211,175,101)},
}

-- Curated hue families rather than unrestricted random RGB. Natural
-- remains the existing approved palette in every pure-species hall.
local VARIANTS={
	Candybark={
		Lavender={Base=Color3.fromRGB(148,85,193),Accent=Color3.fromRGB(244,223,255),Energy=Color3.fromRGB(217,157,255),Grip=Color3.fromRGB(78,49,105)},
		Mint={Base=Color3.fromRGB(59,163,139),Accent=Color3.fromRGB(220,255,221),Energy=Color3.fromRGB(135,255,222),Grip=Color3.fromRGB(44,92,86)},
	},
	Bamboo={
		Jade={Base=Color3.fromRGB(44,133,118),Accent=Color3.fromRGB(182,231,201),Energy=Color3.fromRGB(101,255,224),Grip=Color3.fromRGB(32,71,69)},
		Emerald={Base=Color3.fromRGB(42,126,69),Accent=Color3.fromRGB(197,236,139),Energy=Color3.fromRGB(125,255,130),Grip=Color3.fromRGB(35,69,42)},
	},
	Oak={
		Amber={Base=Color3.fromRGB(164,98,48),Accent=Color3.fromRGB(242,200,112),Energy=Color3.fromRGB(255,188,83),Grip=Color3.fromRGB(95,54,29)},
		Darkwood={Base=Color3.fromRGB(83,54,43),Accent=Color3.fromRGB(206,153,105),Energy=Color3.fromRGB(255,151,79),Grip=Color3.fromRGB(48,34,31)},
	},
	Sapwood={
		Honey={Base=Color3.fromRGB(201,146,69),Accent=Color3.fromRGB(251,216,151),Energy=Color3.fromRGB(214,247,122),Grip=Color3.fromRGB(110,75,40)},
		Chestnut={Base=Color3.fromRGB(151,90,48),Accent=Color3.fromRGB(231,180,125),Energy=Color3.fromRGB(156,230,106),Grip=Color3.fromRGB(79,51,35)},
	},
}
local function resolvePalette(species,variant)
	local base=assert(PALETTES[species])
	if not variant or variant=="Natural" then return base end
	local selected=assert(VARIANTS[species][variant])
	local p=table.clone(base)
	for k,v in pairs(selected) do p[k]=v end
	return p
end

local STAGES={{"I","COMMON / UNCOMMON"},{"II","RARE / EPIC"},{"III","LEGENDARY / MYTHICAL"},{"IV","ULTRA / DIVINE"},{"V","CELESTIAL / ETERNAL"},{"VI","PRIMORDIAL / TRANSCENDENT"}}
local CLASSES={"Dagger","Axe","Battlehammer"}
-- Redistribute the previous shape progression. Save the major
-- crescent/core/wing transformations for later rarity pairs; the
-- accepted final silhouette remains exactly the old Stage VI.
local GEOMETRY_STAGE={1,1,2,3,4,6}
local function buildWeapon(model,class,rarityStage,frame,species,H,cache,appearance)
	local stage=assert(GEOMETRY_STAGE[rarityStage])
	model:SetAttribute("GeometryStage",stage)
	model:SetAttribute("AppearanceProgressionVersion",2)
	local s=H.Classes[class]
	local y,w,L,g=s.HeadY,s.Width,s.Length,s.Grip
	-- Stop the wooden shaft inside the head. No bare handle protruding
	-- through the top; the upper fitting sits below the striking assembly.
	local collarY=if class=="Dagger" then L-0.16 else y-(if class=="Axe" then 0.72 else 1.02)
	local shaftEnd=if class=="Dagger" then L else y-0.20
	model:SetAttribute("AuthoredGripFrame",frame*CFrame.new(0,g*0.50,0))
	model:SetAttribute("AuthoredGripLength",g)
	model:SetAttribute("AuthoredShaftEndY",shaftEnd)
	model:SetAttribute("AuthoredHeadCenterY",y)
	local P=resolvePalette(species,appearance and appearance.Variant)
	-- Only the central grip rib receives secondary colour. Blend toward
	-- the primary accent to prevent incompatible saturated colours.
	local secondaryAccent=P.Accent
	if appearance and appearance.Secondary then
		secondaryAccent=P.Accent:Lerp(PALETTES[appearance.Secondary].Base,0.38)
	end
	-- Rarity in cache key: stage I/II share the base shape but have
	-- different inlays; keep future variants from aliasing templates.
	local prefix=class..":"..rarityStage..":"
	local function loft(name,profile,cf,color,material,sides)
		return G.Loft(model,name,prefix..name,profile,frame*cf,color,material,cache,H,sides or 10)
	end
	local function ring(name,at,r,h,color,material)
		return loft(name,{{-h/2,r*0.82,r*0.82},{-h*0.30,r,r},{h*0.30,r,r},{h/2,r*0.82,r*0.82}},CFrame.new(0,at,0),color,material,12)
	end
	local function blade(name,rows,cf,color)
		return G.Blade(model,name,prefix..name,rows,frame*cf,color,cache,H.Plate)
	end
	-- Namespaced species-only profiles prevent geometry cache collisions.
	-- Neutral class/stage geometry still reuses the exact same templates.
	local function signatureLoft(name,profile,cf,color,material,sides)
		return G.Loft(model,name,prefix..species..":"..name,profile,frame*cf,color,material,cache,H,sides or 10)
	end
	local function signatureBlade(name,rows,cf,color)
		return G.Blade(model,name,prefix..species..":"..name,rows,frame*cf,color,cache,H.Plate)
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
	loft("Shaft",{{0,r*0.82,r*0.82},{0.20,r,r},{g,r,r},{shaftEnd-0.22,r*0.90,r*0.90},{shaftEnd,r*0.72,r*0.72}},
		CFrame.new(),P.Base,Enum.Material.Plastic,12)
	loft("Grip",{{0,r*1.08,r*1.08},{0.16,r*1.17,r*1.17},{g-0.16,r*1.17,r*1.17},{g,r*1.08,r*1.08}},
		CFrame.new(),P.Grip,Enum.Material.Plastic,12)
	-- Slim bands rather than stacked square blocks. A single primary
	-- palette controls all species accents; mixed mapping is deferred.
	for i=1,3 do ring("GripRib"..i,g*i/4,r*1.20,0.075,if i==2 then secondaryAccent else P.Accent,Enum.Material.Plastic) end
	if species=="Candybark" then
		for i=1,3 do
			ring("ShaftInlay"..i,g+(collarY-g)*i/4,r*1.015,0.10,P.Accent,Enum.Material.Plastic)
		end
	elseif species=="Bamboo" then
		-- Tapered stalk nodes, paired fine lips. Keep the hand area clear.
		for i=1,3 do
			local at=g+(collarY-g)*i/4
			signatureLoft("BambooNode"..i,{{-0.10,r,r},{-0.055,r*1.22,r*1.22},{0.055,r*1.22,r*1.22},{0.10,r,r}},
				CFrame.new(0,at,0),P.Accent,Enum.Material.Plastic,12)
		end
	elseif species=="Oak" then
		-- Long, inset-looking carved bark ribs rather than candy bands.
		local h=collarY-g
		for _,side in ipairs({-1,1}) do
			signatureBlade("OakBarkCarving"..side,{{0,-0.03,0.03,0.025},{h*0.26,-0.09,0.04,0.045},{h*0.63,-0.04,0.07,0.04},{h*0.82,-0.015,0.015,0.012}},
				CFrame.new(0,g+h*0.08,side*r*0.91),P.Grip)
		end
	else
		-- Sapwood has a light natural wood spine, not striped bark.
		local h=collarY-g
		for _,side in ipairs({-1,1}) do
			signatureBlade("SapwoodSpine"..side,{{0,-0.02,0.02,0.014},{h*0.20,-0.055,0.055,0.025},{h*0.68,-0.055,0.055,0.025},{h*0.86,-0.01,0.01,0.009}},
				CFrame.new(0,g+h*0.05,side*r*0.94),P.Accent)
		end
	end
	local preciousTrim=P.Trim or GOLD
	local trim=if rarityStage<=2 then DARK elseif rarityStage==3 then IRON elseif rarityStage==4 then EDGE else preciousTrim
	local coreTrim=if rarityStage>=4 then preciousTrim else trim
	model:SetAttribute("TrimTier",if rarityStage<=2 then "DarkSteel" elseif rarityStage==3 then "Steel" elseif rarityStage==4 then "SilverWithPreciousCore" else "Precious")
	ring("GripBottom",0.08,r*1.30,0.20,trim,Enum.Material.Metal)
	ring("GripTop",g,r*1.30,0.20,trim,Enum.Material.Metal)
	ring("Socket",collarY,r*1.48,0.34,trim,Enum.Material.Metal)
	if stage>=3 then
		ring("SocketUpperLip",collarY+0.20,r*1.66,0.16,trim,Enum.Material.Metal)
		ring("GripShoulder",g+0.16,r*1.40,0.13,trim,Enum.Material.Metal)
	end
	local pr=r*(1.28+stage*0.12)
	loft("Pommel",{{-0.67,0.02,0.02},{-0.42,pr,pr},{-0.12,pr*0.82,pr*0.82},{0,pr*0.50,pr*0.50}},CFrame.new(),trim,Enum.Material.Metal,10)
	if stage>=3 then
		crystal("PommelInset",0,-0.36,pr*0.84,0.34+stage*0.035,P.Energy,stage>=5)
		for _,sign in ipairs({-1,1}) do
			local flare=0.43+(stage-3)*0.14
			blade("PommelFin"..sign,{{0,-0.14,0.14,0.10},{flare*0.46,-0.23,0.12,0.13},{flare,0.05,0.075,0.012}},
				CFrame.new(sign*pr*0.55,-0.33,0)*CFrame.Angles(0,0,-sign*1.18),trim)
		end
	end
	-- Neutral weapon shapes. Real bevels narrow to a tiny edge in depth.
	local effectSites={}
	if class=="Dagger" then
		local h=3.95+(stage-1)*0.32
		local bend=(stage-1)*0.23
		local broad=1+math.max(0,stage-2)*0.12
		local rows={{0,-0.56,0.56,0.18},{h*0.18,-0.67*broad,0.67*broad,0.23},
			{h*0.42,-0.47*broad,0.54*broad,0.22},{h*0.62,bend*0.23-0.55*broad,bend*0.23+0.46*broad,0.18},
			{h*0.81,bend*0.58-0.25,bend*0.58+0.31,0.11},
			{h*0.94,bend*0.88-0.09,bend*0.88+0.11,0.04},{h,bend-0.012,bend+0.012,0.012}}
		blade("DaggerBlade",rows,CFrame.new(0,y,0),IRON)
		if rarityStage>=2 then
			-- Raised coloured blade panel follows the underlying curved
			-- ridge, on both faces, leaving silver cutting bevels visible.
			local panel={}
			local fraction=if stage==1 then 0.12 elseif stage==2 then 0.23 else 0.48+0.045*(stage-3)
			for i=1,#rows do
				local a=rows[i]
				local mid=(a[2]+a[3])/2
				local half=(a[3]-a[2])*fraction/2
				table.insert(panel,{a[1],mid-half,mid+half,a[4]+0.018})
			end
			blade("DaggerInlay",panel,CFrame.new(0,y,0),P.Base)
			if stage>=5 then
				blade("DaggerLuminousRidge",{{h*0.17,-0.032,0.032,0.021},{h*0.42,0.006,0.08,0.021},{h*0.62,bend*0.23-0.04,bend*0.23+0.04,0.018},{h*0.81,bend*0.58-0.018,bend*0.58+0.018,0.012}},
					CFrame.new(0,y,0.225),P.Energy)
			end
		end
		for _,sign in ipairs({-1,1}) do
			loft("GuardArm"..sign,{{0,0.32,0.29},{0.42,0.26,0.24},{0.92+stage*0.10,0.018,0.018}},
				CFrame.new(0,y,0)*CFrame.Angles(0,0,-sign*(math.pi/2-0.17)),trim,Enum.Material.Metal,8)
		end
		table.insert(effectSites,Vector3.new(bend*0.45,y+h*0.60,0.2))
		table.insert(effectSites,Vector3.new(bend,y+h-0.14,0))
	elseif class=="Axe" then
		-- The high stages grow primarily in ornamentation, not raw blade
		-- size. Stage VI is ~21% narrower and ~23% shorter than pass 3.
		local rx=2.48+(stage-1)*0.20
		local ry=1.58+(stage-1)*0.23
		loft("Eye",{{-0.65,0.48,0.44},{-0.42,0.63,0.57},{0.42,0.63,0.57},{0.65,0.48,0.44}},
			CFrame.new(0,y,0),DARK,Enum.Material.Metal,10)
		if stage==1 then
			-- Familiar chopping axe: flat poll, flared wedge and gently
			-- convex cutting edge. No swept horns before the higher tiers.
			blade("StarterForgedAxe",{{-1.08,0.66,2.18,0.07},{-0.90,0.32,2.43,0.16},
				{-0.48,0.08,2.59,0.25},{0,0.08,2.65,0.28},{0.48,0.08,2.59,0.25},
				{0.90,0.32,2.43,0.16},{1.08,0.66,2.18,0.07}},CFrame.new(0,y,0),IRON)
			loft("StarterPoll",{{-0.38,0.30,0.34},{-0.27,0.36,0.39},{0.27,0.36,0.39},{0.38,0.30,0.34}},
				CFrame.new(-0.67,y,0)*CFrame.Angles(0,0,math.pi/2),IRON,Enum.Material.Metal,8)
			if rarityStage==2 then
				-- Rare/Epic: a restrained inlay on the conventional axe,
				-- not yet the recognisable magical crescent.
				blade("StarterHeadInlay",{{-0.38,0.97,1.03,0.255},{-0.20,0.86,1.62,0.281},
					{0,0.76,1.94,0.295},{0.20,0.86,1.62,0.281},{0.38,0.97,1.03,0.255}},
					CFrame.new(0,y,0),P.Base)
			end
		else
			-- One continuous forged head, with a curved crescent edge and
			-- integral cheek reaching the shaft eye. No separate bulky bridge
			-- to obscure the blade panels or appear disconnected.
			local rows,arc={},{}
			for i=0,18 do
				local t=i/18
				local angle=-math.pi*0.47+t*math.pi*0.94
				local outer=0.44+rx*math.cos(angle)
				local width=0.025+(1.22+stage*0.095)*math.sin(math.pi*t)^0.80
				local py=ry*math.sin(angle)
				local inner=outer-width
				local cheek=math.clamp((0.68-math.abs(py)/ry)/0.34,0,1)
				cheek=cheek*cheek*(3-2*cheek)
				local left=inner+(0.08-inner)*cheek
				local depth=0.018+0.24*math.sin(math.pi*t)+0.075*cheek
				table.insert(rows,{py,left,outer,depth})
				table.insert(arc,{py,inner,outer,depth})
			end
			blade("ForgedCrescentHead",rows,CFrame.new(0,y,0),IRON)
			if stage>=2 then
				local inlay={}
				for i=2,#arc-1 do
					local q=arc[i];local width=q[3]-q[2]
					local left=if stage==2 then 0.39 else 0.12
					local right=if stage==2 then 0.65 else 0.76
					table.insert(inlay,{q[1],q[2]+width*left,q[2]+width*right,q[4]+0.027})
				end
				blade("CrescentInlay",inlay,CFrame.new(0,y,0),P.Base)
				if stage>=4 then
					local rib={}
					for i=3,#arc-2 do
						local q=arc[i];local width=q[3]-q[2]
						table.insert(rib,{q[1],q[2]+width*0.27,q[2]+width*0.37,q[4]+0.05})
					end
					blade("CrescentAccentRib",rib,CFrame.new(0,y,0),P.Energy)
				end
				-- Small metal cheek ornament fills the transition from the
				-- core to the curved inlay, with pointed ends and a thin bevel.
				if stage>=3 then
					local length=rx*0.46
					blade("ForgedCheekAccent",{{-ry*0.36,length*0.78,length*0.81,0.02},{-ry*0.18,0.22,length,0.12},{0,0.13,length*1.08,0.14},{ry*0.18,0.22,length,0.12},{ry*0.36,length*0.78,length*0.81,0.02}},
						CFrame.new(0,y,0.30),trim)
				end
			end
			local hook=if stage>=3 then 1.05+(stage-3)*0.13 else 0.77
			blade("BackHook",{{-0.60,-hook,-0.32,0.08},{-0.20,-hook-0.30,-0.10,0.19},{0.28,-hook-0.14,-0.08,0.20},{0.80,-hook+0.10,-hook+0.125,0.012}},CFrame.new(0,y,0),IRON)
			table.insert(effectSites,Vector3.new(rx*0.80,y+ry*0.48,0.14))
			table.insert(effectSites,Vector3.new(rx*0.90,y-ry*0.30,0.14))
		end
	else
		-- Keep blunt faces, but use round faceted barrels with tapered
		-- shoulders instead of giant rectangular bricks.
		local half=2.45+(stage-1)*0.22
		local radius=1.34+(stage-1)*0.12
		model:SetAttribute("AuthoredHammerHalfWidth",half)
		model:SetAttribute("AuthoredHammerRadius",radius)
		local hf=CFrame.new(0,y,0)*CFrame.Angles(0,0,-math.pi/2)
		loft("HammerBarrel",{{-half,radius*0.76,radius*0.73},{-half+0.24,radius,radius*0.88},{-0.68,radius*0.82,radius*0.76},{0.68,radius*0.82,radius*0.76},{half-0.24,radius,radius*0.88},{half,radius*0.76,radius*0.73}},hf,IRON,Enum.Material.Metal,10)
		for _,sign in ipairs({-1,1}) do
			local at=sign*(half-0.27)
			loft("StrikeRim"..sign,{{-0.24,radius*0.83,radius*0.76},{-0.14,radius*1.08,radius*0.95},{0.14,radius*1.08,radius*0.95},{0.24,radius*0.83,radius*0.76}},hf*CFrame.new(0,at,0),EDGE,Enum.Material.Metal,10)
			if rarityStage>=2 then
				local width=if stage==1 then 0.12 else 0.23+stage*0.045
				loft("Reinforcement"..sign,{{-width,radius*0.90,radius*0.82},{-width*0.63,radius*1.02,radius*0.96},{width*0.63,radius*1.02,radius*0.96},{width,radius*0.90,radius*0.82}},
					hf*CFrame.new(0,sign*(half-0.73),0),trim,Enum.Material.Metal,10)
				loft("HammerInset"..sign,{{-0.29,radius*0.85,radius*0.80},{-0.19,radius*0.96,radius*0.90},{0.19,radius*0.96,radius*0.90},{0.29,radius*0.85,radius*0.80}},
					hf*CFrame.new(0,sign*(half-1.20),0),P.Base,Enum.Material.Metal,10)
			end
			if stage>=4 then
				for _,v in ipairs({-1,1}) do
					local arm=0.82+(stage-4)*0.33
					blade("HammerCrown"..sign..":"..v,{{0,-0.33,0.33,0.19},{arm*0.44,-0.40,0.22,0.20},{arm,0.12,0.145,0.014}},
						CFrame.new(sign*(half-0.84),y+v*radius*0.61,0)*CFrame.Angles(0,0,if v==1 then -sign*0.65 else math.pi+sign*0.65),trim)
				end
			end
			table.insert(effectSites,Vector3.new(sign*(half-0.45),y+radius*0.35,0.45))
		end
	end
	-- Bring back the visual drama of the first evolution: a framed
	-- statement core and wide swept wings. These sockets are neutral
	-- class/stage shapes; palette and core are replaceable species parts.
	if stage>=2 then
		local z=if class=="Battlehammer" then (1.34+(stage-1)*0.12)*0.82 else 0.49
		local size=if stage==2 then 0.42 else 0.68+(stage-3)*0.15
		for _,sign in ipairs({-1,1}) do
			local face=CFrame.new(0,y,sign*(z+0.06))*CFrame.Angles(math.pi/2,0,0)
			loft("CoreBezel"..sign,{{-0.20,size*0.80,size*0.80},{-0.09,size,size},{0.09,size,size},{0.20,size*0.80,size*0.80}},
				face,coreTrim,Enum.Material.Metal,12)
			loft("CoreStone"..sign,{{-0.08,size*0.70,size*0.70},{0,size*0.77,size*0.77},{0.13,size*0.45,size*0.45},{0.19,0.025,0.025}},
				CFrame.new(0,y,sign*(z+0.15))*CFrame.Angles(sign*math.pi/2,0,0),P.Base,Enum.Material.Glass,12)
			crystal("CoreGem"..sign,0,y,sign*(z+0.30),size*0.58,P.Energy,rarityStage>=4)
		end
		if stage>=3 then
			local span=if class=="Dagger" then 1.15 else if class=="Axe" then 1.48 else 1.75
			span+=0.34*(stage-3)
			local n=if stage==3 then 1 elseif stage==4 then 2 else 3
			for _,side in ipairs({-1,1}) do
				for j=1,n do
					local len=span*(1-0.13*(j-1))
					local width=(0.42+0.055*(stage-3))*(1-0.09*(j-1))
					local angle=-side*(1.18-0.30*(j-1))
					local root=CFrame.new(side*size*0.38,y-0.23+(j-1)*0.18,z+0.03)*CFrame.Angles(0,0,angle)
					-- Broad feather-like curved fins taper to needle points.
					-- Layered gold/silver frame and coloured inner facets.
					local outline={{0,-width*0.50,width*0.50,0.13},{len*0.30,-width,width*0.68,0.20},
						{len*0.64,-width*0.69,width*0.36,0.14},{len*0.86,-width*0.27,width*0.10,0.07},{len,0.02,0.045,0.012}}
					blade("HeroWing"..side..":"..j,outline,root,if j==1 then trim else EDGE)
					local inner={{len*0.10,-width*0.24,width*0.22,0.142},{len*0.34,-width*0.61,width*0.35,0.216},
						{len*0.64,-width*0.40,width*0.20,0.155},{len*0.88,-width*0.05,width*0.02,0.05}}
					blade("WingInlay"..side..":"..j,inner,root,if j==1 then P.Base else P.Energy)
					-- Mirror the ornament to the reverse face for in-hand
					-- viewing, using a shared cached mesh rather than rebakes.
					local back=CFrame.new(0,0,-2*(z+0.03))*root
					blade("HeroWing"..side..":"..j,outline,back,if j==1 then trim else EDGE)
					blade("WingInlay"..side..":"..j,inner,back,if j==1 then P.Base else P.Energy)
				end
				if stage>=4 then
					local len=0.8+(stage-4)*0.29
					blade("CollarSweep"..side,{{0,-0.17,0.17,0.12},{len*0.44,-0.29,0.16,0.16},{len,0.08,0.105,0.012}},
						CFrame.new(side*0.25,collarY+0.04,0)*CFrame.Angles(0,0,-side*2.12),trim)
				end
			end
			-- A distinct shoulder emblem and strengthened pommel restore
			-- the original layered fantasy silhouette without candy bows.
			if class~="Dagger" then
				for _,sign in ipairs({-1,1}) do
					local gemSize=0.30+stage*0.025
					loft("ShoulderGemMount"..sign,{{-gemSize,r*0.23,r*0.12},{0,r*0.77,r*0.29},{gemSize,r*0.23,r*0.12}},
						CFrame.new(0,collarY-0.26,sign*r*0.92),trim,Enum.Material.Metal,8)
					crystal("ShoulderGem"..sign,0,collarY-0.26,sign*r*1.16,gemSize*0.74,P.Energy,stage>=5)
				end
			end
		end
	end
	-- Species-specific statement ornament socket. Same mounting envelope
	-- on every class. Do not replace the shared wing assembly or alter
	-- Candybark's accepted benchmark. These are small authored modules.
	if species~="Candybark" and stage>=3 then
		local z=if class=="Battlehammer" then (1.34+(stage-1)*0.12)*0.82 else 0.49
		local size=0.68+(stage-3)*0.15
		for _,face in ipairs({-1,1}) do
			local mountZ=face*(z+0.31)
			for _,side in ipairs({-1,1}) do
				local len=size*(if stage==6 then 1.08 else 0.83)
				local cf=CFrame.new(side*size*0.63,y-size*0.36,mountZ)*CFrame.Angles(0,0,-side*0.95)
				if species=="Bamboo" then
					-- Slender jade leaves with sharp swept ends, like a
					-- martial crest. Pale metal edges remain visible.
					signatureBlade("JadeLeaf"..face..":"..side,{{0,-0.045,0.045,0.035},{len*0.33,-0.16,0.11,0.08},{len*0.68,-0.10,0.08,0.055},{len,0.025,0.045,0.012}},cf,P.Energy)
				elseif species=="Oak" then
					-- Broad bronze/amber root-claw crest, distinct from
					-- the slender bamboo and pointed sapwood leaves.
					signatureBlade("OakRootCrest"..face..":"..side,{{0,-0.10,0.10,0.05},{len*0.25,-0.21,0.16,0.10},{len*0.58,-0.16,0.11,0.085},{len*0.86,0.01,0.09,0.04},{len,0.05,0.07,0.012}},cf,P.Trim)
				else
					signatureBlade("SapwoodLeaf"..face..":"..side,{{0,-0.035,0.035,0.025},{len*0.38,-0.19,0.19,0.085},{len*0.64,-0.14,0.14,0.06},{len,0.0,0.025,0.01}},cf,P.Energy)
				end
			end
		end
		model:SetAttribute("SignatureKit",species.."Crest")
	end
	-- Effects follow ACTUAL rarity, not the delayed static shape.
	-- Preserve the approved VFX ladder and Stage VI effects.
	local stage=rarityStage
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
	if appearance then
		model:SetAttribute("PaletteVariant",appearance.Variant)
		model:SetAttribute("SecondaryWood",appearance.Secondary or "")
		model:SetAttribute("SecondaryAccentColor",secondaryAccent)
	end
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
	if fallback>0 then warn("[CandybarkWeaponEvolution] "..model.Name.." fallback models: "..fallback.."/"..count) end
	model:SetAttribute("BuildStatus","Ready")
	return model
end
-- Three species blocks, each with three stages in three class columns.
-- Keep the existing six-stage Candybark halls completely unchanged.
local function speciesHall(parent,center,brick,cache,H)
	local model=Instance.new("Model")
	model.Name=if brick then "SpeciesEvolutionBrick" else "SpeciesEvolutionMesh"
	model.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	model:SetAttribute("DevGalleryOwner","Weapons");model:SetAttribute("BuildStatus","Building")
	H.Mark(model);model.Parent=parent
	local width,depth=166,112
	local floor=H.Block(model,"WalkableWeaponFloor",Vector3.new(width,0.5,depth),CFrame.new(center-Vector3.yAxis*0.25),FLOOR,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	local count,fallback=0,0
	for si,species in ipairs({"Bamboo","Oak","Sapwood"}) do
		local baseX=-54+(si-1)*54
		H.Sign(model,"SpeciesHeading",center+Vector3.new(baseX,4.4,49),string.upper(species),42)
		for ci,class in ipairs(CLASSES) do
			local z=32-(ci-1)*34
			for j,stage in ipairs({1,3,6}) do
				local x=baseX+(j-2)*16.5
				local pos=center+Vector3.new(x,1.8,z)
				local weapon=Instance.new("Model")
				weapon.Name=species.."_"..class.."_Stage"..stage
				weapon:SetAttribute("WeaponClass",class);weapon:SetAttribute("Metal","Iron")
				weapon:SetAttribute("VisualStage",stage);weapon:SetAttribute("RarityPair",STAGES[stage][2])
				weapon:SetAttribute("SurfaceTreatment","PremiumFaceted")
				weapon:SetAttribute("WorldComparison",if brick then "Brick" else "Mesh")
				H.Mark(weapon);weapon.Parent=model
				H.Block(model,"StagePedestal",Vector3.new(13,0.7,8),CFrame.new(pos-Vector3.new(0,1.45,0)),STAND,false)
				buildWeapon(weapon,class,stage,CFrame.new(pos),species,H,cache)
				H.Sign(model,"StageLabel",center+Vector3.new(x,1.1,z+4.3),class.." · "..STAGES[stage][1],14.5)
				count+=1;if weapon:GetAttribute("PremiumMeshFallback") then fallback+=1 end
			end
		end
	end
	for _,v in ipairs({{-width/2,0,1,depth},{width/2,0,1,depth},{0,-depth/2,width,1},{0,depth/2,width,1}}) do
		local p=H.Block(model,"SafetyBoundary",Vector3.new(v[3],38,v[4]),CFrame.new(center+Vector3.new(v[1],19,v[2])),FLOOR,true)
		p.Transparency=1;p.CastShadow=false
	end
	model:SetAttribute("NavigationDestinationCFrame",CFrame.lookAt(center+Vector3.new(-54,3.5,43),center+Vector3.new(-54,3.5,32)))
	model:SetAttribute("NavigationFocusPosition",center+Vector3.new(-54,5,32))
	model:SetAttribute("WeaponCount",count);model:SetAttribute("NativeFallbackCount",fallback)
	if fallback>0 then warn("[SpeciesEvolution] "..model.Name.." fallback models: "..fallback.."/"..count) end
	model:SetAttribute("BuildStatus","Ready")
	return model
end
function E.BuildSpecies(parent,center,H)
	assert(RunService:IsStudio(),"Species evolution is Studio-only")
	local cache={}
	local ok,a,b=pcall(function()
		return speciesHall(parent,center,true,cache,H),speciesHall(parent,center+Vector3.new(0,0,140),false,cache,H)
	end)
	G.Destroy(cache)
	if not ok then error(a,2) end
	return a,b
end

-- Gallery fixture volumes only. Candybark has no live MaterialGeometry
-- dimensions yet. Use explicit absolute volumes rather than invent them.
local MIXED={{SpeciesId="Candybark",Volume=4},{SpeciesId="Candybark",Volume=4},
	{SpeciesId="Candybark",Volume=4},{SpeciesId="Candybark",Volume=4},
	{SpeciesId="Bamboo",Volume=4},{SpeciesId="Oak",Volume=4}}
local PURE={{SpeciesId="Candybark",Volume=24}}
local function samples()
	-- Curate actual seeded rolls to show every outcome, not imply that
	-- six selected examples represent the probability distribution.
	local specs={
		{Recipe=MIXED,Primary="Candybark",Variant="Natural"},
		{Recipe=MIXED,Primary="Candybark",Variant="Lavender"},
		{Recipe=MIXED,Primary="Bamboo",Variant="Jade"},
		{Recipe=MIXED,Primary="Oak",Variant="Amber"},
		{Recipe=PURE,Primary="Candybark",Variant="Natural"},
		{Recipe=PURE,Primary="Candybark",Variant="Mint"},
	}
	for _,spec in ipairs(specs) do
		for seed=1,4096 do
			local result=Appearance.Roll(spec.Recipe,Random.new(seed))
			if result.Primary==spec.Primary and result.Variant==spec.Variant then
				spec.Appearance=result;spec.Seed=seed;break
			end
		end
		assert(spec.Appearance,"Missing representative appearance roll")
	end
	return specs
end
local function mixedHall(parent,center,brick,cache,H,examples)
	local model=Instance.new("Model")
	model.Name=if brick then "MixedEvolutionBrick" else "MixedEvolutionMesh"
	model.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	model:SetAttribute("DevGalleryOwner","Weapons");model:SetAttribute("BuildStatus","Building")
	H.Mark(model);model.Parent=parent
	local width,depth=132,100
	local floor=H.Block(model,"WalkableWeaponFloor",Vector3.new(width,0.5,depth),CFrame.new(center-Vector3.yAxis*0.25),FLOOR,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	H.Sign(model,"MixedRecipe",center+Vector3.new(-18,5,44),"MIXED VOLUME · CANDY 66.7% / BAMBOO 16.7% / OAK 16.7%",68)
	H.Sign(model,"PureRecipe",center+Vector3.new(36,5,44),"PURE CANDY · 100%",30)
	H.Sign(model,"SampleNote",center+Vector3.new(0,2.7,45),"SELECTED SEEDED ROLLS · SAME RECIPE CAN LOOK DIFFERENT",94)
	local count,fallback=0,0
	for j,spec in ipairs(examples) do
		local x=-45+(j-1)*18
		local appearance=spec.Appearance
		H.Sign(model,"RollHeading",center+Vector3.new(x,3.4,37),string.upper(appearance.Primary).." / "..string.upper(appearance.Variant),16.5)
		for ci,class in ipairs(CLASSES) do
			local z=25-(ci-1)*29
			local pos=center+Vector3.new(x,1.8,z)
			local weapon=Instance.new("Model")
			weapon.Name="Roll"..j.."_"..class
			weapon:SetAttribute("WeaponClass",class);weapon:SetAttribute("Metal","Iron")
			weapon:SetAttribute("VisualStage",6);weapon:SetAttribute("RarityPair",STAGES[6][2])
			weapon:SetAttribute("SurfaceTreatment","PremiumFaceted")
			weapon:SetAttribute("WorldComparison",if brick then "Brick" else "Mesh")
			weapon:SetAttribute("AppearanceSeed",spec.Seed)
			weapon:SetAttribute("RecipeFixture",if j<=4 then "MixedVolume16_4_4" else "PureCandyVolume24")
			for _,w in ipairs(appearance.Weights) do weapon:SetAttribute("PrimaryChance_"..w.SpeciesId,w.Probability) end
			H.Mark(weapon);weapon.Parent=model
			H.Block(model,"StagePedestal",Vector3.new(13,0.7,8),CFrame.new(pos-Vector3.new(0,1.45,0)),STAND,false)
			buildWeapon(weapon,class,6,CFrame.new(pos),appearance.Primary,H,cache,appearance)
			local secondary=appearance.Secondary or "NONE"
			H.Sign(model,"RollLabel",center+Vector3.new(x,1.1,z+4.3),class.." · ACCENT "..secondary,16)
			count+=1;if weapon:GetAttribute("PremiumMeshFallback") then fallback+=1 end
		end
	end
	for _,v in ipairs({{-width/2,0,1,depth},{width/2,0,1,depth},{0,-depth/2,width,1},{0,depth/2,width,1}}) do
		local p=H.Block(model,"SafetyBoundary",Vector3.new(v[3],38,v[4]),CFrame.new(center+Vector3.new(v[1],19,v[2])),FLOOR,true)
		p.Transparency=1;p.CastShadow=false
	end
	model:SetAttribute("NavigationDestinationCFrame",CFrame.lookAt(center+Vector3.new(-18,3.5,40),center+Vector3.new(-18,3.5,25)))
	model:SetAttribute("NavigationFocusPosition",center+Vector3.new(-18,5,25))
	model:SetAttribute("WeaponCount",count);model:SetAttribute("NativeFallbackCount",fallback)
	if fallback>0 then warn("[MixedEvolution] "..model.Name.." fallback models: "..fallback.."/"..count) end
	model:SetAttribute("BuildStatus","Ready")
	return model
end
function E.BuildMixed(parent,center,H)
	assert(RunService:IsStudio(),"Mixed evolution is Studio-only")
	local cache={}
	local ok,a,b=pcall(function()
		local examples=samples()
		return mixedHall(parent,center,true,cache,H,examples),mixedHall(parent,center+Vector3.new(0,0,130),false,cache,H,examples)
	end)
	G.Destroy(cache)
	if not ok then error(a,2) end
	return a,b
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
-- Single weapon for edit-mode animation authoring. No exhibition halls.
function E.BuildPreviewWeapon(class,stage,species,H)
	assert(RunService:IsStudio(),"Preview weapon is Studio-only")
	assert(H.Classes[class] and GEOMETRY_STAGE[stage] and PALETTES[species],"Invalid preview weapon")
	local model=Instance.new("Model")
	model.Name=species.."_"..class.."_Stage"..stage
	model:SetAttribute("WeaponClass",class)
	model:SetAttribute("VisualStage",stage)
	H.Mark(model)
	local cache={}
	local ok,err=pcall(buildWeapon,model,class,stage,CFrame.new(),species,H,cache)
	G.Destroy(cache)
	if not ok then model:Destroy();error(err,2) end
	return model
end
-- Same geometry and metadata as the brick Candybark hall, without
-- pedestals, labels, floor, secondary halls or forest geometry.
function E.BuildArenaSource(H)
	assert(RunService:IsStudio(),"Arena source is Studio-only")
	local source=Instance.new("Model");source.Name="CandyEvolutionArenaSource"
	local cache={}
	local ok,err=pcall(function()
		for _,class in ipairs(CLASSES) do
			for stage,labels in ipairs(STAGES) do
				local model=Instance.new("Model");model.Name="Candybark_"..class.."_Stage"..stage
				model:SetAttribute("WeaponClass",class);model:SetAttribute("Metal","Iron")
				model:SetAttribute("VisualStage",stage);model:SetAttribute("RarityPair",labels[2])
				model:SetAttribute("SurfaceTreatment","PremiumFaceted");model:SetAttribute("WorldComparison","Brick")
				H.Mark(model);model.Parent=source
				buildWeapon(model,class,stage,CFrame.new(),"Candybark",H,cache)
			end
		end
	end)
	G.Destroy(cache)
	if not ok then source:Destroy();error(err,2) end
	return source
end
return E
