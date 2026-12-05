-- Studio-only Sapwood environment study. Polygon footprints derived from the
-- approved stepped preview, adjusted to keep existing tree and Guardian routes clear.
-- Horizontal triangular prisms reconstruct the stepped geometry without external mesh
-- asset dependencies. This is a traversal/appearance prototype, not final imported art.
local SapwoodTerrainStudy = {}

-- Keep the lighter palette and use the earlier Dev Gallery cartoon grass
-- texture over a matte Sand base; realistic native Grass was rejected.
local GRASS = Color3.fromRGB(151, 203, 126)
local LEDGE_GRASS = Color3.fromRGB(144, 195, 116)
local HIGH_GRASS = Color3.fromRGB(155, 205, 132)
local GRASS_SHADE = Color3.fromRGB(124, 176, 104)
local GRASS_LIGHT = Color3.fromRGB(178, 218, 135)
local ROCK = Color3.fromRGB(149, 101, 66)
local CAP = 0.42
local Kit = require(script.Parent.ForestBuildingKit)
local Layout = require(script.Parent.WorldLayoutConfiguration)
local CARTOON_TEXTURE = Kit.CartoonTextureId
local applyCartoonTexture = Kit.ApplyCartoonTexture
local layer = Kit.PolygonLayer
local FLOWER_COLORS = Kit.FlowerColors

-- Local coordinates measured from Forest1 GroundCenter. All outlines are convex.
-- Side tiers extend outward, never into the existing tree clearances. Keep the
-- central 18-stud corridor open at both ends and all scenery south of the gate.
local PLATFORMS = {
	{ "WestLower", 2.2, { {-69,-47},{-60,-49},{-56,-43},{-56,32},{-60,43},{-70,43},{-73,32},{-73,-34} } },
	{ "WestUpper", 4.4, { {-74,-28},{-65,-29},{-64,-22},{-64,18},{-67,25},{-75,25},{-78,17},{-78,-20} } },
	{ "EastLower", 2.2, { {56,-43},{60,-49},{69,-47},{73,-34},{73,30},{70,43},{60,43},{56,32} } },
	{ "EastUpper", 4.4, { {64,-19},{67,-25},{75,-25},{78,-17},{78,17},{75,28},{65,29},{64,23} } },
	{ "RearWestLower", 2.2, { {-54,42},{-23,42},{-15,47},{-15,59},{-55,59},{-62,52} } },
	{ "RearWestUpper", 4.4, { {-54,51},{-26,51},{-20,55},{-20,63},{-53,63},{-59,59} } },
	{ "RearEastLower", 2.2, { {15,47},{23,42},{54,42},{62,52},{55,59},{15,59} } },
	{ "RearEastUpper", 4.4, { {20,55},{26,51},{54,51},{59,59},{53,63},{20,63} } },
	{ "FrontWestLanding", 1.7, { {-70,-54},{-58,-54},{-56,-50},{-57,-43},{-70,-42},{-74,-47} } },
	{ "FrontEastLanding", 1.7, { {56,-50},{58,-54},{70,-54},{74,-47},{70,-42},{57,-43} } },
	{ "BackWestCorner", 4.4, { {-73,35},{-66,34},{-61,40},{-61,51},{-67,57},{-76,52},{-78,43} } },
	{ "BackEastCorner", 4.4, { {61,40},{66,34},{73,35},{78,43},{76,52},{67,57},{61,51} } },
}

local function platform(parent, origin, spec)
	local name, height, outline = spec[1], spec[2], spec[3]
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("WorldLayoutOwned", true)
	model:SetAttribute("StepTop", height)
	model.Parent = parent
	-- Both body and cap are solid and queryable. Bodies extend into the support
	-- slab rather than floating. The two levels overlap intentionally in plan.
	-- Upper tiers may extend beyond the lower footprints; every body reaches
	-- the support slab so no outside portion floats.
	local bottom = -0.10
	layer(model, "Rock", outline, origin, bottom, height - CAP, ROCK, true)
	layer(model, "Grass", outline, origin, height - CAP, height,
		if height > 3 then HIGH_GRASS else LEDGE_GRASS, true)
end

-- Keep our own source-built grass tufts, not cloned Gallery or Toolbox grass.
local function tuft(parent, position, yaw, scale)
	Kit.GrassTuft(parent, position, yaw, scale, GRASS_SHADE, GRASS_LIGHT)
end

local function flower(parent, position, color, scale)
	Kit.Flower(parent, position, color, scale, GRASS_SHADE)
end

-- Use the polygon outlines to locate the highest grass cap at a given point.
-- Raycasts against unparented staging geometry would not be reliable.
local function contains(outline, x, z)
	local inside = false
	local j = #outline
	for i, a in ipairs(outline) do
		local b = outline[j]
		if (a[2] > z) ~= (b[2] > z)
			and x < (b[1] - a[1]) * (z - a[2]) / (b[2] - a[2]) + a[1] then
			inside = not inside
		end
		j = i
	end
	return inside
end

local function surfaceHeight(x, z)
	local height = 0
	for _, spec in ipairs(PLATFORMS) do
		if contains(spec[3], x, z) then height = math.max(height, spec[2]) end
	end
	return height
end

local function decorate(parent, origin, configuration)
	local folder = Instance.new("Folder")
	folder.Name = "MeadowDetails"
	folder:SetAttribute("WorldLayoutOwned", true)
	folder.Parent = parent
	local random = Random.new(110230)
	local function clear(x, z, y)
		if math.abs(z) > 61 or math.abs(x) > 75 then return false end
		-- Match the curved CorridorA route (local Z -54 through +63).
		-- The existing 18-stud trail gets at least three studs of prop clearance.
		local trailX = Kit.TrailOffset((z + 54) / 117, 6.5)
		if math.abs(x) < 12 or math.abs(x - trailX) < 12.5 then return false end
		local p = origin + Vector3.new(x, y, z)
		for _, tree in ipairs(configuration.Trees) do
			local delta = p - tree.Position
			if Vector2.new(delta.X, delta.Z).Magnitude < 7.5 then return false end
		end
		local sign = configuration.Sign and configuration.Sign.Position
		if sign and Vector2.new(p.X - sign.X, p.Z - sign.Z).Magnitude < 6 then return false end
		-- Keep decorations out of the existing rock clusters.
		for _, rock in ipairs({{-71,-20},{71,19},{-49,57},{49,57},{-70,45},{70,45},{-64,-49},{64,-49}}) do
			if Vector2.new(x - rock[1], z - rock[2]).Magnitude < 4.5 then return false end
		end
		return true
	end
	-- Sparse grouped details, concentrated at the corners and outside the chop
	-- area. Some small meadow pockets interrupt the otherwise uniform floor.
	local anchors = {
		{-51,-44},{-20,-42},{18,-44},{51,-38},
		{-51,-15},{-17,-17},{17,-20},{50,-7},
		{-51,28},{-20,30},{20,26},{51,24},
		{-42,36},{-22,37},{23,37},{43,38},
		{-60,-36},{-60,-8},{-60,18},{-60,36},
		{60,-36},{60,-8},{60,18},{60,36},
		{-69,-10},{69,-10},{-35,47},{35,47},
		{-30,57},{30,57},{-67,-43},{67,-43},
	}
	local count = 0
	for index, anchor in ipairs(anchors) do
		for i = 1, 5 do
			local x = anchor[1] + random:NextNumber(-2.2, 2.2)
			local z = anchor[2] + random:NextNumber(-2.2, 2.2)
			local y = surfaceHeight(x, z)
			-- Ensure all blades have the same supporting tier, not an edge.
			if clear(x, z, y) and (y > 0 or (math.abs(x) < 77 and math.abs(z) < 62))
				and surfaceHeight(x + 0.7,z) == y and surfaceHeight(x - 0.7,z) == y
				and surfaceHeight(x,z + 0.7) == y and surfaceHeight(x,z - 0.7) == y then
				local position = origin + Vector3.new(x, y + 0.02, z)
				if i <= 3 then
					tuft(folder, position, random:NextNumber(0, math.pi * 2), random:NextNumber(0.75, 1.12))
				else
					flower(folder, position, FLOWER_COLORS[(index + i) % #FLOWER_COLORS + 1],
						random:NextNumber(0.85, 1.25))
				end
				count += 1
			end
		end
	end
	folder:SetAttribute("VegetationClustersPlaced", count)
	-- A separate placement pass preserves the already-approved vegetation seed.
	-- Keep mixed rounded stones near edges and on optional landings.
	local pebbles = Instance.new("Folder")
	pebbles.Name = "FlatPebbles"
	pebbles.Parent = folder
	local pebbleCount = 0
	for i, point in ipairs({
		{-53,-34},{53,-30},{-52,25},{52,28},{-31,38},{32,40},
		{-60,-30},{60,-28},{-60,12},{60,14},{-35,54},{35,54},
		{-69,-7},{69,-8},{-63,-47},{63,-47},
	}) do
		local x,z = point[1],point[2]
		local y = surfaceHeight(x,z)
		if clear(x,z,y) and surfaceHeight(x-1.2,z) == y and surfaceHeight(x+1.2,z) == y
			and surfaceHeight(x,z-1.2) == y and surfaceHeight(x,z+1.2) == y then
			local pos = origin + Vector3.new(x,y,z)
			if i % 3 == 0 then
				-- Retain a few of the original flat rocks.
				Kit.FacetedRock(pebbles, origin, "FlatPebble" .. i,x,z,y,
					0.56,0.43,0.30,Color3.fromRGB(143,151,151))
			else
				Kit.Rock04(pebbles,pos,math.rad(i*73),1.0 + (i%3)*0.14,
					if i%2==0 then "ground_rock_a" else "ground_rock_b")
			end
			Kit.Rock04(pebbles,pos+Vector3.new(1.65,0,0.85),
				math.rad(i*129),2.5,"path_pebble_b")
			pebbleCount += 1
		end
	end
	pebbles:SetAttribute("ClustersPlaced", pebbleCount)

	-- Tree-side pockets use a separate seed, preserving the approved perimeter
	-- placement exactly. Leave the trunk and an open approach for harvesting.
	local pockets = Instance.new("Folder")
	pockets.Name = "TreeSideDetails"
	pockets:SetAttribute("WorldLayoutOwned", true)
	pockets.Parent = folder
	local detailRandom = Random.new(617204)
	local placed = {}
	local bushColors = {Color3.fromRGB(78,148,72),Color3.fromRGB(91,162,79),Color3.fromRGB(105,168,83)}
	local function safe(x,z,radius)
		if math.abs(x)+radius>55 or z-radius < -51 or z+radius > 38 then return false end
		local trailX = Kit.TrailOffset((z+54)/117,6.5)
		if math.abs(x-trailX)<11.5+radius then return false end
		if surfaceHeight(x,z)~=0 or surfaceHeight(x+radius,z)~=0 or surfaceHeight(x-radius,z)~=0
			or surfaceHeight(x,z+radius)~=0 or surfaceHeight(x,z-radius)~=0 then return false end
		local pos = origin+Vector3.new(x,0,z)
		for _,tree in ipairs(configuration.Trees) do
			local d=pos-tree.Position
			if Vector2.new(d.X,d.Z).Magnitude<3.9+radius then return false end
		end
		local sign=configuration.Sign and configuration.Sign.Position
		if sign and Vector2.new(pos.X-sign.X,pos.Z-sign.Z).Magnitude<6+radius then return false end
		for _,v in ipairs(placed) do
			if (Vector2.new(x,z)-v.Point).Magnitude<radius+v.Radius+0.35 then return false end
		end
		return true
	end
	local function reserve(x,z,radius)
		table.insert(placed,{Point=Vector2.new(x,z),Radius=radius})
	end
	local bushCount, pocketCount=0,0
	for index,tree in ipairs(configuration.Trees) do
		local localTree=tree.Position-origin
		local phase=detailRandom:NextNumber(0,math.pi*2)
		local found=false
		for attempt=0,11 do
			local angle=phase+attempt*2.39996
			local distance=detailRandom:NextNumber(5.5,7.5)
			local x,z=localTree.X+math.cos(angle)*distance,localTree.Z+math.sin(angle)*distance
			local wantsBush=index%3~=0
			local scale=detailRandom:NextNumber(0.78,1.12)
			local radius=if wantsBush then 2.05*scale else 1.15
			if safe(x,z,radius) then
				local pos=origin+Vector3.new(x,0.01,z)
				if wantsBush then
					Kit.Bush(pockets,pos,angle,scale*1.65,index%2+1,bushColors[index%#bushColors+1])
					bushCount+=1
				else
					Kit.Rock04(pockets,pos,angle,0.62,"ground_rock_b")
				end
				reserve(x,z,radius)
				pocketCount+=1
				-- A few loose blades/flowers flank the main prop, not a full
				-- ring around the trunk. Keep the opposite side clear.
				for j=1,4 do
					local a=angle+j*1.7
					local dist=radius+detailRandom:NextNumber(0.55,1.35)
					local gx,gz=x+math.cos(a)*dist,z+math.sin(a)*dist
					if safe(gx,gz,0.55) then
						local gp=origin+Vector3.new(gx,0.02,gz)
						if j%3==0 then
							flower(pockets,gp,FLOWER_COLORS[(index+j)%#FLOWER_COLORS+1],detailRandom:NextNumber(0.85,1.2))
						else
							tuft(pockets,gp,a,detailRandom:NextNumber(0.85,1.15))
						end
						reserve(gx,gz,0.55)
					end
				end
				found=true
				break
			end
		end
		-- Tight tree arrangements still get a small foliage accent.
		if not found then
			for attempt=0,11 do
				local a=phase+attempt*2.39996
				local x,z=localTree.X+math.cos(a)*5.2,localTree.Z+math.sin(a)*5.2
				if safe(x,z,0.55) then
					tuft(pockets,origin+Vector3.new(x,0.02,z),a,1)
					reserve(x,z,0.55)
					pocketCount+=1
					break
				end
			end
		end
	end
	-- A handful of shrubs also frame the rear meadow, away from the route.
	for index,point in ipairs({{-40,32},{37,30},{-21,34},{25,33}}) do
		local x,z=point[1],point[2]
		if safe(x,z,2.2) and clear(x,z,0) then
			Kit.Bush(pockets,origin+Vector3.new(x,0.01,z),index*1.8,1.73,index%2+1,bushColors[index%#bushColors+1])
			reserve(x,z,2.2)
			bushCount+=1
		end
	end
	pockets:SetAttribute("TreePocketsPlaced",pocketCount)
	pockets:SetAttribute("BushesPlaced",bushCount)
	-- Larger, readable, uneven stones on the curved trail. No collidable
	-- decorations; keep their height low relative to their footprints.
	local trailStones = Instance.new("Folder")
	trailStones.Name = "TrailPebbles"
	trailStones.Parent = folder
	local scatter = Random.new(41201)
	local names = {"path_pebble_a","path_pebble_b","path_pebble_c"}
	-- Uneven, naturally clustered chips across the whole path, not a border
	-- or regular row. Keep long empty stretches and vary cluster density.
	local trailStoneColors = {Color3.fromRGB(143,151,151),Color3.fromRGB(167,169,159),Color3.fromRGB(130,139,145)}
	local sandChipColors = {Color3.fromRGB(217,180,108),Color3.fromRGB(233,201,137)}
	local placedTrailStones = {}
	local pebbleCountOnTrail = 0
	local topY = Layout.PATH_SURFACE_Y+Layout.STUDIO_SAPWOOD_PATH_RISE+Layout.STUDIO_SAPWOOD_PATH_VISUAL_LIFT
	local z = -43 + scatter:NextNumber(0,5)
	while z<52 do
		local centerX = Kit.TrailOffset((z+54)/117,6.5)
		local offset = scatter:NextNumber(-6.0,6.0)
		-- Some pockets are in the worn middle, some off-center. No edge bias.
		if scatter:NextNumber()<0.45 then offset*=0.45 end
		local x = centerX + offset
		local spread = scatter:NextNumber(0.8,2.3)
		local count = scatter:NextInteger(2,5)
		if scatter:NextNumber()<0.25 then count=1 end
		for j = 1, count do
			local yaw = scatter:NextNumber(0,math.pi*2)
			local scale = scatter:NextNumber(1.15,2.65)
			if j==1 and scatter:NextNumber()<0.32 then
				scale = scatter:NextNumber(3.1,4.0)
			end
			local variant = scatter:NextInteger(1,#names)
			local radius = ({0.30,0.23,0.16})[variant]*scale
			local colors = if scatter:NextNumber()<0.22 then sandChipColors else trailStoneColors
			local color = colors[scatter:NextInteger(1,#colors)]
			for attempt = 1, 12 do
				local angle = scatter:NextNumber(0,math.pi*2)
				local distance = math.sqrt(scatter:NextNumber())*spread
				local px = x+math.cos(angle)*distance
				local pz = z+math.sin(angle)*distance*1.35
				local trailCenter = Kit.TrailOffset((pz+54)/117,6.5)
				local point = Vector2.new(px,pz)
				local free = pz>-49 and pz<56 and math.abs(px-trailCenter)+radius<7.7
				for _,stone in ipairs(placedTrailStones) do
					if (point-stone.Point).Magnitude<radius+stone.Radius+0.12 then
						free=false
						break
					end
				end
				if free then
					Kit.Rock04(trailStones,Vector3.new(origin.X+px,topY+0.02,origin.Z+pz),
						yaw,scale,names[variant],color)
					table.insert(placedTrailStones,{Point=point,Radius=radius})
					pebbleCountOnTrail+=1
					break
				end
			end
		end
		-- Deliberately alternate tight pockets and larger empty gaps randomly.
		z+=if scatter:NextNumber()<0.68 then scatter:NextNumber(2.5,6.5) else scatter:NextNumber(9,16)
	end
	trailStones:SetAttribute("PebblesPlaced",pebbleCountOnTrail)

	-- Frame the actual sand/grass seam, not a second row in the meadow.
	-- Independent RNG: no changes to the approved in-path pebble scatter.
	local roadside=Instance.new("Folder")
	roadside.Name="TrailsideDetails"
	roadside:SetAttribute("WorldLayoutOwned",true)
	roadside.Parent=folder
	local edgeRandom=Random.new(90374)
	local edgePlaced={}
	local function slope(t)
		return 6.5*(2*math.pi*math.cos(2*math.pi*t)*math.sin(math.pi*t)
			+math.pi*math.sin(2*math.pi*t)*math.cos(math.pi*t))/117
	end
	local function boundary(t,side)
		local d=slope(t)
		local n=math.sqrt(1+d*d)
		return Kit.TrailOffset(t,6.5)+side*9/n,-54+117*t-side*9*d/n
	end
	local function edgeX(z,side)
		-- Invert the same normal-offset ribbon used by ContinuousDirtTrail.
		local lo,hi=0,1
		for _=1,16 do
			local t=(lo+hi)/2
			local _,bz=boundary(t,side)
			if bz<z then lo=t else hi=t end
		end
		local x=boundary((lo+hi)/2,side)
		return x
	end
	local function edgeClear(x,z,radius,side,minGap)
		if z-radius < -48 or z+radius > 54 then return false end
		if side*(x-edgeX(z,side))<minGap then return false end
		if surfaceHeight(x,z)~=0 or surfaceHeight(x+radius,z)~=0
			or surfaceHeight(x-radius,z)~=0 or surfaceHeight(x,z+radius)~=0
			or surfaceHeight(x,z-radius)~=0 then return false end
		local pos=origin+Vector3.new(x,0,z)
		for _,tree in ipairs(configuration.Trees) do
			local d=pos-tree.Position
			if Vector2.new(d.X,d.Z).Magnitude<4.3+radius then return false end
		end
		local sign=configuration.Sign and configuration.Sign.Position
		if sign and Vector2.new(pos.X-sign.X,pos.Z-sign.Z).Magnitude<6+radius then return false end
		local point=Vector2.new(x,z)
		for _,v in ipairs(placed) do
			if (point-v.Point).Magnitude<radius+v.Radius+1.0 then return false end
		end
		for _,v in ipairs(edgePlaced) do
			if (point-v.Point).Magnitude<radius+v.Radius+0.10 then return false end
		end
		return true
	end
	local function reserveEdge(x,z,radius)
		table.insert(edgePlaced,{Point=Vector2.new(x,z),Radius=radius})
	end
	local function edgePosition(x,z)
		return origin+Vector3.new(x,0.015,z)
	end

	-- Place the two previously approved gallery models as larger deadwood,
	-- aligned roughly along the route. Ground their visible geometry and
	-- bring the inward edge up against the path; no generic substitute.
	local deadwoodCount=0
	local galleryModule=script.Parent.Parent:FindFirstChild("DevGallery")
	local showcase=galleryModule and galleryModule:FindFirstChild("ForestAssetSelectionShowcase")
	local galleryOk,gallery=pcall(function()
		return require(assert(showcase,"Dev Gallery showcase unavailable"))
	end)
	local function logBounds(model)
		local minX,minZ,maxX,maxZ=math.huge,math.huge,-math.huge,-math.huge
		for _,part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency<1 then
				local cf,sz=part.CFrame,part.Size
				local hx=(math.abs(cf.RightVector.X)*sz.X+math.abs(cf.UpVector.X)*sz.Y+math.abs(cf.LookVector.X)*sz.Z)/2
				local hz=(math.abs(cf.RightVector.Z)*sz.X+math.abs(cf.UpVector.Z)*sz.Y+math.abs(cf.LookVector.Z)*sz.Z)/2
				minX=math.min(minX,part.Position.X-origin.X-hx)
				maxX=math.max(maxX,part.Position.X-origin.X+hx)
				minZ=math.min(minZ,part.Position.Z-origin.Z-hz)
				maxZ=math.max(maxZ,part.Position.Z-origin.Z+hz)
			end
		end
		return minX,minZ,maxX,maxZ
	end
	if galleryOk then
		for _,spec in ipairs({
			{"Individual_LowPolyLog","11312714034",-15,1,10.5},
			{"Synty_Log","6933438443",38,-1,9.5},
		}) do
			local name,id,baseZ,side,length=table.unpack(spec)
			for attempt=1,5 do
				local z=baseZ+(attempt-1)*(if attempt%2==0 then -2 else 2)
				local x=edgeX(z,side)+side*2
				local yaw=math.atan(slope((z+54)/117))+edgeRandom:NextNumber(-0.12,0.12)
				local model,status=gallery.CloneApprovedFallenLog(roadside,name,id,edgePosition(x,z),length,yaw)
				if not model then
					warn("Sapwood fallen log unavailable: "..tostring(status))
					break
				end
				local minX,minZ,maxX,maxZ=logBounds(model)
				local inner=if side==1 then minX else maxX
				local shift=0
				for step=0,8 do
					local pz=minZ+(maxZ-minZ)*step/8
					shift=math.max(shift,side*(edgeX(pz,side)-inner)+0.08)
				end
				model:PivotTo(model:GetPivot()+Vector3.new(side*shift,0,0))
				x=(minX+maxX)/2+side*shift
				z=(minZ+maxZ)/2
				local radius=math.sqrt(((maxX-minX)/2)^2+((maxZ-minZ)/2)^2)
				if edgeClear(x,z,radius,side,0) then
					reserveEdge(x,z,radius)
					deadwoodCount+=1
					break
				end
				model:Destroy()
			end
		end
	else
		warn("Sapwood approved fallen logs unavailable: "..tostring(gallery))
	end

	-- Vary pocket size and leave gaps. Keep the stones near the seam, but
	-- let grass spread naturally outward into the meadow.
	local edgeAnchors={
		{-40,-1,"Bush"},{-36,-1,"Grass"},{-29,1,"Stone"},
		{-25,1,"Flower"},{-7,-1,"Grass"},{-3,-1,"Flower"},
		{5,1,"Bush"},{17,-1,"Stone"},{19,-1,"Grass"},
		{29,1,"Flower"},{32,1,"Bush"},{47,1,"Grass"},
	}
	local edgeCount=0
	-- Keep the old accent placements stable while deferring grass placement.
	-- The old grass reservations are removed before the new rock/grass pass.
	local grassRequests={}
	local function placeAccent(z,side,kind,scale,angle,extraOffset)
		local radius=if kind=="Bush" then 2.05*scale elseif kind=="Stone" then 0.85*scale else 0.45*scale
		local offset=if kind=="Bush" then radius*0.77 elseif kind=="Stone" then radius*0.45 else 0.12
		local x=edgeX(z,side)+side*(offset+edgeRandom:NextNumber(0,0.34)+(extraOffset or 0))
		if not edgeClear(x,z,radius,side,0) then return false end
		local pos=edgePosition(x,z)
		if kind=="Bush" then
			Kit.Bush(roadside,pos,angle,scale,edgeRandom:NextInteger(1,2),bushColors[edgeRandom:NextInteger(1,#bushColors)])
		elseif kind=="Stone" then
			Kit.Rock04(roadside,pos,angle,scale,"ground_rock_b")
		elseif kind=="Pebble" then
			Kit.Rock04(roadside,pos,angle,scale*2.8,"path_pebble_b")
		elseif kind=="Flower" then
			flower(roadside,pos,FLOWER_COLORS[edgeRandom:NextInteger(1,#FLOWER_COLORS)],scale)
		else
			table.insert(grassRequests,{Z=z,Side=side,Scale=scale,Yaw=angle})
			table.insert(edgePlaced,{Point=Vector2.new(x,z),Radius=radius,DeferredGrass=true})
			return true
		end
		reserveEdge(x,z,radius)
		return true
	end
	for _,anchor in ipairs(edgeAnchors) do
		local az,side,kind=table.unpack(anchor)
		local scale=if kind=="Bush" then edgeRandom:NextNumber(1.40,1.65) else edgeRandom:NextNumber(0.85,1.20)
		for _=1,8 do
			local z=az+edgeRandom:NextNumber(-2.4,2.4)
			if placeAccent(z,side,kind,scale,edgeRandom:NextNumber(0,math.pi*2)) then
				edgeCount+=1
				for j=1,edgeRandom:NextInteger(3,6) do
					local roll=edgeRandom:NextNumber()
					local companion=if roll<0.52 then "Grass" elseif roll<0.77 then "Flower" else "Pebble"
					local dz=edgeRandom:NextNumber(-4.2,4.2)
					placeAccent(z+dz,side,companion,edgeRandom:NextNumber(0.85,1.30),edgeRandom:NextNumber(0,math.pi*2))
				end
				break
			end
		end
	end
	-- Preserve the previous grass request distribution as a starting point,
	-- then release those seam reservations so actual boulders get first choice.
	for _,side in ipairs({-1,1}) do
		local z=-44+edgeRandom:NextNumber(0,5)
		while z<49 do
			local n=edgeRandom:NextInteger(2,4)
			for _=1,n do
				placeAccent(z+edgeRandom:NextNumber(-1.8,1.8),side,"Grass",
					edgeRandom:NextNumber(0.9,1.35),edgeRandom:NextNumber(0,math.pi*2))
			end
			z+=edgeRandom:NextNumber(5,13)
		end
	end
	for i=#edgePlaced,1,-1 do
		if edgePlaced[i].DeferredGrass then table.remove(edgePlaced,i) end
	end

	-- Broad, grounded, angular slabs: reuse the approved low-profile
	-- meadow rock shapes, not the upright or rounded boulder silhouettes.
	-- Shape-specific scale ranges retain roughly 4-6 studs of width with
	-- 0.5-1.3 studs of height. Radii come from the actual Kit 04b vertices.
	local boulderRandom=Random.new(90376)
	local boulderSpecs={
		{"sculpted_flat_a",2.75,1.00,1.22},
		{"ground_rock_a",2.10,1.20,1.48},
		{"sculpted_flat_b",1.98,1.15,1.42},
		{"ground_rock_b",1.55,1.42,1.75},
	}
	local boulderAnchors={
		{-43,1},{-30,-1},{-17,-1},{-2,1},
		{10,-1},{21,1},{34,-1},{46,1},
	}
	local bigRockCount=0
	local grassPockets={}
	-- Keep grass on the meadow side, taking the curved boundary into
	-- account. Rocks deliberately use a separate partial-overlap rule.
	local function outsideTrail(x,z,radius,side)
		for i=0,15 do
			local angle=i*math.pi/8
			local px=x+math.cos(angle)*radius
			local pz=z+math.sin(angle)*radius
			if side*(px-edgeX(pz,side))<0.04 then return false end
		end
		return true
	end
	for index,anchor in ipairs(boulderAnchors) do
		local az,side=table.unpack(anchor)
		local spec=boulderSpecs[(index-1)%#boulderSpecs+1]
		local scale=boulderRandom:NextNumber(spec[3],spec[4])
		local radius=spec[2]*scale
		for attempt=1,28 do
			local z=az+boulderRandom:NextNumber(-5.8,5.8)
			local yaw=boulderRandom:NextNumber(0,math.pi*2)
			local seam=edgeX(z,side)
			local clearance=0
			for _,v in ipairs(Kit.Rock04FootprintOffsets(spec[1],yaw,scale)) do
				clearance=math.max(clearance,side*(edgeX(z+v.Y,side)-seam-v.X))
			end
			-- Most of the new flat rocks intrude 0.45-0.95 studs into the
			-- sand. Leave a couple just beside the seam for variation.
			local overlap=if index%4==0 then -boulderRandom:NextNumber(0.1,0.45)
				else boulderRandom:NextNumber(0.45,0.95)
			local x=seam+side*math.max(0.35,clearance-overlap)
			if edgeClear(x,z,radius,side,0) then
				Kit.Rock04(roadside,edgePosition(x,z),yaw,scale,spec[1])
				reserveEdge(x,z,radius)
				table.insert(grassPockets,{Z=z,Side=side,Radius=radius})
				bigRockCount+=1
				break
			end
		end
	end
	roadside:SetAttribute("LargeEdgeRocksPlaced",bigRockCount)

	-- Reserve grass before scattering the remaining tiny chips. Mix clumps
	-- touching the boundary with patches extending farther into the meadow.
	local grassRandom=Random.new(90377)
	local grassCount,nearGrassCount=0,0
	local function tryGrass(z,side,scale,yaw,near)
		local radius=0.76*scale
		local seam=edgeX(z,side)
		local clearance=radius
		for i=0,15 do
			local a=i*math.pi/8
			local dx,dz=math.cos(a)*radius,math.sin(a)*radius
			clearance=math.max(clearance,side*(edgeX(z+dz,side)-seam-dx))
		end
		local distance=if near then clearance+grassRandom:NextNumber(0.06,0.32)
			else grassRandom:NextNumber(2.3,7.5)
		local x=seam+side*distance
		if not edgeClear(x,z,radius,side,0) or not outsideTrail(x,z,radius,side) then return false end
		Kit.RoadsideGrassTuft(roadside,edgePosition(x,z),yaw,scale,GRASS_SHADE,GRASS_LIGHT)
		reserveEdge(x,z,radius)
		grassCount+=1
		if near then nearGrassCount+=1 end
		return true
	end
	for index,request in ipairs(grassRequests) do
		local near=index%2==1
		for attempt=1,14 do
			local z=request.Z+grassRandom:NextNumber(-3.1,3.1)
			if tryGrass(z,request.Side,request.Scale,request.Yaw,near) then break end
		end
	end
	-- Around larger rocks, mix close-to-sand grass and outward companion
	-- clumps rather than forming a second parallel line.
	for _,pocket in ipairs(grassPockets) do
		local target=grassRandom:NextInteger(3,6)
		local accepted=0
		for attempt=1,28 do
			if accepted>=target then break end
			local z=pocket.Z+grassRandom:NextNumber(-5.0,5.0)
			local scale=grassRandom:NextNumber(0.72,1.25)
			local near=accepted%2==0
			if tryGrass(z,pocket.Side,scale,grassRandom:NextNumber(0,math.pi*2),near) then
				accepted+=1
			end
		end
	end
	roadside:SetAttribute("MeadowEdgeGrassPlaced",grassCount)
	roadside:SetAttribute("NearSeamGrassPlaced",nearGrassCount)

	-- Extra pebble pockets hug the seam; use the same clearance checks
	-- and leave the existing plant and in-trail placements untouched.
	local extraPebbles=0
	for _,side in ipairs({-1,1}) do
		local z=-44+edgeRandom:NextNumber(0,6)
		while z<49 do
			local target=edgeRandom:NextInteger(1,2)
			local accepted=0
			for _=1,14 do
				if accepted>=target then break end
				local pz=z+edgeRandom:NextNumber(-2.4,2.4)
				local scale=edgeRandom:NextNumber(0.95,1.25)
				if placeAccent(pz,side,"Pebble",scale,edgeRandom:NextNumber(0,math.pi*2),
					edgeRandom:NextNumber(0,0.85)) then
					accepted+=1
					extraPebbles+=1
				end
			end
			z+=edgeRandom:NextNumber(6,15)
		end
	end
	roadside:SetAttribute("ExtraEdgePebblesPlaced",extraPebbles)

	-- A second, independent seam scatter creates a mix of small chips and
	-- more visible rocks, without disturbing the previous accepted placements.
	-- Concentrate companions around a few larger rocks, never a stone border.
	local edgeStoneRandom=Random.new(90375)
	local additionalChips,additionalRocks=0,0
	local function tryEdgeStone(z,side,large,scale)
		local variant = if large then (if edgeStoneRandom:NextNumber()<0.5 then "ground_rock_a" else "ground_rock_b")
			else names[edgeStoneRandom:NextInteger(1,#names)]
		local radius=if large then 1.55*scale else 0.30*scale
		local offset=if large then radius*0.85+edgeStoneRandom:NextNumber(0,0.65)
			else edgeStoneRandom:NextNumber(0.12,1.65)
		local x=edgeX(z,side)+side*offset
		if not edgeClear(x,z,radius,side,0) then return false end
		-- A low rock may slightly overhang the sand, but its root stays on
		-- the meadow. Small chips remain grounded rather than floating.
		Kit.Rock04(roadside,edgePosition(x,z),edgeStoneRandom:NextNumber(0,math.pi*2),scale,variant)
		reserveEdge(x,z,radius)
		if large then additionalRocks+=1 else additionalChips+=1 end
		return true
	end
	for _,side in ipairs({-1,1}) do
		local z=-42+edgeStoneRandom:NextNumber(0,9)
		while z<48 do
			local target=edgeStoneRandom:NextInteger(1,3)
			local center=z
			if edgeStoneRandom:NextNumber()<0.56 then
				for _=1,10 do
					local pz=z+edgeStoneRandom:NextNumber(-2.6,2.6)
					if tryEdgeStone(pz,side,true,edgeStoneRandom:NextNumber(0.85,1.25)) then
						center=pz
						break
					end
				end
			end
			local accepted=0
			for _=1,20 do
				if accepted>=target then break end
				local pz=center+edgeStoneRandom:NextNumber(-3.8,3.8)
				if tryEdgeStone(pz,side,false,edgeStoneRandom:NextNumber(1.35,2.85)) then
					accepted+=1
				end
			end
			z+=edgeStoneRandom:NextNumber(7,17)
		end
	end
	roadside:SetAttribute("AdditionalSeamChipsPlaced",additionalChips)
	roadside:SetAttribute("AdditionalSeamRocksPlaced",additionalRocks)

	-- Only new roadside geometry is migrated; preserve approved meadow props.
	for _,part in ipairs(roadside:GetDescendants()) do
		if part:IsA("BasePart") then
			if part.Material==Enum.Material.SmoothPlastic then part.Material=Enum.Material.Plastic end
			part.Reflectance=0
		end
	end
	roadside:SetAttribute("PocketsPlaced",edgeCount)
	roadside:SetAttribute("FallenLogsPlaced",deadwoodCount)

	-- Dress the OUTER forest perimeter as well as the already approved
	-- trail edges. Independent seed; do not consume any existing scatter RNG.
	local perimeter=Instance.new("Folder")
	perimeter.Name="PerimeterVegetation"
	perimeter:SetAttribute("WorldLayoutOwned",true)
	perimeter.Parent=folder
	local perimeterRandom=Random.new(90378)
	local occupied={}
	-- Existing scenery is already assembled in the staging folder. Record
	-- its projected bounds so new bushes/grass do not bury approved props.
	for _,part in ipairs(folder:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency<1 then
			local localPos=part.Position-origin
			if math.abs(localPos.X)>25 or math.abs(localPos.Z)>38 then
				local cf,sz=part.CFrame,part.Size
				local hx=(math.abs(cf.RightVector.X)*sz.X+math.abs(cf.UpVector.X)*sz.Y+math.abs(cf.LookVector.X)*sz.Z)/2
				local hz=(math.abs(cf.RightVector.Z)*sz.X+math.abs(cf.UpVector.Z)*sz.Y+math.abs(cf.LookVector.Z)*sz.Z)/2
				local hy=(math.abs(cf.RightVector.Y)*sz.X+math.abs(cf.UpVector.Y)*sz.Y+math.abs(cf.LookVector.Y)*sz.Z)/2
				table.insert(occupied,{X=localPos.X,Z=localPos.Z,HX=hx,HZ=hz,Low=localPos.Y-hy,High=localPos.Y+hy})
			end
		end
	end
	local function perimeterClear(x,z,y,radius)
		if math.abs(x)+radius>77 or math.abs(z)+radius>62 then return false end
		if not clear(x,z,y) then return false end
		local trailX=Kit.TrailOffset((z+54)/117,6.5)
		if math.abs(x-trailX)<12.5+radius then return false end
		for i=0,15 do
			local a=i*math.pi/8
			if surfaceHeight(x+math.cos(a)*radius,z+math.sin(a)*radius)~=y then return false end
		end
		local pos=origin+Vector3.new(x,y,z)
		for _,tree in ipairs(configuration.Trees) do
			if Vector2.new(pos.X-tree.Position.X,pos.Z-tree.Position.Z).Magnitude<5.5+radius then return false end
		end
		local sign=configuration.Sign and configuration.Sign.Position
		if sign and Vector2.new(pos.X-sign.X,pos.Z-sign.Z).Magnitude<6+radius then return false end
		for _,v in ipairs(occupied) do
			if v.High>y+0.025 and v.Low<y+4 then
				local dx=math.max(0,math.abs(x-v.X)-v.HX)
				local dz=math.max(0,math.abs(z-v.Z)-v.HZ)
				if dx*dx+dz*dz<(radius+0.12)^2 then return false end
			end
		end
		return true
	end
	local function reservePerimeter(x,z,y,radius,height)
		table.insert(occupied,{X=x,Z=z,HX=radius,HZ=radius,Low=y,High=y+height})
	end

	-- One additional fallen log well away from the trail-side pair. Place
	-- the exact gallery asset on a flat meadow shoulder, with fallbacks
	-- to other perimeter sites if a tree or existing prop occupies it.
	local extraLogCount=0
	if galleryOk then
		for _,site in ipairs({{-36,-48},{43,27},{-43,32},{39,-47},{-52,8}}) do
			if extraLogCount>0 then break end
			for attempt=1,12 do
				local x=site[1]+perimeterRandom:NextNumber(-3,3)
				local z=site[2]+perimeterRandom:NextNumber(-3,3)
				local y=surfaceHeight(x,z)
				-- A 9-stud log needs enough space for its full footprint.
				if y==0 and perimeterClear(x,z,y,5.1) then
					local model,status=gallery.CloneApprovedFallenLog(perimeter,"Individual_LowPolyLog","11312714034",
						origin+Vector3.new(x,y+0.015,z),9.0,perimeterRandom:NextNumber(-0.85,0.85))
					if model then
						local minX,minZ,maxX,maxZ=logBounds(model)
						local cx,cz=(minX+maxX)/2,(minZ+maxZ)/2
						local radius=math.sqrt(((maxX-minX)/2)^2+((maxZ-minZ)/2)^2)
						if perimeterClear(cx,cz,y,radius) then
							reservePerimeter(cx,cz,y,radius,3)
							extraLogCount=1
							break
						end
						model:Destroy()
					else
						warn("Sapwood perimeter fallen log unavailable: "..tostring(status))
						break
					end
				end
			end
		end
	end

	-- Loose drifts along the foot of the cliffs, on ledges and rear/front
	-- shoulders. Keep gaps for optional climbing and exploration.
	local perimeterAnchors={
		{-51,-48},{-52,-27},{-53,-6},{-52,18},{-49,35},
		{51,-47},{52,-31},{52,-10},{52,12},{49,33},
		{-63,-40},{-66,-14},{-67,8},{-64,29},
		{63,-38},{66,-12},{67,12},{64,31},
		{-46,46},{-33,48},{-23,53},{24,53},{36,49},{47,46},
		{-38,-51},{-24,-52},{27,-51},{42,-51},
	}
	local newBushes,newGrass=0,0
	for index,site in ipairs(perimeterAnchors) do
		-- Alternate large and small pockets rather than building a hedge.
		local bx,bz=site[1],site[2]
		if index%4~=2 then
			for attempt=1,18 do
				local x=site[1]+perimeterRandom:NextNumber(-3.4,3.4)
				local z=site[2]+perimeterRandom:NextNumber(-3.4,3.4)
				local y=surfaceHeight(x,z)
				local scale=perimeterRandom:NextNumber(1.02,1.47)
				local radius=2.10*scale
				if perimeterClear(x,z,y,radius) then
					Kit.Bush(perimeter,origin+Vector3.new(x,y+0.015,z),
						perimeterRandom:NextNumber(0,math.pi*2),scale,index%2+1,
						bushColors[perimeterRandom:NextInteger(1,#bushColors)])
					reservePerimeter(x,z,y,radius,2.2*scale)
					newBushes+=1
					bx,bz=x,z
					break
				end
			end
		end
		local target=perimeterRandom:NextInteger(4,7)
		local accepted=0
		for attempt=1,30 do
			if accepted>=target then break end
			local x=bx+perimeterRandom:NextNumber(-5.8,5.8)
			local z=bz+perimeterRandom:NextNumber(-5.8,5.8)
			local y=surfaceHeight(x,z)
			local scale=perimeterRandom:NextNumber(0.75,1.25)
			local radius=0.76*scale
			if perimeterClear(x,z,y,radius) then
				Kit.RoadsideGrassTuft(perimeter,origin+Vector3.new(x,y+0.015,z),
					perimeterRandom:NextNumber(0,math.pi*2),scale,GRASS_SHADE,GRASS_LIGHT)
				reservePerimeter(x,z,y,radius,1.5*scale)
				newGrass+=1
				accepted+=1
			end
		end
	end
	for _,part in ipairs(perimeter:GetDescendants()) do
		if part:IsA("BasePart") then
			if part.Material==Enum.Material.SmoothPlastic then part.Material=Enum.Material.Plastic end
			part.Reflectance=0
		end
	end
	perimeter:SetAttribute("BushesPlaced",newBushes)
	perimeter:SetAttribute("GrassTuftsPlaced",newGrass)
	perimeter:SetAttribute("AdditionalFallenLogsPlaced",extraLogCount)

end

function SapwoodTerrainStudy.Create(forestFolder, ground, forestConfiguration)
	assert(forestConfiguration.ForestId == "Forest1", "Sapwood study is Forest1 only")
	assert(ground and ground:IsA("BasePart"), "Missing ForestGround")
	local center = forestConfiguration.GroundCenter
	local origin = Vector3.new(center.X, center.Y + forestConfiguration.GroundSize.Y / 2, center.Z)
	local folder = Instance.new("Folder")
	folder.Name = "SapwoodTerrainStudy"
	folder:SetAttribute("WorldLayoutOwned", true)
	folder:SetAttribute("BuildStatus", "StudioPrototype")
	local success, err = pcall(function()
		for _, spec in ipairs(PLATFORMS) do platform(folder, origin, spec) end
		for i, point in ipairs({
			{-71,-20,4.4}, {71,19,4.4}, {-49,57,4.4}, {49,57,4.4},
			{-70,45,4.4}, {70,45,4.4}, {-64,-49,1.7}, {64,-49,1.7},
		}) do
			local x,z,y = point[1],point[2],point[3]
			local position = origin + Vector3.new(x,y,z)
			local yaw = math.rad(i * 73)
			local variants = {"tall_rock_a","sculpted_flat_a","medium_rock_a","sculpted_flat_b",
				"tall_rock_b","medium_rock_b","ground_rock_a","ground_rock_b"}
			if i == 5 then
				Kit.SculptedRockCluster(folder, position, yaw, 0.58)
			else
				Kit.Rock04(folder,position,yaw,1.55,variants[i])
				local ox,oz = (if x<0 then 1 else -1)*2.8, 1.2
				if surfaceHeight(x+ox,z+oz)==y then
					Kit.Rock04(folder,origin+Vector3.new(x+ox,y,z+oz),yaw+0.7,0.85,
						if i%2==0 then "ground_rock_b" else "sculpted_flat_b")
				end
			end
		end
		decorate(folder, origin, forestConfiguration)
	end)
	if not success then
		folder:Destroy()
		return nil, tostring(err)
	end
	-- Keep the same harvest surface and Y elevation, but extend its visible
	-- grass skirt under the stepped scenery. No progression/interaction changes.
	ground.Size = Vector3.new(156, ground.Size.Y, 126)
	ground.Color = GRASS
	ground.Material = Enum.Material.Sand
	ground.Reflectance = 0
	applyCartoonTexture(ground, Enum.NormalId.Top)
	ground:SetAttribute("SapwoodSurfaceTreatment", "CartoonGrassTexture")
	ground:SetAttribute("SapwoodGrassTextureId", CARTOON_TEXTURE)
	folder.Parent = forestFolder
	return folder
end

return SapwoodTerrainStudy
