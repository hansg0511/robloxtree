-- Studio-only walkable connector between successive brick forest studies.
-- Uses real route endpoint metadata, not teleport or gameplay gate logic.
local Connection={}
local GREEN_A=Color3.fromRGB(124,211,55)
local GREEN_B=Color3.fromRGB(136,221,66)
local DIRT_A=Color3.fromRGB(218,177,86)
local DIRT_B=Color3.fromRGB(206,183,125)
local SOIL=Color3.fromRGB(157,113,77)
local TURF=Color3.fromRGB(123,207,64)
local FACES={"TopSurface","BottomSurface","LeftSurface","RightSurface","FrontSurface","BackSurface"}
local function part(parent,name,size,position,color,style,visible)
	local p=Instance.new("Part")
	p.Name=name;p.Size=size;p.Position=position;p.Color=color
	p.Material=Enum.Material.Plastic;p.Reflectance=0
	p.Anchored=true;p.CollisionGroup="Default";p.CanCollide=true;p.CanTouch=false;p.CanQuery=true
	for _,face in ipairs(FACES) do
		p[face]=if style=="Wall" or (style=="Top" and face=="TopSurface") then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	end
	if not visible then p.Transparency=1;p.CastShadow=false end
	p:SetAttribute("DevOnly",true);p:SetAttribute("NonHarvestable",true)
	p.Parent=parent
	return p
end

function Connection.Build(parent,fromScene,toScene)
	local a=fromScene:GetAttribute("RouteExitPosition")
	local b=toScene:GetAttribute("RouteEntryPosition")
	local aw=fromScene:GetAttribute("RouteWidth")
	local bw=toScene:GetAttribute("RouteWidth")
	local fromFloor=fromScene:FindFirstChild("WalkableGrass",true)
	local toFloor=toScene:FindFirstChild("WalkableGrass",true)
	local safety=toScene:FindFirstChild("GallerySafetyCollision")
	local front=safety and safety:FindFirstChild("Front")
	assert(typeof(a)=="Vector3" and typeof(b)=="Vector3" and type(aw)=="number" and type(bw)=="number","Missing route endpoints")
	assert(fromFloor and toFloor and front and front:IsA("BasePart"),"Missing route floors or entrance safety barrier")
	assert(math.abs(a.X-b.X)<0.01 and b.Z>a.Z+4,"Brick route endpoints must run north in sequence")
	local x=a.X
	local floorY=fromFloor.Position.Y+fromFloor.Size.Y/2
	assert(math.abs(floorY-(toFloor.Position.Y+toFloor.Size.Y/2))<0.02,"Gallery floor heights differ")
	local near=fromFloor.Position.Z+fromFloor.Size.Z/2
	local far=toFloor.Position.Z-toFloor.Size.Z/2
	-- Bamboo's route stops two studs before its floor ends; the new
	-- connector overlaps that short shoulder without a walkable gap.
	assert(far>near and near-a.Z>=-0.1 and near-a.Z<=3 and b.Z>=far-0.1 and b.Z-far<=3,"Invalid connector floor boundaries")
	local corridor=Instance.new("Model")
	corridor.Name=if toScene.Name=="StuddedBambooForest" then "BrickSapwoodToBamboo" elseif toScene.Name=="StuddedOakForest" then "BrickBambooToOak" else "BrickOakToCandybark"
	corridor:SetAttribute("DevOnly",true)
	corridor:SetAttribute("NonHarvestable",true)
	local replacements={}
	local fromSafety=fromScene:FindFirstChild("GallerySafetyCollision")
	local rear=fromSafety and fromSafety:FindFirstChild("Rear")
	local ok,err=pcall(function()
		local halfWidth=12
		local length=far-near
		local floor=part(corridor,"WalkableConnector",Vector3.new(24,0.5,length),Vector3.new(x,floorY-0.25,(near+far)/2),GREEN_A,nil,false)
		floor:SetAttribute("WalkableUtilitySurface",true)
		-- Studded grass shoulders. The dirt route covers the center, and
		-- the grass ends exactly at the existing forest floor boundaries.
		local count=math.max(1,math.ceil(length/10))
		for i=1,count do
			for _,sign in ipairs({-1,1}) do
				local segment=length/count
				local color=if (i+(if sign<0 then 0 else 1))%2==0 then GREEN_A else GREEN_B
				if toScene.Name=="StuddedCandybarkForest" then
					color=color:Lerp(if (i+(if sign<0 then 0 else 1))%2==0 then Color3.fromRGB(109,220,141) else Color3.fromRGB(126,231,156),(i-0.5)/count)
				end
				part(corridor,"GrassShoulder",Vector3.new(12,0.07,segment),
					Vector3.new(x+sign*6,floorY+0.035,near+(i-0.5)*segment),color,"Top",true)
			end
		end
		-- Gentle width and colour transition from 18-stud Sapwood to
		-- 14-stud Bamboo. Native aligned rectangles avoid rotated studs.
		local pathLength=b.Z-a.Z
		local sections=math.max(3,math.ceil(pathLength/5))
		for i=1,sections do
			local t=(i-0.5)/sections
			local w=math.round(aw+(bw-aw)*t)
			local top=a.Y+(b.Y-a.Y)*t
			part(corridor,"DirtConnection",Vector3.new(w,0.25,pathLength/sections),
				Vector3.new(x,top-0.125,a.Z+t*pathLength),DIRT_A:Lerp(DIRT_B,t),"Top",true)
		end
		-- Short matching earthen sides prevent falling off the connecting
		-- corridor and visually join the two perimeter openings.
		for _,sign in ipairs({-1,1}) do
			local wallX=x+sign*(halfWidth+1.5)
			part(corridor,"EarthWall",Vector3.new(3,10,length),Vector3.new(wallX,floorY+5,(near+far)/2),SOIL,"Wall",true)
			part(corridor,"GrassWallCap",Vector3.new(3.15,1.25,length),Vector3.new(wallX,floorY+10.625,(near+far)/2),TURF,"Top",true)
			part(corridor,"SideSafety",Vector3.new(1,64,length),Vector3.new(x+sign*12.5,floorY+31,(near+far)/2),SOIL,nil,false)
		end
		-- Replace only Bamboo's front blocker with two flank blockers,
		-- leaving exactly the 24-stud corridor opening. Keep the original
		-- until both replacements and connector have been constructed.
		local half=front.Size.X/2
		local span=half-halfWidth
		assert(span>0,"Entrance blocker is narrower than the connection")
		for _,sign in ipairs({-1,1}) do
			local p=front:Clone()
			p.Name=if sign<0 then "FrontWest" else "FrontEast"
			p.Size=Vector3.new(span,front.Size.Y,front.Size.Z)
			p.Position=front.Position+Vector3.new(sign*(halfWidth+span/2),0,0)
			table.insert(replacements,{Part=p,Parent=safety})
		end
		-- Bamboo has a rear blocker across its entire floor. Split it
		-- transactionally too, only after the onward corridor is built.
		if rear and rear:IsA("BasePart") then
			local rearSpan=rear.Size.X/2-halfWidth
			assert(rearSpan>0,"Exit blocker narrower than connection")
			for _,sign in ipairs({-1,1}) do
				local p=rear:Clone()
				p.Name=if sign<0 then "RearWest" else "RearEast"
				p.Size=Vector3.new(rearSpan,rear.Size.Y,rear.Size.Z)
				p.Position=rear.Position+Vector3.new(sign*(halfWidth+rearSpan/2),0,0)
				table.insert(replacements,{Part=p,Parent=fromSafety})
			end
		end
		corridor.Parent=parent
		for _,entry in ipairs(replacements) do entry.Part.Parent=entry.Parent end
		front:Destroy()
		if rear then rear:Destroy() end
	end)
	if not ok then
		corridor:Destroy()
		for _,entry in ipairs(replacements) do entry.Part:Destroy() end
		error(err,2)
	end
	corridor:SetAttribute("BuildStatus","Ready")
	corridor:SetAttribute("RouteStart",a)
	corridor:SetAttribute("RouteEnd",b)
	fromScene:SetAttribute("ConnectedNextForest",toScene.Name)
	toScene:SetAttribute("ConnectedPreviousForest",fromScene.Name)
	local parts=0
	for _,p in ipairs(corridor:GetDescendants()) do if p:IsA("BasePart") then parts+=1 end end
	return corridor,#corridor:GetDescendants()+1,parts
end
return Connection
