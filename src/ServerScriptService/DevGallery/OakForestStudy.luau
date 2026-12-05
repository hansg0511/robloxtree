-- Studio-only Forest 3 comparison. Same seed, geometry and prop positions
-- in both styles. Existing Oak generator is the baseline; no gameplay trees.
local RunService=game:GetService("RunService")
local WorldLayout=script.Parent.Parent.WorldLayout
local Layout=require(WorldLayout.WorldLayoutConfiguration)
local Kit=require(WorldLayout.ForestBuildingKit)
local Cliff=require(WorldLayout.CliffBackdrop)
local Trail=require(WorldLayout.ContinuousDirtTrail)
local Chamfer=require(script.Parent.ChamferedSapwoodStudy)
local Oak=require(script.Parent.Parent.Trees.StarterOakGenerator)
local T=require(script.Parent.BambooForestStudy).GalleryTerrain
local Study={}
local GRASS=Color3.fromRGB(142,184,83)
local EARTH=Color3.fromRGB(162,117,77)
local TURF=Color3.fromRGB(130,182,70)
local PATH=Color3.fromRGB(211,176,110)
local LEAF=Color3.fromRGB(99,157,49)
local GOLD=Color3.fromRGB(221,178,61)
local FACES={"TopSurface","BottomSurface","LeftSurface","RightSurface","FrontSurface","BackSurface"}
local function clean(root,brick,collidable)
	for _,p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") then
			if p.Material==Enum.Material.SmoothPlastic then p.Material=Enum.Material.Plastic end
			if not brick then for _,face in ipairs(FACES) do p[face]=Enum.SurfaceType.Smooth end end
			p.Reflectance=0
			T.Mark(p,collidable)
		end
	end
end
local function oakTree(parent,position,seed,brick,scale,cache)
	local source=Oak.Generate(seed,{Extreme=false})
	local model=Instance.new("Model")
	model.Name="OakStudyTree"
	model:SetAttribute("NonHarvestable",true)
	model:SetAttribute("VisualOnly",true)
	model.Parent=parent
	local planned={}
	for _,p in ipairs(source:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency<1 then
			local foliage=p.Parent.Name=="FoliageDecorations"
			-- Core parts live inside Section models, not directly in the
			-- HarvestableCore folder. Use the generator's explicit role.
			local kind=if foliage then "Leaf" elseif p:GetAttribute("HarvestableCore")==true then "Trunk" else "Detail"
			local localFrame=p.CFrame
			local color=if foliage then p.Color:Lerp(LEAF,0.15) else p.Color
			-- Keep the procedural branch/crown silhouette. Template sizes
			-- are rounded only for cache reuse; restore each exact size.
			local size=p.Size*scale
			local rounded=Vector3.new(math.max(0.12,math.round(size.X*2)/2),
				math.max(0.12,math.round(size.Y*2)/2),math.max(0.12,math.round(size.Z*2)/2))
			local frame=CFrame.new(position+localFrame.Position*scale)*localFrame.Rotation
			local stub={Name=p.Name,Size=rounded,CFrame=frame,CastShadow=true}
			table.insert(planned,{Name=p.Name,Size=size,Template=rounded,Frame=frame,Color=color,Kind=kind,Stub=stub})
		end
	end
	source:Destroy()
	local created={}
	local ok,err=pcall(function()
		for _,p in ipairs(planned) do
			local mesh=Chamfer.CreatePart(p.Stub,Vector3.zero,p.Color,p.Kind,brick,cache)
			table.insert(created,mesh)
			local ratio=p.Size/p.Template
			local offset=p.Frame:PointToObjectSpace(mesh.Position)
			mesh.Size=mesh.Size*ratio
			mesh.CFrame=p.Frame*CFrame.new(offset*ratio)
		end
	end)
	if ok then
		for _,p in ipairs(created) do p.Parent=model end
	else
		for _,p in ipairs(created) do p:Destroy() end
		for _,p in ipairs(planned) do
			T.Block(model,p.Name,p.Size,p.Frame,p.Color,false,if brick then (if p.Kind=="Trunk" then "Bark" elseif p.Kind=="Leaf" then "Leaf" else nil) else nil)
		end
		warn("[OakStudy] Native tree fallback: "..tostring(err))
	end
	model:SetAttribute("ChamferedTreeStatus",if ok then "Ready" else "NativeFallback")
	return ok
end
local function acorn(parent,pos,scale,brick,yaw)
	-- Exaggerated acorns signal the playful direction before Candybark.
	-- Native faceted layers are deliberately chunky, not smooth spheres.
	local function outline(rx,rz)
		local p={}
		for i=0,7 do local a=i*math.pi/4;table.insert(p,{math.cos(a)*rx*scale,math.sin(a)*rz*scale}) end
		return p
	end
	local model=T.Folder(parent,"OversizedAcorn")
	local function layer(name,r,h0,h1,c)
		Kit.PolygonLayer(model,name,outline(r,r*0.88),pos,h0*scale,h1*scale,c,false)
	end
	layer("AcornTip",0.42,0,0.35,Color3.fromRGB(178,113,51))
	layer("AcornBody",0.73,0.35,1.13,Color3.fromRGB(207,148,64))
	layer("AcornShoulder",0.82,1.13,1.43,Color3.fromRGB(224,163,74))
	layer("AcornCap",0.98,1.43,1.80,Color3.fromRGB(113,77,43))
	layer("AcornCapTop",0.76,1.80,2.0,Color3.fromRGB(136,92,49))
	T.Block(model,"AcornStem",Vector3.new(0.25,0.48,0.25)*scale,CFrame.new(pos+Vector3.new(0,2.20*scale,0))*CFrame.Angles(0,0,0.20),EARTH,false,if brick then "Bark" else nil)
	-- Roll the complete acorn onto its side, preserving the original
	-- faceted layers, cap and stem. Centre the horizontal length on the
	-- existing scatter point; the widest cap seats on the terrain.
	local rotation=CFrame.Angles(0,yaw,0)*CFrame.Angles(0,0,math.pi/2)
	local resting=CFrame.new(pos+Vector3.new(0,0.98*scale-0.025,0))*rotation
		*CFrame.new(0,-1.22*scale,0)
	for _,p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CFrame=resting*(CFrame.new(pos):ToObjectSpace(p.CFrame))
		end
	end
	model:SetAttribute("FallenAcorn",true)
	if brick then T.BrickRock(model) end
	clean(model,brick,false)
end
function Study.Build(parent,center,brick)
	assert(RunService:IsStudio(),"Oak study is Studio-only")
	local config
	for _,f in ipairs(Layout.FORESTS) do if f.ForestId=="Forest3" then config=f;break end end
	assert(config,"Missing Forest3")
	local width,depth=config.GroundSize.X+24,config.GroundSize.Z+20
	local x,z=width/2,depth/2
	local scene=Instance.new("Model")
	scene.Name=if brick then "StuddedOakForest" else "MeshOakForest"
	scene.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	scene:SetAttribute("DevGalleryOwner","Forest")
	scene:SetAttribute("DevOnly",true)
	scene:SetAttribute("VisualOnly",true)
	scene:SetAttribute("NonHarvestable",true)
	scene:SetAttribute("BuildStatus","Building")
	scene:SetAttribute("ForestStudySpecies","Oak")
	scene:SetAttribute("SurfaceTreatment",if brick then "Brick" else "Mesh")
	scene.Parent=parent
	local floor=T.Block(scene,"WalkableGrass",Vector3.new(width+30,0.5,depth+30),CFrame.new(center-Vector3.yAxis*0.25),if brick then T.GreenA else GRASS,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	local xe,xc=T.CheckerAxis(width+30,14)
	local ze,zc=T.CheckerAxis(depth+30,14)
	local grid={NX=14,NZ=14,XEdges=xe,ZEdges=ze,XCell=xc,ZCell=zc}
	if brick then
		floor.Transparency=1;floor.CastShadow=false
		local tiles=T.Folder(scene,"GrassTiles")
		for i=1,14 do for j=1,14 do
			local a,b,c,d=xe[i],xe[i+1],ze[j],ze[j+1]
			T.Block(tiles,"GrassTile",Vector3.new(b-a,0.07,d-c),
				CFrame.new(center+Vector3.new((a+b)/2,0.035,(c+d)/2)),T.CheckerColor(i,j),false,"Ground")
		end end
	else T.CartoonGrass(floor) end
	local terraces=T.Folder(scene,"OakPerimeterTerraces")
	local profiles={}
	local function shelf(name,height,outline,bottom)
		local m=Instance.new("Model");m.Name=name;m.Parent=terraces
		Kit.PolygonLayer(m,"Rock",outline,center,bottom,height-0.42,EARTH,true)
		Kit.PolygonLayer(m,"Grass",outline,center,height-0.42,height,if brick then T.GreenA else GRASS,true)
		for _,p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				local grass=string.sub(p.Name,1,5)=="Grass"
				if brick then
					for _,c in ipairs(p:GetChildren()) do if c:IsA("Texture") then c:Destroy() end end
					T.Surfaces(p,if grass then nil else "Wall")
				else
					for _,face in ipairs(FACES) do p[face]=Enum.SurfaceType.Smooth end
					if not grass then p.Material=Enum.Material.Plastic end
				end
				T.Mark(p,true)
			end
		end
		if brick then T.AddBrickCheckerCap(m,outline,center,height,grid) end
		table.insert(profiles,{Outline=outline,Height=height})
	end
	-- Deliberately asymmetric and simpler than Bamboo. No second pond.
	shelf("WestShelf",2.2,{{-67,-49},{-56,-45},{-53,3},{-57,32},{-67,38}},-0.10)
	shelf("WestUpper",4.4,{{-66,-34},{-61,-31},{-59,-9},{-61,18},{-66,23}},2.2)
	shelf("WestRear",2.2,{{-67,44},{-54,40},{-18,54},{-18,62},{-67,62}},-0.10)
	shelf("EastShelf",2.2,{{54,-40},{61,-52},{67,-47},{67,35},{56,32}},-0.10)
	shelf("EastUpper",4.4,{{61,-27},{66,-30},{66,23},{61,27}},2.2)
	shelf("EastRear",1.7,{{30,53},{56,49},{67,53},{67,62},{28,62}},-0.10)
	local function contains(poly,px,pz)
		local inside=false
		local j=#poly
		for i,a in ipairs(poly) do local b=poly[j]
			if (a[2]>pz)~=(b[2]>pz) and px<(b[1]-a[1])*(pz-a[2])/(b[2]-a[2])+a[1] then inside=not inside end
			j=i
		end
		return inside
	end
	local function heightAt(px,pz)
		local h=0
		for _,p in ipairs(profiles) do if contains(p.Outline,px,pz) then h=math.max(h,p.Height) end end
		return h
	end
	local collision=T.Folder(scene,"GallerySafetyCollision")
	local function edge(name,size,pos)
		local p=T.Block(collision,name,size,CFrame.new(center+pos),EARTH,true);p.Transparency=1;p.CastShadow=false
	end
	local h=64
	edge("Front",Vector3.new(width+29,h,1),Vector3.new(0,h/2-1,-z-14))
	edge("Rear",Vector3.new(width+29,h,1),Vector3.new(0,h/2-1,z+14))
	for _,sign in ipairs({-1,1}) do
		edge(if sign<0 then "West" else "East",Vector3.new(1,h,depth+29),Vector3.new(sign*(x+14),h/2-1,0))
		edge("SideCliff",Vector3.new(1,h,depth+6),Vector3.new(sign*(x+2),h/2-1,0))
		edge("RearCliff",Vector3.new(x-9,h,1),Vector3.new(sign*(x+13)/2,h/2-1,z+2))
	end
	local start,finish=center+Vector3.new(0,0,-z-15),center+Vector3.new(0,0,z+15)
	local pathWidth,amplitude=16,4
	scene:SetAttribute("RouteEntryPosition",start+Vector3.yAxis*0.15)
	scene:SetAttribute("RouteExitPosition",finish+Vector3.yAxis*0.15)
	scene:SetAttribute("RouteWidth",pathWidth)
	local route=Kit.CurvedTrail(scene,"OakTrailCollision",start,finish,pathWidth,center.Y+0.15,0.20,amplitude,PATH,Enum.Material.Plastic,false)
	for _,p in ipairs(route:GetDescendants()) do if p:IsA("BasePart") then
		T.Surfaces(p,nil);T.Mark(p,p.CanCollide)
		if brick then p[if p.CFrame.RightVector.Y>0 then "RightSurface" else "LeftSurface"]=Enum.SurfaceType.Studs end
	end end
	local trailY=0.15
	if not brick then
		local mesh,reason=Trail.Create(scene,"OakTexturedTrail",start,finish,pathWidth,center.Y+0.15,0.20,amplitude,
			{Color=PATH,Seed=20261209,FacetSize=5.5,Pattern="WornGoldenSand",VisualLift=0.035})
		if mesh then
			for _,p in ipairs(route:GetDescendants()) do if p:IsA("BasePart") then p.Transparency=1;p.CastShadow=false end end
			trailY=0.185;scene:SetAttribute("TrailStatus","BakedMesh")
		else warn("[OakStudy] Trail fallback: "..tostring(reason));scene:SetAttribute("TrailStatus","NativeFallback") end
	else
		local wear=Kit.CurvedTrail(scene,"OakWornCenter",start,finish,6.2,center.Y+0.174,0.018,amplitude,PATH:Lerp(EARTH,0.20),Enum.Material.Plastic,false)
		for _,p in ipairs(wear:GetDescendants()) do if p:IsA("BasePart") then
			T.Surfaces(p,nil);p[if p.CFrame.RightVector.Y>0 then "RightSurface" else "LeftSurface"]=Enum.SurfaceType.Studs
			T.Mark(p,false);p.CastShadow=false
		end end
		scene:SetAttribute("TrailStatus","NativeStuddedWearBand")
	end
	local trees=T.Folder(scene,"OakTrees")
	local cache={}
	local count=0
	local occupied={}
	local function reserve(px,pz,r) table.insert(occupied,{X=px,Z=pz,R=r}) end
	for i,record in ipairs(config.Trees) do
		local d=record.Position-config.GroundCenter
		if oakTree(trees,center+Vector3.new(d.X,0.08,d.Z),8400+i*97,brick,1,cache) then count+=1 end
		reserve(d.X,d.Z,5.5)
	end
	Chamfer.DestroyCache(cache)
	scene:SetAttribute("TreeCount",#config.Trees)
	scene:SetAttribute("ChamferedTreeCount",count)
	scene:SetAttribute("ChamferedTreeStatus",if count==#config.Trees then "Ready" else "PartialFallback")
	local dressing=T.Folder(scene,"OakDressing")
	local rng=Random.new(20261209)
	local function clear(px,pz,r,raised)
		if math.abs(px)>x-r-1 or math.abs(pz)>z-r-1 then return false end
		local t=(pz+z+15)/(2*z+30)
		if math.abs(px-Kit.TrailOffset(t,amplitude))<pathWidth/2+r+1 then return false end
		local height=heightAt(px,pz)
		if raised and height==0 then return false end
		for i=0,7 do local a=i*math.pi/4
			if heightAt(px+math.cos(a)*r,pz+math.sin(a)*r)~=height then return false end
		end
		for _,o in ipairs(occupied) do if (px-o.X)^2+(pz-o.Z)^2<(r+o.R+0.2)^2 then return false end end
		return true
	end
	local function place(name,num,r,raised,callback)
		local placed=0
		for attempt=1,num*180 do
			if placed>=num then break end
			local px,pz=rng:NextNumber(-x+r+1,x-r-1),rng:NextNumber(-z+r+1,z-r-1)
			if clear(px,pz,r,raised) then
				callback(center+Vector3.new(px,heightAt(px,pz)+0.08,pz),rng:NextNumber(0,math.pi*2),placed+1)
				reserve(px,pz,r);placed+=1
			end
		end
		scene:SetAttribute(name.."Count",placed)
	end
	local rockNames={"ground_rock_a","sculpted_flat_b","medium_rock_b"}
	place("OakAcorn",5,2.4,false,function(pos,yaw,i) acorn(dressing,pos,1.15+(i%3)*0.32,brick,yaw) end)
	place("OakBush",16,3,false,function(pos,yaw,i)
		local bush=Kit.Bush(dressing,pos,yaw,1.2,if i%2==0 then 2 else 1,LEAF)
		if brick then T.BrickBush(bush) end
	end)
	place("OakRock",20,1.7,false,function(pos,yaw,i)
		local rock=Kit.Rock04(dressing,pos,yaw,0.82,rockNames[(i-1)%3+1])
		if brick then T.BrickRock(rock) end
	end)
	place("OakTerraceGrass",18,0.9,true,function(pos,yaw,i) Kit.GrassTuft(dressing,pos,yaw,1.1,LEAF,TURF,0.8+(i%4)*0.22) end)
	place("OakTerraceFlowers",9,1.0,true,function(pos,yaw,i) Kit.Flower(dressing,pos,if i%2==0 then GOLD else Color3.fromRGB(240,132,103),1.2,LEAF) end)
	place("OakGrass",32,0.8,false,function(pos,yaw,i) Kit.GrassTuft(dressing,pos,yaw,1,LEAF,TURF,0.75+(i%5)*0.23) end)
	place("OakFlowers",27,1,false,function(pos,yaw,i)
		local colors={GOLD,Color3.fromRGB(244,125,98),Color3.fromRGB(248,237,200),Color3.fromRGB(195,139,234)}
		for j=1,3 do local a=yaw+j*2.399;Kit.Flower(dressing,pos+Vector3.new(math.cos(a)*0.43,0,math.sin(a)*0.43),colors[(i-1)%4+1],0.9,LEAF) end
	end)
	local pebbles=T.Folder(dressing,"OakTrailPebbles")
	for i=1,75 do
		local t=rng:NextNumber(0.10,0.90)
		local offset=rng:NextNumber(-6.6,6.6)
		local py=if brick and math.abs(offset)<3.1 then 0.174 else trailY
		local p=center+Vector3.new(Kit.TrailOffset(t,amplitude)+offset,py+0.02,-z-15+(2*z+30)*t)
		Kit.Rock04(pebbles,p,rng:NextNumber(0,math.pi*2),rng:NextNumber(1.15,2.4),({"path_pebble_a","path_pebble_b","path_pebble_c"})[(i-1)%3+1])
	end
	clean(dressing,brick,false)
	local backdrop=T.Folder(scene,"OakBackdrop")
	local runs={{"West",Vector3.new(-x,0,-z),Vector3.new(-x,0,z+9),Vector3.xAxis,410},
		{"East",Vector3.new(x,0,-z),Vector3.new(x,0,z+9),-Vector3.xAxis,420},
		{"RearWest",Vector3.new(-x-8,0,z),Vector3.new(-11,0,z),-Vector3.zAxis,430},
		{"RearEast",Vector3.new(11,0,z),Vector3.new(x+8,0,z),-Vector3.zAxis,440}}
	for _,run in ipairs(runs) do
		local name,a,b,inward,seed=run[1],center+run[2],center+run[3],run[4],run[5]
		if brick then
			local len=(b-a).Magnitude;local n=math.ceil(len/12)
			for i=1,n do
				local pos=a:Lerp(b,(i-0.5)/n)-inward*3
				local frame=CFrame.fromMatrix(pos,inward,Vector3.yAxis,inward:Cross(Vector3.yAxis))
				T.Block(backdrop,name.."Earth",Vector3.new(6,10,len/n),frame*CFrame.new(0,5,0),EARTH,true,"Wall")
				T.Block(backdrop,name.."Turf",Vector3.new(6.25,1.35,len/n),frame*CFrame.new(0,10.675,0),TURF,true,"Wall")
			end
		else Cliff.CreateGalleryRun(backdrop,name,a,b,inward,seed,{RockColor=EARTH,TurfColor=TURF,HeightScale=0.82}) end
	end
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
return Study
