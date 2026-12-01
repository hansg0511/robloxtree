-- Gallery-only comparison of three mesa boundary profiles.
--
-- This keeps the approved Terrain and Border contours/profile language, while
-- using a fixed local seed to vary each run's size, height, yaw and placement.
-- The mixed sample uses a connected cluster graph, including multiple depth
-- positions at selected wall-longitudinal coordinates.
-- Gallery parts stay visual-only. Production collision is generated separately as
-- a filled vertical prism that follows each formation's exact base outline.
local MesaShapeShowcase = {}
local CliffBackdrop = require(script.Parent.CliffBackdrop)

local EPSILON = 1e-4
local TAU = math.pi * 2
local SIDE_PANEL_THICKNESS = 1.1
-- Thin production skins meet at their shared vertices rather than exposing
-- the thick panel edges. The original gallery sample remains untouched.
local PRODUCTION_PANEL_THICKNESS = 0.22
local LAYER_OVERLAP = 0.06
local CAP_OVERLAP = 0.08
local COLLISION_ENVELOPE_TOP_MARGIN = 10
local MIN_COLLISION_ENVELOPE_HEIGHT = 18

local ROCK_MATERIAL = Enum.Material.SmoothPlastic
local GRASS_MATERIAL = Enum.Material.SmoothPlastic
local ROCK_COLOR = Color3.fromRGB(101, 47, 32)
local GRASS_COLOR = Color3.fromRGB(70, 158, 54)

-- Keep Dev Gallery's approved original as a reference. Production cliffs
-- use a lighter, muted sandstone palette so they recede behind the meadow.
local PRODUCTION_ROCK_COLORS = {
	Color3.fromRGB(158, 108, 79),
	Color3.fromRGB(173, 123, 92),
	Color3.fromRGB(185, 135, 102),
}
local PRODUCTION_GRASS_COLOR = Color3.fromRGB(110, 175, 88)

local ROOT_NAME = "MesaBoundarySampleRuns"
local TERRAIN_NAME = "TerrainBoundarySample"
local FACETED_NAME = "FacetedBoundarySample"
local MIXED_NAME = "MixedBoundarySample"
local MIN_DEPTH_STAGGER_BY_NAME = {
	[ TERRAIN_NAME ] = 18,
	[ FACETED_NAME ] = 22,
	[ MIXED_NAME ] = 26,
}

local PAIR_CENTER_X = -460
local PAIR_CENTER_Z = -40
local PAIR_X_OFFSETS = { -240, 0, 240 }
local RUN_CENTER_Z = 0
local MAX_RUN_HALF_WIDTH = 42
local MAX_RUN_HALF_DEPTH = 123
local MIN_CORE_OVERLAP = 0.5
local FORMATION_COUNT = 9
local FORMATION_SPACING_Z = 21.5
local MIXED_FORMATION_COUNT = 16
local MIXED_STYLE_SEED = 161_803
local MIN_VISIBLE_WALL_LENGTH = 200

-- Bounds of the temporary gallery extension. These checks are intentionally
-- local to the candidate; they do not affect the live world layout service.
local GALLERY_FLOOR = {
	MinX = -960,
	MaxX = 0,
	MinZ = -180,
	MaxZ = 180,
}

-- The approved broad Terrain-like contour and irregular Border-like contour.
local TERRAIN_CONTOUR = {
	{ -0.90, -0.62 }, { -0.25, -1.00 }, { 0.61, -0.94 }, { 1.00, -0.44 },
	{ 0.92, 0.55 }, { 0.38, 0.98 }, { -0.54, 0.91 }, { -1.00, 0.28 },
}

local BORDER_CONTOUR = {
	{ 1.00, 0.16 }, { 0.77, 0.73 }, { 0.25, 1.00 }, { -0.34, 0.94 },
	{ -0.88, 0.62 }, { -1.00, -0.14 }, { -0.68, -0.84 }, { 0.02, -1.00 },
	{ 0.79, -0.72 }, { 1.00, -0.10 },
}

local BORDER_UPPER_VERTEX_SCALES = {
	1.02, 0.97, 1.04, 0.96, 1.02, 0.95, 1.01, 1.04, 0.95, 1.02,
}

local MAX_POSITION_JITTER_X = 0.6
local MAX_POSITION_JITTER_Z = 0.35
local MIN_RADIUS_SCALE = 0.93
local MAX_RADIUS_SCALE = 1.06
local MAX_YAW_DEGREES = 3.5
local MIN_LAYER_SCALE = 0.97
local CORE_HALF_X_SCALE = 0.50
local CORE_HALF_Z_SCALE = 0.75

local TERRAIN_CENTER_X_PATTERN = { -10, -6, -1, 5, 10, 7, 1, -6, -10 }
local FACETED_CENTER_X_PATTERN = { -12, -7, -2, 4, 12, 8, 2, -5, -12 }
local RADIUS_X_PATTERN = { 18, 21, 17, 22, 19, 16, 22, 18, 20 }
local RADIUS_Z_PATTERN = { 24.5, 23.5, 25, 24, 31.5, 23.5, 25, 24, 24.5 }
local HEIGHT_PATTERN = { 28, 35, 25, 39, 32, 27, 37, 30, 34 }

local MIXED_ANCHOR_CENTER_Z = { -81, -54, -27, 0, 27, 54, 81 }
local MIXED_ANCHOR_CENTER_X = { -9, -6, -3, 1, 8, 5, 2 }
local MIXED_ANCHOR_RADIUS_X = { 20, 21, 18.5, 22, 18.5, 20, 18.5 }
local MIXED_ANCHOR_RADIUS_Z = { 27.5, 29, 27, 33, 28, 29, 27.5 }
local MIXED_ANCHOR_HEIGHT = { 23, 37, 21, 47, 30, 24, 42 }
local MIXED_BRANCHES = {
	{ Anchor = 1, Name = "WestShoulder", Side = -1, RadiusX = 18, RadiusZ = 20, Height = 25 },
	{ Anchor = 4, Name = "EastShoulder", Side = 1, RadiusX = 18.5, RadiusZ = 21, Height = 34 },
	{ Anchor = 5, Name = "WestOutcrop", Side = 1, RadiusX = 18.5, RadiusZ = 19, Height = 26 },
}
local MIXED_BRANCH_OFFSET_X = 7.5
-- Local negative X faces the side-view camera; positive X recedes behind the
-- anchor spine. These paired tiers make foreground and background layers.
local MIXED_DEPTH_FORMATIONS = {
	{ Name = "NearMidShelf", CenterX = -18.3, CenterZ = -81, RadiusX = 17.5, RadiusZ = 21, Height = 28, TopScale = 0.80 },
	{ Name = "NearForegroundOutcrop", CenterX = -24.2, CenterZ = -81, RadiusX = 14.5, RadiusZ = 13, Height = 38, TopScale = 0.75 },
	{ Name = "FarMidShelf", CenterX = 14, CenterZ = 20, RadiusX = 20, RadiusZ = 23, Height = 62, TopScale = 0.80 },
	{ Name = "FarBackgroundOutcrop", CenterX = 20, CenterZ = 34, RadiusX = 13.5, RadiusZ = 18, Height = 70, TopScale = 0.775 },
	{ Name = "NearRidge54", CenterX = -2.5, CenterZ = 54, RadiusX = 16.5, RadiusZ = 17, Height = 34, TopScale = 0.775 },
	{ Name = "FarPillar54", CenterX = 12.5, CenterZ = 54, RadiusX = 16, RadiusZ = 18, Height = 43, TopScale = 0.80 },
}
-- Keep the mixed fill cores inside both approved irregular contours.
local MIXED_CORE_HALF_X_SCALE = 0.44
local MIXED_CORE_HALF_Z_SCALE = 0.78

local function makeControlWallConfigs(namePrefix, isFaceted, centerXPattern)
	local configs = table.create(FORMATION_COUNT)
	for index = 1, FORMATION_COUNT do
		local source = {
			Name = string.format("%sAnchor%02d", namePrefix, index),
			ProfileKind = if isFaceted then "Faceted" else "Terrain",
			CenterX = centerXPattern[index],
			CenterZ = (index - (FORMATION_COUNT + 1) * 0.5) * FORMATION_SPACING_Z,
			RadiusX = RADIUS_X_PATTERN[index],
			RadiusZ = RADIUS_Z_PATTERN[index],
			RotationDegrees = ({ -2.5, 1.5, 0, 2, -1.5, 1, -2, 2.5, -0.5 })[index],
			CapScale = if isFaceted then 1.16 + (index % 3) * 0.01 else 1.00 + (index % 2) * 0.01,
			CapThickness = if isFaceted then 3.0 + (index % 3) * 0.2 else 0.85,
		}
		if isFaceted then
			source.Layers = {
				{ TopScale = 0.76 + (index % 3) * 0.025, Height = HEIGHT_PATTERN[index] * 0.48 },
				{ TopScale = 0.57 + (index % 3) * 0.025, Height = HEIGHT_PATTERN[index] * 0.52 },
			}
		else
			source.TopScale = 0.75 + (index % 4) * 0.025
			source.Height = HEIGHT_PATTERN[index]
		end
		configs[index] = source
	end
	return configs
end

local TERRAIN_FORMS = makeControlWallConfigs("Plateau", false, TERRAIN_CENTER_X_PATTERN)
local FACETED_FORMS = makeControlWallConfigs("BorderPillar", true, FACETED_CENTER_X_PATTERN)

local function makeMixedClusterConfigs()
	local configs = table.create(MIXED_FORMATION_COUNT)
	for index, centerZ in ipairs(MIXED_ANCHOR_CENTER_Z) do
		local source = {
			Name = string.format("MixedAnchor%02d", index),
			CenterX = MIXED_ANCHOR_CENTER_X[index],
			CenterZ = centerZ,
			RadiusX = MIXED_ANCHOR_RADIUS_X[index],
			RadiusZ = MIXED_ANCHOR_RADIUS_Z[index],
			RotationDegrees = ({ -2.5, 1.5, 0, 2, -1.5, 1, -2 })[index],
			CapScale = 1.08,
			CapThickness = 1.6,
			CoreHalfXScale = MIXED_CORE_HALF_X_SCALE,
			CoreHalfZScale = MIXED_CORE_HALF_Z_SCALE,
			TopScale = 0.75 + (index % 4) * 0.025,
			Height = MIXED_ANCHOR_HEIGHT[index],
		}
		configs[#configs + 1] = source
	end

	for index, branch in ipairs(MIXED_BRANCHES) do
		local anchor = configs[branch.Anchor]
		configs[#configs + 1] = {
			Name = "Mixed" .. branch.Name,
			CenterX = anchor.CenterX + branch.Side * MIXED_BRANCH_OFFSET_X,
			CenterZ = anchor.CenterZ,
			RadiusX = branch.RadiusX,
			RadiusZ = branch.RadiusZ,
			RotationDegrees = ({ -1.5, 2.5, -2 })[index],
			CapScale = 1.08,
			CapThickness = 1.4 + (index % 2) * 0.2,
			CoreHalfXScale = MIXED_CORE_HALF_X_SCALE,
			CoreHalfZScale = MIXED_CORE_HALF_Z_SCALE,
			TopScale = 0.76 + (index % 3) * 0.025,
			Height = branch.Height,
		}
	end

	for index, depthForm in ipairs(MIXED_DEPTH_FORMATIONS) do
		configs[#configs + 1] = {
			Name = "Mixed" .. depthForm.Name,
			CenterX = depthForm.CenterX,
			CenterZ = depthForm.CenterZ,
			RadiusX = depthForm.RadiusX,
			RadiusZ = depthForm.RadiusZ,
			RotationDegrees = ({ -2, 1.5, -1, 2.5, -2.5, 1 })[index],
			CapScale = 1.08,
			CapThickness = 1.4 + (index % 2) * 0.2,
			CoreHalfXScale = MIXED_CORE_HALF_X_SCALE,
			CoreHalfZScale = MIXED_CORE_HALF_Z_SCALE,
			TopScale = depthForm.TopScale,
			Height = depthForm.Height,
		}
	end
	return configs
end

local function assignMixedProfiles(configs, seed)
	assert(#configs >= 4, "Mixed profile assignment requires at least four formations")
	local random = Random.new(seed)
	local pairedStyle = if random:NextInteger(1, 2) == 1 then "Terrain" else "Faceted"
	local otherStyle = if pairedStyle == "Terrain" then "Faceted" else "Terrain"
	local pairedTotal = math.floor(#configs / 2)
	local otherTotal = #configs - pairedTotal
	local shuffledRemainder = table.create(#configs - 2)
	for _ = 1, pairedTotal - 2 do
		shuffledRemainder[#shuffledRemainder + 1] = pairedStyle
	end
	for _ = 1, otherTotal do
		shuffledRemainder[#shuffledRemainder + 1] = otherStyle
	end
	for index = #shuffledRemainder, 2, -1 do
		local swapIndex = random:NextInteger(1, index)
		shuffledRemainder[index], shuffledRemainder[swapIndex] = shuffledRemainder[swapIndex], shuffledRemainder[index]
	end

	configs[1].ProfileKind = pairedStyle
	configs[2].ProfileKind = pairedStyle
	local terrainCount = if pairedStyle == "Terrain" then 2 else 0
	local facetedCount = if pairedStyle == "Faceted" then 2 else 0
	for index = 3, #configs do
		local profile = shuffledRemainder[index - 2]
		configs[index].ProfileKind = profile
		if profile == "Terrain" then
			terrainCount += 1
		else
			facetedCount += 1
		end
	end
	assert(terrainCount > 0 and facetedCount > 0,
		"Mixed sample must always include Terrain and Border profiles")
	assert(configs[1].ProfileKind == configs[2].ProfileKind,
		"Mixed sample must contain a same-style pair, so it cannot strictly alternate")

	for index, config in ipairs(configs) do
		local isFaceted = config.ProfileKind == "Faceted"
		config.CapScale = if isFaceted then 1.16 + (index % 3) * 0.01 else 1.00 + (index % 2) * 0.01
		config.CapThickness = if isFaceted then 3.0 + (index % 3) * 0.2 else 0.85
		if isFaceted then
			config.Layers = {
				{ TopScale = config.TopScale, Height = config.Height * 0.48 },
				{ TopScale = math.max(0.57, config.TopScale - 0.20), Height = config.Height * 0.52 },
			}
			config.TopScale = nil
			config.Height = nil
		end
	end
	return terrainCount, facetedCount
end

local MIXED_FORMS = makeMixedClusterConfigs()
local MIXED_TERRAIN_COUNT, MIXED_FACETED_COUNT = assignMixedProfiles(MIXED_FORMS, MIXED_STYLE_SEED)

-- Production keeps every formation from the approved mixed gallery sample.
-- Only profile assignment and small visual variation change per seeded tile.
local PRODUCTION_MIXED_HALF_WIDTH = 45
local PRODUCTION_MIXED_HALF_DEPTH = 123
local PRODUCTION_TILE_SPACING = 180
-- Visual and collision parts are tracked separately; the visual budget excludes
-- the generated collision prism parts and boundary pillar instances.
local PRODUCTION_PART_BUDGET = 20_000
local PRODUCTION_TILE_PART_BUDGET = 1_232
local PRODUCTION_COLLISION_PART_BUDGET = 5_000
local PRODUCTION_TILE_COLLISION_PART_BUDGET = 320
-- Separately bounded decorative silhouettes; no additional collision parts.
local PRODUCTION_TOP_DRESSING_BUDGET = 360
local PRODUCTION_TILE_TOP_DRESSING_BUDGET = 18


local function makeMixedConfigSequence(seed)
	local configs = makeMixedClusterConfigs()
	local terrainCount, facetedCount = assignMixedProfiles(configs, seed)
	return configs, terrainCount, facetedCount
end

local function horizontal(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function makeOutline(center, radiusX, radiusZ, yawRadians, contour, phase)
	local points = table.create(#contour)
	local cosine = math.cos(yawRadians)
	local sine = math.sin(yawRadians)
	for index, normalized in ipairs(contour) do
		local wobble = 1
			+ 0.025 * math.sin(index * 1.73 + phase)
			+ 0.018 * math.cos(index * 2.41 - phase * 0.7)
		local x = normalized[1] * radiusX * wobble
		local z = normalized[2] * radiusZ * wobble
		points[index] = center + Vector3.new(
			x * cosine - z * sine,
			0,
			x * sine + z * cosine
		)
	end
	return points, center
end

local function scaleOutline(points, anchor, scale, vertexScales)
	local scaled = table.create(#points)
	assert(not vertexScales or #vertexScales == #points,
		"Outline vertex-scale count must match its contour")
	for index, point in ipairs(points) do
		local vertexScale = if vertexScales then vertexScales[index] else 1
		scaled[index] = anchor + (point - anchor) * (scale * vertexScale)
	end
	return scaled
end

local function makeCapOutline(points, anchor, scale, phase, variation)
	local cap = table.create(#points)
	for index, point in ipairs(points) do
		local radial = point - anchor
		local angle = math.atan2(radial.Z, radial.X)
		local factor = scale * (1 + variation * math.sin(2 * angle + phase * 1.7))
		cap[index] = anchor + radial * factor
	end
	return cap
end

local function stylePart(part, color, material, name)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = true
	part.Material = material
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("VisualOnly", true)
	part:SetAttribute("WorldDecoration", ROOT_NAME)
	return part
end

local function tagDecorationForParent(part, parent)
	if parent and parent:GetAttribute("BoundaryStyle") == "World1MixedMesa" then
		part:SetAttribute("WorldDecoration", "World1MixedMesa")
	end
end

-- Built-in WedgeParts fill a right triangle in their local Y/Z plane and
-- extrude along local X. The horizontal version is used for the green cap.
local function markCollisionEnvelopePart(part)
	part.Transparency = 1
	part.CanCollide = true
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute("VisualOnly", false)
	part:SetAttribute("ProductionMesaCollisionSurface", true)
	part:SetAttribute("ProductionMesaCollisionEnvelope", true)
end

local function makeFootprintWedge(parent, name, rightCorner, endpointA, endpointB, bottomY, height, isCollisionEnvelope)
	local legA = horizontal(endpointA - rightCorner)
	local legB = horizontal(endpointB - rightCorner)
	local lengthA = legA.Magnitude
	local lengthB = legB.Magnitude
	if lengthA <= EPSILON or lengthB <= EPSILON or height <= EPSILON then
		return nil
	end

	local yAxis = legA.Unit
	local zAxis = -legB.Unit
	local xAxis = yAxis:Cross(zAxis).Unit
	local partPosition = horizontal(rightCorner) + yAxis * (lengthA * 0.5) - zAxis * (lengthB * 0.5)
	partPosition = Vector3.new(partPosition.X, bottomY + height * 0.5, partPosition.Z)

	local wedge = Instance.new("WedgePart")
	wedge.Size = Vector3.new(height, lengthA, lengthB)
	wedge.CFrame = CFrame.fromMatrix(partPosition, xAxis, yAxis, zAxis)
	stylePart(wedge, GRASS_COLOR, GRASS_MATERIAL, name)
	if isCollisionEnvelope then
		markCollisionEnvelopePart(wedge)
	end
	wedge.Parent = parent
	tagDecorationForParent(wedge, parent)
	return wedge
end

local function createFootprintTriangle(parent, name, pointA, pointB, pointC, bottomY, height, isCollisionEnvelope)
	local candidates = {
		{ Apex = pointA, BaseA = pointB, BaseB = pointC },
		{ Apex = pointB, BaseA = pointC, BaseB = pointA },
		{ Apex = pointC, BaseA = pointA, BaseB = pointB },
	}
	for _, candidate in ipairs(candidates) do
		local first = horizontal(candidate.BaseA - candidate.Apex)
		local second = horizontal(candidate.BaseB - candidate.Apex)
		local denominator = first.Magnitude * second.Magnitude
		candidate.Cosine = denominator <= EPSILON
			and 1
			or math.clamp(first:Dot(second) / denominator, -1, 1)
	end
	table.sort(candidates, function(left, right)
		return left.Cosine < right.Cosine
	end)

	local triangle = candidates[1]
	local baseDirection = horizontal(triangle.BaseB - triangle.BaseA)
	local baseLengthSquared = baseDirection:Dot(baseDirection)
	if baseLengthSquared <= EPSILON then
		return 0
	end
	local projection = horizontal(triangle.Apex - triangle.BaseA):Dot(baseDirection) / baseLengthSquared
	local foot = triangle.BaseA + baseDirection * math.clamp(projection, 0, 1)

	local count = 0
	if makeFootprintWedge(parent, name .. "_A", foot, triangle.Apex, triangle.BaseA, bottomY, height, isCollisionEnvelope) then
		count += 1
	end
	if makeFootprintWedge(parent, name .. "_B", foot, triangle.Apex, triangle.BaseB, bottomY, height, isCollisionEnvelope) then
		count += 1
	end
	return count
end

local function createPolygonCap(parent, name, points, interiorAnchor, bottomY, height, isCollisionEnvelope)
	for index = 1, #points do
		local nextIndex = if index == #points then 1 else index + 1
		createFootprintTriangle(
			parent,
			string.format("%s_Facet%02d", name, index),
			interiorAnchor,
			points[index],
			points[nextIndex],
			bottomY,
			height,
			isCollisionEnvelope
		)
	end
end

local function createCollisionEnvelope(parent, name, points, interiorAnchor, floorY, topY)
	assert(#points >= 3, "Production mesa collision envelope needs a closed outline")
	assert(topY > floorY, "Production mesa collision envelope top must be above its floor")
	local partCount = 0
	for index = 1, #points do
		local nextIndex = if index == #points then 1 else index + 1
		partCount += createFootprintTriangle(
			parent,
			string.format("%s_Facet%02d", name, index),
			interiorAnchor,
			points[index],
			points[nextIndex],
			floorY,
			topY - floorY,
			true
		)
	end
	return partCount
end

local function angleCosineAt3D(vertex, pointA, pointB)
	local toA = pointA - vertex
	local toB = pointB - vertex
	local denominator = toA.Magnitude * toB.Magnitude
	if denominator <= EPSILON then
		return 1
	end
	return math.clamp(toA:Dot(toB) / denominator, -1, 1)
end

-- A thin triangular WedgePart panel keeps the sloping outer face visible.
local function makeSlopePanel(parent, name, rightCorner, endpointA, endpointB)
	local legA = endpointA - rightCorner
	local legB = endpointB - rightCorner
	local lengthA = legA.Magnitude
	local lengthB = legB.Magnitude
	if lengthA <= EPSILON or lengthB <= EPSILON then
		return nil
	end

	local yAxis = legA.Unit
	local zAxis = -legB.Unit
	local xAxis = yAxis:Cross(zAxis).Unit
	local partPosition = rightCorner + yAxis * (lengthA * 0.5) - zAxis * (lengthB * 0.5)

	local wedge = Instance.new("WedgePart")
	local thickness = if parent:GetAttribute("BoundaryStyle") == "World1MixedMesa"
		then PRODUCTION_PANEL_THICKNESS else SIDE_PANEL_THICKNESS
	wedge.Size = Vector3.new(thickness, lengthA, lengthB)
	wedge.CFrame = CFrame.fromMatrix(partPosition, xAxis, yAxis, zAxis)
	stylePart(wedge, ROCK_COLOR, ROCK_MATERIAL, name)
	wedge.Parent = parent
	tagDecorationForParent(wedge, parent)
	return wedge
end

local function createSlopeTriangle(parent, name, pointA, pointB, pointC)
	local candidates = {
		{ Apex = pointA, BaseA = pointB, BaseB = pointC },
		{ Apex = pointB, BaseA = pointC, BaseB = pointA },
		{ Apex = pointC, BaseA = pointA, BaseB = pointB },
	}
	for _, candidate in ipairs(candidates) do
		candidate.Cosine = angleCosineAt3D(candidate.Apex, candidate.BaseA, candidate.BaseB)
	end
	table.sort(candidates, function(left, right)
		return left.Cosine < right.Cosine
	end)

	local triangle = candidates[1]
	local baseDirection = triangle.BaseB - triangle.BaseA
	local baseLengthSquared = baseDirection:Dot(baseDirection)
	if baseLengthSquared <= EPSILON then
		return 0
	end
	local projection = (triangle.Apex - triangle.BaseA):Dot(baseDirection) / baseLengthSquared
	local foot = triangle.BaseA + baseDirection * math.clamp(projection, 0, 1)

	local count = 0
	if makeSlopePanel(parent, name .. "_A", foot, triangle.Apex, triangle.BaseA) then
		count += 1
	end
	if makeSlopePanel(parent, name .. "_B", foot, triangle.Apex, triangle.BaseB) then
		count += 1
	end
	return count
end

local function createSlopeShell(parent, name, lowerOutline, upperOutline, bottomY, height)
	assert(#lowerOutline == #upperOutline, "Tapered rings must have matching vertex counts")
	for index = 1, #lowerOutline do
		local nextIndex = if index == #lowerOutline then 1 else index + 1
		local lowerA = Vector3.new(lowerOutline[index].X, bottomY, lowerOutline[index].Z)
		local lowerB = Vector3.new(lowerOutline[nextIndex].X, bottomY, lowerOutline[nextIndex].Z)
		local upperA = Vector3.new(upperOutline[index].X, bottomY + height, upperOutline[index].Z)
		local upperB = Vector3.new(upperOutline[nextIndex].X, bottomY + height, upperOutline[nextIndex].Z)
		createSlopeTriangle(parent, string.format("%s_Slope%02d_1", name, index), lowerA, lowerB, upperB)
		createSlopeTriangle(parent, string.format("%s_Slope%02d_2", name, index), lowerA, upperB, upperA)
	end
end

local function markModel(model, kind, isProduction)
	model:SetAttribute("VisualOnly", not isProduction)
	if isProduction then
		model:SetAttribute("WorldLayoutOwned", true)
		model:SetAttribute("WorldBoundary", true)
		model:SetAttribute("BoundaryStyle", "World1MixedMesa")
		model:SetAttribute("BoundaryRun", kind)
		model:SetAttribute("WorldDecoration", "World1MixedMesa")
		return
	end
	model:SetAttribute("DevOnly", true)
	model:SetAttribute("ShowcaseOnly", true)
	model:SetAttribute("WorldDecoration", ROOT_NAME)
	model:SetAttribute("ShowcaseKind", kind)
end

local function createLabel(parent, name, position, text, width)
	local anchor = Instance.new("Part")
	anchor.Name = name .. "Anchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor:SetAttribute("VisualOnly", true)
	anchor:SetAttribute("WorldDecoration", ROOT_NAME)
	anchor.Parent = parent

	local billboard = Instance.new("BillboardGui")
	billboard.Name = name
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 400
	billboard.Size = UDim2.fromOffset(width, 82)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 0, 0)
	billboard.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(31, 42, 42)
	label.BackgroundTransparency = 0.08
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = Color3.fromRGB(244, 242, 225)
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = billboard

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 13)
	padding.PaddingRight = UDim.new(0, 13)
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = label
	return anchor
end

local function copyAndVary(config, random, profileKind)
	local selectedProfile = config.ProfileKind or profileKind
	local variation = {
		Name = config.Name,
		CenterX = config.CenterX + random:NextNumber(-MAX_POSITION_JITTER_X, MAX_POSITION_JITTER_X),
		CenterZ = config.CenterZ + random:NextNumber(-MAX_POSITION_JITTER_Z, MAX_POSITION_JITTER_Z),
		RadiusX = config.RadiusX * random:NextNumber(0.94, 1.06),
		RadiusZ = config.RadiusZ * random:NextNumber(0.94, 1.06),
		RotationRadians = math.rad(config.RotationDegrees + random:NextNumber(-0.75, 0.75)),
		Phase = random:NextNumber(0, TAU),
		CapScale = config.CapScale * random:NextNumber(0.98, 1.02),
		CapThickness = config.CapThickness,
		ProfileKind = selectedProfile,
		CoreHalfXScale = config.CoreHalfXScale,
		CoreHalfZScale = config.CoreHalfZScale,
		Contour = if selectedProfile == "Terrain" then TERRAIN_CONTOUR else BORDER_CONTOUR,
		Layers = {},
	}
	local heightScale = random:NextNumber(0.90, 1.10)
	if selectedProfile == "Terrain" then
		variation.Layers[1] = {
			TopScale = config.TopScale * random:NextNumber(0.97, 1.03),
			Height = config.Height * heightScale,
		}
	else
		for index, layer in ipairs(config.Layers) do
			variation.Layers[index] = {
				TopScale = layer.TopScale * random:NextNumber(0.97, 1.03),
				Height = layer.Height * heightScale,
				VertexScales = BORDER_UPPER_VERTEX_SCALES,
			}
		end
	end
	return variation
end

-- Low-cost, cuboid foliage silhouettes for the distant cliff tops. Keep the
-- exact meadow foliage language, but don't spend a full foreground bush/tuft
-- asset's part count on each distant cluster. The whole cluster is nonphysical.
local function dressProductionCap(formation, capOutline, anchor, capTopY, config, options)
	if not options.Dressing then return 0 end
	local side = options.DressingSide or 1
	local direction = CFrame.Angles(0, options.OrientationYaw or 0, 0)
		:VectorToWorldSpace(Vector3.new(side, 0, 0))
	local candidates = {}
	for index, a in ipairs(capOutline) do
		local b = capOutline[index % #capOutline + 1]
		local radial = (a+b)*0.5-anchor
		if radial.Magnitude > EPSILON then
			table.insert(candidates, {Radial=radial, Score=radial.Unit:Dot(direction)})
		end
	end
	table.sort(candidates, function(a,b) return a.Score>b.Score end)
	-- Leave enough room for the entire cluster to stand on its own cap,
	-- rather than floating over a cliff lip.
	local function clearance(point)
		local nearest=math.huge
		for index,a in ipairs(capOutline) do
			local b=capOutline[index % #capOutline+1]
			local edge=b-a
			local denominator=edge:Dot(edge)
			if denominator>EPSILON then
				local t=math.clamp((point-a):Dot(edge)/denominator,0,1)
				nearest=math.min(nearest,(point-(a+edge*t)).Magnitude)
			end
		end
		return nearest
	end
	local location
	for _,candidate in ipairs(candidates) do
		for _,fraction in ipairs({0.72,0.60,0.45}) do
			local point=anchor+candidate.Radial*fraction
			if clearance(point)>=3.4 then
				location=Vector3.new(point.X,capTopY+0.015,point.Z)
				break
			end
		end
		if location then break end
	end
	if not location then return 0 end
	local folder=Instance.new("Folder")
	folder.Name="CliffTopVegetation"
	folder.Parent=formation
	local frame=CFrame.new(location)*CFrame.Angles(0,config.Phase,0)
	local count=0
	local function piece(name,size,offset,color,tilt)
		local part=Instance.new("Part")
		part.Size=size
		part.CFrame=frame*CFrame.new(offset)*(tilt or CFrame.identity)
		stylePart(part,color,Enum.Material.Plastic,name)
		part.Reflectance=0
		part:SetAttribute("WorldLayoutOwned",true)
		part:SetAttribute("WorldDecoration","World1MixedMesa")
		part:SetAttribute("CliffTopVegetation",true)
		part.Parent=folder
		count+=1
	end
	local green=Color3.fromRGB(82,150,65)
	local light=Color3.fromRGB(126,185,88)
	if options.Dressing=="Tree" then
		-- A small Sapwood-like cuboid tree, strictly decorative.
		piece("DecorativeTrunk",Vector3.new(0.72,3.8,0.72),Vector3.new(0,1.9,0),Color3.fromRGB(154,109,70))
		piece("DecorativeCrown",Vector3.new(3.8,2.3,3.5),Vector3.new(0,4.0,0),green)
		piece("DecorativeCrownHigh",Vector3.new(2.9,2.0,2.8),Vector3.new(-0.55,5.2,-0.15),light)
		piece("DecorativeCrownSide",Vector3.new(2.2,1.7,2.5),Vector3.new(1.0,4.5,0.35),Color3.fromRGB(99,164,73))
	else
		piece("BushBase",Vector3.new(2.5,1.15,2.0),Vector3.new(-0.35,0.575,0),green)
		piece("BushSide",Vector3.new(1.6,1.0,1.65),Vector3.new(0.95,0.65,0.3),Color3.fromRGB(100,166,75))
		piece("BushCrown",Vector3.new(1.85,0.85,1.6),Vector3.new(-0.45,1.28,-0.12),light)
	end
	-- Two broad angular blades at an offset from the main silhouette.
	piece("GrassBladeA",Vector3.new(0.36,1.15,0.18),Vector3.new(1.85,0.55,-0.75),light,CFrame.Angles(0,0,-0.25))
	piece("GrassBladeB",Vector3.new(0.32,0.85,0.18),Vector3.new(2.13,0.40,-0.70),green,CFrame.Angles(0,0,0.30))
	folder:SetAttribute("BasePartCount",count)
	return count
end

local function createFormation(parent, origin, config, kind, productionOptions)
	local formation = Instance.new("Model")
	formation.Name = config.Name
	local isProduction = type(productionOptions) == "table"
	markModel(formation, kind, isProduction)
	formation:SetAttribute("FootprintSides", #config.Contour)
	formation:SetAttribute("NominalRadius", math.max(config.RadiusX, config.RadiusZ))
	formation:SetAttribute("RotationDegrees", math.deg(config.RotationRadians))

	local orientationYaw = if isProduction then productionOptions.OrientationYaw or 0 else 0
	local centerOffset = Vector3.new(config.CenterX, 0, config.CenterZ)
	if orientationYaw ~= 0 then
		centerOffset = CFrame.Angles(0, orientationYaw, 0):VectorToWorldSpace(centerOffset)
	end
	local center = origin + centerOffset
	if isProduction then
		formation:SetAttribute("BoundaryRun", productionOptions.RunName)
		formation:SetAttribute("MesaProfile", config.ProfileKind)
		formation:SetAttribute("VisualOnly", false)
	end
	local baseOutline, anchor = makeOutline(
		center,
		config.RadiusX,
		config.RadiusZ,
		config.RotationRadians + orientationYaw,
		config.Contour,
		config.Phase
	)
	local currentY = origin.Y
	local currentOutline = baseOutline
	for layerIndex, layer in ipairs(config.Layers) do
		local nextOutline = scaleOutline(baseOutline, anchor, layer.TopScale, layer.VertexScales)
		if isProduction and layerIndex == #config.Layers then
			-- Small asymmetric shaping at the top only. Preserve the base
			-- outline, inscribed core and collision footprint exactly.
			for index, point in ipairs(nextOutline) do
				local radial=point-anchor
				local variation=1+0.035*math.sin(index*1.61+config.Phase)
				nextOutline[index]=anchor+radial*variation
			end
		end
		local layerBottom = currentY - (if layerIndex > 1 then LAYER_OVERLAP else 0)
		local layerHeight = layer.Height + (if layerIndex > 1 then LAYER_OVERLAP else 0)

		-- Keep an inscribed visual core for the approved silhouette and for
		-- junction layout measurements. Production collision is built separately.
		local core = Instance.new("Part")
		core.Name = string.format("%s_Core%02d", config.Name, layerIndex)
		core.Size = Vector3.new(
			2 * config.RadiusX * layer.TopScale * (config.CoreHalfXScale or CORE_HALF_X_SCALE),
			layerHeight,
			2 * config.RadiusZ * layer.TopScale * (config.CoreHalfZScale or CORE_HALF_Z_SCALE)
		)
		core.CFrame = CFrame.new(center.X, layerBottom + layerHeight * 0.5, center.Z)
			* CFrame.Angles(0, config.RotationRadians + orientationYaw, 0)
		core.Parent = formation
		stylePart(core, ROCK_COLOR, ROCK_MATERIAL, core.Name)
		tagDecorationForParent(core, formation)
		if isProduction and productionOptions.EnableCollision == true and layerIndex == 1 then
			-- Junction generation uses this geometry marker to locate terminal
			-- formations; it is deliberately independent of CanCollide.
			core:SetAttribute("ProductionMesaCoreGeometry", true)
		end

		createSlopeShell(
			formation,
			string.format("%s_Band%02d", config.Name, layerIndex),
			currentOutline,
			nextOutline,
			layerBottom,
			layerHeight
		)
		currentY += layer.Height
		currentOutline = nextOutline
	end

	-- Sink the thicker turf down into the top of the rock rather than
	-- raising the peak. Collision envelope heights remain exactly as before.
	local capTopY = currentY - CAP_OVERLAP + config.CapThickness
	local capThickness=config.CapThickness
	local capScale=config.CapScale
	local capVariation=0.025
	if isProduction then
		if config.ProfileKind=="Terrain" then
			capThickness=2.1+0.55*(0.5+0.5*math.sin(config.Phase))
			capScale=math.max(capScale,1.10+0.025*math.cos(config.Phase))
		else
			capThickness=math.max(capThickness,3.4+0.35*math.sin(config.Phase))
			capScale=math.max(capScale,1.17)
		end
		capVariation=0.045
	end
	local capOutline = makeCapOutline(currentOutline,anchor,capScale,config.Phase,capVariation)
	if isProduction then
		-- Never extend the overhang beyond the pre-existing base footprint
		-- along its corresponding radial ray (path and junction clearances).
		for index,point in ipairs(capOutline) do
			local radial=point-anchor
			local maxRadius=(baseOutline[index]-anchor).Magnitude*0.995
			if radial.Magnitude>maxRadius then
				capOutline[index]=anchor+radial.Unit*maxRadius
			end
		end
	end
	createPolygonCap(
		formation,
		config.Name .. "_GrassCap",
		capOutline,
		anchor,
		capTopY-capThickness,
		capThickness
	)
	formation:SetAttribute("GrassCapThickness",capThickness)
	formation:SetAttribute("LayerCount", #config.Layers)
	formation:SetAttribute("PeakHeight", capTopY - origin.Y)
	if isProduction and productionOptions.EnableCollision == true then
		local collisionTopY = math.max(
			capTopY + COLLISION_ENVELOPE_TOP_MARGIN,
			origin.Y + MIN_COLLISION_ENVELOPE_HEIGHT
		)
		local collisionPartCount = createCollisionEnvelope(
			formation,
			config.Name .. "_CollisionEnvelope",
			baseOutline,
			anchor,
			origin.Y,
			collisionTopY
		)
		local maximumCollisionPartCount = #config.Contour * 2
		assert(collisionPartCount >= #config.Contour and collisionPartCount <= maximumCollisionPartCount,
			string.format("%s collision envelope did not close every outline facet", config.Name))
		formation:SetAttribute("CollisionEnvelope", "FilledBaseOutlinePrism")
		formation:SetAttribute("CollisionEnvelopePartCount", collisionPartCount)
		formation:SetAttribute("CollisionTopY", collisionTopY)
		formation:SetAttribute("CollisionTopClearance", collisionTopY - capTopY)
	end
	if isProduction then
		-- All panels and cores of a formation share a shade to avoid seams;
		-- deterministic variation between formations, not individual faces.
		local shadeIndex = 2
		local shade = math.sin(config.Phase * 1.37 + config.RotationRadians * 2.1)
		if shade < -0.45 then shadeIndex = 1 elseif shade > 0.45 then shadeIndex = 3 end
		for _, part in ipairs(formation:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency < 1 then
				if part.Color == ROCK_COLOR then
					part.Color = PRODUCTION_ROCK_COLORS[shadeIndex]
				elseif part.Color == GRASS_COLOR then
					part.Color = PRODUCTION_GRASS_COLOR
				end
				part.Material = Enum.Material.Plastic
				part.Reflectance = 0
				part.TopSurface = Enum.SurfaceType.Smooth
				part.BottomSurface = Enum.SurfaceType.Smooth
				part.FrontSurface = Enum.SurfaceType.Smooth
				part.BackSurface = Enum.SurfaceType.Smooth
				part.LeftSurface = Enum.SurfaceType.Smooth
				part.RightSurface = Enum.SurfaceType.Smooth
			end
		end
		formation:SetAttribute("CliffTopDressingPartCount",
			dressProductionCap(formation,capOutline,anchor,capTopY,config,productionOptions))
	end
	formation.Parent = parent
	if isProduction and productionOptions.BackdropBatch then
		table.insert(productionOptions.BackdropBatch,{
			Model=formation, Base=baseOutline, Anchor=anchor,
			FloorY=origin.Y, Height=capTopY-origin.Y, Phase=config.Phase,
		})
	end
	return formation, capTopY
end

local measureContourZ

local function createRun(parent, name, labelText, kind, origin, configs, seed, profileKind)
	local run = Instance.new("Model")
	run.Name = name
	run.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	markModel(run, kind)
	run:SetAttribute("BuildStatus", "Building")
	run:SetAttribute("Seed", seed)
	run:SetAttribute("FormationCount", #configs)
	run:SetAttribute("ProfileKind", profileKind)
	run:SetAttribute("StyleSeed", seed)

	local random = Random.new(seed)
	local profileCounts = { Terrain = 0, Faceted = 0 }
	local profileSequence = table.create(#configs)
	local highestTop = origin.Y
	local contourMinZ = math.huge
	local contourMaxZ = -math.huge
	local minimumCenterX = math.huge
	local maximumCenterX = -math.huge
	for _, sourceConfig in ipairs(configs) do
		local config = copyAndVary(sourceConfig, random, profileKind)
		profileCounts[config.ProfileKind] += 1
		profileSequence[#profileSequence + 1] = config.ProfileKind
		minimumCenterX = math.min(minimumCenterX, config.CenterX)
		maximumCenterX = math.max(maximumCenterX, config.CenterX)
		local minZ, maxZ = measureContourZ(config)
		contourMinZ = math.min(contourMinZ, minZ)
		contourMaxZ = math.max(contourMaxZ, maxZ)
		local _, topY = createFormation(run, origin, config, kind)
		highestTop = math.max(highestTop, topY)
	end
	local visibleLength = contourMaxZ - contourMinZ
	assert(visibleLength >= MIN_VISIBLE_WALL_LENGTH,
		string.format("%s contour length is only %.2f studs", name, visibleLength))
	local depthStaggerRange = maximumCenterX - minimumCenterX
	local minimumStagger = MIN_DEPTH_STAGGER_BY_NAME[name]
	assert(minimumStagger and depthStaggerRange >= minimumStagger,
		string.format("%s depth stagger is only %.2f studs", name, depthStaggerRange))
	run:SetAttribute("VisibleContourMinZ", contourMinZ)
	run:SetAttribute("VisibleContourMaxZ", contourMaxZ)
	run:SetAttribute("VisibleLengthZ", visibleLength)
	run:SetAttribute("DepthStaggerRangeX", depthStaggerRange)
	run:SetAttribute("TerrainFormationCount", profileCounts.Terrain)
	run:SetAttribute("FacetedFormationCount", profileCounts.Faceted)
	run:SetAttribute("ProfileSequence", table.concat(profileSequence, ","))

	local labelAnchor = createLabel(
		run,
		"BoundaryRunLabel",
		Vector3.new(origin.X, highestTop + 3.1, origin.Z),
		labelText,
		340
	)
	run.PrimaryPart = labelAnchor
	local generatedBasePartCount = 0
	for _, descendant in ipairs(run:GetDescendants()) do
		if descendant:IsA("BasePart") then
			generatedBasePartCount += 1
		end
	end
	run:SetAttribute("GeneratedBasePartCount", generatedBasePartCount)
	local maximumPossibleBasePartCount = profileCounts.Terrain
		* (#TERRAIN_CONTOUR * 6 + 1)
		+ profileCounts.Faceted * (#BORDER_CONTOUR * (2 * 4 + 2) + 2)
		+ 1
	run:SetAttribute("MaximumPossibleBasePartCount", maximumPossibleBasePartCount)
	run:SetAttribute("TopY", highestTop)
	run:SetAttribute("LabelAnchorY", labelAnchor.Position.Y)
	run:SetAttribute("BuildStatus", "Ready")
	run.Parent = parent
	return run
end

measureContourZ = function(config)
	local center = Vector3.new(config.CenterX, 0, config.CenterZ)
	local points = makeOutline(
		center,
		config.RadiusX,
		config.RadiusZ,
		config.RotationRadians,
		config.Contour,
		config.Phase
	)
	local minimumZ = math.huge
	local maximumZ = -math.huge
	for _, point in ipairs(points) do
		minimumZ = math.min(minimumZ, point.Z)
		maximumZ = math.max(maximumZ, point.Z)
	end
	return minimumZ, maximumZ
end

local function projectedHalfExtent(radiusX, radiusZ, yawRadians, axis)
	if axis == "X" then
		return math.abs(radiusX * math.cos(yawRadians)) + math.abs(radiusZ * math.sin(yawRadians))
	end
	return math.abs(radiusX * math.sin(yawRadians)) + math.abs(radiusZ * math.cos(yawRadians))
end

local function coreLayerScale(config)
	if config.TopScale then
		return config.TopScale
	end
	return config.Layers[1].TopScale
end

-- This computes an axis-aligned rectangle that is inscribed inside the
-- rotated lower-band core. If the rectangles overlap in both axes, the rock
-- cores overlap with a positive margin, so the run cannot have base gaps.
local function inscribedCoreHalfExtents(config, maximumYawDegrees)
	local scale = coreLayerScale(config) * MIN_LAYER_SCALE
	local halfX = config.RadiusX * MIN_RADIUS_SCALE * scale
		* (config.CoreHalfXScale or CORE_HALF_X_SCALE)
	local halfZ = config.RadiusZ * MIN_RADIUS_SCALE * scale
		* (config.CoreHalfZScale or CORE_HALF_Z_SCALE)
	local yaw = math.rad(maximumYawDegrees or MAX_YAW_DEGREES)
	return
		halfX * math.cos(yaw) - halfZ * math.sin(yaw),
		halfZ * math.cos(yaw) - halfX * math.sin(yaw)
end

local function worstCaseContourReach(config, direction)
	local contour = if config.ProfileKind == "Terrain" then TERRAIN_CONTOUR else BORDER_CONTOUR
	local maxNormalizedZ = 0
	local maxNormalizedX = 0
	for _, point in ipairs(contour) do
		maxNormalizedZ = math.max(maxNormalizedZ, point[2] * direction)
		maxNormalizedX = math.max(maxNormalizedX, math.abs(point[1]))
	end
	local yaw = math.rad(MAX_YAW_DEGREES)
	local innerZ = config.RadiusZ * MIN_RADIUS_SCALE * 0.957 * maxNormalizedZ * math.cos(yaw)
	local outerX = config.RadiusX * MAX_RADIUS_SCALE * maxNormalizedX * math.sin(yaw)
	return innerZ - outerX
end

local function minimumVisibleWallLength(configs)
	local first = configs[1]
	local last = configs[1]
	for _, config in ipairs(configs) do
		if config.CenterZ < first.CenterZ then
			first = config
		end
		if config.CenterZ > last.CenterZ then
			last = config
		end
	end
	return math.abs(last.CenterZ - first.CenterZ)
		- 2 * MAX_POSITION_JITTER_Z
		+ worstCaseContourReach(first, -1)
		+ worstCaseContourReach(last, 1)
end

local function validateRun(name, configs)
	assert(#configs == FORMATION_COUNT,
		string.format("%s must contain exactly %d formations", name, FORMATION_COUNT))
	local previous
	for _, config in ipairs(configs) do
		local xRadius = config.RadiusX * MAX_RADIUS_SCALE
		local zRadius = config.RadiusZ * MAX_RADIUS_SCALE
		local yaw = math.rad(MAX_YAW_DEGREES)
		local halfWidth = math.abs(config.CenterX) + MAX_POSITION_JITTER_X
			+ projectedHalfExtent(xRadius, zRadius, yaw, "X") * 1.045
		local halfDepth = math.abs(config.CenterZ) + MAX_POSITION_JITTER_Z
			+ projectedHalfExtent(xRadius, zRadius, yaw, "Z") * 1.045
		assert(halfWidth <= MAX_RUN_HALF_WIDTH,
			string.format("%s exceeds its bounded run width (%.2f)", name, halfWidth))
		assert(halfDepth <= MAX_RUN_HALF_DEPTH,
			string.format("%s exceeds its bounded run depth (%.2f)", name, halfDepth))

		if previous then
			local horizontalSpacing = math.abs(config.CenterX - previous.CenterX)
				+ 2 * MAX_POSITION_JITTER_X
			local lateralSpacing = math.abs(config.CenterZ - previous.CenterZ)
				+ 2 * MAX_POSITION_JITTER_Z
			local previousHalfX, previousHalfZ = inscribedCoreHalfExtents(previous)
			local currentHalfX, currentHalfZ = inscribedCoreHalfExtents(config)
			assert(horizontalSpacing + MIN_CORE_OVERLAP <= previousHalfX + currentHalfX,
				string.format("%s lower cores may gap between %s and %s", name, previous.Name, config.Name))
			assert(lateralSpacing + MIN_CORE_OVERLAP <= previousHalfZ + currentHalfZ,
				string.format("%s lower cores may gap laterally between %s and %s", name, previous.Name, config.Name))
		end
		previous = config
	end
	local minCenterX = math.huge
	local maxCenterX = -math.huge
	for _, config in ipairs(configs) do
		minCenterX = math.min(minCenterX, config.CenterX)
		maxCenterX = math.max(maxCenterX, config.CenterX)
	end
	local minimumStagger = MIN_DEPTH_STAGGER_BY_NAME[name]
	assert(minimumStagger
		and maxCenterX - minCenterX - 2 * MAX_POSITION_JITTER_X >= minimumStagger,
		string.format("%s depth stagger is not robustly noticeable", name))
	local visibleLength = minimumVisibleWallLength(configs)
	assert(visibleLength >= MIN_VISIBLE_WALL_LENGTH,
		string.format("%s is too short in actual contour length (%.2f studs)", name, visibleLength))
end

local function validateMixedRun(name, configs)
	assert(#configs == MIXED_FORMATION_COUNT,
		string.format("%s must contain exactly %d formations", name, MIXED_FORMATION_COUNT))
	local coreHalfXs = table.create(#configs)
	local coreHalfZs = table.create(#configs)
	local maximumHalfWidth = 0
	local maximumHalfDepth = 0
	local minimumCenterX = math.huge
	local maximumCenterX = -math.huge
	local sameZBranchPairs = 0
	local sameZBranchStations = {}

	for index, config in ipairs(configs) do
		local xRadius = config.RadiusX * MAX_RADIUS_SCALE
		local zRadius = config.RadiusZ * MAX_RADIUS_SCALE
		local yaw = math.rad(MAX_YAW_DEGREES)
		local halfWidth = math.abs(config.CenterX) + MAX_POSITION_JITTER_X
			+ projectedHalfExtent(xRadius, zRadius, yaw, "X") * 1.045
		local halfDepth = math.abs(config.CenterZ) + MAX_POSITION_JITTER_Z
			+ projectedHalfExtent(xRadius, zRadius, yaw, "Z") * 1.045
		assert(halfWidth <= MAX_RUN_HALF_WIDTH,
			string.format("%s exceeds its bounded run width at %s (%.2f)", name, config.Name, halfWidth))
		assert(halfDepth <= MAX_RUN_HALF_DEPTH,
			string.format("%s exceeds its bounded run depth at %s (%.2f)", name, config.Name, halfDepth))
		maximumHalfWidth = math.max(maximumHalfWidth, halfWidth)
		maximumHalfDepth = math.max(maximumHalfDepth, halfDepth)
		minimumCenterX = math.min(minimumCenterX, config.CenterX)
		maximumCenterX = math.max(maximumCenterX, config.CenterX)
		coreHalfXs[index], coreHalfZs[index] = inscribedCoreHalfExtents(config)
	end

	for index, config in ipairs(configs) do
		for otherIndex = index + 1, #configs do
			local other = configs[otherIndex]
			if math.abs(config.CenterZ - other.CenterZ) <= 1e-4
				and math.abs(config.CenterX - other.CenterX) > 1e-4 then
				sameZBranchPairs += 1
				sameZBranchStations[config.CenterZ] = true
			end
		end
	end
	local sameZBranchStationCount = 0
	for _ in pairs(sameZBranchStations) do
		sameZBranchStationCount += 1
	end
	assert(sameZBranchPairs >= #MIXED_BRANCHES and sameZBranchStationCount >= #MIXED_BRANCHES,
		string.format("%s must have same-longitudinal-position depth branches", name))

	-- For mixed clusters, pairwise checks form an overlap graph instead of
	-- assuming array order is one continuous path. Every edge uses the worst-
	-- case inscribed core rectangles, including the full random placement jitter.
	local neighbors = table.create(#configs)
	for index = 1, #configs do
		neighbors[index] = {}
	end
	local edgeMargins = table.create(#configs)
	for index = 1, #configs do
		for otherIndex = index + 1, #configs do
			local config = configs[index]
			local other = configs[otherIndex]
			local overlapX = coreHalfXs[index] + coreHalfXs[otherIndex]
				- math.abs(config.CenterX - other.CenterX) - 2 * MAX_POSITION_JITTER_X
			local overlapZ = coreHalfZs[index] + coreHalfZs[otherIndex]
				- math.abs(config.CenterZ - other.CenterZ) - 2 * MAX_POSITION_JITTER_Z
			local edgeMargin = math.min(overlapX, overlapZ)
			if edgeMargin >= MIN_CORE_OVERLAP then
				neighbors[index][#neighbors[index] + 1] = otherIndex
				neighbors[otherIndex][#neighbors[otherIndex] + 1] = index
				edgeMargins[index] = edgeMargins[index] or {}
				edgeMargins[otherIndex] = edgeMargins[otherIndex] or {}
				edgeMargins[index][otherIndex] = edgeMargin
				edgeMargins[otherIndex][index] = edgeMargin
			end
		end
	end

	local reached = { [1] = true }
	local queue = { 1 }
	local queueIndex = 1
	local connectedCount = 1
	local minimumTreeMargin = math.huge
	while queueIndex <= #queue do
		local index = queue[queueIndex]
		queueIndex += 1
		for _, otherIndex in ipairs(neighbors[index]) do
			if not reached[otherIndex] then
				reached[otherIndex] = true
				queue[#queue + 1] = otherIndex
				connectedCount += 1
				minimumTreeMargin = math.min(minimumTreeMargin, edgeMargins[index][otherIndex])
			end
		end
	end
	assert(connectedCount == #configs,
		string.format("%s mixed formation cores are not all connected (%d of %d)", name, connectedCount, #configs))

	local robustStagger = maximumCenterX - minimumCenterX - 2 * MAX_POSITION_JITTER_X
	assert(robustStagger >= MIN_DEPTH_STAGGER_BY_NAME[name],
		string.format("%s depth stagger is only %.2f studs after jitter", name, robustStagger))
	local visibleLength = minimumVisibleWallLength(configs)
	assert(visibleLength >= MIN_VISIBLE_WALL_LENGTH,
		string.format("%s is too short in actual contour length (%.2f studs)", name, visibleLength))
	assert(MIXED_TERRAIN_COUNT > 0 and MIXED_FACETED_COUNT > 0,
		"Mixed sample must contain both approved profiles")
	assert(MIXED_FORMS[1].ProfileKind == MIXED_FORMS[2].ProfileKind,
		"Mixed profiles must include a same-style pair and cannot strictly alternate")

	return {
		HalfWidth = maximumHalfWidth,
		HalfDepth = maximumHalfDepth,
		DepthStagger = robustStagger,
		VisibleLength = visibleLength,
		MinimumCoreOverlap = minimumTreeMargin,
		SameZBranchPairs = sameZBranchPairs,
		SameZBranchStations = sameZBranchStationCount,
	}
end

local function findGalleryAncestor(instance)
	local ancestor = instance
	while ancestor do
		if ancestor.Name == "DevTreeGallery" then
			return ancestor
		end
		ancestor = ancestor.Parent
	end
	return nil
end

-- Static layout checks use the rock outlines and inscribed cores, never the
-- billboard label or the oriented bounding boxes of the wedge parts.
validateRun(TERRAIN_NAME, TERRAIN_FORMS)
validateRun(FACETED_NAME, FACETED_FORMS)
local MIXED_GEOMETRY_PROOF = validateMixedRun(MIXED_NAME, MIXED_FORMS)
assert(#PAIR_X_OFFSETS == 3 and PAIR_X_OFFSETS[2] == 0,
	"The boundary comparison needs three centered gallery bays")
for index, offset in ipairs(PAIR_X_OFFSETS) do
	assert(PAIR_CENTER_X + offset - MAX_RUN_HALF_WIDTH >= GALLERY_FLOOR.MinX,
		string.format("Boundary bay %d exceeds the west extension floor", index))
	assert(PAIR_CENTER_X + offset + MAX_RUN_HALF_WIDTH <= GALLERY_FLOOR.MaxX,
		string.format("Boundary bay %d crosses into the original gallery", index))
	if index > 1 then
		assert(offset - PAIR_X_OFFSETS[index - 1] > 2 * MAX_RUN_HALF_WIDTH,
			"Boundary bays must stay separated for independent viewing angles")
	end
end
assert(PAIR_CENTER_Z + RUN_CENTER_Z - MAX_RUN_HALF_DEPTH >= GALLERY_FLOOR.MinZ,
	"The boundary walls exceed the front extension floor edge")
assert(PAIR_CENTER_Z + RUN_CENTER_Z + MAX_RUN_HALF_DEPTH <= GALLERY_FLOOR.MaxZ,
	"The boundary walls exceed the rear extension floor edge")

local function getFormationBasePartCount(config)
	if config.ProfileKind == "Terrain" then
		return #TERRAIN_CONTOUR * 6 + 1
	end
	return #BORDER_CONTOUR * (2 * 4 + 2) + 2
end

local function getFormationCollisionPartCount(config)
	local contour = config.Contour
	if not contour then
		contour = if config.ProfileKind == "Terrain" then TERRAIN_CONTOUR else BORDER_CONTOUR
	end
	return #contour * 2
end

local function getStableProductionSeed(name)
	local seed = MIXED_STYLE_SEED
	for index = 1, #name do
		seed = (seed * 33 + string.byte(name, index)) % 2_147_483_647
	end
	return math.max(1, math.floor(seed))
end

local function assertProductionFormsConnected(configs, crossScale, alongScale, rotationScale, name)
	local reaches = table.create(#configs)
	local yawLimit = MAX_YAW_DEGREES * rotationScale
	for index, config in ipairs(configs) do
		local scaledConfig = table.clone(config)
		scaledConfig.RadiusX *= crossScale
		scaledConfig.RadiusZ *= alongScale
		local halfX, halfZ = inscribedCoreHalfExtents(scaledConfig, yawLimit)
		reaches[index] = {
			CenterX = config.CenterX * crossScale,
			CenterZ = config.CenterZ * alongScale,
			HalfX = halfX,
			HalfZ = halfZ,
		}
	end

	local neighbors = table.create(#configs)
	for index = 1, #configs do
		neighbors[index] = {}
	end
	for index = 1, #configs do
		for otherIndex = index + 1, #configs do
			local current = reaches[index]
			local other = reaches[otherIndex]
			local overlapX = current.HalfX + other.HalfX
				- math.abs(current.CenterX - other.CenterX)
				- 2 * MAX_POSITION_JITTER_X * crossScale
			local overlapZ = current.HalfZ + other.HalfZ
				- math.abs(current.CenterZ - other.CenterZ)
				- 2 * MAX_POSITION_JITTER_Z * alongScale
			local edgeMargin = math.min(overlapX, overlapZ)
			if edgeMargin >= MIN_CORE_OVERLAP then
				neighbors[index][#neighbors[index] + 1] = otherIndex
				neighbors[otherIndex][#neighbors[otherIndex] + 1] = index
			end
		end
	end

	local reached = { [1] = true }
	local queue = { 1 }
	local queueIndex = 1
	while queueIndex <= #queue do
		local index = queue[queueIndex]
		queueIndex += 1
		for _, otherIndex in ipairs(neighbors[index]) do
			if not reached[otherIndex] then
				reached[otherIndex] = true
				queue[#queue + 1] = otherIndex
			end
		end
	end
	assert(#queue == #configs,
		string.format("%s production formation cores are not all connected (%d of %d)",
			name, #queue, #configs))
end

local function assertProductionFormsWithinBounds(configs, crossScale, alongScale, rotationScale, name)
	local yawLimit = math.rad(MAX_YAW_DEGREES * rotationScale)
	for _, config in ipairs(configs) do
		local radiusX = config.RadiusX * crossScale * MAX_RADIUS_SCALE
		local radiusZ = config.RadiusZ * alongScale * MAX_RADIUS_SCALE
		local halfWidth = math.abs(config.CenterX * crossScale) + MAX_POSITION_JITTER_X * crossScale
			+ projectedHalfExtent(radiusX, radiusZ, yawLimit, "X") * 1.045
		local halfDepth = math.abs(config.CenterZ * alongScale) + MAX_POSITION_JITTER_Z * alongScale
			+ projectedHalfExtent(radiusX, radiusZ, yawLimit, "Z") * 1.045
		assert(halfWidth <= PRODUCTION_MIXED_HALF_WIDTH * crossScale + 1e-3,
			string.format("%s production formation %s exceeds its 45-stud cross bound (%.2f)", name, config.Name, halfWidth))
		assert(halfDepth <= PRODUCTION_MIXED_HALF_DEPTH * alongScale + 1e-3,
			string.format("%s production formation %s exceeds its 123-stud run bound (%.2f)", name, config.Name, halfDepth))
	end
end

local function assertProductionTileSeamConnected(leftForms, rightForms, tileStep, direction, axis, crossScale, alongScale, rotationScale, name)
	local yawLimit = MAX_YAW_DEGREES * rotationScale
	local alongOrientationSign = if axis == "Z" then 1 else -1
	local bestEdgeMargin = -math.huge
	for _, left in ipairs(leftForms) do
		local leftConfig = table.clone(left)
		leftConfig.RadiusX *= crossScale
		leftConfig.RadiusZ *= alongScale
		local leftHalfX, leftHalfZ = inscribedCoreHalfExtents(leftConfig, yawLimit)
		for _, right in ipairs(rightForms) do
			local rightConfig = table.clone(right)
			rightConfig.RadiusX *= crossScale
			rightConfig.RadiusZ *= alongScale
			local rightHalfX, rightHalfZ = inscribedCoreHalfExtents(rightConfig, yawLimit)
			local crossDelta = math.abs(left.CenterX - right.CenterX) * crossScale
			local alongDelta = math.abs(tileStep
				+ direction * alongOrientationSign * (right.CenterZ - left.CenterZ) * alongScale)
			local overlapX = leftHalfX + rightHalfX - crossDelta
				- 2 * MAX_POSITION_JITTER_X * crossScale
			local overlapZ = leftHalfZ + rightHalfZ - alongDelta
				- 2 * MAX_POSITION_JITTER_Z * alongScale
			bestEdgeMargin = math.max(bestEdgeMargin, math.min(overlapX, overlapZ))
		end
	end
	assert(bestEdgeMargin >= MIN_CORE_OVERLAP,
		string.format("%s adjacent production tiles may gap (best core seam margin %.2f)", name, bestEdgeMargin))
end

local PRODUCTION_FORMATION_PLACEMENT_OFFSETS = {
	["MixedNearMidShelf"] = { CenterX = 20.6, CenterZ = 12 },
	["MixedAnchor07"] = { CenterX = 8, CenterZ = 0 },
	["MixedNearForegroundOutcrop"] = { CenterX = 1.7, CenterZ = -14 },
	["MixedFarBackgroundOutcrop"] = { CenterX = 0, CenterZ = 5 },
	["MixedNearRidge54"] = { CenterX = 0.5, CenterZ = 8 },
	["MixedFarPillar54"] = { CenterX = -0.5, CenterZ = -8 },
}

local function makeJunctionFormationConfig(name, profileKind, centerX, centerZ, height)
	return {
		Name = name,
		ProfileKind = profileKind,
		CenterX = centerX,
		CenterZ = centerZ,
		RadiusX = 26,
		RadiusZ = 26,
		RotationDegrees = 0,
		CapScale = if profileKind == "Faceted" then 1.16 else 1.01,
		CapThickness = if profileKind == "Faceted" then 2.4 else 1.6,
		-- A 0.60 square stays inside both profiles after a conservative 0.909
		-- upper-ring shrink for contour wobble and the Border vertex scaling.
		CoreHalfXScale = 0.60,
		CoreHalfZScale = 0.60,
		TopScale = if profileKind == "Terrain" then 0.76 else nil,
		Height = if profileKind == "Terrain" then height else nil,
		Layers = if profileKind == "Faceted" then {
			{ TopScale = 0.76, Height = height * 0.48 },
			{ TopScale = 0.56, Height = height * 0.52 },
		} else nil,
	}
end

local JUNCTION_HEIGHT_PATTERN = { 26, 34, 25, 31, 24, 29, 27, 33, 25, 30, 26, 32 }

local function getJunctionFormationMinimumHeight(config)
	if config.ProfileKind == "Faceted" then
		return config.Layers[1].Height * 0.90
	end
	return config.Height * 0.90
end

local function getJunctionCoreHalfExtents(config)
	-- Inscribed rectangles stay inside the slightly varied, near-zero-yaw cores.
	return inscribedCoreHalfExtents(config, 0.75)
end

local function junctionCoreOverlapMargin(leftCenter, leftHalfX, leftHalfZ, rightCenter, rightHalfX, rightHalfZ, jitterCount)
	local overlapX = leftHalfX + rightHalfX - math.abs(leftCenter.X - rightCenter.X)
		- jitterCount * MAX_POSITION_JITTER_X
	local overlapZ = leftHalfZ + rightHalfZ - math.abs(leftCenter.Z - rightCenter.Z)
		- jitterCount * MAX_POSITION_JITTER_Z
	return math.min(overlapX, overlapZ)
end

local function makeJunctionSources(name, firstCenter, lastCenter, origin, connectorCount)
	local profileRandom = Random.new(getStableProductionSeed(name .. "JunctionProfiles" .. tostring(connectorCount)))
	local repeatedProfile = if profileRandom:NextInteger(1, 2) == 1 then "Terrain" else "Faceted"
	local otherProfile = if repeatedProfile == "Terrain" then "Faceted" else "Terrain"
	local sources = table.create(connectorCount)
	local centers = table.create(connectorCount)
	for index = 1, connectorCount do
		local alpha = if connectorCount == 1 then 0.5 else (index - 1) / (connectorCount - 1)
		local worldCenter = firstCenter:Lerp(lastCenter, alpha)
		local profileKind = if index % 2 == 1 then repeatedProfile else otherProfile
		local heightIndex = ((index - 1) % #JUNCTION_HEIGHT_PATTERN) + 1
		local source = makeJunctionFormationConfig(
			string.format("%s_MesaConnector%02d", name, index),
			profileKind,
			worldCenter.X - origin.X,
			worldCenter.Z - origin.Z,
			JUNCTION_HEIGHT_PATTERN[heightIndex]
		)
		sources[index] = source
		centers[index] = worldCenter
	end
	return sources, centers
end

function MesaShapeShowcase.CreateProductionMixedJunction(parent, configuration)
	assert(parent ~= nil, "CreateProductionMixedJunction requires a parent")
	assert(type(configuration) == "table", "CreateProductionMixedJunction requires junction configuration")
	assert(type(configuration.Name) == "string" and configuration.Name ~= "",
		"Production mesa junction needs a name")
	assert(typeof(configuration.Center) == "Vector3" and type(configuration.FloorY) == "number",
		"Production mesa junction requires a Vector3 center and numeric floor")
	assert(type(configuration.EndpointA) == "table" and type(configuration.EndpointB) == "table",
		"Production mesa junction requires two terminal layout cores")

	local endpointA = configuration.EndpointA
	local endpointB = configuration.EndpointB
	assert(typeof(endpointA.Center) == "Vector3" and typeof(endpointB.Center) == "Vector3",
		"Production mesa junction endpoints must have Vector3 centers")
	assert(type(endpointA.HalfX) == "number" and type(endpointA.HalfZ) == "number"
		and type(endpointB.HalfX) == "number" and type(endpointB.HalfZ) == "number",
		"Production mesa junction endpoints must include inscribed horizontal half-extents")
	assert(type(endpointA.BottomY) == "number" and type(endpointA.TopY) == "number"
		and type(endpointB.BottomY) == "number" and type(endpointB.TopY) == "number",
		"Production mesa junction endpoints must include vertical extents")

	local startCenter = Vector3.new(endpointA.Center.X, configuration.FloorY, endpointA.Center.Z)
	local endCenter = Vector3.new(endpointB.Center.X, configuration.FloorY, endpointB.Center.Z)
	local bridgeDirection = endCenter - startCenter
	if bridgeDirection.Magnitude <= EPSILON then
		local outward = configuration.OutwardDirection or Vector3.new(0, 0, 1)
		bridgeDirection = Vector3.new(outward.X, 0, outward.Z)
	end
	assert(bridgeDirection.Magnitude > EPSILON, "Production mesa junction endpoints cannot occupy the same point")
	bridgeDirection = bridgeDirection.Unit
	local inset = math.min(8, (endCenter - startCenter).Magnitude * 0.15)
	local firstBridgeCenter = startCenter + bridgeDirection * inset
	local lastBridgeCenter = endCenter - bridgeDirection * inset
	local origin = Vector3.new(configuration.Center.X, configuration.FloorY, configuration.Center.Z)

	local sources = nil
	local centers = nil
	local sourceHalfExtents = nil
	local connectorCount = 2
	while connectorCount <= 12 do
		sources, centers = makeJunctionSources(
			configuration.Name,
			firstBridgeCenter,
			lastBridgeCenter,
			origin,
			connectorCount
		)
		sourceHalfExtents = table.create(connectorCount)
		for index, source in ipairs(sources) do
			sourceHalfExtents[index] = table.pack(getJunctionCoreHalfExtents(source))
		end

		local minimumTopA = configuration.FloorY + getJunctionFormationMinimumHeight(sources[1]) * 0.94
		local lastIndex = #sources
		local minimumTopB = configuration.FloorY + getJunctionFormationMinimumHeight(sources[lastIndex]) * 0.94
		local connected = endpointA.TopY > configuration.FloorY
			and endpointA.BottomY < minimumTopA
			and endpointB.TopY > configuration.FloorY
			and endpointB.BottomY < minimumTopB
			and junctionCoreOverlapMargin(
				centers[1],
				sourceHalfExtents[1][1],
				sourceHalfExtents[1][2],
				endpointA.Center,
				endpointA.HalfX,
				endpointA.HalfZ,
				1
			) >= MIN_CORE_OVERLAP
			and junctionCoreOverlapMargin(
				centers[lastIndex],
				sourceHalfExtents[lastIndex][1],
				sourceHalfExtents[lastIndex][2],
				endpointB.Center,
				endpointB.HalfX,
				endpointB.HalfZ,
				1
			) >= MIN_CORE_OVERLAP
		for index = 2, lastIndex do
			connected = connected and junctionCoreOverlapMargin(
				centers[index - 1],
				sourceHalfExtents[index - 1][1],
				sourceHalfExtents[index - 1][2],
				centers[index],
				sourceHalfExtents[index][1],
				sourceHalfExtents[index][2],
				2
			) >= MIN_CORE_OVERLAP
		end
		if connected then
			break
		end
		connectorCount += 1
	end
	assert(connectorCount <= 12 and sources and centers and sourceHalfExtents,
		string.format("%s junction could not connect its actual terminal mesa cores", configuration.Name))

	local estimatedParts = 0
	local estimatedCollisionParts = 0
	for _, source in ipairs(sources) do
		estimatedParts += getFormationBasePartCount(source)
		estimatedCollisionParts += getFormationCollisionPartCount(source)
	end
	local existingPartCount = parent:GetAttribute("World1MixedMesaEstimatedBasePartCount") or 0
	local estimatedTotal = existingPartCount + estimatedParts
	assert(estimatedTotal <= PRODUCTION_PART_BUDGET,
		string.format("Production mixed boundaries and junctions exceed the %d-part budget", PRODUCTION_PART_BUDGET))
	parent:SetAttribute("World1MixedMesaEstimatedBasePartCount", estimatedTotal)
	local existingCollisionPartCount = parent:GetAttribute("World1MixedMesaEstimatedCollisionPartCount") or 0
	local estimatedCollisionTotal = existingCollisionPartCount + estimatedCollisionParts
	assert(estimatedCollisionTotal <= PRODUCTION_COLLISION_PART_BUDGET,
		string.format("Production mesa collision envelopes exceed the %d-part budget", PRODUCTION_COLLISION_PART_BUDGET))
	parent:SetAttribute("World1MixedMesaEstimatedCollisionPartCount", estimatedCollisionTotal)
	parent:SetAttribute("World1MixedMesaJunctionCount", (parent:GetAttribute("World1MixedMesaJunctionCount") or 0) + 1)

	local junction = Instance.new("Model")
	junction.Name = configuration.Name .. "MixedMesaJunction"
	junction.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	markModel(junction, configuration.Name, true)
	junction:SetAttribute("BoundaryJunction", true)
	junction:SetAttribute("FormationCount", #sources)
	junction:SetAttribute("EstimatedBasePartCount", estimatedParts)
	junction:SetAttribute("EstimatedCollisionPartCount", estimatedCollisionParts)
	junction:SetAttribute("JunctionPosition", configuration.Center)
	junction:SetAttribute("ActualOutlineBridgePosition", (startCenter + endCenter) * 0.5)
	junction:SetAttribute("ConnectedTerminalCoreA", endpointA.Center)
	junction:SetAttribute("ConnectedTerminalCoreB", endpointB.Center)

	local backdropBatch = if CliffBackdrop.Enabled(origin) then {} else nil
	local variationRandom = Random.new(getStableProductionSeed(configuration.Name .. "JunctionVariation"))
	for _, source in ipairs(sources) do
		local config = copyAndVary(source, variationRandom, source.ProfileKind)
		config.Name = source.Name
		createFormation(junction, origin, config, configuration.Name, {
			OrientationYaw = 0,
			RunName = configuration.Name,
			EnableCollision = true,
			BackdropBatch = backdropBatch,
		})
	end
	if backdropBatch then CliffBackdrop.Apply(junction,backdropBatch) end
	junction.Parent = parent
	return #sources, estimatedParts
end
function MesaShapeShowcase.CreateProductionMixedRun(parent, configuration)
	assert(parent ~= nil, "CreateProductionMixedRun requires a parent")
	assert(type(configuration) == "table", "CreateProductionMixedRun requires run configuration")
	assert(configuration.Axis == "X" or configuration.Axis == "Z", "Production boundary axis must be X or Z")
	assert(type(configuration.Name) == "string" and configuration.Name ~= "", "Production boundary needs a name")
	assert(type(configuration.StartCoordinate) == "number" and type(configuration.EndCoordinate) == "number",
		"Production boundary run coordinates must be numbers")
	assert(type(configuration.Coordinate) == "number" and type(configuration.FloorY) == "number",
		"Production boundary plane and floor must be numbers")


	local alongScale = configuration.AlongScale or 1.2
	local crossScale = configuration.CrossScale or 0.9
	local rotationScale = configuration.RotationScale or 1
	assert(alongScale > 0 and crossScale > 0 and rotationScale >= 0 and rotationScale <= 1,
		"Production boundary scales must be positive and rotation scale must be from 0 to 1")
	local runLength = math.abs(configuration.EndCoordinate - configuration.StartCoordinate)
	if runLength <= EPSILON then
		return 0, 0
	end

	-- The first and last tile centers sit one template half-depth inside the
	-- clearance-clamped run endpoints, so caps and outcrops stay out of paths.
	local halfRun = PRODUCTION_MIXED_HALF_DEPTH * alongScale
	local coveredLength = 2 * halfRun
	local tileCount = math.max(1, math.ceil(math.max(0, runLength - coveredLength) / PRODUCTION_TILE_SPACING) + 1)
	local tileSpan = runLength - coveredLength
	local tileStep = if tileCount > 1 then tileSpan / (tileCount - 1) else 0
	assert(tileStep <= PRODUCTION_TILE_SPACING + 1e-3,
		"Production mixed boundary tiles exceed the approved overlap spacing")
	local direction = configuration.EndCoordinate >= configuration.StartCoordinate and 1 or -1

	local halfCross = PRODUCTION_MIXED_HALF_WIDTH * crossScale
	local crossCenter = configuration.CrossCenter
	if type(crossCenter) ~= "number" then
		local interiorSide = configuration.InteriorSide or 0
		local outboardSide = if interiorSide == 0 then 0 else -interiorSide
		crossCenter = configuration.Coordinate + outboardSide * (halfCross - (configuration.CollisionOverlap or 12.5))
	end
	if type(configuration.AllowedCrossRange) == "table" then
		assert(crossCenter - halfCross >= configuration.AllowedCrossRange.Minimum - 1e-3,
			string.format("%s mixed boundary crosses its near-side clearance", configuration.Name))
		assert(crossCenter + halfCross <= configuration.AllowedCrossRange.Maximum + 1e-3,
			string.format("%s mixed boundary crosses its far-side clearance", configuration.Name))
	end
	local interiorSide = configuration.InteriorSide or 0
	if interiorSide > 0 then
		assert(crossCenter + halfCross <= configuration.Coordinate + (configuration.CollisionOverlap or 12.5) + 1e-3,
			string.format("%s mixed boundary intrudes too far into its playable side", configuration.Name))
	elseif interiorSide < 0 then
		assert(crossCenter - halfCross >= configuration.Coordinate - (configuration.CollisionOverlap or 12.5) - 1e-3,
			string.format("%s mixed boundary intrudes too far into its playable side", configuration.Name))
	end

	local formsByTile = table.create(tileCount)
	local partCountsByTile = table.create(tileCount)
	local collisionPartCountsByTile = table.create(tileCount)
	local estimatedParts = 0
	local estimatedCollisionParts = 0
	for tileIndex = 1, tileCount do
		local styleSeed = getStableProductionSeed(configuration.Name .. "Profiles" .. tostring(tileIndex))
		local forms, terrainCount, facetedCount = makeMixedConfigSequence(styleSeed)
		for _, source in ipairs(forms) do
			local offset = PRODUCTION_FORMATION_PLACEMENT_OFFSETS[source.Name]
			if offset then
				source.CenterX += offset.CenterX
				source.CenterZ += offset.CenterZ
			end
		end
		assert(#forms == MIXED_FORMATION_COUNT,
			string.format("%s production tile must retain all %d gallery formations", configuration.Name, MIXED_FORMATION_COUNT))
		assert(terrainCount > 0 and facetedCount > 0,
			"Production mixed boundary must include both approved profiles on every tile")
		local sameZBranchStations = {}
		for index, source in ipairs(forms) do
			for otherIndex = index + 1, #forms do
				local other = forms[otherIndex]
				if math.abs(source.CenterZ - other.CenterZ) <= 1e-4
					and math.abs(source.CenterX - other.CenterX) > 1e-4
				then
					sameZBranchStations[source.CenterZ] = true
				end
			end
		end
		local sameZBranchStationCount = 0
		for _ in pairs(sameZBranchStations) do
			sameZBranchStationCount += 1
		end
		assert(sameZBranchStationCount >= #MIXED_BRANCHES,
			string.format("%s production tile lost approved same-depth formations", configuration.Name))
		assertProductionFormsWithinBounds(forms, crossScale, alongScale, rotationScale, configuration.Name)
		assertProductionFormsConnected(forms, crossScale, alongScale, rotationScale, configuration.Name)
		if tileIndex > 1 then
			assertProductionTileSeamConnected(
				formsByTile[tileIndex - 1],
				forms,
				tileStep,
				direction,
				configuration.Axis,
				crossScale,
				alongScale,
				rotationScale,
				configuration.Name
			)
		end
		local tilePartCount = 0
		local tileCollisionPartCount = 0
		for _, source in ipairs(forms) do
			tilePartCount += getFormationBasePartCount(source)
			tileCollisionPartCount += getFormationCollisionPartCount(source)
		end
		assert(tilePartCount <= PRODUCTION_TILE_PART_BUDGET,
			string.format("Production mixed tile exceeds its %d-part bound", PRODUCTION_TILE_PART_BUDGET))
		assert(tileCollisionPartCount <= PRODUCTION_TILE_COLLISION_PART_BUDGET,
			string.format("Production mesa collision tile exceeds its %d-part bound", PRODUCTION_TILE_COLLISION_PART_BUDGET))
		formsByTile[tileIndex] = forms
		partCountsByTile[tileIndex] = tilePartCount
		collisionPartCountsByTile[tileIndex] = tileCollisionPartCount
		estimatedParts += tilePartCount
		estimatedCollisionParts += tileCollisionPartCount
	end
	local existingPartCount = parent:GetAttribute("World1MixedMesaEstimatedBasePartCount") or 0
	local estimatedTotal = existingPartCount + estimatedParts
	assert(estimatedTotal <= PRODUCTION_PART_BUDGET,
		string.format("Production mixed boundaries exceed the %d-part budget", PRODUCTION_PART_BUDGET))
	parent:SetAttribute("World1MixedMesaEstimatedBasePartCount", estimatedTotal)
	local existingCollisionPartCount = parent:GetAttribute("World1MixedMesaEstimatedCollisionPartCount") or 0
	local estimatedCollisionTotal = existingCollisionPartCount + estimatedCollisionParts
	assert(estimatedCollisionTotal <= PRODUCTION_COLLISION_PART_BUDGET,
		string.format("Production mesa collision envelopes exceed the %d-part budget", PRODUCTION_COLLISION_PART_BUDGET))
	parent:SetAttribute("World1MixedMesaEstimatedCollisionPartCount", estimatedCollisionTotal)
	parent:SetAttribute("World1MixedMesaTileCount", (parent:GetAttribute("World1MixedMesaTileCount") or 0) + tileCount)

	local orientationYaw = if configuration.Axis == "X" then -math.pi * 0.5 else 0
	local tileSeedRoot = getStableProductionSeed(configuration.Name)
	for tileIndex = 1, tileCount do
		local alongCenter
		if tileCount == 1 then
			alongCenter = (configuration.StartCoordinate + configuration.EndCoordinate) * 0.5
		else
			alongCenter = configuration.StartCoordinate + direction * (halfRun + tileSpan * (tileIndex - 1) / (tileCount - 1))
		end
		local origin = if configuration.Axis == "Z"
			then Vector3.new(crossCenter, configuration.FloorY, alongCenter)
			else Vector3.new(alongCenter, configuration.FloorY, crossCenter)

		local forms = formsByTile[tileIndex]
		local tilePartCount = partCountsByTile[tileIndex]
		local tile = Instance.new("Model")
		tile.Name = string.format("%sMixedBoundaryTile%02d", configuration.Name, tileIndex)
		tile.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		tile:SetAttribute("WorldLayoutOwned", true)
		tile:SetAttribute("WorldBoundary", true)
		tile:SetAttribute("BoundaryStyle", "World1MixedMesa")
		tile:SetAttribute("BoundaryRun", configuration.Name)
		tile:SetAttribute("TileIndex", tileIndex)
		tile:SetAttribute("TileCount", tileCount)
		tile:SetAttribute("EstimatedBasePartCount", tilePartCount)
		tile:SetAttribute("EstimatedCollisionPartCount", collisionPartCountsByTile[tileIndex])

		local random = Random.new(getStableProductionSeed(configuration.Name .. "TileVariation" .. tostring(tileIndex)))
		local profileSequence = table.create(#forms)
		local backdropBatch = if CliffBackdrop.Enabled(origin) then {} else nil
		local dressingCount=0
		local worldDressingCount=parent:GetAttribute("World1CliffTopDressingPartCount") or 0
		for formationIndex, source in ipairs(forms) do
			local config = copyAndVary(source, random, "Mixed")
			config.CenterX *= crossScale
			config.CenterZ *= alongScale
			config.RadiusX *= crossScale
			config.RadiusZ *= alongScale
			config.RotationRadians *= rotationScale
			config.Name = string.format("Formation%02d_%s", formationIndex, source.Name)
			profileSequence[formationIndex] = config.ProfileKind
			-- Dress selected silhouettes only: near outcrop, high anchor,
			-- and distant high outcrop. Leave other tops bare for variation.
			local dressing
			if source.Name=="MixedNearForegroundOutcrop" or source.Name=="MixedAnchor04"
				or source.Name=="MixedFarBackgroundOutcrop" then
				if dressingCount+6<=PRODUCTION_TILE_TOP_DRESSING_BUDGET
					and worldDressingCount+dressingCount+6<=PRODUCTION_TOP_DRESSING_BUDGET then
					dressing=if source.Name=="MixedAnchor04" and (tileIndex+tileSeedRoot)%3==0
						then "Tree" else "Bush"
				end
			end
			local side=configuration.InteriorSide or 0
			if side==0 then side=if (formationIndex+tileIndex)%2==0 then 1 else -1 end
			local formation=createFormation(tile, origin, config, configuration.Name, {
				OrientationYaw = orientationYaw,
				RunName = configuration.Name,
				EnableCollision = true,
				Dressing = dressing,
				DressingSide = side,
				BackdropBatch = backdropBatch,
			})
			dressingCount+=formation:GetAttribute("CliffTopDressingPartCount") or 0
		end
		tile:SetAttribute("FormationCount", #forms)
		tile:SetAttribute("ProfileSequence", table.concat(profileSequence, ","))
		tile:SetAttribute("CliffTopDressingPartCount",dressingCount)
		parent:SetAttribute("World1CliffTopDressingPartCount",worldDressingCount+dressingCount)
		if backdropBatch then CliffBackdrop.Apply(tile,backdropBatch) end
		tile.Parent = parent
	end

	return tileCount, estimatedParts
end

function MesaShapeShowcase.Create(parent, origin)
	assert(parent ~= nil, "MesaShapeShowcase.Create requires a parent")
	assert(typeof(origin) == "Vector3", "MesaShapeShowcase.Create requires a Vector3 midpoint origin")

	local gallery = findGalleryAncestor(parent)
	local galleryOrigin = gallery and gallery:GetAttribute("GalleryOrigin")
	if typeof(galleryOrigin) == "Vector3" then
		assert(math.abs((origin.X - galleryOrigin.X) - PAIR_CENTER_X) <= 1,
			"MesaShapeShowcase.Create expects the three-bay midpoint at GalleryOrigin X-460")
		assert(math.abs((origin.Z - galleryOrigin.Z) - PAIR_CENTER_Z) <= 1,
			"MesaShapeShowcase.Create expects the three-bay row at GalleryOrigin Z-40")
	end

	local existing = parent:FindFirstChild(ROOT_NAME)
	if existing then
		existing:Destroy()
	end

	local samples = Instance.new("Model")
	samples.Name = ROOT_NAME
	-- Child runs stream atomically and independently across the wide gallery.
	samples.ModelStreamingMode = Enum.ModelStreamingMode.Default
	samples:SetAttribute("DevOnly", true)
	samples:SetAttribute("VisualOnly", true)
	samples:SetAttribute("ShowcaseOnly", true)
	samples:SetAttribute("WorldDecoration", ROOT_NAME)
	samples:SetAttribute("SampleCount", 3)
	samples:SetAttribute("BuildStatus", "Building")
	samples:SetAttribute("PairCenterX", origin.X)
	samples:SetAttribute("PairCenterZ", origin.Z)
	samples:SetAttribute("VisibleLengthMinimum", MIN_VISIBLE_WALL_LENGTH)

	local terrainOrigin = origin + Vector3.new(PAIR_X_OFFSETS[1], 0, RUN_CENTER_Z)
	local facetedOrigin = origin + Vector3.new(PAIR_X_OFFSETS[2], 0, RUN_CENTER_Z)
	local mixedOrigin = origin + Vector3.new(PAIR_X_OFFSETS[3], 0, RUN_CENTER_Z)
	local terrainRun = createRun(
		samples,
		TERRAIN_NAME,
		"TERRAIN INSPIRED\nBROAD PLATEAU WALL",
		"TerrainBoundary",
		terrainOrigin,
		TERRAIN_FORMS,
		314_159,
		"Terrain"
	)
	local facetedRun = createRun(
		samples,
		FACETED_NAME,
		"BORDER INSPIRED\nFACETED TERRACE WALL",
		"FacetedBoundary",
		facetedOrigin,
		FACETED_FORMS,
		271_828,
		"Faceted"
	)
	local mixedRun = createRun(
		samples,
		MIXED_NAME,
		"MIXED CLUSTERS\nTERRAIN + BORDER PROFILES",
		"MixedBoundary",
		mixedOrigin,
		MIXED_FORMS,
		MIXED_STYLE_SEED,
		"Mixed"
	)
	mixedRun:SetAttribute("MixedStyleSeed", MIXED_STYLE_SEED)
	mixedRun:SetAttribute("MixedProfileCounts",
		string.format("Terrain:%d,Faceted:%d", MIXED_TERRAIN_COUNT, MIXED_FACETED_COUNT))
	mixedRun:SetAttribute("ConservativeHalfWidthBound", MIXED_GEOMETRY_PROOF.HalfWidth)
	mixedRun:SetAttribute("ConservativeHalfDepthBound", MIXED_GEOMETRY_PROOF.HalfDepth)
	mixedRun:SetAttribute("ConservativeVisibleLengthBound", MIXED_GEOMETRY_PROOF.VisibleLength)
	mixedRun:SetAttribute("CoreOverlapProofMargin", MIXED_GEOMETRY_PROOF.MinimumCoreOverlap)
	mixedRun:SetAttribute("SameZBranchPairCount", MIXED_GEOMETRY_PROOF.SameZBranchPairs)
	mixedRun:SetAttribute("SameZBranchStationCount", MIXED_GEOMETRY_PROOF.SameZBranchStations)
	assert(terrainRun.Parent == samples and facetedRun.Parent == samples and mixedRun.Parent == samples,
		"All three boundary samples must be direct children of the sample root")
	assert(terrainRun.ModelStreamingMode == Enum.ModelStreamingMode.Atomic
		and facetedRun.ModelStreamingMode == Enum.ModelStreamingMode.Atomic
		and mixedRun.ModelStreamingMode == Enum.ModelStreamingMode.Atomic,
		"Each comparison lane must stream as its own atomic sample")
	local directModelCount = 0
	for _, child in ipairs(samples:GetChildren()) do
		if child:IsA("Model") then
			directModelCount += 1
		end
	end
	assert(directModelCount == 3, "MesaBoundarySampleRuns must contain exactly three direct sample Models")
	samples.PrimaryPart = terrainRun.PrimaryPart
	samples:SetAttribute("BuildStatus", "Ready")
	samples.Parent = parent
	return samples
end

return MesaShapeShowcase
