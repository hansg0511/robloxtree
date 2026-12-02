-- Studio-only visual comparison. Reuses the completed live Sapwood scenery
-- instead of the older A/B clearings. Never registers gameplay trees.
local Workspace = game:GetService("Workspace")
local AssetService = game:GetService("AssetService")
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
	local deadline = os.clock()+120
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
local function copyPart(source,parent,offset,color,collidable,preserveOriginal)
	if source.Transparency>=1 or not source.Archivable then return end
	local p=source:Clone()
	if not p then return end
	for _,child in ipairs(p:GetChildren()) do
		if child:IsA("SpecialMesh") or (preserveOriginal and (child:IsA("Texture")
			or child:IsA("Decal") or child:IsA("SurfaceAppearance"))) then
			if child:IsA("SpecialMesh") and not preserveOriginal then child.TextureId="" end
			for _,nested in ipairs(child:GetChildren()) do nested:Destroy() end
		else
			child:Destroy()
		end
	end
	for name in pairs(p:GetAttributes()) do p:SetAttribute(name,nil) end
	for _,tag in ipairs(CollectionService:GetTags(p)) do CollectionService:RemoveTag(p,tag) end
	p.CFrame=source.CFrame+offset
	if not preserveOriginal then
		if p:IsA("MeshPart") then p.TextureID="" end
		brick(p,color,true)
		p.MaterialVariant=""
	end
	mark(p,collidable)
	p.Parent=parent
	return p
end

local function green(color)
	return color.G>color.R*1.12 and color.G>color.B*1.12
end

-- These approved fallen-log meshes often use a white base colour and
-- obtain their wood colour entirely from the imported texture. Forest C
-- intentionally removes that texture, so supply a wooden brick palette.
local function logAncestor(p)
	local ancestor=p.Parent
	while ancestor do
		if ancestor:IsA("Model") and ancestor:GetAttribute("TrailsideSourceAsset")==true then
			return ancestor
		end
		ancestor=ancestor.Parent
	end
	return nil
end

local function fallenLogColor(p)
	if logAncestor(p) then
		do
			local original=p.Color
			local name=string.lower(p.Name)
			if string.find(name,"ring",1,true) or string.find(name,"endcap",1,true)
				or string.find(name,"cutface",1,true) or string.find(name,"cut face",1,true) then
				return Color3.fromRGB(207,166,113)
			end
			-- Preserve already-authored brown/tan wood tones, but replace
			-- white/gray texture bases with a warm bark colour.
			if original.R-original.B>0.08 and original.R>=original.G and original.G>=original.B then
				return original
			end
			return Color3.fromRGB(169,117,72)
		end
	end
	return nil
end

local function terrainColor(p)
	local wood=fallenLogColor(p)
	if wood then return wood end
	if green(p.Color) then
		return p.Color:Lerp(TURF,0.38)
	end
	if p.Name:sub(1,4)=="Rock" and p.CanCollide then return CLIFF end
	return p.Color
end

-- Native SurfaceType studs do not reliably render on imported MeshParts.
-- Sample the actual mesh surface and place small square raised studs,
-- preserving the exact underlying log geometry when its mesh is readable.
local function addMeshStuds(source,copy,parent,occupied)
	if not source:IsA("MeshPart") then return 0 end
	local editable
	local count=0
	local ok,err=pcall(function()
		editable=assert(AssetService:CreateEditableMeshAsync(source.MeshContent),"mesh not editable")
		local scale=source.Size/source.MeshSize
		local half=source.Size/2
		local axes={Vector3.xAxis,Vector3.yAxis,Vector3.zAxis}
		for axis=1,3 do
			local u=axes[axis%3+1]
			local v=axes[(axis+1)%3+1]
			local along=axes[axis]
			local hu,hv,hn=half:Dot(u),half:Dot(v),half:Dot(along)
			local nu,nv=math.floor(hu*2/1.0),math.floor(hv*2/1.0)
			for _,sign in ipairs({-1,1}) do
				local outward=along*sign
				for i=1,nu do
					for j=1,nv do
						if #occupied>=180 then return end
						local plane=u*((i-0.5)*hu*2/nu-hu)+v*((j-0.5)*hv*2/nv-hv)
						local from=plane+outward*(hn+1)
						local direction=-outward*(2*hn+2)
						local face,hit=editable:RaycastLocal(from/scale,direction/scale)
						if face and typeof(hit)=="Vector3" then
							local ids=editable:GetFaceVertices(face)
							local a=editable:GetPosition(ids[1])*scale
							local b=editable:GetPosition(ids[2])*scale
							local c=editable:GetPosition(ids[3])*scale
							local cross=(b-a):Cross(c-a)
							if cross.Magnitude>0.00001 then
								local normal=cross.Unit
								if normal:Dot(outward)<0 then normal=-normal end
								local worldNormal=copy.CFrame:VectorToWorldSpace(normal)
								local position=copy.CFrame:PointToWorldSpace(hit*scale)
								local clear=normal:Dot(outward)>0.73 and worldNormal.Y> -0.22
								for _,old in ipairs(occupied) do
									if (position-old).Magnitude<0.70 then clear=false;break end
								end
								if clear then
									local right=(u-normal*u:Dot(normal)).Unit
									local worldRight=copy.CFrame:VectorToWorldSpace(right)
									local stud=Instance.new("Part")
									stud.Name="RaisedSquareStud"
									stud.Size=Vector3.new(0.46,0.13,0.46)
									stud.CFrame=CFrame.fromMatrix(position+worldNormal*0.035,
										worldRight,worldNormal,worldRight:Cross(worldNormal))
									stud.Color=copy.Color
									stud.Material=Enum.Material.Plastic
									for _,f in ipairs(FACES) do stud[f]=Enum.SurfaceType.Smooth end
									mark(stud,false)
									stud.Parent=parent
									table.insert(occupied,position)
									count+=1
								end
							end
						end
					end
				end
			end
		end
	end)
	if editable then editable:Destroy() end
	if not ok then warn("[Forest C] Log mesh studs unavailable: "..tostring(err)) end
	return count
end

local function buildNativeStuddedLog(parent,position,length,radius,axis)
	-- Fallback if third-party mesh read permissions are unavailable. Eight
	-- flat bark faces, with real native studs, and contrasting cut end grain.
	local frame=CFrame.fromMatrix(position+Vector3.yAxis*radius,axis,Vector3.yAxis,axis:Cross(Vector3.yAxis))
	local apothem=radius*math.cos(math.pi/8)
	local panelWidth=2*radius*math.sin(math.pi/8)
	local bark=Color3.fromRGB(169,117,72)
	local function cylinder(name,diameter,thickness,x,color)
		local p=block(parent,name,Vector3.new(thickness,diameter,diameter),position,color,false,false)
		p.Shape=Enum.PartType.Cylinder
		p.CFrame=frame*CFrame.new(x,0,0)
		for _,f in ipairs(FACES) do p[f]=Enum.SurfaceType.Smooth end
		return p
	end
	cylinder("BarkCore",2*apothem,length,0,bark)
	for i=0,7 do
		local faceFrame=frame*CFrame.Angles(i*math.pi/4,0,0)
		local panel=block(parent,"StuddedBarkFace",Vector3.new(length,0.22,panelWidth+0.025),
			position,bark,false,false)
		panel.CFrame=faceFrame*CFrame.new(0,apothem-0.11,0)
	end
	for _,side in ipairs({-1,1}) do
		cylinder("CutEnd",2*apothem*0.93,0.07,side*(length/2+0.035),Color3.fromRGB(207,166,113))
		cylinder("GrowthRing",2*apothem*0.68,0.07,side*(length/2+0.075),Color3.fromRGB(178,128,80))
		cylinder("Heartwood",2*apothem*0.50,0.07,side*(length/2+0.115),Color3.fromRGB(218,177,121))
	end
end

local function addLogComparison(study,details,offset)
	local logs={}
	for _,model in ipairs(study:GetDescendants()) do
		if model:IsA("Model") and model:GetAttribute("TrailsideSourceAsset")==true then
			table.insert(logs,model)
		end
	end
	table.sort(logs,function(a,b) return a:GetPivot().Position.Z<b:GetPivot().Position.Z end)
	if #logs==0 then warn("[Forest C] No approved fallen log found");return 0 end
	-- Same source, scale and orientation for both treatments. Reuse the two
	-- reserved roadside locations (discard the extra perimeter log in C).
	local source=logs[1]
	for _,candidate in ipairs(logs) do
		if candidate.Name=="Trailside_Individual_LowPolyLog" and candidate.Parent.Name=="TrailsideDetails" then
			source=candidate;break
		end
	end
	local target
	for _,candidate in ipairs(logs) do
		if candidate~=source and candidate.Parent.Name=="TrailsideDetails" then target=candidate;break end
	end
	if not target then
		for _,candidate in ipairs(logs) do if candidate~=source then target=candidate;break end end
	end
	-- Measure world-aligned visible bounds, independent of a model pivot's
	-- rotation and any hidden imported helper parts.
	local function bounds(model)
		local lo=Vector3.new(math.huge,math.huge,math.huge)
		local hi=-lo
		for _,p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency<1 then
				local h=p.Size/2
				for _,x in ipairs({-1,1}) do
					for _,y in ipairs({-1,1}) do
						for _,z in ipairs({-1,1}) do
							local v=p.CFrame:PointToWorldSpace(Vector3.new(x*h.X,y*h.Y,z*h.Z))
							lo=Vector3.new(math.min(lo.X,v.X),math.min(lo.Y,v.Y),math.min(lo.Z,v.Z))
							hi=Vector3.new(math.max(hi.X,v.X),math.max(hi.Y,v.Y),math.max(hi.Z,v.Z))
						end
					end
				end
			end
		end
		return (lo+hi)/2,hi-lo
	end
	local sourcePosition,size=bounds(source)
	local targetPosition,targetSize=sourcePosition,size
	if target then targetPosition,targetSize=bounds(target) end
	local position=targetPosition+offset
	if not target then position+=Vector3.new(0,0,12) end
	local translation=position-sourcePosition+Vector3.yAxis*(size.Y-targetSize.Y)/2
	local original=Instance.new("Model")
	original.Name="OriginalTexturedLog"
	original:SetAttribute("LogTreatment","OriginalWoodTexture")
	original.Parent=details
	local studded=Instance.new("Model")
	studded.Name="StuddedComparisonLog"
	studded.Parent=details
	local studGeometry=Instance.new("Folder")
	studGeometry.Name="RaisedStuds"
	studGeometry.Parent=studded
	local occupied={}
	local count=0
	local largest
	for _,p in ipairs(source:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency<1 then
			copyPart(p,original,offset,nil,false,true)
			local copy=copyPart(p,studded,translation,fallenLogColor(p),false)
			if copy then
				count+=addMeshStuds(p,copy,studGeometry,occupied)
				if not largest or p.Size.Magnitude>largest.Size.Magnitude then largest=p end
			end
		end
	end
	if count>=8 then
		studded:SetAttribute("LogTreatment","OriginalMeshWithRaisedStuds")
		studded:SetAttribute("RaisedStudCount",count)
	else
		-- Guarantee a visibly studded comparison, not another plain mesh.
		studded:ClearAllChildren()
		local axis=Vector3.xAxis
		if largest then
			local best=0
			for _,localAxis in ipairs({Vector3.xAxis,Vector3.yAxis,Vector3.zAxis}) do
				local world=largest.CFrame:VectorToWorldSpace(localAxis)
				local horizontal=Vector3.new(world.X,0,world.Z)
				local extent=largest.Size:Dot(localAxis)*horizontal.Magnitude
				if extent>best and horizontal.Magnitude>0.01 then best=extent;axis=horizontal.Unit end
			end
		end
		local length=math.max(size.X,size.Z)
		if largest then
			length=math.max(largest.Size.X,largest.Size.Y,largest.Size.Z)
		end
		local radius=math.clamp(size.Y/2,0.65,2.0)
		buildNativeStuddedLog(studded,position-Vector3.yAxis*targetSize.Y/2,length,radius,axis)
		studded:SetAttribute("LogTreatment","NativeStuddedFacetedFallback")
	end
	return 2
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
		if p:IsA("BasePart") and not logAncestor(p) then
			copyPart(p,details,offset,terrainColor(p),p.CanCollide)
		end
	end
	scene:SetAttribute("FallenLogComparisonCount",addLogComparison(source.SapwoodTerrainStudy,details,offset))

	local trees=Instance.new("Folder")
	trees.Name="DecorativeSapwoodTrees"
	trees.Parent=scene
	local treeCount=0
	local ChamferedStudy=require(script.Parent.ChamferedSapwoodStudy)
	local cache={}
	local chamferedCount=0
	local lastError
	for _,model in ipairs(source:GetChildren()) do
		if model:IsA("Model") and model:GetAttribute("DefinitionId")=="SapwoodTree" then
			local visual,status=ChamferedStudy.Build(model,offset,true,function(p) return if green(p.Color) then p.Color:Lerp(TURF,0.23) else p.Color end,cache)
			if visual then
				chamferedCount+=1
			else
				lastError=status
				visual=Instance.new("Model")
				visual.Name="DecorativeSapwood"
				visual:SetAttribute("NonHarvestable",true)
				for _,p in ipairs(model:GetDescendants()) do
					if p:IsA("BasePart") then copyPart(p,visual,offset,if green(p.Color) then p.Color:Lerp(TURF,0.23) else p.Color,false) end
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

	-- Rebuild the identical curved native ribbon rather than copy the baked
	-- dirt texture. The path uses its production width, curve and height.
	for _,segment in ipairs(Layout.PATH_SEGMENTS) do
		if segment.Name=="CorridorA" then
			local join=Vector3.new(segment.Start.X,segment.Start.Y,sourceGround.Position.Z+depth/2)
			scene:SetAttribute("RouteExitPosition",Vector3.new(join.X+offset.X,Layout.PATH_SURFACE_Y+Layout.STUDIO_SAPWOOD_PATH_RISE+offset.Y,join.Z+offset.Z))
			scene:SetAttribute("RouteWidth",segment.Width)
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

	-- Reference-inspired flat studded earth walls, not cloned mesh cliffs.
	-- Keep the entrance and the central rear route open. Flat faces share a
	-- common plane and stud orientation; the grass lip is the only stepped
	-- silhouette. The walls live just outside the existing stepped terrain.
	local cliffs=Instance.new("Folder")
	cliffs.Name="StuddedBackdrop"
	cliffs.Parent=scene
	local wallHeight=12
	local wallDepth=6
	local capHeight=1.5
	local wallColors={
		Color3.fromRGB(157,113,77),
		Color3.fromRGB(163,118,81),
		Color3.fromRGB(151,109,75),
	}
	local capColor=Color3.fromRGB(123,207,64)
	local function run(name,startPoint,endPoint,inward)
		local delta=endPoint-startPoint
		local length=delta.Magnitude
		local forward=delta.Unit
		local count=math.ceil(length/12)
		local segment=length/count
		for i=1,count do
			local point=startPoint+forward*((i-0.5)*segment)
			local frame=CFrame.fromMatrix(point,inward,Vector3.yAxis,inward:Cross(Vector3.yAxis))
			local color=wallColors[(i-1)%#wallColors+1]
			local body=block(cliffs,name.."Earth",Vector3.new(wallDepth,wallHeight,segment),
				point+Vector3.yAxis*(wallHeight/2),color,true,true)
			body.CFrame=frame*CFrame.new(0,wallHeight/2,0)
			local cap=block(cliffs,name.."Turf",Vector3.new(wallDepth+0.35,capHeight,segment),
				point,capColor,true,true)
			cap.CFrame=frame*CFrame.new(0,wallHeight+capHeight/2,0)
			-- A pixelated grass edge, like the reference: short rectangular
			-- green teeth hang over selected sections of the brown face.
			local tabs=math.max(1,math.floor(segment/3))
			local tabWidth=segment/tabs
			for j=1,tabs do
				local drop=({0.75,2.25,1.5,0.75})[(i+j-2)%4+1]
				local tab=block(cliffs,name.."GrassEdge",Vector3.new(0.30,drop,tabWidth),
					point,capColor,false,true)
				tab.CFrame=frame*CFrame.new(wallDepth/2+0.05,wallHeight-drop/2,-segment/2+(j-0.5)*tabWidth)
			end
		end
	end
	local x,z=width/2+wallDepth/2,depth/2
	run("West",center+Vector3.new(-x,0,-z),center+Vector3.new(-x,0,z),Vector3.xAxis)
	run("East",center+Vector3.new(x,0,-z),center+Vector3.new(x,0,z),-Vector3.xAxis)
	-- Rear walls leave a 24-stud-wide opening around the existing path.
	local rear=z+wallDepth/2
	run("RearWest",center+Vector3.new(-width/2,0,rear),center+Vector3.new(-12,0,rear),-Vector3.zAxis)
	run("RearEast",center+Vector3.new(12,0,rear),center+Vector3.new(width/2,0,rear),-Vector3.zAxis)
	scene:SetAttribute("BackdropStyle","FlatStuddedEarthWithPixelTurf")
	scene:SetAttribute("BackdropWallHeight",wallHeight+capHeight)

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
