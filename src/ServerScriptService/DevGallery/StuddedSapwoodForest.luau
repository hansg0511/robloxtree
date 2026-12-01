-- Studio-only visual comparison. Reuses the completed live Sapwood scenery
-- instead of the older A/B clearings. Never registers gameplay trees.
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local WorldLayout = script.Parent.Parent.WorldLayout
local Layout = require(WorldLayout.WorldLayoutConfiguration)
local Kit = require(WorldLayout.ForestBuildingKit)

local ForestC = {}
local GREEN_A = Color3.fromRGB(124, 211, 55)
local GREEN_B = Color3.fromRGB(136, 221, 66)
local TURF = Color3.fromRGB(119, 200, 59)
local DIRT = Color3.fromRGB(218, 177, 86)
local CLIFF = Color3.fromRGB(167, 117, 73)
local FACES = {"TopSurface","BottomSurface","FrontSurface","BackSurface","LeftSurface","RightSurface"}

local function readySource()
	local deadline = os.clock()+45
	repeat
		local root = Workspace:FindFirstChild(Layout.ROOT_NAME)
		if root and root:GetAttribute("WorldLayoutVersion")==Layout.VERSION then
			local forests=root:FindFirstChild("Forests")
			local forest=forests and forests:FindFirstChild("StarterForest")
			if forest and forest:FindFirstChild("ForestGround") and forest:FindFirstChild("SapwoodTerrainStudy") then
				return root,forest
			end
		end
		task.wait(0.15)
	until os.clock()>=deadline
	error("Current Sapwood layout was not ready; Forest C requires the Studio Sapwood study")
end

local function brick(part, color, allFaces)
	part.Material=Enum.Material.Plastic
	part.Reflectance=0
	if color then part.Color=color end
	for _,face in ipairs(FACES) do part[face]=Enum.SurfaceType.Smooth end
	if allFaces then
		for _,face in ipairs(FACES) do part[face]=Enum.SurfaceType.Studs end
	else
		part.TopSurface=Enum.SurfaceType.Studs
	end
end

local function mark(part, collidable)
	part.Anchored=true
	part.CanCollide=collidable
	part.CanTouch=false
	part.CanQuery=collidable
	part:SetAttribute("DevOnly",true)
	part:SetAttribute("VisualOnly",true)
	part:SetAttribute("NonHarvestable",true)
end

local function block(parent,name,size,position,color,collidable,allFaces)
	local p=Instance.new("Part")
	p.Name=name
	p.Size=size
	p.CFrame=CFrame.new(position)
	brick(p,color,allFaces)
	mark(p,collidable)
	p.Parent=parent
	return p
end

-- Copy only geometry: discard all gameplay metadata, scripts, joints, prompts,
-- sounds, textures, tags and other interactive children. Preserve mesh shape
-- where an approved prop uses a mesh; native studs are for primitive parts.
local function copyPart(source,parent,offset,color,collidable)
	if source.Transparency>=1 or not source.Archivable then return end
	local p=source:Clone()
	if not p then return end
	for _,child in ipairs(p:GetChildren()) do
		if child:IsA("SpecialMesh") then
			child.TextureId=""
			for _,nested in ipairs(child:GetChildren()) do nested:Destroy() end
		else
			child:Destroy()
		end
	end
	for name in pairs(p:GetAttributes()) do p:SetAttribute(name,nil) end
	for _,tag in ipairs(CollectionService:GetTags(p)) do CollectionService:RemoveTag(p,tag) end
	if p:IsA("MeshPart") then p.TextureID="" end
	p.CFrame=source.CFrame+offset
	brick(p,color,true)
	mark(p,collidable)
	p.Parent=parent
	return p
end

local function green(color)
	return color.G>color.R*1.12 and color.G>color.B*1.12
end

local function terrainColor(p)
	if green(p.Color) then
		return p.Color:Lerp(TURF,0.38)
	end
	if p.Name:sub(1,4)=="Rock" and p.CanCollide then return CLIFF end
	return p.Color
end

function ForestC.Build(parent,center)
	local sourceRoot,source=readySource()
	local sourceGround=source:FindFirstChild("ForestGround")
	local sourceTop=sourceGround.Position.Y+sourceGround.Size.Y/2
	local offset=center-Vector3.new(sourceGround.Position.X,sourceTop,sourceGround.Position.Z)
	local scene=Instance.new("Model")
	scene.Name="StuddedSapwoodForest"
	scene.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	scene:SetAttribute("DevGalleryOwner","Forest")
	scene:SetAttribute("DevOnly",true)
	scene:SetAttribute("VisualOnly",true)
	scene:SetAttribute("NonHarvestable",true)
	scene:SetAttribute("SourceLayoutVersion",Layout.VERSION)
	scene:SetAttribute("BuildStatus","Building")
	scene.Parent=parent

	-- Checkerboard is only a surface treatment. Preserve the full live
	-- 156 x 126 footprint and height; one hidden walkable floor under tiles.
	local width,depth=sourceGround.Size.X,sourceGround.Size.Z
	local floor=block(scene,"WalkableGrass",Vector3.new(width,0.5,depth),center-Vector3.new(0,0.25,0),GREEN_A,true,false)
	floor.Transparency=1
	floor.CastShadow=false
	floor:SetAttribute("WalkableUtilitySurface",true)
	local nx,nz=13,12
	local dx,dz=width/nx,depth/nz
	for x=1,nx do
		for z=1,nz do
			local pos=center+Vector3.new(-width/2+(x-0.5)*dx,-0.055,-depth/2+(z-0.5)*dz)
			block(scene,"StuddedGrassTile",Vector3.new(dx,0.11,dz),pos,
				if (x+z)%2==0 then GREEN_A else GREEN_B,false,false)
		end
	end

	local details=Instance.new("Folder")
	details.Name="SapwoodTerrainAndDressing"
	details.Parent=scene
	for _,p in ipairs(source.SapwoodTerrainStudy:GetDescendants()) do
		if p:IsA("BasePart") then copyPart(p,details,offset,terrainColor(p),p.CanCollide) end
	end

	local trees=Instance.new("Folder")
	trees.Name="DecorativeSapwoodTrees"
	trees.Parent=scene
	local treeCount=0
	for _,model in ipairs(source:GetChildren()) do
		if model:IsA("Model") and model:GetAttribute("DefinitionId")=="SapwoodTree" then
			local visual=Instance.new("Model")
			visual.Name="DecorativeSapwood"
			visual:SetAttribute("NonHarvestable",true)
			for _,p in ipairs(model:GetDescendants()) do
				if p:IsA("BasePart") then
					copyPart(p,visual,offset,if green(p.Color) then p.Color:Lerp(TURF,0.23) else p.Color,false)
				end
			end
			visual.Parent=trees
			treeCount+=1
		end
	end
	scene:SetAttribute("TreeCount",treeCount)

	-- Rebuild the identical curved native ribbon rather than copy the baked
	-- dirt texture. The path uses its production width, curve and height.
	for _,segment in ipairs(Layout.PATH_SEGMENTS) do
		if segment.Name=="CorridorA" then
			local join=Vector3.new(segment.Start.X,segment.Start.Y,sourceGround.Position.Z+depth/2)
			local trail=Kit.CurvedTrail(scene,"StuddedSapwoodTrail",segment.Start+offset,join+offset,
				segment.Width,Layout.PATH_SURFACE_Y+Layout.STUDIO_SAPWOOD_PATH_RISE+offset.Y,
				Layout.PATH_THICKNESS+Layout.STUDIO_SAPWOOD_PATH_RISE,6.5,DIRT,Enum.Material.Plastic,false)
			for _,p in ipairs(trail:GetDescendants()) do
				if p:IsA("BasePart") then
					for name in pairs(p:GetAttributes()) do p:SetAttribute(name,nil) end
					brick(p,DIRT,true)
					mark(p,true)
				end
			end
			break
		end
	end

	-- Retain nearby production mesa shapes and cap/vegetation silhouettes.
	-- Pick whole formations from their marked base cores, not entire world runs.
	local cliffs=Instance.new("Folder")
	cliffs.Name="StuddedBackdrop"
	cliffs.Parent=scene
	local environment=sourceRoot:FindFirstChild("Environment")
	local formations={}
	if environment then
		for _,p in ipairs(environment:GetDescendants()) do
			if p:IsA("BasePart") and p:GetAttribute("ProductionMesaCoreGeometry")==true then
				local d=p.Position-sourceGround.Position
				if math.abs(d.X)<=width/2+26 and math.abs(d.Z)<=depth/2+32 then
					formations[p.Parent]=true
				end
			end
		end
	end
	local cliffCount=0
	for formation in pairs(formations) do
		local visual=Instance.new("Model")
		visual.Name="StuddedMesa"
		for _,p in ipairs(formation:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency<1 then
				local color=if green(p.Color) then p.Color:Lerp(TURF,0.35) else p.Color:Lerp(CLIFF,0.55)
				copyPart(p,visual,offset,color,false)
			end
		end
		visual.Parent=cliffs
		cliffCount+=1
	end
	scene:SetAttribute("CliffFormationCount",cliffCount)

	local focus=center+Vector3.new(0,5,-10)
	local landing=CFrame.lookAt(center+Vector3.new(0,3.5,-49),center+Vector3.new(0,3.5,0))
	-- Camera focus is farther along the actual +Z entrance direction.
	focus=center+Vector3.new(0,5,5)
	scene:SetAttribute("LandingCFrame",landing)
	scene:SetAttribute("FocusPosition",focus)
	scene:SetAttribute("BuildStatus","Ready")
	local parts=0
	for _,d in ipairs(scene:GetDescendants()) do if d:IsA("BasePart") then parts+=1 end end
	scene:SetAttribute("BasePartCount",parts)
	return scene,landing,focus,#scene:GetDescendants()+1,parts
end
return ForestC
