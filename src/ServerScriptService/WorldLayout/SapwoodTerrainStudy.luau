-- Studio-only Sapwood environment study. Polygon footprints derived from the
-- approved stepped preview, adjusted to keep existing tree and Guardian routes clear.
-- Horizontal triangular prisms reconstruct the stepped geometry without external mesh
-- asset dependencies. This is a traversal/appearance prototype, not final imported art.
local SapwoodTerrainStudy = {}

local GRASS = Color3.fromRGB(146, 199, 91)
local LEDGE_GRASS = Color3.fromRGB(141, 194, 88)
local HIGH_GRASS = Color3.fromRGB(137, 190, 84)
local ROCK = Color3.fromRGB(149, 101, 66)
local CAP = 0.42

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

local function makeWedge(parent, name, size, frame, color, collidable)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = frame
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = collidable
	p.CanTouch = false
	p.CanQuery = collidable
	p.CastShadow = true
	p:SetAttribute("WorldLayoutOwned", true)
	p:SetAttribute("SapwoodTerrainStudy", true)
	p.Parent = parent
	return p
end

-- A horizontal triangle is split into two right triangles along the altitude
-- to its longest edge. The local X (thickness) axis is vertical in world space.
local function trianglePrism(parent, name, a, b, c, thickness, color, collidable)
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Dot(ab) >= ac:Dot(ac) and ab:Dot(ab) >= bc:Dot(bc) then
		a, c = c, a
	elseif ac:Dot(ac) >= ab:Dot(ab) and ac:Dot(ac) >= bc:Dot(bc) then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 0.001 or bc.Magnitude < 0.001 then return end
	local right = cross.Unit
	local back = bc.Unit
	local up = bc:Cross(right).Unit
	local altitude = math.abs(ab:Dot(up))
	local first = math.abs(ab:Dot(back))
	local second = math.abs(ac:Dot(back))
	if altitude < 0.001 then return end
	if first > 0.001 then
		makeWedge(parent, name .. "A", Vector3.new(thickness, altitude, first),
			CFrame.fromMatrix((a + b) / 2, right, up, back), color, collidable)
	end
	if second > 0.001 then
		makeWedge(parent, name .. "B", Vector3.new(thickness, altitude, second),
			CFrame.fromMatrix((a + c) / 2, -right, up, -back), color, collidable)
	end
end

local function layer(parent, name, outline, origin, bottom, top, color, collidable)
	local thickness = top - bottom
	assert(thickness > 0, "Invalid terrain layer")
	local y = origin.Y + (bottom + top) / 2
	local points = {}
	local center = Vector3.zero
	for _, point in ipairs(outline) do
		local v = Vector3.new(origin.X + point[1], y, origin.Z + point[2])
		table.insert(points, v)
		center += v
	end
	center /= #points
	for i, point in ipairs(points) do
		trianglePrism(parent, name .. i, center, point, points[i % #points + 1], thickness, color, collidable)
	end
end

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

local function detailRock(parent, origin, name, x, z, y, width, depth, height, shade)
	-- Broad faceted silhouette, using two tapered polygon layers; decorative only.
	local function outline(scale)
		local points = {}
		for i = 0, 5 do
			local a = math.pi * 2 * i / 6 + 0.2
			table.insert(points, { x + math.cos(a) * width * scale, z + math.sin(a) * depth * scale })
		end
		return points
	end
	layer(parent, name .. "Base", outline(1), origin, y, y + height * 0.60, shade, false)
	layer(parent, name .. "Crown", outline(0.68), origin, y + height * 0.60, y + height, shade:Lerp(Color3.new(1,1,1), 0.13), false)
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
			detailRock(folder, origin, "CornerRock" .. i, x,z,y,2.0,1.6,1.65,Color3.fromRGB(130,139,145))
			detailRock(folder, origin, "SmallRock" .. i, x+1.8,z+1.0,y,0.9,0.75,0.8,Color3.fromRGB(150,155,158))
		end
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
	folder.Parent = forestFolder
	return folder
end

return SapwoodTerrainStudy
