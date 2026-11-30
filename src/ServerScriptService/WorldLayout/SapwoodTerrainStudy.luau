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
local CARTOON_TEXTURE = "rbxassetid://7209230195"
local MaterialService = game:GetService("MaterialService")

-- Same texture as the earlier controlled Dev Gallery Cartoony Grass tests.
-- Reuse the local sample's tiling if it exists, otherwise use the recorded URI.
-- The base and organic colour washes remain usable if the image cannot load.
local function applyCartoonTexture(part, face)
	local archive = MaterialService:FindFirstChild("TemporaryForestGrassComparisonArchive_20261114")
	local preview = archive and archive:FindFirstChild("GrassFloorPreview_Temporary")
	local sample = preview and preview:FindFirstChild("GrassSample_07")
	local source = sample and sample:FindFirstChild("Texture")
	local texture
	if source and source:IsA("Texture") and source.Texture == CARTOON_TEXTURE then
		texture = source:Clone()
	else
		texture = Instance.new("Texture")
		texture.Texture = CARTOON_TEXTURE
		texture.StudsPerTileU = 8
		texture.StudsPerTileV = 8
	end
	texture.Name = "SapwoodCartoonGrass"
	texture.Face = face
	-- Blend the cartoon pattern into the light ground instead of making
	-- the canopy and floor share the same saturated green.
	texture.Color3 = Color3.new(1, 1, 1)
	texture.Transparency = 0.30
	texture.Parent = part
end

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
	if collidable and string.sub(name, 1, 5) == "Grass" then
		-- The triangle prism's local X axis is vertical. Texture the upward
		-- triangular face, not the sloping or underside face.
		local face = if frame.RightVector.Y > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		applyCartoonTexture(p, face)
	end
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

-- Decorative vegetation borrows Forest A's three-blade sedge and angular
-- woodland blooms. All parts are noninteractive, including raycast filtering.
local function prop(parent, name, size, frame, color, className)
	local part = Instance.new(className or "Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("WorldLayoutOwned", true)
	part:SetAttribute("SapwoodTerrainStudy", true)
	part.Parent = parent
	return part
end

local function tuft(parent, position, yaw, scale)
	for i = 1, 3 do
		local offset = i - 2
		local frame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
			* CFrame.new(offset * 0.40 * scale, 0.55 * scale, offset * 0.12 * scale)
			* CFrame.Angles(0, math.rad(offset * 30), math.rad(offset * 7))
		prop(parent, "GrassBlade", Vector3.new(0.80, 1.15, 0.44) * scale,
			frame, if i == 3 then GRASS_LIGHT else GRASS_SHADE, "WedgePart")
	end
end

local FLOWER_COLORS = {
	Color3.fromRGB(244, 187, 63), Color3.fromRGB(231, 126, 103),
	Color3.fromRGB(250, 239, 198), Color3.fromRGB(178, 144, 207),
}

local function flower(parent, position, color, scale)
	prop(parent, "Stem", Vector3.new(0.13, 0.55, 0.13) * scale,
		CFrame.new(position + Vector3.new(0, 0.275 * scale, 0)), GRASS_SHADE)
	for i = 0, 3 do
		local a = math.pi * i / 2
		local frame = CFrame.new(position + Vector3.new(math.cos(a) * 0.27, 0.58, math.sin(a) * 0.27) * scale)
			* CFrame.Angles(0, a, 0)
		prop(parent, "Petal", Vector3.new(0.46, 0.20, 0.34) * scale, frame, color, "WedgePart")
	end
	prop(parent, "FlowerHeart", Vector3.new(0.23, 0.20, 0.23) * scale,
		CFrame.new(position + Vector3.new(0, 0.69 * scale, 0)), FLOWER_COLORS[1])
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
		if math.abs(x) < 12 or math.abs(z) > 61 or math.abs(x) > 75 then return false end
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
	-- Broad, softly contrasting lobes are borrowed from the gallery's
	-- Cartoon Simulator comparisons. They provide a no-asset fallback pattern
	-- and stay off the central route and raised platforms.
	for i, patch in ipairs({
		{-44,-37,13,8},{-37,-34,11,7},{46,-40,14,8},{38,-38,11,6},
		{-45,-13,12,8},{-35,-9,10,6},{44,-8,12,8},{35,-4,10,7},
		{-46,25,14,8},{-37,28,11,7},{45,27,13,8},{36,31,10,7},
		{-28,36,12,7},{28,36,12,7},{-18,-35,9,6},{18,15,9,6},
	}) do
		local x,z,w,d = table.unpack(patch)
		local color = if i % 3 == 0 then GRASS:Lerp(GRASS_LIGHT, 0.32)
			else GRASS:Lerp(GRASS_SHADE, 0.28)
		local p = prop(folder, "CartoonMeadowLobe" .. i, Vector3.new(w, 0.035, d),
			CFrame.new(origin + Vector3.new(x, 0.012 + (i % 5) * 0.001, z))
				* CFrame.Angles(0, math.rad((i * 19) % 45 - 22), 0), color)
		p.Shape = Enum.PartType.Ball
		p.CastShadow = false
		-- Keep these understated so they don't read as hard painted islands.
		p.Transparency = 0.62
	end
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
	ground:SetAttribute("SapwoodSurfaceTreatment", "CartoonGrassTextureAndOrganicPatches")
	ground:SetAttribute("SapwoodGrassTextureId", CARTOON_TEXTURE)
	folder.Parent = forestFolder
	return folder
end

return SapwoodTerrainStudy
