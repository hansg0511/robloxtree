-- Reusable, source-owned World 1 art building blocks. No Dev Gallery model
-- cloning or Toolbox dependency for these shapes/props. The approved cartoon
-- surface texture uses a known asset URI (optional local sample tiling).
-- Geometry remains identical to the approved Sapwood Studio study.
local ForestBuildingKit = {}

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

-- Adapt the original tools/terrain_kit/generate_kit.py grass silhouette:
-- five short radial, outward-leaning, tapered leaves rather than the three
-- broad upright Gallery wedges. Native thin triangle prisms keep it source-owned.
local function tuft(parent, position, yaw, scale, shade, highlight)
	local heights = {0.83, 1.12, 0.70, 0.98, 0.78}
	local widths = {0.25, 0.29, 0.21, 0.27, 0.23}
	local leans = {0.36, 0.26, 0.43, 0.32, 0.40}
	for i = 1, 5 do
		local angle = yaw + (i - 1) * 2.4
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local sideways = Vector3.new(-direction.Z, 0, direction.X)
		local root = position + direction * (0.12 + (i % 3) * 0.055) * scale
		local halfWidth = widths[i] * scale * 0.5
		local tip = root + (direction * leans[i] + Vector3.new(0, heights[i], 0)) * scale
		-- Keep the blade rooted at ground level, with a sharp tip and a
		-- slightly varied green tone. No thick rectangular wedge profiles.
		local color = shade:Lerp(highlight, (i % 3) * 0.18)
		trianglePrism(parent, "KitGrassBlade" .. i,
			root - sideways * halfWidth, root + sideways * halfWidth, tip,
			0.075 * scale, color, false)
	end
end

local FLOWER_COLORS = {
	Color3.fromRGB(244, 187, 63), Color3.fromRGB(231, 126, 103),
	Color3.fromRGB(250, 239, 198), Color3.fromRGB(178, 144, 207),
}

local function flower(parent, position, color, scale, stemColor)
	prop(parent, "Stem", Vector3.new(0.13, 0.55, 0.13) * scale,
		CFrame.new(position + Vector3.new(0, 0.275 * scale, 0)), stemColor)
	for i = 0, 3 do
		local a = math.pi * i / 2
		local frame = CFrame.new(position + Vector3.new(math.cos(a) * 0.27, 0.58, math.sin(a) * 0.27) * scale)
			* CFrame.Angles(0, a, 0)
		prop(parent, "Petal", Vector3.new(0.46, 0.20, 0.34) * scale, frame, color, "WedgePart")
	end
	prop(parent, "FlowerHeart", Vector3.new(0.23, 0.20, 0.23) * scale,
		CFrame.new(position + Vector3.new(0, 0.69 * scale, 0)), FLOWER_COLORS[1])
end


-- Low rounded stones complement the faceted rocks; visual only.
function ForestBuildingKit.RoundedPebbles(parent, position, yaw, scale)
	local frame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	local stones = {
		{0, 0, 1.05, 0.58, 0.84, Color3.fromRGB(143, 151, 151)},
		{0.76, 0.36, 0.68, 0.39, 0.58, Color3.fromRGB(167, 169, 159)},
		{-0.61, 0.46, 0.55, 0.31, 0.46, Color3.fromRGB(121, 135, 139)},
	}
	for i, stone in ipairs(stones) do
		local x,z,w,h,d,color = table.unpack(stone)
		local p = prop(parent, "RoundedPebble" .. i, Vector3.new(w,h,d) * scale,
			frame * CFrame.new(x * scale, h * scale * 0.40, z * scale)
				* CFrame.Angles(0, i * 0.6, 0), color)
		p.Shape = Enum.PartType.Ball
		p:SetAttribute("ForestKitAsset", "RoundedPebble")
	end
end

-- Larger rounded boulders share the pebble silhouette and muted stone palette.
-- Sink the base slightly so the stones sit naturally on a grass cap.
function ForestBuildingKit.RoundedBoulder(parent, position, yaw, scale)
	local frame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	local stones = {
		{0, 0, 3.8, 2.5, 2.9, Color3.fromRGB(134, 143, 144)},
		{1.65, 0.50, 1.85, 1.12, 1.55, Color3.fromRGB(160, 166, 162)},
		{-1.55, 0.80, 1.25, 0.80, 1.10, Color3.fromRGB(118, 131, 135)},
	}
	for i, stone in ipairs(stones) do
		local x,z,w,h,d,color = table.unpack(stone)
		local p = prop(parent, "RoundedBoulder" .. i, Vector3.new(w,h,d) * scale,
			frame * CFrame.new(x * scale, h * scale * 0.40, z * scale)
				* CFrame.Angles(0, i * 0.48, 0), color)
		p.Shape = Enum.PartType.Ball
		p:SetAttribute("ForestKitAsset", "RoundedBoulder")
	end
end

-- Gentle two-bend meander, with straight tangents at the ends.
-- Positive distance is along the route; displacement is across it.
function ForestBuildingKit.TrailOffset(t, amplitude)
	t = math.clamp(t, 0, 1)
	return amplitude * math.sin(2 * math.pi * t) * math.sin(math.pi * t)
end

-- A continuous ribbon of exact shared-edge triangles avoids overlapping
-- tile surfaces and gaps on corners. Keep collision and landing queries.
function ForestBuildingKit.CurvedTrail(parent, name, startPosition, endPosition, width, topY, thickness, amplitude, color, material)
	local delta = Vector3.new(endPosition.X-startPosition.X, 0, endPosition.Z-startPosition.Z)
	local length = delta.Magnitude
	assert(length > 0 and width > 0 and thickness > 0, "Invalid trail dimensions")
	local forward = delta.Unit
	local across = Vector3.new(forward.Z, 0, -forward.X)
	local y = topY - thickness / 2
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("WorldLayoutOwned", true)
	local count = math.max(2, math.ceil(length / 2.5))
	local previousLeft, previousRight
	for i = 0, count do
		local t = i / count
		local offset = ForestBuildingKit.TrailOffset(t, amplitude)
		local derivative = amplitude * (2 * math.pi * math.cos(2*math.pi*t)*math.sin(math.pi*t)
			+ math.pi * math.sin(2*math.pi*t)*math.cos(math.pi*t)) / length
		local tangent = (forward + across * derivative).Unit
		local normal = Vector3.new(tangent.Z, 0, -tangent.X)
		local center = Vector3.new(startPosition.X,y,startPosition.Z) + forward * (t * length) + across * offset
		local left = center - normal * width * 0.5
		local right = center + normal * width * 0.5
		if previousLeft and previousRight then
			trianglePrism(model, "Trail" .. i .. "L", previousLeft, previousRight, left, thickness, color, true)
			trianglePrism(model, "Trail" .. i .. "R", previousRight, right, left, thickness, color, true)
		end
		previousLeft, previousRight = left, right
	end
	for _, part in ipairs(model:GetChildren()) do
		part.Material = material
		part:SetAttribute("HarvestLandingSurface", true)
		part:SetAttribute("Route", "Forests1To5")
	end
	model.Parent = parent
	return model
end

ForestBuildingKit.ApplyCartoonTexture = applyCartoonTexture
ForestBuildingKit.CartoonTextureId = CARTOON_TEXTURE
ForestBuildingKit.PolygonLayer = layer
ForestBuildingKit.FacetedRock = detailRock
ForestBuildingKit.DecorativePart = prop
ForestBuildingKit.GrassTuft = tuft
ForestBuildingKit.Flower = flower
ForestBuildingKit.FlowerColors = table.freeze(FLOWER_COLORS)
return table.freeze(ForestBuildingKit)
