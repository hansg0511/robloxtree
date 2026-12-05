-- Studio-only modular weapon appearance comparison. No Tools, inventory,
-- recipes or gameplay changes. Class sockets and species kits are separate.
local RunService=game:GetService("RunService")
local T=require(script.Parent.BambooForestStudy).GalleryTerrain
local Chamfer=require(script.Parent.ChamferedSapwoodStudy)
local Kit=require(script.Parent.Parent.WorldLayout.ForestBuildingKit)
local G=require(script.Parent.WeaponFinishGeometry)
local Lab={}
local IRON=Color3.fromRGB(112,125,141)
local EDGE=Color3.fromRGB(203,216,226)
local DARK=Color3.fromRGB(70,81,94)
local FLOOR=Color3.fromRGB(61,70,79)
local STAND=Color3.fromRGB(88,98,111)
local FACES={"TopSurface","BottomSurface","LeftSurface","RightSurface","FrontSurface","BackSurface"}
local SPECIES={
	Sapwood={Bark=Color3.fromRGB(176,115,63),Accent=Color3.fromRGB(224,169,95),Dark=Color3.fromRGB(119,75,42)},
	Bamboo={Bark=Color3.fromRGB(138,181,67),Accent=Color3.fromRGB(203,221,105),Dark=Color3.fromRGB(85,130,51)},
	Oak={Bark=Color3.fromRGB(128,82,48),Accent=Color3.fromRGB(189,132,75),Dark=Color3.fromRGB(91,56,39)},
	Candybark={Bark=Color3.fromRGB(213,91,132),Accent=Color3.fromRGB(255,229,186),Dark=Color3.fromRGB(151,73,112),Bonbon=Color3.fromRGB(255,203,94)},
}
-- Display units: deliberately enlarged to make surface geometry readable.
-- Y is the shaft axis, Z is depth. Class-specific socket heights, grip
-- spans and striking components are independent of the selected wood.
local CLASSES={
	Dagger={Length=3.4,Width=0.76,Grip=1.9,HeadY=3.4,Socket=0.86},
	Axe={Length=4.85,Width=0.86,Grip=1.75,HeadY=5.05,Socket=1.12},
	Battlehammer={Length=9.20,Width=1.08,Grip=3.10,HeadY=9.40,Socket=1.35},
}
local ORDER={"Dagger","Axe","Battlehammer"}
local ROWS={
	{Label="SAPWOOD",Primary="Sapwood",Grip="Sapwood",Pommel="Sapwood"},
	{Label="BAMBOO",Primary="Bamboo",Grip="Bamboo",Pommel="Bamboo"},
	{Label="OAK",Primary="Oak",Grip="Oak",Pommel="Oak"},
	{Label="CANDYBARK",Primary="Candybark",Grip="Candybark",Pommel="Candybark"},
	{Label="MIXED · CANDY / BAMBOO / OAK",Primary="Candybark",Grip="Bamboo",Pommel="Oak"},
}
local function mark(model)
	model:SetAttribute("DevOnly",true)
	model:SetAttribute("VisualOnly",true)
	model:SetAttribute("NonHarvestable",true)
end
local function piece(parent,name,size,frame,color,role,brick,cache)
	-- Weapons are exempt from the studded world aesthetic.
	brick=false
	local stub={Name=name,Size=size,CFrame=frame,CastShadow=true}
	local ok,p=pcall(Chamfer.CreatePart,stub,Vector3.zero,color,role,brick,cache)
	if not ok then
		p=T.Block(parent,name,size,frame,color,false,if brick and role=="Trunk" then "Bark" elseif brick and role=="Leaf" then "Leaf" else nil)
		parent:SetAttribute("NativeFallback",true)
	else p.Parent=parent end
	mark(p)
	p:SetAttribute("AppearanceRole",role)
	return p
end
-- A closed faceted blade silhouette, extruded from the XY outline by
-- reusing the terrain polygon prism helper and turning it upright.
local function plate(parent,name,outline,frame,thickness,color)
	local folder=T.Folder(parent,name)
	Kit.PolygonLayer(folder,name,outline,Vector3.zero,-thickness/2,thickness/2,color,false)
	local rot=frame*CFrame.Angles(math.pi/2,0,0)
	for _,p in ipairs(folder:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CFrame=rot*p.CFrame
			p.Material=Enum.Material.Plastic
			p.Reflectance=0
			for _,face in ipairs(FACES) do p[face]=Enum.SurfaceType.Smooth end
			T.Mark(p,false)
			mark(p)
		end
	end
	return folder
end
local function makeHead(model,class,s,frame,cache)
	local function metal(name,size,localFrame,color)
		return piece(model,name,size,frame*localFrame,color,"Detail",false,cache)
	end
	local y=s.HeadY
	if class=="Dagger" then
		G.Blade(model,"IronDaggerBlade","Base:Dagger",{{0,-0.58,0.58,0.16},{0.75,-0.65,0.65,0.19},{2.8,-0.43,0.43,0.13},{3.65,-0.12,0.12,0.045},{4,-0.012,0.012,0.012}},
			frame*CFrame.new(0,y,0),IRON,cache,plate)
		metal("IronGuard",Vector3.new(1.85,0.26,0.62),CFrame.new(0,y,0),DARK)
	elseif class=="Axe" then
		metal("IronEye",Vector3.new(1.25,1.20,0.92),CFrame.new(0,y,0),DARK)
		G.Blade(model,"IronAxeBlade","Base:Axe",{{-1.65,2.15,2.18,0.015},{-1.20,1.0,2.75,0.18},{-0.60,0.32,2.98,0.26},{0.60,0.32,2.98,0.26},{1.20,1.0,2.75,0.18},{1.65,2.15,2.18,0.015}},
			frame*CFrame.new(0,y,0),IRON,cache,plate)
		metal("AxeBackPoll",Vector3.new(0.68,0.98,0.75),CFrame.new(-0.86,y,0),IRON)
	else
		-- Twin large blunt faces; recognizable hammer even in silhouette.
		metal("HammerEye",Vector3.new(1.58,1.8,1.48),CFrame.new(0,y,0),DARK)
		metal("IronHammerBody",Vector3.new(4.85,2.67,2.16),CFrame.new(0,y,0),IRON)
		for _,sign in ipairs({-1,1}) do
			metal("HammerReinforcement",Vector3.new(0.38,2.95,2.43),CFrame.new(sign*2.02,y,0),DARK)
			metal("HammerStrikeFace",Vector3.new(0.48,3.12,2.55),CFrame.new(sign*2.44,y,0),EDGE)
		end
	end
end
local function makeWood(model,class,s,row,frame,brick,cache)
	local primary,grip,pommel=SPECIES[row.Primary],SPECIES[row.Grip],SPECIES[row.Pommel]
	local w,L,g=s.Width,s.Length,s.Grip
	local function wood(name,size,localFrame,color,role)
		return piece(model,name,size,frame*localFrame,color,role or "Detail",brick,cache)
	end
	-- Every shaft has one continuous structural wood core; species motifs
	-- occupy the same socket envelope and do not change class identity.
	wood("PrimaryShaft",Vector3.new(w,L,w),CFrame.new(0,L/2,0),primary.Bark,"Trunk")
	if row.Primary=="Sapwood" then
		wood("SapwoodSpine",Vector3.new(w*0.23,L*0.72,0.08),CFrame.new(0,L*0.55,-w/2),primary.Accent)
	elseif row.Primary=="Bamboo" then
		for i=1,3 do
			local y=g+(L-g)*i/4
			wood("BambooNode",Vector3.new(w*1.23,0.17,w*1.23),CFrame.new(0,y,0),primary.Dark)
			wood("BambooNodeHighlight",Vector3.new(w*1.20,0.10,w*1.20),CFrame.new(0,y+0.11,0),primary.Accent)
		end
	elseif row.Primary=="Oak" then
		wood("OakUpperShaft",Vector3.new(w*1.17,(L-g)*0.74,w*1.17),CFrame.new(0,g+(L-g)*0.50,0),primary.Bark,"Trunk")
		for _,sign in ipairs({-1,1}) do
			wood("OakBarkRidge",Vector3.new(0.13,(L-g)*0.62,w*0.23),CFrame.new(sign*w*0.55,g+(L-g)*0.48,0),primary.Dark)
		end
	else
		-- Cream bands wrap the pink harvest wood, without covering all studs.
		for i=1,4 do
			local y=g+(L-g)*i/5
			wood("CandyStripe",Vector3.new(w*1.12,0.19,w*1.12),CFrame.new(0,y,0),primary.Accent)
		end
		-- Crown-inspired bonbon ornaments flank the collar, not the grip.
		for _,sign in ipairs({-1,1}) do
			wood("CandyCollarBonbon",Vector3.new(w*0.52,0.57,w*0.57),CFrame.new(sign*w*0.71,L-0.65,0)*CFrame.Angles(0,0,sign*0.22),primary.Bonbon,"Leaf")
		end
	end
	-- Secondary species occupies a real component, not an arbitrary tint.
	wood("GripCore",Vector3.new(w*1.17,g,w*1.17),CFrame.new(0,g/2,0),grip.Dark,"Trunk")
	local n=if row.Grip=="Bamboo" then 3 else 4
	for i=1,n do
		local y=g*i/(n+1)
		wood("GripBand",Vector3.new(w*1.23,0.13,w*1.23),CFrame.new(0,y,0),grip.Accent)
	end
	wood("UpperCollar",Vector3.new(s.Socket,0.29,s.Socket),CFrame.new(0,L-0.35,0),primary.Dark)
	if row.Pommel=="Candybark" then
		wood("BonbonPommel",Vector3.new(w*1.55,0.69,w*1.45),CFrame.new(0,-0.35,0)*CFrame.Angles(0,0.35,0),pommel.Bonbon,"Leaf")
		for _,sign in ipairs({-1,1}) do
			wood("PommelWrapper",Vector3.new(w*0.47,0.42,w*0.63),CFrame.new(sign*w*0.88,-0.35,0)*CFrame.Angles(0,0,sign*0.32),pommel.Accent)
		end
	elseif row.Pommel=="Bamboo" then
		wood("BambooEndNode",Vector3.new(w*1.42,0.42,w*1.42),CFrame.new(0,-0.21,0),pommel.Accent,"Trunk")
	elseif row.Pommel=="Oak" then
		wood("OakCounterweight",Vector3.new(w*1.50,0.55,w*1.50),CFrame.new(0,-0.275,0),pommel.Bark,"Trunk")
		wood("OakEndGrain",Vector3.new(w*1.18,0.08,w*1.18),CFrame.new(0,-0.59,0),pommel.Accent)
	else
		wood("SapwoodPommel",Vector3.new(w*1.30,0.40,w*1.30),CFrame.new(0,-0.20,0),pommel.Bark,"Trunk")
	end
end
local function sign(parent,name,position,words,width)
	local p=T.Block(parent,name,Vector3.new(width,1.12,0.22),CFrame.new(position),Color3.fromRGB(38,46,55),false)
	local gui=Instance.new("SurfaceGui")
	gui.Face=Enum.NormalId.Back
	gui.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud=44
	gui.Parent=p
	local label=Instance.new("TextLabel")
	label.Size=UDim2.fromScale(1,1)
	label.BackgroundTransparency=1
	label.Font=Enum.Font.GothamBold
	label.Text=words
	label.TextColor3=Color3.fromRGB(241,235,218)
	label.TextScaled=true
	label.Parent=gui
	return p
end
local function buildHall(root,center,brick,cache)
	local hall=Instance.new("Model")
	hall.Name=if brick then "ModularWeaponBrick" else "ModularWeaponMesh"
	hall.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	hall:SetAttribute("DevGalleryOwner","Weapons")
	hall:SetAttribute("BuildStatus","Building")
	mark(hall)
	hall.Parent=root
	local floor=T.Block(hall,"WalkableWeaponFloor",Vector3.new(76,0.5,92),CFrame.new(center-Vector3.yAxis*0.25),FLOOR,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	-- Face the display from +Z; columns are arranged left to right.
	-- Each row is a matched species family with a separate mixed-material
	-- row. Compare geometry without changing metal, class or display scale.
	local count,fallback=0,0
	for ri,row in ipairs(ROWS) do
		local z=36-(ri-1)*17
		sign(hall,"SpeciesLabel",center+Vector3.new(-27,2.2,z),row.Label,14)
		for ci,class in ipairs(ORDER) do
			local x=-13+(ci-1)*17
			local position=center+Vector3.new(x,1.72,z)
			local model=Instance.new("Model")
			model.Name=row.Primary.."_"..class.."_"..ri
			model:SetAttribute("WeaponClass",class)
			model:SetAttribute("Metal","Iron")
			model:SetAttribute("PrimaryWood",row.Primary)
			model:SetAttribute("GripWood",row.Grip)
			model:SetAttribute("PommelWood",row.Pommel)
			model:SetAttribute("SurfaceTreatment","SmoothWeapon")
			model:SetAttribute("WorldComparison",if brick then "Brick" else "Mesh")
			mark(model)
			model.Parent=hall
			T.Block(hall,"DisplayPedestal",Vector3.new(9,0.85,7),CFrame.new(position-Vector3.new(0,1.295,0)),STAND,false)
			local frame=CFrame.new(position)
			makeWood(model,class,CLASSES[class],row,frame,brick,cache)
			makeHead(model,class,CLASSES[class],frame,cache)
			sign(hall,"ClassLabel",center+Vector3.new(x,0.95,z+3.65),class.." · IRON",8.8)
			count+=1
			if model:GetAttribute("NativeFallback") then fallback+=1 end
		end
	end
	sign(hall,"HallTitle",center+Vector3.new(0,4,43),if brick then "MODULAR WEAPONS · BRICK" else "MODULAR WEAPONS · MESH",26)
	-- Continuous floor and invisible safety edges, not playable weapons.
	for _,side in ipairs({{-38,0,1,92},{38,0,1,92},{0,-46,76,1},{0,46,76,1}}) do
		local p=T.Block(hall,"SafetyBoundary",Vector3.new(side[3],32,side[4]),CFrame.new(center+Vector3.new(side[1],16,side[2])),FLOOR,true)
		p.Transparency=1;p.CastShadow=false
	end
	local dest=CFrame.lookAt(center+Vector3.new(3,3.5,42),center+Vector3.new(3,3.5,25))
	local focus=center+Vector3.new(3,4.5,36)
	hall:SetAttribute("NavigationDestinationCFrame",dest)
	hall:SetAttribute("NavigationFocusPosition",focus)
	hall:SetAttribute("WeaponCount",count)
	hall:SetAttribute("NativeFallbackCount",fallback)
	hall:SetAttribute("BuildStatus","Ready")
	return hall
end
function Lab.Build(parent,center)
	assert(RunService:IsStudio(),"Weapon lab is Studio-only")
	local root=Instance.new("Model")
	root.Name="ModularWeaponLab"
	root:SetAttribute("DevGalleryOwner","Weapons")
	root:SetAttribute("BuildStatus","Building")
	mark(root)
	local cache={}
	local ok,err=pcall(function()
		buildHall(root,center,true,cache)
		buildHall(root,center+Vector3.new(0,0,116),false,cache)
	end)
	if not ok then Chamfer.DestroyCache(cache);root:Destroy();error(err,2) end
	local stage=Instance.new("Model")
	stage.Name="CandyEvolutionStaging"
	stage.Parent=root
	local evolved,reason=pcall(function()
		local E=require(script.Parent:WaitForChild("CandybarkWeaponEvolution",10))
		local a,b=E.Build(stage,center+Vector3.new(-150,0,0),cache,{
			Classes=CLASSES,MakeWood=makeWood,MakeHead=makeHead,Piece=piece,Plate=plate,
			Block=T.Block,Mark=mark,Sign=sign,
		})
		assert(a:GetAttribute("WeaponCount")==18 and b:GetAttribute("WeaponCount")==18,"Incomplete evolution comparison")
		a.Parent=root;b.Parent=root
	end)
	stage:Destroy()
	-- Independent staging: a failure in this new comparison never
	-- removes the accepted Candybark or existing modular halls.
	local speciesStage=Instance.new("Model")
	speciesStage.Name="SpeciesEvolutionStaging"
	speciesStage.Parent=root
	local speciesReady,speciesReason=pcall(function()
		local E=require(script.Parent:WaitForChild("CandybarkWeaponEvolution",10))
		local a,b=E.BuildSpecies(speciesStage,center+Vector3.new(-330,0,0),{
			Classes=CLASSES,MakeWood=makeWood,MakeHead=makeHead,Piece=piece,Plate=plate,
			Block=T.Block,Mark=mark,Sign=sign,
		})
		assert(a:GetAttribute("WeaponCount")==27 and b:GetAttribute("WeaponCount")==27,"Incomplete species comparison")
		a.Parent=root;b.Parent=root
	end)
	speciesStage:Destroy()
	if not speciesReady then warn("[ModularWeaponStudy] Species evolution unavailable: "..tostring(speciesReason)) end
	root:SetAttribute("SpeciesEvolutionReady",speciesReady)
	local mixedStage=Instance.new("Model")
	mixedStage.Name="MixedEvolutionStaging";mixedStage.Parent=root
	local mixedReady,mixedReason=pcall(function()
		local E=require(script.Parent:WaitForChild("CandybarkWeaponEvolution",10))
		local a,b=E.BuildMixed(mixedStage,center+Vector3.new(-510,0,0),{
			Classes=CLASSES,MakeWood=makeWood,MakeHead=makeHead,Piece=piece,Plate=plate,
			Block=T.Block,Mark=mark,Sign=sign,
		})
		assert(a:GetAttribute("WeaponCount")==18 and b:GetAttribute("WeaponCount")==18,"Incomplete mixed comparison")
		a.Parent=root;b.Parent=root
	end)
	mixedStage:Destroy()
	if not mixedReady then warn("[ModularWeaponStudy] Mixed evolution unavailable: "..tostring(mixedReason)) end
	root:SetAttribute("MixedEvolutionReady",mixedReady)
	local arenaStage=Instance.new("Model")
	arenaStage.Name="ArenaStaging";arenaStage.Parent=root
	local arenaReady,arenaReason=pcall(function()
		local source=assert(root:FindFirstChild("CandyEvolutionBrick"),"Candybark source unavailable")
		local A=require(script.Parent:WaitForChild("WeaponTestArena",10))
		local result=A.Build(arenaStage,center+Vector3.new(-690,0,0),source,{
			Block=T.Block,Mark=mark,Sign=sign,
		})
		assert(result:GetAttribute("WeaponCount")==18,"Incomplete weapon arena")
		result.Parent=root
	end)
	arenaStage:Destroy()
	if not arenaReady then warn("[ModularWeaponStudy] Weapon arena unavailable: "..tostring(arenaReason)) end
	root:SetAttribute("ArenaReady",arenaReady)
	Chamfer.DestroyCache(cache)
	if not evolved then warn("[ModularWeaponStudy] Candybark evolution unavailable: "..tostring(reason)) end
	root:SetAttribute("EvolutionReady",evolved)
	root:SetAttribute("BuildStatus","Ready")
	root:SetAttribute("SchemaVersion",10)
	root.Parent=parent
	return root
end
-- Reuse the exact production gallery geometry helpers without building
-- any display halls, forests or arena. Returned model is unparented.
function Lab.BuildPreviewWeapon(class,stage,species)
	assert(RunService:IsStudio(),"Preview weapon is Studio-only")
	-- Edit-mode require() caches module results across Rojo source edits.
	-- Load a fresh evolution builder while retaining its sibling context.
	local fresh=script.Parent.CandybarkWeaponEvolution:Clone()
	fresh.Parent=script.Parent
	local ok,result=pcall(function()
		return require(fresh).BuildPreviewWeapon(class,stage,species,{
			Classes=CLASSES,MakeWood=makeWood,MakeHead=makeHead,Piece=piece,Plate=plate,
			Block=T.Block,Mark=mark,Sign=sign,
		})
	end)
	fresh:Destroy()
	if not ok then error(result,2) end
	return result
end
-- Focused Studio mode: generate the same approved 18 source models
-- with a shared geometry cache, then clone into the existing arena.
-- Keep the usual navigation root, owner, center and rack names.
function Lab.BuildArenaOnly(parent,center)
	assert(RunService:IsStudio(),"Weapon lab is Studio-only")
	local root=Instance.new("Model")
	root.Name="ModularWeaponLab";root:SetAttribute("DevGalleryOwner","Weapons")
	root:SetAttribute("BuildStatus","Building");mark(root)
	local source
	local ok,err=pcall(function()
		local E=require(script.Parent.CandybarkWeaponEvolution)
		source=E.BuildArenaSource({
			Classes=CLASSES,MakeWood=makeWood,MakeHead=makeHead,Piece=piece,Plate=plate,
			Block=T.Block,Mark=mark,Sign=sign,
		})
		local result=require(script.Parent.WeaponTestArena).Build(root,center+Vector3.new(-690,0,0),source,{
			Block=T.Block,Mark=mark,Sign=sign,
		})
		assert(result:GetAttribute("WeaponCount")==18,"Incomplete weapon arena")
	end)
	if source then source:Destroy() end
	if not ok then root:Destroy();error(err,2) end
	root:SetAttribute("ArenaReady",true);root:SetAttribute("BuildStatus","Ready")
	root:SetAttribute("SchemaVersion",10);root:SetAttribute("ArenaOnly",true)
	root.Parent=parent
	print("[ModularWeaponStudy] Arena-only ready: 18 approved weapons")
	return root
end
return Lab
