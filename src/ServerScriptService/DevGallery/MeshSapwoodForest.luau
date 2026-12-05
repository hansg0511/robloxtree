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
	local ChamferedStudy=require(script.Parent.ChamferedSapwoodStudy)
	local cache={}
	local chamferedCount=0
	local lastError
	for _,model in ipairs(source:GetChildren()) do
		if model:IsA("Model") and model:GetAttribute("DefinitionId")=="SapwoodTree" then
			local visual,status=ChamferedStudy.Build(model,offset,false,nil,cache)
			if visual then
				chamferedCount+=1
			else
				lastError=status
				visual=Instance.new("Model")
				visual.Name="DecorativeSapwood"
				visual:SetAttribute("NonHarvestable",true)
				for _,p in ipairs(model:GetDescendants()) do
					if p:IsA("BasePart") then local copy=copyPart(p,visual,offset,false,false); if copy and copy.Material==Enum.Material.SmoothPlastic then copy.Material=Enum.Material.Plastic end end
				end
			end
			visual.Parent=trees
			treeCount+=1
		end
	end
	ChamferedStudy.DestroyCache(cache)
	scene:SetAttribute("ChamferedTreeCount",chamferedCount)
	scene:SetAttribute("ChamferedTreeStatus",if treeCount>0 and chamferedCount==treeCount then "Ready" else "PartialFallback")
	if lastError then scene:SetAttribute("ChamferedTreeError",lastError) end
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

	-- Build a complete, local perimeter rather than relying on nearby live
	-- world tiles being discoverable or their baked content being cloneable.
	-- Keep C's open front and 24-stud rear route; match its field footprint.
	local CliffBackdrop=require(script.Parent.Parent.WorldLayout.CliffBackdrop)
	local backdrop=folder(scene,"MeshBackdrop")
	local x,z=width/2,depth/2
	local runs={
		{"WestCliff",Vector3.new(-x,0,-z),Vector3.new(-x,0,z+12),Vector3.xAxis,83},
		{"EastCliff",Vector3.new(x,0,-z),Vector3.new(x,0,z+12),-Vector3.xAxis,137},
		{"RearWestCliff",Vector3.new(-x-10,0,z),Vector3.new(-12,0,z),-Vector3.zAxis,197},
		{"RearEastCliff",Vector3.new(12,0,z),Vector3.new(x+10,0,z),-Vector3.zAxis,251},
	}
	local bakedCount,fallbackCount=0,0
	for _,run in ipairs(runs) do
		if CliffBackdrop.CreateGalleryRun(backdrop,run[1],center+run[2],center+run[3],run[4],run[5]) then
			bakedCount+=1
		else
			fallbackCount+=1
		end
	end
	scene:SetAttribute("BakedBackdropRunCount",bakedCount)
	scene:SetAttribute("NativeBackdropRunCount",fallbackCount)
	scene:SetAttribute("BackdropRenderStatus",if fallbackCount==0 then "BakedMesh" elseif bakedCount==0 then "NativeFallback" else "MixedFallback")
	assert(bakedCount+fallbackCount==#runs and #backdrop:GetChildren()>=#runs*2,"Forest D incomplete perimeter")

	-- One continuous textured foundation beneath the main floor and walls.
	-- The small Y offset avoids z-fighting; never expose the gallery baseplate
	-- through the strip between the platforms and backdrop.
	local foundation=assert(copyPart(ground,scene,offset,true,false),"Forest D foundation failed")
	foundation.Name="BackdropGrassFoundation"
	foundation.Size=Vector3.new(width+36,ground.Size.Y,depth+36)
	foundation.CFrame=CFrame.new(center-Vector3.yAxis*(ground.Size.Y/2+0.025))
	foundation.CastShadow=false

	-- The gallery is suspended above the world. Render-only cliffs and open
	-- entrance/exit routes must not let a player walk through into the void.
	-- Keep the visual meshes untouched; use simple invisible containment.
	local safety=folder(scene,"GallerySafetyCollision")
	local function barrier(name,size,position)
		local p=Instance.new("Part")
		p.Name=name
		p.Size=size
		p.CFrame=CFrame.new(center+position)
		p.Material=Enum.Material.Plastic
		p.Transparency=1
		p.CastShadow=false
		p.Anchored=true
		p.CollisionGroup="Default"
		p.CanCollide=true
		p.CanTouch=false
		p.CanQuery=true
		p:SetAttribute("DevOnly",true)
		p:SetAttribute("VisualOnly",false)
		p:SetAttribute("NonHarvestable",true)
		p.Parent=safety
	end
	local h=64
	-- Place blockers just inside the cliff mass, behind the sloped toe.
	-- The grass foundation also supports the open path ends.
	local sideX=x+2.5
	local rearZ=z+2.5
	barrier("WestCliffCollision",Vector3.new(1,h,depth+5),Vector3.new(-sideX,h/2-1,0))
	barrier("EastCliffCollision",Vector3.new(1,h,depth+5),Vector3.new(sideX,h/2-1,0))
	barrier("RearWestCliffCollision",Vector3.new(sideX-12,h,1),Vector3.new(-(sideX+12)/2,h/2-1,rearZ))
	barrier("RearEastCliffCollision",Vector3.new(sideX-12,h,1),Vector3.new((sideX+12)/2,h/2-1,rearZ))
	-- Retain the open views and path appearance, but stop players before
	-- the actual foundation edge, including both otherwise open ends.
	local outerX=x+17
	local outerZ=z+17
	barrier("WestSafetyEdge",Vector3.new(1,h,2*outerZ+1),Vector3.new(-outerX,h/2-1,0))
	barrier("EastSafetyEdge",Vector3.new(1,h,2*outerZ+1),Vector3.new(outerX,h/2-1,0))
	barrier("FrontSafetyEdge",Vector3.new(2*outerX+1,h,1),Vector3.new(0,h/2-1,-outerZ))
	barrier("RearSafetyEdge",Vector3.new(2*outerX+1,h,1),Vector3.new(0,h/2-1,outerZ))
	scene:SetAttribute("SafetyCollisionReady",true)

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
