-- Studio-only paired Forest 2 composition. Both versions share authored
-- Forest2 tree locations, deterministic geometry and dressing. No gameplay
-- tree registration, interaction, progression or live-world mutation.
local RunService=game:GetService("RunService")
local WorldLayout=script.Parent.Parent.WorldLayout
local Layout=require(WorldLayout.WorldLayoutConfiguration)
local Kit=require(WorldLayout.ForestBuildingKit)
local Cliff=require(WorldLayout.CliffBackdrop)
local Trail=require(WorldLayout.ContinuousDirtTrail)
local Chamfer=require(script.Parent.ChamferedSapwoodStudy)
local Study={}
local GRASS=Color3.fromRGB(129,183,103)
-- Match Sapwood C exactly; keep the mesh palette separate.
local BRICK_GRASS=Color3.fromRGB(124,211,55)
local BRICK_GRASS_LIGHT=Color3.fromRGB(136,221,66)
local TURF=Color3.fromRGB(114,169,91)
local EARTH=Color3.fromRGB(153,123,87)
local PATH=Color3.fromRGB(206,183,125)
local STEM={Color3.fromRGB(148,192,80),Color3.fromRGB(120,171,74),Color3.fromRGB(161,199,92)}
local NODE=Color3.fromRGB(83,133,60)
local LEAF={Color3.fromRGB(49,130,76),Color3.fromRGB(67,153,81),Color3.fromRGB(99,177,89)}
local FACES={"TopSurface","BottomSurface","LeftSurface","RightSurface","FrontSurface","BackSurface"}

local function folder(parent,name)
	local f=Instance.new("Folder")
	f.Name=name
	f.Parent=parent
	return f
end

local function mark(p,collidable)
	p.Anchored=true
	p.CollisionGroup="Default"
	p.CanCollide=collidable
	p.CanTouch=false
	p.CanQuery=collidable
	p:SetAttribute("DevOnly",true)
	p:SetAttribute("VisualOnly",not collidable)
	p:SetAttribute("NonHarvestable",true)
end

local function surfaces(p,style)
	p.Material=Enum.Material.Plastic
	p.Reflectance=0
	for _,face in ipairs(FACES) do p[face]=Enum.SurfaceType.Smooth end
	if style=="Ground" or style=="Leaf" then
		p.TopSurface=Enum.SurfaceType.Studs
	elseif style=="Bark" then
		p.FrontSurface=Enum.SurfaceType.Studs
		p.BackSurface=Enum.SurfaceType.Studs
		p.LeftSurface=Enum.SurfaceType.Inlet
		p.RightSurface=Enum.SurfaceType.Inlet
	elseif style=="Wall" then
		for _,face in ipairs(FACES) do p[face]=Enum.SurfaceType.Studs end
	end
end

-- Match Sapwood C's native brick treatment on the existing prop geometry.
-- Rock04 uses thin native wedge prisms, not MeshParts. Both broad local
-- X faces are studded so the outward facet is covered regardless of winding.
-- Leave thin wedge edges and tiny hedge fringes/twigs clean.
local function brickRock(model)
	for _,p in ipairs(model:GetDescendants()) do
		if p:IsA("WedgePart") then
			surfaces(p,nil)
			p.LeftSurface=Enum.SurfaceType.Studs
			p.RightSurface=Enum.SurfaceType.Studs
		elseif p:IsA("Part") then
			surfaces(p,"Wall")
		end
	end
end

local function brickBush(model)
	for _,p in ipairs(model:GetDescendants()) do
		if p:IsA("Part") and (string.find(p.Name,"LeafBlock",1,true)
			or string.find(p.Name,"HedgeBody",1,true)
			or string.find(p.Name,"HedgeCap",1,true)) then
			surfaces(p,"Wall")
		end
	end
end

local function block(parent,name,size,frame,color,collidable,style)
	local p=Instance.new("Part")
	p.Name=name
	p.Size=size
	p.CFrame=frame
	p.Color=color
	surfaces(p,style)
	mark(p,collidable)
	p.Parent=parent
	return p
end

-- Clip the convex terrace outline to each rectangular floor-grid cell.
-- This preserves the authored angled silhouette without overhanging tiles.
local function clipPolygon(points,axis,bound,keepGreater)
	local result={}
	if #points==0 then return result end
	local function inside(p)
		return if keepGreater then p[axis]>=bound else p[axis]<=bound
	end
	local prev=points[#points]
	local prevInside=inside(prev)
	for _,curr in ipairs(points) do
		local currInside=inside(curr)
		if currInside~=prevInside then
			local t=(bound-prev[axis])/(curr[axis]-prev[axis])
			local hit={prev[1]+(curr[1]-prev[1])*t,prev[2]+(curr[2]-prev[2])*t}
			hit[axis]=bound
			table.insert(result,hit)
		end
		if currInside then table.insert(result,curr) end
		prev,prevInside=curr,currInside
	end
	-- Remove repeated vertices when a corner sits exactly on a grid line.
	local clean={}
	for _,p in ipairs(result) do
		local last=clean[#clean]
		if not last or math.abs(last[1]-p[1])+math.abs(last[2]-p[2])>0.00001 then
			table.insert(clean,p)
		end
	end
	if #clean>1 and math.abs(clean[1][1]-clean[#clean][1])+math.abs(clean[1][2]-clean[#clean][2])<=0.00001 then
		table.remove(clean)
	end
	return clean
end

local function checkerColor(i,j,grid)
	return if (i+j)%2==0 then (grid and grid.GreenA or BRICK_GRASS) else (grid and grid.GreenB or BRICK_GRASS_LIGHT)
end

-- Integer checker edges share the same one-stud lattice as the native
-- stud runs. Round each ideal boundary, not each width, to preserve the
-- original outer footprint and keep the colour boundaries within 0.5 stud.
local function checkerAxis(span,count)
	local edges,cells={},{}
	for i=0,count do edges[i+1]=math.round(-span/2+span*i/count) end
	for i=1,count do
		for cell=edges[i],edges[i+1]-1 do cells[cell]=i end
	end
	return edges,cells
end

-- Native stud surfaces on world-aligned integer rectangular runs. Only
-- genuine outline clipping may exclude a unit cell, never a colour seam.
-- Both floor and raised caps use the identical lattice and checker edges.
local function alignedCapStuds(parent,outline,center,height,grid)
	local function inside(px,pz)
		-- Convex outlines can run clockwise or counterclockwise.
		local positive,negative=false,false
		for i,a in ipairs(outline) do
			local b=outline[i%#outline+1]
			local cross=(b[1]-a[1])*(pz-a[2])-(b[2]-a[2])*(px-a[1])
			if cross>0.00001 then positive=true elseif cross< -0.00001 then negative=true end
			if positive and negative then return false end
		end
		return true
	end
	local minX,maxX,minZ,maxZ=math.huge,-math.huge,math.huge,-math.huge
	for _,p in ipairs(outline) do
		minX,maxX=math.min(minX,p[1]),math.max(maxX,p[1])
		minZ,maxZ=math.min(minZ,p[2]),math.max(maxZ,p[2])
	end
	local layer=folder(parent,"NativeAlignedStudSurfaces")
	local total,rectangles=0,0
	local active={}
	local function emit(run)
		local w,d=run.X1-run.X0,run.Z1-run.Z0
		-- Keep the checker overlay underneath intact. Only 0.025 studs of
		-- additional height; the top face uses Roblox's native stud render.
		local p=block(layer,"AlignedStudTile",Vector3.new(w,0.025,d),
			CFrame.new(center+Vector3.new((run.X0+run.X1)/2,height+0.0525,(run.Z0+run.Z1)/2)),
			checkerColor(run.I,run.J,grid),false,"Ground")
		p.CastShadow=false
		rectangles+=1
	end
	for iz=math.floor(minZ),math.ceil(maxZ)-1 do
		local row={}
		local run
		for ix=math.floor(minX),math.ceil(maxX)-1 do
			local i,j=grid.XCell[ix],grid.ZCell[iz]
			local valid=i~=nil and j~=nil
				and inside(ix,iz) and inside(ix+1,iz)
				and inside(ix,iz+1) and inside(ix+1,iz+1)
			if valid then
				total+=1
				if run and run.X1==ix and run.I==i and run.J==j then
					run.X1=ix+1
				else
					run={X0=ix,X1=ix+1,Z0=iz,Z1=iz+1,I=i,J=j}
					table.insert(row,run)
				end
			else
				run=nil
			end
		end
		local nextActive={}
		for _,r in ipairs(row) do
			local key=string.format("%d:%d:%d:%d",r.X0,r.X1,r.I,r.J)
			local previous=active[key]
			if previous then
				previous.Z1=r.Z1
				nextActive[key]=previous
				active[key]=nil
			else
				nextActive[key]=r
			end
		end
		for _,r in pairs(active) do emit(r) end
		active=nextActive
	end
	for _,r in pairs(active) do emit(r) end
	parent:SetAttribute("AlignedStudStatus","IntegerGridNativeStudSurfaces")
	parent:SetAttribute("AlignedStudCount",total)
	parent:SetAttribute("AlignedStudRectangleCount",rectangles)
	return total
end

-- Thin noncolliding checker finish above the existing solid grass cap.
-- Full and clipped checker cells stay smooth underneath native aligned
-- stud rectangles. Narrow clipped edge strips retain the checker colour.
local function addBrickCheckerCap(parent,outline,center,height,grid)
	local tiles=folder(parent,"CheckerGrassTop")
	local count=0
	local thickness=0.04
	for i=1,grid.NX do
		local x0,x1=grid.XEdges[i],grid.XEdges[i+1]
		for j=1,grid.NZ do
			local z0,z1=grid.ZEdges[j],grid.ZEdges[j+1]
			local clipped=clipPolygon(outline,1,x0,true)
			clipped=clipPolygon(clipped,1,x1,false)
			clipped=clipPolygon(clipped,2,z0,true)
			clipped=clipPolygon(clipped,2,z1,false)
			if #clipped>=3 then
				local area=0
				local minX,maxX,minZ,maxZ=math.huge,-math.huge,math.huge,-math.huge
				for k,p in ipairs(clipped) do
					local q=clipped[k%#clipped+1]
					area+=p[1]*q[2]-q[1]*p[2]
					minX,maxX=math.min(minX,p[1]),math.max(maxX,p[1])
					minZ,maxZ=math.min(minZ,p[2]),math.max(maxZ,p[2])
				end
				area=math.abs(area)*0.5
				if area>0.0001 then
					local color=checkerColor(i,j,grid)
					local tileName="Checker_"..i.."_"..j
					local w,d=maxX-minX,maxZ-minZ
					if w>0.002 and d>0.002 and math.abs(area-w*d)<0.00001 then
						block(tiles,tileName,Vector3.new(w,thickness,d),
							CFrame.new(center+Vector3.new((minX+maxX)/2,height+thickness/2,(minZ+maxZ)/2)),
							color,false,nil)
					else
						local tile=folder(tiles,tileName)
						Kit.PolygonLayer(tile,"Checker",clipped,center,height,height+thickness,color,false)
						for _,p in ipairs(tile:GetChildren()) do
							if p:IsA("BasePart") then
								surfaces(p,nil)
								mark(p,false)
							end
						end
					end
					count+=1
				end
			end
		end
	end
	parent:SetAttribute("CheckerGrassCellCount",count)
	alignedCapStuds(tiles,outline,center,height,grid)
	return count
end

local function cartoonGrass(part)
	part.Material=Enum.Material.Sand
	local texture=Instance.new("Texture")
	texture.Name="CartoonGrass"
	texture.Texture="rbxassetid://7209230195"
	texture.Face=Enum.NormalId.Top
	texture.StudsPerTileU=8
	texture.StudsPerTileV=8
	texture.Transparency=0.30
	texture.Parent=part
end

-- The existing five-stalk BambooClump supplies the species grammar. This
-- gallery-only variant makes the stalk silhouette more vertical and adds
-- small angular branch/leaf sprays near the upper nodes. All foliage remains
-- geometric; the exact same seeded sizes and positions appear in both scenes.
local function clump(parent,base,seed,brick,scale,decorative,cache)
	local rng=Random.new(seed)
	local model=Instance.new("Model")
	model.Name=if decorative then "DecorativeBamboo" else "BambooClumpStudy"
	model:SetAttribute("NonHarvestable",true)
	model:SetAttribute("VisualOnly",true)
	model.Parent=parent
	local frame=CFrame.new(base)*CFrame.Angles(0,rng:NextNumber(-math.pi,math.pi),0)
	local stalks={{0,0,12.6,1.10},{-1.45,-1.1,10.7,0.86},{1.35,-1.05,11.3,0.84},
		{-1.35,1.15,11.8,0.90},{1.4,1.05,10.2,0.86}}
	for i,s in ipairs(stalks) do
		local x,z,h,d=s[1]*scale,s[2]*scale,s[3]*scale,s[4]*scale
		h*=rng:NextNumber(0.90,1.12)
		local localFrame=frame*CFrame.new(x,0,z)
		local color=STEM[(i-1)%#STEM+1]
		block(model,"Stalk"..i,Vector3.new(d,h,d),localFrame*CFrame.new(0,h/2,0),color,false,if brick then "Bark" else nil)
		for j=1,4 do
			block(model,"Node"..i.."_"..j,Vector3.new(d*1.14,0.16*scale,d*1.14),
				localFrame*CFrame.new(0,h*j/5,0),NODE,false)
		end
		-- Two small staggered sprays rather than a single thin top canopy.
		for j=1,2 do
			local angle=(i*2.399+j*2.2)+rng:NextNumber(-0.28,0.28)
			local spray=localFrame*CFrame.new(0,h*(if j==1 then 0.77 else 0.98),0)*CFrame.Angles(0,angle,0)
			block(model,"Branch",Vector3.new(1.3*scale,0.13*scale,0.13*scale),
				spray*CFrame.new(0.64*scale,0.12*scale,0)*CFrame.Angles(0,0,0.18),NODE,false)
			for k=1,2 do
				local leafFrame=spray*CFrame.new((0.8+k*0.40)*scale,(0.22+k*0.08)*scale,(k==1 and -0.38 or 0.38)*scale)
					*CFrame.Angles(0,k==1 and -0.48 or 0.48,k==1 and 0.16 or -0.12)
				block(model,"LeafSpray",Vector3.new(1.7*scale,0.24*scale,0.67*scale),leafFrame,
					LEAF[(i+j+k-1)%#LEAF+1],false,if brick then "Leaf" else nil)
			end
		end
	end
	-- Convert the entire clump as one transaction: if any template fails,
	-- retain the original full clump rather than a partly missing tree.
	local replacements={}
	local ok,err=pcall(function()
		for _,p in ipairs(model:GetChildren()) do
			if p:IsA("Part") then
				local kind=if string.match(p.Name,"^Stalk%d+$") then "Trunk"
					elseif p.Name=="LeafSpray" then "BambooLeaf" else "Detail"
				local chamfered=Chamfer.CreatePart(p,Vector3.zero,p.Color,kind,brick,cache)
				table.insert(replacements,{Original=p,Mesh=chamfered})
			end
		end
	end)
	if ok then
		for _,pair in ipairs(replacements) do
			pair.Mesh.Parent=model
			pair.Original:Destroy()
		end
		model:SetAttribute("ChamferedPartCount",#replacements)
		model:SetAttribute("ChamferedTreeStatus","Ready")
	else
		for _,pair in ipairs(replacements) do pair.Mesh:Destroy() end
		warn("[BambooStudy] Chamfer fallback: "..tostring(err))
		model:SetAttribute("ChamferedTreeStatus","NativeFallback")
	end
	return model,ok
end

function Study.Build(parent,center,brick)
	assert(RunService:IsStudio(),"Bamboo gallery is Studio-only")
	local config
	for _,f in ipairs(Layout.FORESTS) do if f.ForestId=="Forest2" then config=f;break end end
	assert(config,"Missing Forest2 layout")
	-- Extend only the gallery footprint to make room for Sapwood-like ledges.
	-- Preserve every configured harvest clump position in the original field.
	local width,depth=config.GroundSize.X+24,config.GroundSize.Z+20
	local x,z=width/2,depth/2
	local scene=Instance.new("Model")
	scene.Name=if brick then "StuddedBambooForest" else "MeshBambooForest"
	scene.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	scene:SetAttribute("DevGalleryOwner","Forest")
	scene:SetAttribute("DevOnly",true)
	scene:SetAttribute("VisualOnly",true)
	scene:SetAttribute("NonHarvestable",true)
	scene:SetAttribute("BuildStatus","Building")
	scene:SetAttribute("ForestStudySpecies","Bamboo")
	scene:SetAttribute("SurfaceTreatment",if brick then "Brick" else "Mesh")
	scene.Parent=parent
	-- A continuous walkable foundation covers the forest and all visual
	-- boundary approaches. Invisible perimeter blockers close the void.
	local floor=block(scene,"WalkableGrass",Vector3.new(width+30,0.5,depth+30),
		CFrame.new(center-Vector3.yAxis*0.25),if brick then BRICK_GRASS else GRASS,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	local xEdges,xCells=checkerAxis(width+30,14)
	local zEdges,zCells=checkerAxis(depth+30,14)
	local grid={NX=14,NZ=14,XEdges=xEdges,ZEdges=zEdges,XCell=xCells,ZCell=zCells}
	scene:SetAttribute("CheckerStudPitch",1)
	if brick then
		local tiles=folder(scene,"GrassTiles")
		local nx,nz=grid.NX,grid.NZ
		floor.Transparency=1
		floor.CastShadow=false
		for i=1,nx do for j=1,nz do
			local x0,x1=xEdges[i],xEdges[i+1]
			local z0,z1=zEdges[j],zEdges[j+1]
			local pos=center+Vector3.new((x0+x1)/2,0.035,(z0+z1)/2)
			block(tiles,"GrassTile",Vector3.new(x1-x0,0.07,z1-z0),CFrame.new(pos),
				checkerColor(i,j),false,"Ground")
		end end
	else
		cartoonGrass(floor)
	end
	-- Shared convex stepped perimeter profiles, adapted from the approved
	-- Sapwood terrain kit. Keep the original tree field and corridor clear.
	local shelves=folder(scene,"BambooPerimeterTerraces")
	local profiles={}
	local checkerCells=0
	local function addShelf(name,height,outline,bottom)
		local model=Instance.new("Model")
		model.Name=name
		model:SetAttribute("StepTop",height)
		model.Parent=shelves
		local cap=0.42
		Kit.PolygonLayer(model,"Rock",outline,center,bottom,height-cap,EARTH,true)
		Kit.PolygonLayer(model,"Grass",outline,center,height-cap,height,
			if brick then (if height>3 then BRICK_GRASS_LIGHT else BRICK_GRASS)
			else (if height>3 then GRASS:Lerp(Color3.fromRGB(150,202,115),0.45) else GRASS),true)
		for _,p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				local grass=string.sub(p.Name,1,5)=="Grass"
				if brick then
					for _,child in ipairs(p:GetChildren()) do
						if child:IsA("Texture") then child:Destroy() end
					end
					surfaces(p,nil)
					-- The original grass cap remains solid and plain; the
					-- checker overlay provides its visible top studs.
					if not grass then surfaces(p,"Wall") end
				else
					-- WedgeParts can inherit native surface defaults (including
					-- inlets). Explicitly smooth all six faces; keep the grass
					-- cap's matte Sand and cartoon Texture intact.
					for _,face in ipairs(FACES) do p[face]=Enum.SurfaceType.Smooth end
					if not grass then p.Material=Enum.Material.Plastic end
				end
				p.Reflectance=0
				mark(p,true)
			end
		end
		if brick then checkerCells+=addBrickCheckerCap(model,outline,center,height,grid) end
		table.insert(profiles,{Name=name,Height=height,Outline=outline})
	end
	for _,sign in ipairs({-1,1}) do
		local function mirror(points)
			local result={}
			for _,p in ipairs(points) do table.insert(result,{p[1]*sign,p[2]}) end
			return result
		end
		local prefix=if sign<0 then "West" else "East"
		-- Two-tier side shelves with broad angled ends, plus offset rear landings.
		-- West rear shelves meet through a diagonal inner corner, with
		-- exact integer seams at z=43 and z=53. The east shelves terminate
		-- on the two straight sides of the taller spring retaining wall:
		-- z=39, x=55..66 and x=44, z=53..61. No lower-floor gaps.
		local sideOutline=if sign<0 then {{54,-48},{60,-55},{67,-51},{67,43},{55,43}}
			else {{54,-48},{60,-55},{66,-51},{66,39},{55,39}}
		local rearOutline=if sign<0 then {{16,53},{67,53},{67,62},{16,62},{14,57}}
			else {{16,53},{44,53},{44,61},{16,61},{14,57}}
		addShelf(prefix.."Lower",2.2,mirror(sideOutline),-0.10)
		if sign<0 then
			addShelf("WestCornerChamfer",2.2,mirror({{55,43},{67,43},{67,53},{45,53}}),-0.10)
		end
		addShelf(prefix.."Upper",4.4,mirror({{60,-31},{65,-35},{66,-30},{66,25},{64,32},{60,27}}),2.2)
		addShelf(prefix.."RearLower",2.2,mirror(rearOutline),-0.10)
		addShelf(prefix.."RearUpper",4.4,mirror({{25,56},{42,56},{46,58},{44,61},{25,61}}),2.2)
		addShelf(prefix.."FrontLanding",1.7,mirror({{37,-57},{52,-57},{54,-54},{52,-50},{39,-50}}),-0.10)
	end
	scene:SetAttribute("CornerLayout","RearWestFilled_RearEastRaisedConnectedSpring_FrontWestQuiet_FrontEastLanding")
	scene:SetAttribute("PerimeterTerraceCount",#profiles)
	scene:SetAttribute("PerimeterCheckerCellCount",checkerCells)
	local function contains(outline,px,pz)
		local inside=false
		local j=#outline
		for i,a in ipairs(outline) do
			local b=outline[j]
			if (a[2]>pz)~=(b[2]>pz) and px<(b[1]-a[1])*(pz-a[2])/(b[2]-a[2])+a[1] then
				inside=not inside
			end
			j=i
		end
		return inside
	end
	local function surfaceHeight(px,pz)
		local height=0
		for _,profile in ipairs(profiles) do
			if contains(profile.Outline,px,pz) then height=math.max(height,profile.Height) end
		end
		return height
	end
	local collision=folder(scene,"GallerySafetyCollision")
	local function edge(name,size,position)
		local p=block(collision,name,size,CFrame.new(center+position),EARTH,true)
		p.Transparency=1;p.CastShadow=false
	end
	local h=64
	edge("West",Vector3.new(1,h,depth+29),Vector3.new(-x-14,h/2-1,0))
	edge("East",Vector3.new(1,h,depth+29),Vector3.new(x+14,h/2-1,0))
	edge("Front",Vector3.new(width+29,h,1),Vector3.new(0,h/2-1,-z-14))
	edge("Rear",Vector3.new(width+29,h,1),Vector3.new(0,h/2-1,z+14))
	scene:SetAttribute("SafetyCollisionReady",true)

	-- A gentle narrow garden trail, shared geometry across both variants.
	-- A continuous native ribbon supports traversal even if the baked mesh fails.
	local start=center+Vector3.new(0,0,-z-13)
	local finish=center+Vector3.new(0,0,z+13)
	local pathWidth=14
	scene:SetAttribute("RouteEntryPosition",start+Vector3.new(0,0.15,0))
	scene:SetAttribute("RouteExitPosition",finish+Vector3.new(0,0.15,0))
	scene:SetAttribute("RouteWidth",pathWidth)
	local route=Kit.CurvedTrail(scene,"BambooTrailCollision",start,finish,pathWidth,center.Y+0.15,0.20,5,
		PATH,Enum.Material.Plastic,false)
	for _,p in ipairs(route:GetDescendants()) do
		if p:IsA("BasePart") then
			surfaces(p,nil)
			mark(p,p.CanCollide)
			if brick then
				-- Ribbon triangles are wedges; choose the face actually
				-- pointing upward rather than studding every triangle side.
				local dirs={TopSurface=p.CFrame.UpVector,BottomSurface=-p.CFrame.UpVector,
					RightSurface=p.CFrame.RightVector,LeftSurface=-p.CFrame.RightVector,
					BackSurface=-p.CFrame.LookVector,FrontSurface=p.CFrame.LookVector}
				local best,bestY
				for face,v in pairs(dirs) do if not bestY or v.Y>bestY then best,bestY=face,v.Y end end
				if best and bestY>0.95 then p[best]=Enum.SurfaceType.Studs end
			end
		end
	end
	if brick then
		-- Native studded, slightly darker compacted centre; keep the main
		-- route and its collision unchanged. This is only a thin visual skin.
		local wear=Kit.CurvedTrail(scene,"BrickTrailWearBand",start,finish,5.8,center.Y+0.174,0.018,5,
			PATH:Lerp(Color3.fromRGB(158,116,66),0.22),Enum.Material.Plastic,false)
		for _,p in ipairs(wear:GetDescendants()) do
			if p:IsA("BasePart") then
				surfaces(p,nil)
				if p.CFrame.RightVector.Y>0 then p.RightSurface=Enum.SurfaceType.Studs
				else p.LeftSurface=Enum.SurfaceType.Studs end
				mark(p,false)
				p.CastShadow=false
			end
		end
		scene:SetAttribute("TrailStatus","NativeStuddedWearBand")
	else
		local mesh,reason=Trail.Create(scene,"BambooTexturedTrail",start,finish,pathWidth,center.Y+0.15,0.20,5,
			{Color=PATH,Seed=20261202,FacetSize=5.5,Pattern="WornGoldenSand",VisualLift=0.035})
		if mesh then
			for _,p in ipairs(route:GetDescendants()) do
				if p:IsA("BasePart") then p.Transparency=1;p.CastShadow=false end
			end
			scene:SetAttribute("TrailStatus","BakedMesh")
		else
			warn("[BambooStudy] Trail fallback: "..tostring(reason))
			scene:SetAttribute("TrailStatus","NativeFallback")
		end
	end

	local trees=folder(scene,"BambooClumps")
	local cache={}
	local chamferedTrees,chamferedDecor=0,0
	local occupied={}
	local function reserve(px,pz,radius)
		table.insert(occupied,{X=px,Z=pz,Radius=radius})
	end
	for index,record in ipairs(config.Trees) do
		local d=record.Position-config.GroundCenter
		local _,ok=clump(trees,center+Vector3.new(d.X,0.08,d.Z),1403+index*173,brick,1.1,false,cache)
		if ok then chamferedTrees+=1 end
		reserve(d.X,d.Z,4.5)
	end
	scene:SetAttribute("TreeCount",#config.Trees)

	-- A few small border clumps, arranged in pockets, build depth without
	-- obstructing the ordinary harvest field. No tall decorative landmarks.
	local dressing=folder(scene,"BambooDressing")
	for index,site in ipairs({{-49,-24},{49,-6},{-48,21},{48,34},{-30,46},{30,46}}) do
		local _,ok=clump(dressing,center+Vector3.new(site[1],0.08,site[2]),3819+index*191,brick,0.54,true,cache)
		if ok then chamferedDecor+=1 end
		reserve(site[1],site[2],2.8)
	end
	Chamfer.DestroyCache(cache)
	scene:SetAttribute("ChamferedTreeCount",chamferedTrees)
	scene:SetAttribute("ChamferedDecorativeTreeCount",chamferedDecor)
	scene:SetAttribute("ChamferedTreeStatus",if chamferedTrees==#config.Trees and chamferedDecor==6 then "Ready" else "PartialFallback")
	for i,site in ipairs({{-17,-32},{18,-12},{-22,11},{22,29},{-35,-41},{35,43}}) do
		local origin=center+Vector3.new(site[1],0.08,site[2])
		local rock=Kit.Rock04(dressing,origin,i*0.81,0.78,"ground_rock_b",Color3.fromRGB(134,151,128))
		if brick then brickRock(rock) end
		reserve(site[1],site[2],1.6)
	end
	-- Short golden-green bamboo shoots, sparse and clustered, not flowers
	-- copied from Sapwood. Noncollidable secondary silhouettes.
	for i,site in ipairs({{-22,-38},{20,-27},{-19,4},{23,17},{-25,34},{21,40}}) do
		local origin=center+Vector3.new(site[1],0.08,site[2])
		reserve(site[1],site[2],1.2)
		for j=1,3 do
			local yaw=i*0.7+j*2.1
			local height=0.7+j*0.22
			local pos=origin+Vector3.new(math.cos(yaw)*0.55,height/2,math.sin(yaw)*0.55)
			block(dressing,"BambooShoot",Vector3.new(0.33,height,0.33),
				CFrame.new(pos)*CFrame.Angles(0,yaw,0.12),STEM[j],false)
		end
	end
	-- Approved raised corner hot spring: a hollow, chamfered retaining
	-- basin, physically joined to the two lower grassy terraces. Keep its
	-- exposed forest-facing soil wall and water higher than the 2.2 ledges.
	-- The rear/east faces are flush to the existing perimeter walls.
	local spring=folder(dressing,"RearEastSpring")
	local springStructure=folder(scene,"RaisedSpringStructure")
	local springOutline={{44,53},{46,48},{50,43},{55,39},{67,39},{67,62},{44,62}}
	local springX,springZ=56.5,51.5
	local rimY,waterY=3.75,3.38
	local inner={}
	for i,p in ipairs(springOutline) do
		inner[i]={springX+(p[1]-springX)*0.79,springZ+(p[2]-springZ)*0.79}
	end
	local function styleSpringParts(root,collidable,studs)
		for _,p in ipairs(root:GetDescendants()) do
			if p:IsA("BasePart") then
				surfaces(p,if brick and studs then "Wall" else nil)
				mark(p,collidable)
			end
		end
	end
	-- True hollow ring (not a solid raised disk). Each convex sector
	-- shares its radial edges exactly with its neighbours. A low floor
	-- provides collision inside and a dark teal bottom visible through water.
	local wall=folder(springStructure,"RetainingWall")
	for i,a in ipairs(springOutline) do
		local j=i%#springOutline+1
		Kit.PolygonLayer(wall,"Soil"..i,{a,springOutline[j],inner[j],inner[i]},
			center,-0.10,rimY,EARTH,true)
	end
	styleSpringParts(wall,true,true)
	local bottom=folder(springStructure,"BasinFloor")
	Kit.PolygonLayer(bottom,"TealBed",inner,center,0.075,0.19,Color3.fromRGB(44,105,105),true)
	styleSpringParts(bottom,true,true)
	-- Two broad interior steps beside the east approach allow leaving
	-- the basin without relying on swimming or a new gameplay mechanic.
	for i,step in ipairs({{61.9,42.4,2.32},{60.7,44.8,1.20}}) do
		local p=block(springStructure,"ExitStep"..i,Vector3.new(3.0,step[3],2.3),
			CFrame.new(center+Vector3.new(step[1],step[3]/2,step[2])),
			Color3.fromRGB(82,126,119),true,if brick then "Wall" else nil)
		p.CastShadow=false
	end
	local water=folder(spring,"SpringWater")
	Kit.PolygonLayer(water,"WaterSurface",inner,center,waterY-0.025,waterY,Color3.fromRGB(44,166,177),false)
	styleSpringParts(water,false,false)
	for _,p in ipairs(water:GetDescendants()) do
		if p:IsA("BasePart") then p.Transparency=0.28;p.CastShadow=false end
	end
	-- Continuous irregular rock rim. Use the existing approved Rock04b
	-- faceted shapes, not a uniform tiled coping or a circle of spheres.
	local springRng=Random.new(20261208)
	local stoneColors={Color3.fromRGB(137,143,132),Color3.fromRGB(151,151,139),Color3.fromRGB(123,136,128)}
	local rimVariants={"medium_rock_a","sculpted_flat_b","medium_rock_b","sculpted_flat_a"}
	local rimCount,spillCount=0,0
	-- Dedicated low-rock pockets keep the lantern and bamboo clear of
	-- tall boulders. Their supports are built below the props, not floating.
	local lanternX,lanternZ=65.4,49.8
	local bambooX,bambooZ=57.5,60.3
	local supportTop=rimY+1.40
	local function propPocket(px,pz)
		return (px-lanternX)^2+(pz-lanternZ)^2<4.5^2
			or (px-bambooX)^2+(pz-bambooZ)^2<4.5^2
	end
	local function springRock(parent,pos,yaw,scale,variant,color)
		local rock=Kit.Rock04(parent,pos,yaw,scale,variant,color)
		if brick then brickRock(rock) end
		return rock
	end
	for i,a in ipairs(springOutline) do
		local j=i%#springOutline+1
		local b=springOutline[j]
		local ax,az=(a[1]+inner[i][1])/2,(a[2]+inner[i][2])/2
		local bx,bz=(b[1]+inner[j][1])/2,(b[2]+inner[j][2])/2
		local length=Vector2.new(bx-ax,bz-az).Magnitude
		local count=math.max(1,math.ceil(length/2.25))
		local yaw=-math.atan2(bz-az,bx-ax)
		for k=1,count do
			local t=(k-0.5)/count
			local px,pz=ax+(bx-ax)*t,az+(bz-az)*t
			local n=rimCount+1
			local pocket=propPocket(px,pz)
			local variant=if pocket then "sculpted_flat_b" else rimVariants[(n-1)%#rimVariants+1]
			local scale=springRng:NextNumber(1.14,1.36)
			-- Broader silhouettes overlap both the exterior lip and the
			-- water-facing edge. Sink their bases into the wall so no
			-- coping strip is exposed between the rocks and retaining wall.
			local rock=springRock(spring,center+Vector3.new(px,rimY-0.31,pz),
				yaw+springRng:NextNumber(-0.18,0.18),scale,variant,stoneColors[(n-1)%#stoneColors+1])
			rimCount+=1
			-- Use the rock's actual bounds to seat sparse vegetation above
			-- its facets instead of burying it in the now taller stones.
			if not pocket and (n%5==2 or n%7==3) then
				local cf,size=rock:GetBoundingBox()
				local top=cf.Position.Y+math.abs(cf.RightVector.Y)*size.X/2
					+math.abs(cf.UpVector.Y)*size.Y/2+math.abs(cf.LookVector.Y)*size.Z/2
				local pos=Vector3.new(px+center.X,top-0.08,pz+center.Z)
				if n%5==2 then
					Kit.GrassTuft(spring,pos,yaw,0.72,LEAF[2],LEAF[3],1.1)
				else
					Kit.Flower(spring,pos,Color3.fromRGB(244,111,161),0.9,LEAF[2])
				end
			end
		end
		-- Lower interlocking stones straddle the inner lip and spill into
		-- the water. Keep the original exit-step approach clear.
		local innerLength=Vector2.new(inner[j][1]-inner[i][1],inner[j][2]-inner[i][2]).Magnitude
		local fillers=math.max(1,math.ceil(innerLength/3.4))
		for k=1,fillers do
			local t=(k-0.5)/fillers
			local px=inner[i][1]+(inner[j][1]-inner[i][1])*t
			local pz=inner[i][2]+(inner[j][2]-inner[i][2])*t
			if not (i==4 and px>59 and px<65) then
				local scale=springRng:NextNumber(0.84,1.04)
				springRock(spring,center+Vector3.new(px,waterY-0.03,pz),
					yaw+springRng:NextNumber(-0.22,0.22),scale,
					if k%2==0 then "sculpted_flat_b" else "ground_rock_a",
					stoneColors[(k+i-1)%#stoneColors+1])
				spillCount+=1
			end
		end
	end
	-- Waterfall tucked into the actual rear-east corner, facing inward
	-- diagonally. Taller rocks rise out of the rim to hide its source.
	for i,spec in ipairs({{65.0,60.2,1.40,0.35},{62.6,60.4,1.23,1.25},{65.0,57.5,1.18,2.05},{64.1,60.3,0.84,0.95}}) do
		local baseY=if i==4 then rimY+2.05 else rimY+0.45
		springRock(spring,center+Vector3.new(spec[1],baseY,spec[2]),spec[4],spec[3],
			if i==2 then "medium_rock_b" else "medium_rock_a",stoneColors[(i-1)%#stoneColors+1])
	end
	local source=center+Vector3.new(63.8,6.95,59.1)
	local lip=center+Vector3.new(62.2,6.78,57.5)
	local splash=center+Vector3.new(60.5,waterY+0.04,55.8)
	local across=Vector3.new(1,0,-1).Unit
	-- Solid stone outlet below the raised spillway. It joins the taller
	-- corner rock stack and keeps the visible waterfall lip supported.
	local outletMid=(source+lip)/2-Vector3.new(0,0.26,0)
	local outlet=block(spring,"WaterfallStoneOutlet",Vector3.new(2.75,0.38,(source-lip).Magnitude+0.12),
		CFrame.fromMatrix(outletMid,across,Vector3.yAxis,across:Cross(Vector3.yAxis)),
		stoneColors[1],false,if brick then "Ground" else nil)
	outlet.CastShadow=true
	local function waterSheet(name,a,b,width,thickness,color,alpha)
		local along=(a-b).Unit
		local normal=across:Cross(along).Unit
		local p=block(spring,name,Vector3.new(width,(a-b).Magnitude,thickness),
			CFrame.fromMatrix((a+b)/2,across,along,normal),color,false)
		p.Transparency=alpha;p.CastShadow=false
		return p
	end
	waterSheet("WaterfallSpill",source,lip,2.5,0.09,Color3.fromRGB(86,190,198),0.12)
	waterSheet("WaterfallCurtain",lip,splash,2.5,0.11,Color3.fromRGB(104,207,214),0.14)
	for i=1,5 do
		local shift=across*((i-3)*0.42)
		waterSheet("WaterfallStreak",lip+shift+Vector3.new(-0.065,0,-0.065),
			splash+shift+Vector3.new(-0.065,0,-0.065),0.08+(i%2)*0.045,0.025,
			Color3.fromRGB(191,239,235),0.28)
	end
	for i=1,11 do
		local a=i*2.399
		local r=0.25+0.14*i
		local p=block(spring,"SplashFoam",Vector3.new(0.38+(i%3)*0.13,0.045,0.22+(i%2)*0.15),
			CFrame.new(splash+Vector3.new(math.cos(a)*r,0.015,math.sin(a)*r*0.65))*CFrame.Angles(0,a,0),
			Color3.fromRGB(206,242,231),false)
		p.CastShadow=false
	end
	-- A few broad, quiet surface glints and faceted lily pads, no fountain.
	for i,site in ipairs({{52,51},{57,47},{56,57},{61,50},{50,54},{59,53}}) do
		local p=block(spring,"WaterGlint",Vector3.new(0.9+(i%3)*0.38,0.018,0.075),
			CFrame.new(center+Vector3.new(site[1],waterY+0.018,site[2]))*CFrame.Angles(0,0.20*i,0),
			Color3.fromRGB(159,226,218),false)
		p.Transparency=0.28;p.CastShadow=false
	end
	for i,site in ipairs({{52.7,51.8},{53.8,52.4},{60.2,49.3},{61.2,49.8}}) do
		local radius=if i%2==0 then 0.50 else 0.78
		local outline={}
		for j=0,7 do
			local a=j*math.pi/4
			table.insert(outline,{math.cos(a)*radius,math.sin(a)*radius})
		end
		local pad=folder(spring,"LilyPad"..i)
		Kit.PolygonLayer(pad,"LilyLeaf",outline,center+Vector3.new(site[1],waterY+0.025,site[2]),
			0,0.055,Color3.fromRGB(126,190,66),false)
		styleSpringParts(pad,false,false)
	end
	-- Corner bamboo and a compact warm stone lantern, hand-authored rather
	-- than importing an unrelated asset. No gameplay trees on the terraces.
	-- A compact raised planting pocket on the rear rim, just left of
	-- the waterfall. The low rocks under it stay below the planting cap.
	local plantHeight=supportTop-(rimY-0.12)
	block(spring,"BambooPlanterStone",Vector3.new(3.9,plantHeight,1.8),
		CFrame.new(center+Vector3.new(bambooX,supportTop-plantHeight/2,bambooZ)),
		stoneColors[1],false,if brick then "Wall" else nil)
	block(spring,"BambooPlanterTurf",Vector3.new(3.7,0.16,1.65),
		CFrame.new(center+Vector3.new(bambooX,supportTop+0.08,bambooZ)),
		if brick then BRICK_GRASS else GRASS,false,if brick then "Ground" else nil)
	for i,site in ipairs({{56.3,60.0},{57.5,60.6},{58.7,60.1}}) do
		local h=3.3+i*0.52
		local foot=center+Vector3.new(site[1],supportTop+0.16,site[2])
		block(spring,"SpringBamboo",Vector3.new(0.46,h,0.46),CFrame.new(foot+Vector3.new(0,h/2,0)),
			STEM[i],false,if brick then "Bark" else nil)
		for j=1,3 do
			block(spring,"SpringBambooNode",Vector3.new(0.54,0.10,0.54),
				CFrame.new(foot+Vector3.new(0,h*j/4,0)),NODE,false)
		end
		for j=1,2 do
			local frame=CFrame.new(foot+Vector3.new(0,h-0.24*j,0))*CFrame.Angles(0,i*2.2+j*2.7,0)
			block(spring,"SpringBambooLeaf",Vector3.new(1.4,0.15,0.48),frame*CFrame.new(0.65,0,0)*CFrame.Angles(0,0,0.20),
				LEAF[j+1],false,if brick then "Leaf" else nil)
		end
	end
	local stone=Color3.fromRGB(112,118,110)
	-- Raise the lantern onto a distinct stone pedestal above its reserved
	-- low-rock pocket; the lantern base touches, rather than intersects, it.
	block(spring,"LanternStonePedestal",Vector3.new(1.95,plantHeight,1.95),
		CFrame.new(center+Vector3.new(lanternX,supportTop-plantHeight/2,lanternZ)),
		stoneColors[2],false,if brick then "Wall" else nil)
	local lantern=center+Vector3.new(lanternX,supportTop+0.175,lanternZ)
	block(spring,"LanternBase",Vector3.new(1.6,0.35,1.6),CFrame.new(lantern),stone,false,if brick then "Ground" else nil)
	local lamp=block(spring,"LanternWarmCore",Vector3.new(0.86,0.92,0.86),CFrame.new(lantern+Vector3.new(0,0.65,0)),
		Color3.fromRGB(255,211,113),false)
	lamp.Material=Enum.Material.Neon
	for _,sx in ipairs({-1,1}) do for _,sz in ipairs({-1,1}) do
		block(spring,"LanternPost",Vector3.new(0.14,1.05,0.14),CFrame.new(lantern+Vector3.new(sx*0.48,0.65,sz*0.48)),stone,false)
	end end
	block(spring,"LanternRoof",Vector3.new(1.44,0.24,1.44),CFrame.new(lantern+Vector3.new(0,1.28,0)),stone,false)
	block(spring,"LanternRoofCap",Vector3.new(0.88,0.20,0.88),CFrame.new(lantern+Vector3.new(0,1.50,0)),stone,false)

	-- Protect the complete pool footprint (including rocks) from random
	-- dressing without reserving an oversized circular patch of the forest.
	local function springClear(px,pz,radius)
		if contains(springOutline,px,pz) then return false end
		local point=Vector2.new(px,pz)
		for i,a in ipairs(springOutline) do
			local b=springOutline[i%#springOutline+1]
			local av,bv=Vector2.new(a[1],a[2]),Vector2.new(b[1],b[2])
			local delta=bv-av
			local t=math.clamp((point-av):Dot(delta)/delta:Dot(delta),0,1)
			if (point-(av+delta*t)).Magnitude<radius+1.85 then return false end
		end
		return true
	end
	reserve(-60,-55,5.2)
	scene:SetAttribute("SpringFeatureCount",1)
	scene:SetAttribute("SpringStyle","RaisedConnectedRockRim")
	scene:SetAttribute("SpringWaterSurfaceY",center.Y+waterY)
	scene:SetAttribute("SpringRimBaseY",center.Y+rimY)
	scene:SetAttribute("SpringRimRockCount",rimCount)
	scene:SetAttribute("SpringSpillRockCount",spillCount)
	scene:SetAttribute("SpringWaterfallDrop",lip.Y-splash.Y)
	scene:SetAttribute("SpringPropSupportY",center.Y+supportTop)
	scene:SetAttribute("SpringTerraceConnectionCount",2)

	-- Shared path dressing, with a separate seed so it does not consume
	-- the existing woodland scatter RNG. Pebbles are small and low, never
	-- arranged as symmetrical nails along either shoulder.
	local pathDetails=folder(dressing,"BambooPathDetails")
	local pathRandom=Random.new(20261204)
	local function pathPoint(t,offset,y)
		return center+Vector3.new(Kit.TrailOffset(t,5)+offset,y,-z-13+(2*z+26)*t)
	end
	local function pathSurface(offset)
		if not brick then
			return if scene:GetAttribute("TrailStatus")=="BakedMesh" then 0.185 else 0.15
		end
		return if math.abs(offset)<2.9 then 0.174 else 0.15
	end
	if brick or scene:GetAttribute("TrailStatus")=="NativeFallback" then
		for i=1,46 do
			local t=pathRandom:NextNumber(0.11,0.89)
			local offset=if i%3==0 then (if i%2==0 then -1 else 1)*pathRandom:NextNumber(4,5.6)
				else pathRandom:NextNumber(-1.9,1.9)
			local diameter=pathRandom:NextNumber(0.46,1.25)
			local shade=PATH:Lerp(if i%4==0 then Color3.fromRGB(242,217,160) else Color3.fromRGB(160,114,64),
				pathRandom:NextNumber(0.18,0.34))
			local p=block(pathDetails,"DirtScuff",Vector3.new(0.018,diameter,diameter*pathRandom:NextNumber(0.65,1.15)),
				CFrame.new(pathPoint(t,offset,pathSurface(offset)+0.011))*CFrame.Angles(0,pathRandom:NextNumber(0,math.pi*2),0)
					*CFrame.Angles(0,0,math.pi/2),shade,false)
			p.Shape=Enum.PartType.Cylinder
			p.CastShadow=false
		end
	end
	local pebbleColors={Color3.fromRGB(145,151,148),Color3.fromRGB(165,167,156),Color3.fromRGB(123,135,138)}
	local pebbleCount=0
	local pebbleVariants={"path_pebble_a","path_pebble_b","path_pebble_c"}
	local pebbleShapeRandom=Random.new(20261207)
	local placedPebbles={}
	local function pebble(t,offset)
		-- Consume the same placement RNG draws as schema 20 so the cluster
		-- centres and shoulder vegetation do not move. Shape RNG is separate.
		pathRandom:NextNumber(0.27,0.66)
		pathRandom:NextNumber(0.30,0.48)
		pathRandom:NextNumber(0.68,1.16)
		local yaw=pathRandom:NextNumber(0,math.pi*2)
		local color=pebbleColors[pathRandom:NextInteger(1,#pebbleColors)]
		local variant=pebbleShapeRandom:NextInteger(1,#pebbleVariants)
		local scale=pebbleShapeRandom:NextNumber(1.15,2.45)
		local radius=({0.30,0.23,0.16})[variant]*scale
		local pos=pathPoint(t,offset,pathSurface(offset)+0.02)
		local point=Vector2.new(pos.X,pos.Z)
		if math.abs(offset)+radius>6.65 then return end
		for _,other in ipairs(placedPebbles) do
			if (point-other.Point).Magnitude<radius+other.Radius+0.08 then return end
		end
		-- Exact approved Sapwood flat pebble kit, not primitive balls.
		-- Keep tiny irregular stone facets smooth instead of distorted studs.
		local rock=Kit.Rock04(pathDetails,pos,yaw,scale,pebbleVariants[variant],color)
		for _,p in ipairs(rock:GetDescendants()) do
			if p:IsA("BasePart") then surfaces(p,nil);mark(p,false) end
		end
		table.insert(placedPebbles,{Point=point,Radius=radius})
		pebbleCount+=1
	end
	-- A separate seed at the shared pebble seam guarantees paired positions
	-- regardless of whether either variant needed native scuff geometry.
	pathRandom=Random.new(20261205)
	for i=1,30 do
		local t=pathRandom:NextNumber(0.115,0.885)
		local side=if pathRandom:NextInteger(0,1)==0 then -1 else 1
		local offset=side*pathRandom:NextNumber(3.4,5.5)
		for j=1,pathRandom:NextInteger(2,4) do
			pebble(t+pathRandom:NextNumber(-0.009,0.009),offset+pathRandom:NextNumber(-0.7,0.7))
		end
	end
	for i=1,22 do
		pebble(pathRandom:NextNumber(0.11,0.89),pathRandom:NextNumber(-5.8,5.8))
	end
	scene:SetAttribute("PathPebbleCount",pebbleCount)
	scene:SetAttribute("PathPebbleAsset","RockKit04b_path_pebble_a_b_c")

	-- Shared dressing pass: separate roadside, woodland interior and
	-- perimeter budgets so props cannot collapse into two roadside strips.
	-- Preserve tree clearances and a generous unobstructed route.
	local accents=folder(dressing,"ForestAccents")
	local random=Random.new(20261203)
	local counts={Bush=0,Grass=0,FallenBamboo=0,LeafLitter=0,Rock=0,FlowerPatch=0}
	local zoneTotals={Roadside=0,Interior=0,Perimeter=0}
	local function clear(px,pz,radius)
		if not springClear(px,pz,radius) then return false end
		if math.abs(px)>x-radius-2 or math.abs(pz)>z-radius-2 then return false end
		local t=(pz+z+13)/(2*z+26)
		local pathX=Kit.TrailOffset(t,5)
		if math.abs(px-pathX)<pathWidth/2+radius+1.1 then return false end
		-- Don't let a rock or flower patch straddle a terrace edge.
		local height=surfaceHeight(px,pz)
		for i=0,7 do
			local a=i*math.pi/4
			if surfaceHeight(px+math.cos(a)*radius,pz+math.sin(a)*radius)~=height then return false end
		end
		for _,o in ipairs(occupied) do
			if (px-o.X)^2+(pz-o.Z)^2<(radius+o.Radius+0.25)^2 then return false end
		end
		return true
	end
	-- Explicit raised-surface pass, rather than hoping perimeter scatter
	-- happens to land on a ledge. Sample each profile independently with
	-- same-height footprint clearance, including higher overlapping tiers.
	local terraceDressing=folder(dressing,"TerraceTopDressing")
	local terraceRandom=Random.new(20261206)
	local terraceCounts={Bush=0,Grass=0,Rock=0,FlowerPatch=0,FallenBamboo=0}
	local function onTerrace(profile,kind,radius,callback)
		local minX,maxX,minZ,maxZ=math.huge,-math.huge,math.huge,-math.huge
		for _,v in ipairs(profile.Outline) do
			minX=math.min(minX,v[1]);maxX=math.max(maxX,v[1])
			minZ=math.min(minZ,v[2]);maxZ=math.max(maxZ,v[2])
		end
		for attempt=1,160 do
			local px=terraceRandom:NextNumber(minX,maxX)
			local pz=terraceRandom:NextNumber(minZ,maxZ)
			if contains(profile.Outline,px,pz) and surfaceHeight(px,pz)==profile.Height and clear(px,pz,radius) then
				-- Stay inside the specific ledge even where the same-height
				-- adjoining west shelves form a single continuous corner.
				local fits=true
				for i=0,7 do
					local a=i*math.pi/4
					if not contains(profile.Outline,px+math.cos(a)*radius,pz+math.sin(a)*radius) then fits=false;break end
				end
				if fits then
					callback(center+Vector3.new(px,profile.Height+0.09,pz),terraceRandom:NextNumber(0,math.pi*2))
					reserve(px,pz,radius)
					terraceCounts[kind]+=1
					return true
				end
			end
		end
		return false
	end
	for i,profile in ipairs(profiles) do
		-- Compact bushes only on the broader ledges, grass and flowers on
		-- narrower tops. No tall trees or obstacles on the optional steps.
		if string.find(profile.Name,"Lower",1,true) or string.find(profile.Name,"Landing",1,true) then
			onTerrace(profile,"Bush",2.65,function(pos,yaw)
				local bush=Kit.Bush(terraceDressing,pos,yaw,1.18,if i%2==0 then 2 else 1,Color3.fromRGB(77,156,76))
				if brick then brickBush(bush) end
			end)
		end
		for j=1,2 do
			onTerrace(profile,"Grass",0.85,function(pos,yaw)
				Kit.GrassTuft(terraceDressing,pos,yaw,0.95+j*0.16,LEAF[2],LEAF[3],0.85+j*0.28)
			end)
		end
		onTerrace(profile,"FlowerPatch",0.95,function(pos,yaw)
			local color=({Color3.fromRGB(255,209,64),Color3.fromRGB(244,111,161),Color3.fromRGB(250,244,226),Color3.fromRGB(178,122,242)})[(i-1)%4+1]
			for j=1,3 do
				local a=yaw+j*2.399
				Kit.Flower(terraceDressing,pos+Vector3.new(math.cos(a)*0.42,0,math.sin(a)*0.42),color,0.82+j*0.11,LEAF[2])
			end
		end)
		if i%2==0 then
			onTerrace(profile,"Rock",1.4,function(pos,yaw)
				local rock=Kit.Rock04(terraceDressing,pos,yaw,0.82,"sculpted_flat_b",Color3.fromRGB(143,152,144))
				if brick then brickRock(rock) end
			end)
		end
		if profile.Name=="WestRearLower" or profile.Name=="EastLower" then
			onTerrace(profile,"FallenBamboo",2.25,function(pos,yaw)
				local frame=CFrame.new(pos+Vector3.new(0,0.25,0))*CFrame.Angles(0,yaw,0)*CFrame.Angles(0,0,math.pi/2)
				block(terraceDressing,"TerraceFallenBamboo",Vector3.new(0.42,3.6,0.42),frame,STEM[1],false,if brick then "Bark" else nil)
				for j=1,3 do
					block(terraceDressing,"TerraceFallenNode",Vector3.new(0.49,0.12,0.49),
						frame*CFrame.new(0,3.6*(j/4-0.5),0),NODE,false)
				end
			end)
		end
	end
	for kind,count in pairs(terraceCounts) do scene:SetAttribute("Terrace"..kind.."Count",count) end

	-- Uneven clusters of grass at selected shoulders; no continuous row.
	for i=1,12 do
		local t=pathRandom:NextNumber(0.14,0.86)
		local side=if pathRandom:NextInteger(0,1)==0 then -1 else 1
		local offset=side*pathRandom:NextNumber(7.9,9.7)
		local pos=pathPoint(t,offset,0.08)
		local px,pz=pos.X-center.X,pos.Z-center.Z
		local fits=surfaceHeight(px,pz)==0
		for _,o in ipairs(occupied) do
			if (px-o.X)^2+(pz-o.Z)^2<(0.85+o.Radius+0.25)^2 then fits=false;break end
		end
		if fits then
			Kit.GrassTuft(pathDetails,pos,pathRandom:NextNumber(0,math.pi*2),0.8,LEAF[2],LEAF[3],0.85)
			reserve(px,pz,0.85)
		end
	end

	-- Separate quotas for each zone and side, with a fresh random position
	-- for each candidate. No linear rows, repeated spacing or fallback that
	-- sends unplaced perimeter props back to the trail.
	local function place(kind,amount,radius,callback)
		local roadside=math.floor(amount*0.25+0.5)
		local perimeter=math.floor(amount*0.30+0.5)
		local zones={{"Roadside",roadside},{"Interior",amount-roadside-perimeter},{"Perimeter",perimeter}}
		for _,zone in ipairs(zones) do
			local zoneName,quota=zone[1],zone[2]
			local placed=0
			local initialSide=if random:NextInteger(0,1)==0 then -1 else 1
			for attempt=1,quota*150 do
				if placed>=quota then break end
				local sign=if placed%2==0 then initialSide else -initialSide
				local pz=random:NextNumber(-z+radius+2,z-radius-2)
				local t=(pz+z+13)/(2*z+26)
				local pathX=Kit.TrailOffset(t,5)
				local px
				if zoneName=="Roadside" then
					px=pathX+sign*random:NextNumber(pathWidth/2+radius+1.3,21)
				elseif zoneName=="Interior" then
					px=sign*random:NextNumber(23,49)
					pz=random:NextNumber(-z+8,z-8)
				else
					-- Alternate side shelves/feet with front and rear landings.
					if attempt%3==0 then
						px=sign*random:NextNumber(18,x-radius-2)
						pz=(if random:NextInteger(0,1)==0 then -1 else 1)*random:NextNumber(z-12,z-radius-2)
					else
						px=sign*random:NextNumber(50,x-radius-2)
					end
				end
				if clear(px,pz,radius) then
					callback(center+Vector3.new(px,surfaceHeight(px,pz)+0.08,pz),random:NextNumber(0,math.pi*2),counts[kind]+1)
					reserve(px,pz,radius)
					counts[kind]+=1
					placed+=1
					zoneTotals[zoneName]+=1
				end
			end
			scene:SetAttribute("Accent"..kind..zoneName.."Count",placed)
		end
	end
	place("FallenBamboo",6,3.0,function(pos,yaw,i)
		local frame=CFrame.new(pos+Vector3.new(0,0.32,0))*CFrame.Angles(0,yaw,0)*CFrame.Angles(0,0,math.pi/2)
		local length=if i%2==0 then 4.4 else 5.1
		block(accents,"FallenBamboo",Vector3.new(0.52,length,0.52),frame,
			Color3.fromRGB(163,184,89),false,if brick then "Bark" else nil)
		for j=1,3 do
			block(accents,"FallenNode",Vector3.new(0.59,0.13,0.59),frame*CFrame.new(0,length*(j/4-0.5),0),NODE,false)
		end
		for _,sign in ipairs({-1,1}) do
			block(accents,"CutEnd",Vector3.new(0.40,0.035,0.40),frame*CFrame.new(0,sign*(length/2+0.012),0),
				Color3.fromRGB(225,213,143),false)
		end
	end)
	place("Bush",22,3.85,function(pos,yaw,i)
		local bush=Kit.Bush(accents,pos,yaw,if i%3==0 then 1.80 else 1.45,if i%2==0 then 2 else 1,
			Color3.fromRGB(77,156,76))
		if brick then brickBush(bush) end
	end)
	place("Grass",38,0.85,function(pos,yaw,i)
		local frame=CFrame.new(pos)*CFrame.Angles(0,yaw,0)
		for j=1,5 do
			local a=j*math.pi*2/5
			local height=0.42+0.18*((i+j)%4)
			local bladeFrame=frame*CFrame.Angles(0,a,0)*CFrame.new(0,height/2,0.15)*CFrame.Angles(0.30,0,0)
			block(accents,"BambooGrassBlade",Vector3.new(0.13,height,0.09),bladeFrame,
				LEAF[(i+j)%#LEAF+1],false)
		end
	end)
	place("LeafLitter",20,0.65,function(pos,yaw,i)
		local frame=CFrame.new(pos)*CFrame.Angles(0,yaw,0)
		for j=1,3 do
			block(accents,"FallenLeaf",Vector3.new(0.48+0.09*j,0.045,0.19),
				frame*CFrame.new((j-2)*0.32,0.025,(j%2)*0.29)*CFrame.Angles(0,j*0.5,0),
				if (i+j)%3==0 then Color3.fromRGB(198,186,91) else Color3.fromRGB(126,161,69),false)
		end
	end)
	-- More stone variety and bright woodland flowers, using the approved
	-- Sapwood rock/flower kit. Deliberately avoid spherical boulders.
	local stoneVariants={"ground_rock_a","ground_rock_b","sculpted_flat_a","sculpted_flat_b","medium_rock_a","medium_rock_b"}
	local stoneColors={Color3.fromRGB(140,151,145),Color3.fromRGB(160,157,140),Color3.fromRGB(127,142,143)}
	place("Rock",32,1.65,function(pos,yaw,i)
		local scale=if i%4==0 then 1.35 else 0.82+(i%3)*0.15
		local rock=Kit.Rock04(accents,pos,yaw,scale,stoneVariants[(i-1)%#stoneVariants+1],stoneColors[(i-1)%#stoneColors+1])
		if brick then brickRock(rock) end
	end)
	local flowerColors={Color3.fromRGB(255,209,64),Color3.fromRGB(244,111,161),
		Color3.fromRGB(250,244,226),Color3.fromRGB(178,122,242),Color3.fromRGB(255,157,66)}
	place("FlowerPatch",42,1.15,function(pos,yaw,i)
		local frame=CFrame.new(pos)*CFrame.Angles(0,yaw,0)
		local color=flowerColors[(i-1)%#flowerColors+1]
		for j=1,3+(i%2) do
			local a=j*2.399
			local offset=Vector3.new(math.cos(a)*0.54,0,math.sin(a)*0.54)
			Kit.Flower(accents,frame:PointToWorldSpace(offset),color,0.9+(j%3)*0.18,LEAF[2])
		end
	end)
	for kind,count in pairs(counts) do scene:SetAttribute("Accent"..kind.."Count",count) end
	for zone,count in pairs(zoneTotals) do scene:SetAttribute("AccentZone"..zone.."Count",count) end
	for _,p in ipairs(dressing:GetDescendants()) do
		if p:IsA("BasePart") then
			if p.Material==Enum.Material.SmoothPlastic then p.Material=Enum.Material.Plastic end
			if not brick and (p:IsA("Part") or p:IsA("WedgePart")) then
				for _,face in ipairs(FACES) do p[face]=Enum.SurfaceType.Smooth end
			end
			p.Reflectance=0
			mark(p,false)
		end
	end

	local backdrop=folder(scene,"BambooBackdrop")
	local runs={
		{"West",Vector3.new(-x,0,-z),Vector3.new(-x,0,z+9),Vector3.xAxis,183},
		{"East",Vector3.new(x,0,-z),Vector3.new(x,0,z+9),-Vector3.xAxis,237},
		{"RearWest",Vector3.new(-x-8,0,z),Vector3.new(-11,0,z),-Vector3.zAxis,297},
		{"RearEast",Vector3.new(11,0,z),Vector3.new(x+8,0,z),-Vector3.zAxis,351},
	}
	local fallback=0
	for _,run in ipairs(runs) do
		local name,a,b,inward,seed=run[1],center+run[2],center+run[3],run[4],run[5]
		if brick then
			local len=(b-a).Magnitude
			local n=math.ceil(len/12)
			for i=1,n do
				local pos=a:Lerp(b,(i-0.5)/n)-inward*3
				local frame=CFrame.fromMatrix(pos,inward,Vector3.yAxis,inward:Cross(Vector3.yAxis))
				local wallH=10+((i%3==0) and 1 or 0)
				block(backdrop,name.."Earth",Vector3.new(6,wallH,len/n),frame*CFrame.new(0,wallH/2,0),
					EARTH:Lerp(Color3.fromRGB(165,135,99),0.25*(i%3)),true,"Wall")
				block(backdrop,name.."Turf",Vector3.new(6.25,1.35,len/n),frame*CFrame.new(0,wallH+0.675,0),
					TURF,true,"Wall")
			end
		else
			if not Cliff.CreateGalleryRun(backdrop,name,a,b,inward,seed,
				{RockColor=EARTH,TurfColor=TURF,HeightScale=0.82}) then fallback+=1 end
		end
	end
	-- Both views retain open sky and matched access. Mesh visual slopes are
	-- backed by simple hidden collision (no walking through cliff faces).
	edge("WestCliff",Vector3.new(1,h,depth+6),Vector3.new(-x-2,h/2-1,0))
	edge("EastCliff",Vector3.new(1,h,depth+6),Vector3.new(x+2,h/2-1,0))
	for _,sign in ipairs({-1,1}) do
		edge("RearCliff",Vector3.new(x-9,h,1),Vector3.new(sign*(x+13)/2,h/2-1,z+2))
	end
	scene:SetAttribute("BackdropFallbackCount",fallback)
	local landing=CFrame.lookAt(center+Vector3.new(0,3.5,-z+9),center+Vector3.new(0,3.5,0))
	local focus=center+Vector3.new(0,6,7)
	scene:SetAttribute("LandingCFrame",landing)
	scene:SetAttribute("FocusPosition",focus)
	scene:SetAttribute("BuildStatus","Ready")
	local parts=0
	for _,p in ipairs(scene:GetDescendants()) do if p:IsA("BasePart") then parts+=1 end end
	scene:SetAttribute("BasePartCount",parts)
	return scene,landing,focus,#scene:GetDescendants()+1,parts
end
-- Expose the approved gallery-only terrain primitives to later paired
-- studies; one source for native checker pitch, clipped caps and prop style.
Study.GalleryTerrain=table.freeze({
	Folder=folder,Mark=mark,Surfaces=surfaces,Block=block,BrickRock=brickRock,BrickBush=brickBush,
	CheckerAxis=checkerAxis,CheckerColor=checkerColor,AddBrickCheckerCap=addBrickCheckerCap,
	CartoonGrass=cartoonGrass,GreenA=BRICK_GRASS,GreenB=BRICK_GRASS_LIGHT,
})
return Study
