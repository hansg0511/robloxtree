-- Studio-only Forest D: a visual replica of the completed Sapwood study.
-- Keep the source colours, materials, textures, tree layout and actual baked
-- meshes. Copy no gameplay objects, progression gates or neighbouring forests.
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Layout = require(script.Parent.Parent.WorldLayout.WorldLayoutConfiguration)
local MeshForest = {}

local function readySource()
	local deadline = os.clock()+120
	repeat
		local root=Workspace:FindFirstChild(Layout.ROOT_NAME)
		if root and root:GetAttribute("WorldLayoutVersion")==Layout.VERSION then
			local forests=root:FindFirstChild("Forests")
			local forest=forests and forests:FindFirstChild("StarterForest")
			if forest and forest:FindFirstChild("ForestGround") and forest:FindFirstChild("SapwoodTerrainStudy") then
				return root,forest
			end
		end
		task.wait(0.15)
	until os.clock()>=deadline
	error("Current Sapwood study not ready")
end

local function clean(instance)
	for name in pairs(instance:GetAttributes()) do instance:SetAttribute(name,nil) end
	for _,tag in ipairs(CollectionService:GetTags(instance)) do CollectionService:RemoveTag(instance,tag) end
end

local function copyPart(source,parent,offset,collidable,includeHidden)
	if not source.Archivable or (source.Transparency>=1 and not includeHidden) then return nil end
	local part=source:Clone()
	if not part then return nil end
	-- Keep actual render content (including runtime baked TextureContent
	-- and MeshContent). Drop scripts, prompts, welds, sounds and gameplay UI.
	for _,child in ipairs(part:GetChildren()) do
		if child:IsA("SpecialMesh") or child:IsA("Texture") or child:IsA("Decal")
			or child:IsA("SurfaceAppearance") then
			clean(child)
			for _,nested in ipairs(child:GetChildren()) do nested:Destroy() end
		else
			child:Destroy()
		end
	end
	clean(part)
	part.CFrame=source.CFrame+offset
	part.Anchored=true
	part.CollisionGroup="Default"
	part.CanCollide=collidable
	part.CanTouch=false
	part.CanQuery=collidable
	part:SetAttribute("DevOnly",true)
	part:SetAttribute("VisualOnly",true)
	part:SetAttribute("NonHarvestable",true)
	part.Parent=parent
	return part
end

local function folder(parent,name)
	local result=Instance.new("Folder")
	result.Name=name
	result.Parent=parent
	return result
end

function MeshForest.Build(parent,center)
	assert(RunService:IsStudio(),"Forest D is Studio-only")
	local sourceRoot,source=readySource()
	local ground=source:FindFirstChild("ForestGround")
	local top=ground.Position.Y+ground.Size.Y/2
	local offset=center-Vector3.new(ground.Position.X,top,ground.Position.Z)
	local width,depth=ground.Size.X,ground.Size.Z
	local scene=Instance.new("Model")
	scene.Name="MeshSapwoodForest"
	scene.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	scene:SetAttribute("DevGalleryOwner","Forest")
	scene:SetAttribute("DevOnly",true)
	scene:SetAttribute("VisualOnly",true)
	scene:SetAttribute("NonHarvestable",true)
	scene:SetAttribute("SourceLayoutVersion",Layout.VERSION)
	scene:SetAttribute("BuildStatus","Building")
	scene.Parent=parent

	local floor=assert(copyPart(ground,scene,offset,true,false),"Sapwood floor could not be copied")
	floor.Name="WalkableGrass"
	floor:SetAttribute("WalkableUtilitySurface",true)

	local details=folder(scene,"SapwoodTerrainAndDressing")
	for _,p in ipairs(source.SapwoodTerrainStudy:GetDescendants()) do
		if p:IsA("BasePart") then copyPart(p,details,offset,p.CanCollide,false) end
	end

	local trees=folder(scene,"DecorativeSapwoodTrees")
	local treeCount=0
	for _,model in ipairs(source:GetChildren()) do
		if model:IsA("Model") and model:GetAttribute("DefinitionId")=="SapwoodTree" then
			local visual=Instance.new("Model")
			visual.Name="DecorativeSapwood"
			visual:SetAttribute("NonHarvestable",true)
			for _,p in ipairs(model:GetDescendants()) do
				if p:IsA("BasePart") then copyPart(p,visual,offset,false,false) end
			end
			visual.Parent=trees
			treeCount+=1
		end
	end
	scene:SetAttribute("TreeCount",treeCount)

	local trail=folder(scene,"SapwoodCurvedPath")
	local path=assert(sourceRoot:FindFirstChild("Path"),"Missing live path")
	local collisionTrail=assert(path:FindFirstChild("SapwoodCurvedTrail"),"Missing Sapwood curved trail")
	for _,p in ipairs(collisionTrail:GetDescendants()) do
		if p:IsA("BasePart") then
			-- Keep the hidden collision ribbon if the visible baked mesh exists.
			copyPart(p,trail,offset,p.CanCollide,p.CanCollide)
		end
	end
	local bakedTrail=path:FindFirstChild("SapwoodTexturedTrail")
	if bakedTrail and bakedTrail:IsA("BasePart") then
		assert(copyPart(bakedTrail,trail,offset,false,false),"Could not copy baked trail")
	end
	scene:SetAttribute("PathSurfaceStatus",path:GetAttribute("SapwoodTrailStatus"))

	-- Baked cliff parts belong to tiles, not to the individual hidden cores.
	-- Select nearby formations using those original core markers and copy each
	-- corresponding visible baked tile once. Do not copy the rest of World 1.
	local backdrop=folder(scene,"MeshBackdrop")
	local environment=sourceRoot:FindFirstChild("Environment")
	local tiles,native={},{}
	if environment then
		for _,p in ipairs(environment:GetDescendants()) do
			if p:IsA("BasePart") and p:GetAttribute("ProductionMesaCoreGeometry")==true then
				local d=p.Position-ground.Position
				if math.abs(d.X)<=width/2+26 and math.abs(d.Z)<=depth/2+32 then
					local formation=p.Parent
					local tile=formation and formation.Parent
					if tile and tile:GetAttribute("BackdropRenderStatus")=="BakedMesh" then
						tiles[tile]=true
					elseif formation then
						native[formation]=true
					end
				end
			end
		end
	end
	local bakedCount,nativeCount=0,0
	for tile in pairs(tiles) do
		local model=Instance.new("Model")
		model.Name="MeshCliffTile"
		for _,name in ipairs({"FacetedSandstoneCliff","BeveledGrassTurf"}) do
			local p=tile:FindFirstChild(name)
			if p and p:IsA("BasePart") then copyPart(p,model,offset,false,false) end
		end
		if #model:GetChildren()>0 then
			model.Parent=backdrop
			bakedCount+=1
		else
			model:Destroy()
		end
	end
	for formation in pairs(native) do
		local model=Instance.new("Model")
		model.Name="NativeCliffFallback"
		for _,p in ipairs(formation:GetDescendants()) do
			if p:IsA("BasePart") then copyPart(p,model,offset,false,false) end
		end
		model.Parent=backdrop
		nativeCount+=1
	end
	scene:SetAttribute("BakedBackdropTileCount",bakedCount)
	scene:SetAttribute("NativeBackdropFormationCount",nativeCount)

	-- Hide the empty gap beneath the cloned cliff tiles with the existing
	-- cartoon grass treatment, not a different-colour baseplate. Keep the
	-- original walkable field at precisely the same height and size as C.
	local extentX,extentZ=width/2,depth/2
	for _,p in ipairs(backdrop:GetDescendants()) do
		if p:IsA("BasePart") then
			local d=p.Position-center
			local h=p.Size/2
			local r,u,f=p.CFrame.RightVector,p.CFrame.UpVector,p.CFrame.LookVector
			local hx=math.abs(r.X)*h.X+math.abs(u.X)*h.Y+math.abs(f.X)*h.Z
			local hz=math.abs(r.Z)*h.X+math.abs(u.Z)*h.Y+math.abs(f.Z)*h.Z
			extentX=math.max(extentX,math.abs(d.X)+hx)
			extentZ=math.max(extentZ,math.abs(d.Z)+hz)
		end
	end
	-- Four nonoverlapping skirt strips prevent coplanar faces under the
	-- approved ground. They are visual only, so no new playable territory.
	local function skirt(name,x,z,w,d)
		if w<=0.01 or d<=0.01 then return end
		local p=copyPart(ground,scene,offset,false,false)
		if not p then return end
		p.Name=name
		p.Size=Vector3.new(w,ground.Size.Y,d)
		p.CFrame=CFrame.new(center+Vector3.new(x,-ground.Size.Y/2-0.025,z))
	end
	local extraX=math.min(140,math.max(0,extentX-width/2)+3)
	local extraZ=math.min(140,math.max(0,extentZ-depth/2)+3)
	skirt("WestGrassSkirt",-width/2-extraX/2,0,extraX,depth+2*extraZ)
	skirt("EastGrassSkirt",width/2+extraX/2,0,extraX,depth+2*extraZ)
	skirt("SouthGrassSkirt",0,-depth/2-extraZ/2,width,extraZ)
	skirt("NorthGrassSkirt",0,depth/2+extraZ/2,width,extraZ)

	-- Same entrance, look direction and focus as Forest C.
	local landing=CFrame.lookAt(center+Vector3.new(0,3.5,-49),center+Vector3.new(0,3.5,0))
	local focus=center+Vector3.new(0,5,5)
	scene:SetAttribute("LandingCFrame",landing)
	scene:SetAttribute("FocusPosition",focus)
	scene:SetAttribute("BuildStatus","Ready")
	local parts=0
	for _,p in ipairs(scene:GetDescendants()) do if p:IsA("BasePart") then parts+=1 end end
	scene:SetAttribute("BasePartCount",parts)
	return scene,landing,focus,#scene:GetDescendants()+1,parts
end

return MeshForest
