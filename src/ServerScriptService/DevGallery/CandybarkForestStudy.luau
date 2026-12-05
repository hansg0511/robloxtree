-- Studio-only paired Candybark concept. Identical composition in both styles.
local RunService=game:GetService("RunService")
local WorldLayout=script.Parent.Parent.WorldLayout
local Kit=require(WorldLayout.ForestBuildingKit)
local Cliff=require(WorldLayout.CliffBackdrop)
local Trail=require(WorldLayout.ContinuousDirtTrail)
local Chamfer=require(script.Parent.ChamferedSapwoodStudy)
local T=require(script.Parent.BambooForestStudy).GalleryTerrain
local Study={}
local GRASS=Color3.fromRGB(119,199,145)
local GREEN_A=Color3.fromRGB(109,220,141)
local GREEN_B=Color3.fromRGB(126,231,156)
local EARTH=Color3.fromRGB(161,111,104)
local TURF=Color3.fromRGB(113,194,137)
local PATH=Color3.fromRGB(222,184,138)
local LEAF=Color3.fromRGB(83,173,126)
local GOLD=Color3.fromRGB(255,202,95)
local CREAM=Color3.fromRGB(255,229,186)
local CANDY={
	{Color3.fromRGB(220,91,133),Color3.fromRGB(255,131,169),Color3.fromRGB(255,188,204),Color3.fromRGB(255,213,103)},
	{Color3.fromRGB(146,99,195),Color3.fromRGB(190,143,242),Color3.fromRGB(232,174,249),Color3.fromRGB(121,223,204)},
	{Color3.fromRGB(65,155,151),Color3.fromRGB(101,214,184),Color3.fromRGB(168,242,203),Color3.fromRGB(255,165,194)},
	{Color3.fromRGB(205,126,67),Color3.fromRGB(255,184,88),Color3.fromRGB(255,218,138),Color3.fromRGB(194,145,242)},
}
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
-- Fixed-size chamfer templates shared across all trees. Two thick wood
-- sections, narrow cream bands, three wrapped-candy lobes and central crown.
local function candybarkTree(parent,position,index,brick,scale,cache)
	local model=Instance.new("Model")
	model.Name="CandybarkStudyTree"
	model:SetAttribute("NonHarvestable",true)
	model:SetAttribute("VisualOnly",true)
	model.Parent=parent
	local palette=CANDY[(index-1)%#CANDY+1]
	local origin=CFrame.new(position)*CFrame.Angles(0,index*2.399963,0)
	local plan={}
	local function piece(name,size,frame,color,kind)
		table.insert(plan,{Name=name,Size=size,Frame=frame,Color=color,Kind=kind})
	end
	local bark=palette[1]:Lerp(Color3.fromRGB(132,76,65),0.30)
	piece("LowerCandywood",Vector3.new(2.8,5.2,2.8),CFrame.new(0,2.6,0),bark,"Trunk")
	piece("UpperCandywood",Vector3.new(2.55,5,2.55),CFrame.new(0,7.7,0),bark:Lerp(palette[1],0.22),"Trunk")
	piece("RootFoot",Vector3.new(3.5,0.65,3.3),CFrame.new(0,0.325,0),bark:Lerp(Color3.fromRGB(103,64,65),0.3),"Detail")
	for i,y in ipairs({1.75,4.15,6.5,8.85}) do
		local w=if i<=2 then 2.84 else 2.59
		piece("CreamBarkBand"..i,Vector3.new(w,0.35,w),CFrame.new(0,y,0),CREAM,"Detail")
	end
	for i=1,3 do
		local angle=(i-1)*math.pi*2/3+0.35
		local direction=Vector3.new(math.cos(angle),0,math.sin(angle))
		local start=Vector3.new(0,7.5,0)
		local finish=direction*3.25+Vector3.new(0,11.1,0)
		local up=(finish-start).Unit
		local right=Vector3.yAxis:Cross(up).Unit
		piece("CandyBranch"..i,Vector3.new(0.9,(finish-start).Magnitude,0.9),
			CFrame.fromMatrix((start+finish)/2,right,up,right:Cross(up)),bark,"Detail")
		local frame=CFrame.new(direction*3.15+Vector3.new(0,11.55,0))*CFrame.Angles(0,-angle,0)
		piece("CandyCrownLobe"..i,Vector3.new(5.2,3.7,4.5),frame,palette[2],"Leaf")
		piece("CandyCrownCap"..i,Vector3.new(3.8,1.4,3.5),frame*CFrame.new(0,2.35,0),palette[3],"Leaf")
		for _,sign in ipairs({-1,1}) do
			piece("WrapperFold"..i..tostring(sign),Vector3.new(1.55,1.8,1.6),
				frame*CFrame.new(2.45,0.15,sign*0.77)*CFrame.Angles(sign*0.20,sign*0.23,0.32),palette[4],"Detail")
		end
	end
	piece("CentralCandyCrown",Vector3.new(5.5,4.4,5.5),CFrame.new(0,12.45,0)*CFrame.Angles(0,0.35,0),palette[2],"Leaf")
	piece("CentralCandyCap",Vector3.new(4.05,1.5,4.05),CFrame.new(0,15.05,0)*CFrame.Angles(0,0.35,0),palette[3],"Leaf")
	piece("CrownBonbon",Vector3.new(1.9,1.9,1.9),CFrame.new(0,16.65,0)*CFrame.Angles(0,0.7,0),palette[4],"Leaf")
	local created={}
	local ok,err=pcall(function()
		for _,p in ipairs(plan) do
			local frame=origin*CFrame.new(p.Frame.Position*scale)*p.Frame.Rotation
			local mesh=Chamfer.CreatePart({Name=p.Name,Size=p.Size,CFrame=frame,CastShadow=true},Vector3.zero,p.Color,p.Kind,brick,cache)
			table.insert(created,mesh)
			local offset=frame:PointToObjectSpace(mesh.Position)
			mesh.Size=mesh.Size*scale
			mesh.CFrame=frame*CFrame.new(offset*scale)
			if p.Kind=="Trunk" then mesh:SetAttribute("CandybarkHarvestVisual",true) end
		end
	end)
	if ok then
		for _,p in ipairs(created) do p.Parent=model end
	else
		for _,p in ipairs(created) do p:Destroy() end
		for _,p in ipairs(plan) do
			local frame=origin*CFrame.new(p.Frame.Position*scale)*p.Frame.Rotation
			local part=T.Block(model,p.Name,p.Size*scale,frame,p.Color,false,if brick then (if p.Kind=="Trunk" then "Bark" elseif p.Kind=="Leaf" then "Leaf" else nil) else nil)
			if p.Kind=="Trunk" then part:SetAttribute("CandybarkHarvestVisual",true) end
		end
		warn("[CandybarkStudy] Native tree fallback: "..tostring(err))
	end
	model:SetAttribute("ChamferedTreeStatus",if ok then "Ready" else "NativeFallback")
	model:SetAttribute("PaletteIndex",(index-1)%#CANDY+1)
	return ok
end
local function fallenCandy(parent,pos,scale,brick,yaw,index)
	local model=T.Folder(parent,"FallenWrappedCandy")
	local frame=CFrame.new(pos+Vector3.new(0,0.64*scale,0))*CFrame.Angles(0,yaw,0)
	local palette=CANDY[(index-1)%#CANDY+1]
	T.Block(model,"CandyBody",Vector3.new(2.15,1.28,1.42)*scale,frame,palette[2],false,if brick then "Leaf" else nil)
	T.Block(model,"CandyStripe",Vector3.new(0.46,1.30,1.44)*scale,frame,CREAM,false)
	for _,sign in ipairs({-1,1}) do
		T.Block(model,"WrapperNeck",Vector3.new(0.58,0.61,0.61)*scale,frame*CFrame.new(sign*1.24*scale,0,0),palette[1],false)
		for _,side in ipairs({-1,1}) do
			T.Block(model,"WrapperFan",Vector3.new(0.85,0.75,0.39)*scale,frame*CFrame.new(sign*1.68*scale,0,side*0.26*scale)*CFrame.Angles(0,sign*side*0.38,0),palette[3],false)
		end
	end
	clean(model,brick,false)
end
local function candyFlower(parent,pos,yaw,index)
	local palette=CANDY[(index-1)%#CANDY+1]
	local frame=CFrame.new(pos)*CFrame.Angles(0,yaw,0)
	T.Block(parent,"CandyFlowerStem",Vector3.new(0.22,1.65,0.22),frame*CFrame.new(0,0.825,0),LEAF,false)
	for j=0,4 do
		local a=j*math.pi*2/5
		T.Block(parent,"CandyPetal",Vector3.new(0.52,0.52,0.31),frame*CFrame.new(math.cos(a)*0.47,1.75+math.sin(a)*0.47,0)*CFrame.Angles(0,0,a),palette[2],false)
	end
	T.Block(parent,"CandyFlowerHeart",Vector3.new(0.42,0.42,0.39),frame*CFrame.new(0,1.75,-0.04),CREAM,false)
end
function Study.Build(parent,center,brick)
	assert(RunService:IsStudio(),"Candybark study is Studio-only")
	-- Candidate fourth gallery stop; not a live Forest4 assignment.
	local width,depth=134,124
	local x,z=width/2,depth/2
	local scene=Instance.new("Model")
	scene.Name=if brick then "StuddedCandybarkForest" else "MeshCandybarkForest"
	scene.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	scene:SetAttribute("DevGalleryOwner","Forest")
	scene:SetAttribute("DevOnly",true)
	scene:SetAttribute("VisualOnly",true)
	scene:SetAttribute("NonHarvestable",true)
	scene:SetAttribute("BuildStatus","Building")
	scene:SetAttribute("ForestStudySpecies","Candybark")
	scene:SetAttribute("CandybarkConcept","WrappedCandyCrown_StripedHarvestWood")
	scene:SetAttribute("CheckerStudPitch",1)
	scene:SetAttribute("SurfaceTreatment",if brick then "Brick" else "Mesh")
	scene.Parent=parent
	local floor=T.Block(scene,"WalkableGrass",Vector3.new(width+30,0.5,depth+30),CFrame.new(center-Vector3.yAxis*0.25),if brick then GREEN_A else GRASS,true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	local xe,xc=T.CheckerAxis(width+30,14)
	local ze,zc=T.CheckerAxis(depth+30,14)
	local grid={NX=14,NZ=14,XEdges=xe,ZEdges=ze,XCell=xc,ZCell=zc,GreenA=GREEN_A,GreenB=GREEN_B}
	if brick then
		floor.Transparency=1;floor.CastShadow=false
		local tiles=T.Folder(scene,"GrassTiles")
		for i=1,14 do for j=1,14 do
			local a,b,c,d=xe[i],xe[i+1],ze[j],ze[j+1]
			T.Block(tiles,"GrassTile",Vector3.new(b-a,0.07,d-c),
				CFrame.new(center+Vector3.new((a+b)/2,0.035,(c+d)/2)),T.CheckerColor(i,j,grid),false,"Ground")
		end end
	else T.CartoonGrass(floor) end
	local terraces=T.Folder(scene,"CandybarkPerimeterTerraces")
	local profiles={}
	local function shelf(name,height,outline,bottom)
		local m=Instance.new("Model");m.Name=name;m.Parent=terraces
		Kit.PolygonLayer(m,"Rock",outline,center,bottom,height-0.42,EARTH,true)
		Kit.PolygonLayer(m,"Grass",outline,center,height-0.42,height,if brick then GREEN_A else GRASS,true)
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
	-- Asymmetric ledges and a filled rear corner, no repeat pond.
	shelf("WestShelf",2.2,{{-67,-49},{-57,-44},{-54,24},{-60,40},{-67,40}},-0.10)
	shelf("WestUpper",4.4,{{-66,-34},{-61,-30},{-59,-5},{-61,18},{-66,23}},2.2)
	shelf("WestRear",2.2,{{-67,40},{-60,40},{-20,55},{-20,62},{-67,62}},-0.10)
	shelf("EastShelf",2.2,{{55,-38},{62,-52},{67,-47},{67,31},{57,28}},-0.10)
	shelf("EastUpper",4.4,{{62,-28},{66,-30},{66,18},{61,23}},2.2)
	shelf("EastRear",2.2,{{31,53},{54,48},{67,53},{67,62},{28,62}},-0.10)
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
	local route=Kit.CurvedTrail(scene,"CandybarkTrailCollision",start,finish,pathWidth,center.Y+0.15,0.20,amplitude,PATH,Enum.Material.Plastic,false)
	for _,p in ipairs(route:GetDescendants()) do if p:IsA("BasePart") then
		T.Surfaces(p,nil);T.Mark(p,p.CanCollide)
		if brick then p[if p.CFrame.RightVector.Y>0 then "RightSurface" else "LeftSurface"]=Enum.SurfaceType.Studs end
	end end
	local trailY=0.15
	if not brick then
		local mesh,reason=Trail.Create(scene,"CandybarkTexturedTrail",start,finish,pathWidth,center.Y+0.15,0.20,amplitude,
			{Color=PATH,Seed=20261210,FacetSize=5.5,Pattern="WornGoldenSand",VisualLift=0.035})
		if mesh then
			for _,p in ipairs(route:GetDescendants()) do if p:IsA("BasePart") then p.Transparency=1;p.CastShadow=false end end
			trailY=0.185;scene:SetAttribute("TrailStatus","BakedMesh")
		else warn("[CandybarkStudy] Trail fallback: "..tostring(reason));scene:SetAttribute("TrailStatus","NativeFallback") end
	else
		local wear=Kit.CurvedTrail(scene,"CandybarkWornCenter",start,finish,6.2,center.Y+0.174,0.018,amplitude,PATH:Lerp(EARTH,0.20),Enum.Material.Plastic,false)
		for _,p in ipairs(wear:GetDescendants()) do if p:IsA("BasePart") then
			T.Surfaces(p,nil);p[if p.CFrame.RightVector.Y>0 then "RightSurface" else "LeftSurface"]=Enum.SurfaceType.Studs
			T.Mark(p,false);p.CastShadow=false
		end end
		scene:SetAttribute("TrailStatus","NativeStuddedWearBand")
	end
	local trees=T.Folder(scene,"CandybarkTrees")
	local cache={}
	local count=0
	local occupied={}
	local function reserve(px,pz,r) table.insert(occupied,{X=px,Z=pz,R=r}) end
	local sites={{-37,-40,1.04},{-18,-24,0.94},{-43,-8,1.12},{-25,12,1.0},{-39,37,1.14},
		{29,-40,1.0},{44,-16,1.12},{21,-5,0.96},{37,15,1.05},{24,39,1.12}}
	for i,site in ipairs(sites) do
		if candybarkTree(trees,center+Vector3.new(site[1],0.08,site[2]),i,brick,site[3],cache) then count+=1 end
		reserve(site[1],site[2],6.8*site[3])
	end
	Chamfer.DestroyCache(cache)
	scene:SetAttribute("TreeCount",#sites)
	scene:SetAttribute("ChamferedTreeCount",count)
	scene:SetAttribute("ChamferedTreeStatus",if count==#sites then "Ready" else "PartialFallback")
	local dressing=T.Folder(scene,"CandybarkDressing")
	local rng=Random.new(20261210)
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
	place("FallenCandy",8,2.8,false,function(pos,yaw,i) fallenCandy(dressing,pos,0.95+(i%3)*0.16,brick,yaw,i) end)
	place("CandyFlowers",16,1.1,false,function(pos,yaw,i) candyFlower(dressing,pos,yaw,i) end)
	place("CandybarkBush",16,3,false,function(pos,yaw,i)
		local bush=Kit.Bush(dressing,pos,yaw,1.2,if i%2==0 then 2 else 1,if i%4==0 then CANDY[2][2] elseif i%4==1 then CANDY[1][2] else LEAF)
		if brick then T.BrickBush(bush) end
	end)
	place("CandybarkRock",20,1.7,false,function(pos,yaw,i)
		local rock=Kit.Rock04(dressing,pos,yaw,0.82,rockNames[(i-1)%3+1],if i%3==0 then Color3.fromRGB(191,144,184) else Color3.fromRGB(159,142,151))
		if brick then T.BrickRock(rock) end
	end)
	place("CandybarkTerraceGrass",18,0.9,true,function(pos,yaw,i) Kit.GrassTuft(dressing,pos,yaw,1.1,LEAF,TURF,0.8+(i%4)*0.22) end)
	place("CandybarkTerraceFlowers",9,1.0,true,function(pos,yaw,i) Kit.Flower(dressing,pos,if i%2==0 then GOLD else Color3.fromRGB(240,132,103),1.2,LEAF) end)
	place("CandybarkGrass",32,0.8,false,function(pos,yaw,i) Kit.GrassTuft(dressing,pos,yaw,1,LEAF,TURF,0.75+(i%5)*0.23) end)
	place("CandybarkFlowers",27,1,false,function(pos,yaw,i)
		local colors={GOLD,Color3.fromRGB(255,158,181),CREAM,Color3.fromRGB(195,139,234),Color3.fromRGB(123,224,218)}
		for j=1,3 do local a=yaw+j*2.399;Kit.Flower(dressing,pos+Vector3.new(math.cos(a)*0.43,0,math.sin(a)*0.43),colors[(i-1)%#colors+1],0.9,LEAF) end
	end)
	local pebbles=T.Folder(dressing,"CandybarkTrailPebbles")
	for i=1,75 do
		local t=rng:NextNumber(0.10,0.90)
		local offset=rng:NextNumber(-6.6,6.6)
		local py=if brick and math.abs(offset)<3.1 then 0.174 else trailY
		local p=center+Vector3.new(Kit.TrailOffset(t,amplitude)+offset,py+0.02,-z-15+(2*z+30)*t)
		Kit.Rock04(pebbles,p,rng:NextNumber(0,math.pi*2),rng:NextNumber(1.15,2.4),({"path_pebble_a","path_pebble_b","path_pebble_c"})[(i-1)%3+1])
	end
	clean(dressing,brick,false)
	local backdrop=T.Folder(scene,"CandybarkBackdrop")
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
