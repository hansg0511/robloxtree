-- Studio-only Sapwood environment study. Polygon footprints derived from the
-- approved stepped preview, adjusted to keep existing tree and Guardian routes clear.
-- Horizontal triangular prisms reconstruct the stepped geometry without external mesh
-- asset dependencies. This is a traversal/appearance prototype, not final imported art.
local SapwoodTerrainStudy = {}

-- Keep the lighter palette and use the earlier Dev Gallery cartoon grass
-- texture over a clean SmoothPlastic base; realistic native Grass was rejected.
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

	-- Small, asymmetrical roadside vignettes. Keep the existing tree pockets,
	-- flowers and approved in-trail pebble distribution unchanged.
	local roadside = Instance.new("Folder")
	roadside.Name = "TrailsideDetails"
	roadside:SetAttribute("WorldLayoutOwned",true)
	roadside.Parent = folder
	local edgeRandom = Random.new(90374)
	local edgePlaced = {}
	local function edgeClear(x,z,radius)
		if z-radius < -46 or z+radius > 52 then return false end
		local trailX=Kit.TrailOffset((z+54)/117,6.5)
		-- Conservative extra margin for the curve's local slope.
		if math.abs(x-trailX)<10.15+radius then return false end
		if surfaceHeight(x,z)~=0 or surfaceHeight(x+radius,z)~=0
			or surfaceHeight(x-radius,z)~=0 or surfaceHeight(x,z+radius)~=0
			or surfaceHeight(x,z-radius)~=0 then return false end
		local pos=origin+Vector3.new(x,0,z)
		for _,tree in ipairs(configuration.Trees) do
			local d=pos-tree.Position
			if Vector2.new(d.X,d.Z).Magnitude<5.5+radius then return false end
		end
		local sign=configuration.Sign and configuration.Sign.Position
		if sign and Vector2.new(pos.X-sign.X,pos.Z-sign.Z).Magnitude<6+radius then return false end
		local point=Vector2.new(x,z)
		for _,v in ipairs(placed) do
			-- Earlier tree-side bush placement reserves its original radius.
			-- Give those larger shrubs additional room.
			if (point-v.Point).Magnitude<radius+v.Radius+1.25 then return false end
		end
		for _,v in ipairs(edgePlaced) do
			if (point-v.Point).Magnitude<radius+v.Radius+0.2 then return false end
		end
		return true
	end
	local function edgeReserve(x,z,radius)
		table.insert(edgePlaced,{Point=Vector2.new(x,z),Radius=radius})
	end
	local function edgePosition(x,z)
		return origin+Vector3.new(x,0.015,z)
	end
	local function fallenLog(x,z,yaw)
		-- Decorative deadwood, not a harvestable resource or physics object.
		local model=Instance.new("Model")
		model.Name="FallenSapwoodLog"
		model:SetAttribute("WorldLayoutOwned",true)
		model:SetAttribute("ForestKitAsset","FallenLog")
		model.Parent=roadside
		local frame=CFrame.new(edgePosition(x,z))*CFrame.Angles(0,yaw,0)
		local function piece(name,size,offset,color,shape)
			local part=Kit.DecorativePart(model,name,size,frame*CFrame.new(offset),color)
			part.Material=Enum.Material.Plastic
			if shape then part.Shape=shape end
			return part
		end
		piece("Bark",Vector3.new(5.2,1.15,1.15),Vector3.new(0,0.57,0),Color3.fromRGB(127,84,48))
		piece("BarkRidge",Vector3.new(4.2,0.09,0.16),Vector3.new(-0.25,1.16,-0.24),Color3.fromRGB(166,116,66))
		piece("BarkRidge",Vector3.new(3.5,0.14,0.09),Vector3.new(0.35,0.76,0.60),Color3.fromRGB(99,66,39))
		for _,side in ipairs({-1,1}) do
			piece("EndWood",Vector3.new(0.07,1.04,1.04),Vector3.new(side*2.62,0.57,0),Color3.fromRGB(211,175,120),Enum.PartType.Cylinder)
			piece("GrowthRing",Vector3.new(0.04,0.72,0.72),Vector3.new(side*2.67,0.57,0),Color3.fromRGB(154,112,68),Enum.PartType.Cylinder)
			piece("Heartwood",Vector3.new(0.04,0.43,0.43),Vector3.new(side*2.70,0.57,0),Color3.fromRGB(221,188,136),Enum.PartType.Cylinder)
		end
		piece("BrokenBranch",Vector3.new(0.37,0.65,0.40),Vector3.new(0.92,1.27,0.13),Color3.fromRGB(114,74,43))
	end

	-- Uneven longitudinal gaps and mixed pocket compositions, not a border.
	-- z, side, distance from trail center, primary prop.
	local edgeAnchors={
		{-39,-1,14.0,"Bush"},
		{-32,-1,11.8,"Stone"},
		{-15,1,14.1,"Log"},
		{-7,1,12.1,"Flower"},
		{9,-1,14.2,"Bush"},
		{28,1,13.4,"Stone"},
		{33,1,14.5,"Bush"},
		{46,-1,11.8,"Flower"},
	}
	local edgeCount,deadwoodCount=0,0
	for index,anchor in ipairs(edgeAnchors) do
		local az,side,dist,kind=table.unpack(anchor)
		local radius=if kind=="Bush" then 2.9 elseif kind=="Log" then 3.0 elseif kind=="Stone" then 1.15 else 0.55
		for attempt=1,9 do
			local z=az+edgeRandom:NextNumber(-1.6,1.6)
			local x=Kit.TrailOffset((z+54)/117,6.5)+side*(dist+edgeRandom:NextNumber(-0.5,1.6))
			if edgeClear(x,z,radius) then
				local pos=edgePosition(x,z)
				if kind=="Bush" then
					Kit.Bush(roadside,pos,edgeRandom:NextNumber(0,math.pi*2),1.38,index%2+1,bushColors[index%#bushColors+1])
				elseif kind=="Log" then
					fallenLog(x,z,math.pi/2+edgeRandom:NextNumber(-0.22,0.22))
					deadwoodCount+=1
				elseif kind=="Stone" then
					Kit.Rock04(roadside,pos,edgeRandom:NextNumber(0,math.pi*2),0.95,"ground_rock_b")
				else
					flower(roadside,pos,FLOWER_COLORS[index%#FLOWER_COLORS+1],1.05)
				end
				edgeReserve(x,z,radius)
				edgeCount+=1
				-- A few uneven companion flowers, grass blades or pebbles.
				for j=1,edgeRandom:NextInteger(2,5) do
					local angle=edgeRandom:NextNumber(0,math.pi*2)
					local d=radius+edgeRandom:NextNumber(0.45,1.35)
					local px,pz=x+math.cos(angle)*d,z+math.sin(angle)*d
					if edgeClear(px,pz,0.45) then
						local gp=edgePosition(px,pz)
						local roll=edgeRandom:NextNumber()
						if roll<0.48 then
							flower(roadside,gp,FLOWER_COLORS[edgeRandom:NextInteger(1,#FLOWER_COLORS)],edgeRandom:NextNumber(0.85,1.16))
						elseif roll<0.78 then
							tuft(roadside,gp,angle,edgeRandom:NextNumber(0.8,1.05))
						else
							Kit.Rock04(roadside,gp,angle,edgeRandom:NextNumber(1.2,2.0),"path_pebble_b")
						end
						edgeReserve(px,pz,0.45)
					end
				end
				break
			end
		end
	end
	-- The older reusable kit still creates legacy SmoothPlastic parts.
	-- Apply the new matte material rule only to these new roadside assets,
	-- preserving the previously approved scenery outside this folder.
	for _,part in ipairs(roadside:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Material=Enum.Material.Plastic
			part.Reflectance=0
		end
	end
	roadside:SetAttribute("PocketsPlaced",edgeCount)
	roadside:SetAttribute("FallenLogsPlaced",deadwoodCount)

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
	ground.Material = Enum.Material.SmoothPlastic
	applyCartoonTexture(ground, Enum.NormalId.Top)
	ground:SetAttribute("SapwoodSurfaceTreatment", "CartoonGrassTexture")
	ground:SetAttribute("SapwoodGrassTextureId", CARTOON_TEXTURE)
	folder.Parent = forestFolder
	return folder
end

return SapwoodTerrainStudy
