-- Shared server-owned palette and chunky log geometry for species visuals.
-- This module contains presentation data only; item identity and size are
-- always supplied by server-owned tree/log records.
local SpeciesVisuals = {}
local MaterialDefinitions = require(game.ServerScriptService.Economy.MaterialDefinitions)
local MaterialGeometry = require(game.ReplicatedStorage.Shared.MaterialGeometry)
local replicatedStorage = game:GetService("ReplicatedStorage")
local OakLogAppearance = require(replicatedStorage:WaitForChild("Shared"):WaitForChild("OakLogAppearance"))
local HarvestLogAppearance = require(replicatedStorage.Shared.HarvestLogAppearance)

local PALETTES = {
	Oak = OakLogAppearance.Palette,
	-- A recognizable young tree rather than a bamboo stalk: pale warm bark
	-- and cuboid green foliage, distinct from mature Oaks.
	Sapwood = {
		Bark = Color3.fromRGB(159, 111, 71),
		BarkHighlight = Color3.fromRGB(185, 138, 91),
		BarkShadow = Color3.fromRGB(113, 76, 49),
		CutEnd = Color3.fromRGB(224, 193, 146),
		CutRing = Color3.fromRGB(174, 131, 85),
		CutRingShadow = Color3.fromRGB(122, 91, 61),
		Leaf = Color3.fromRGB(49, 124, 64),
		LeafHighlight = Color3.fromRGB(77, 161, 80),
		LeafShadow = Color3.fromRGB(34, 91, 53),
	},
	Ironwood = {
		Bark = Color3.fromRGB(79, 50, 36),
		BarkHighlight = Color3.fromRGB(116, 76, 49),
		BarkShadow = Color3.fromRGB(52, 38, 31),
		CutEnd = Color3.fromRGB(185, 159, 126),
		CutRing = Color3.fromRGB(145, 116, 82),
		CutRingShadow = Color3.fromRGB(105, 82, 61),
		Leaf = Color3.fromRGB(30, 105, 76),
		LeafHighlight = Color3.fromRGB(48, 141, 91),
		LeafShadow = Color3.fromRGB(23, 77, 63),
	},
	Bamboo = {
		Bark = Color3.fromRGB(127, 179, 80),
		BarkHighlight = Color3.fromRGB(170, 207, 105),
		BarkShadow = Color3.fromRGB(78, 132, 60),
		CutEnd = Color3.fromRGB(224, 219, 145),
		CutRing = Color3.fromRGB(153, 177, 91),
		CutRingShadow = Color3.fromRGB(97, 135, 61),
		Leaf = Color3.fromRGB(63, 151, 68),
		LeafHighlight = Color3.fromRGB(121, 194, 75),
		LeafShadow = Color3.fromRGB(42, 111, 60),
	},
}

local FALLBACK_SPECIES = "Oak"
local CARRY_LOG_LENGTH = 2.15
local CARRY_LOG_DIAMETER = 0.48
local CARRY_CAP_THICKNESS = 0.07
local CARRY_CAP_DIAMETER_RATIO = 0.88

function SpeciesVisuals.GetPalette(speciesId)
	return PALETTES[speciesId] or PALETTES[FALLBACK_SPECIES]
end

function SpeciesVisuals.GetCarryVisualScale(speciesId)
	local definition = MaterialDefinitions.Get(speciesId)
	local scale = definition and definition.CarryVisualScale
	if type(scale) ~= "number" or scale ~= scale or scale <= 0 or scale == math.huge then
		return 1
	end
	return math.clamp(scale, 0.05, 4)
end

local function hasNonemptyText(value)
	return type(value) == "string" and string.match(value, "%S") ~= nil
end

local function isValidMutationEntry(key, value)
	-- Mutation records are server-owned maps keyed by a nonempty mutation name.
	-- Empty strings, false flags, non-finite numbers, and malformed values are
	-- ignored so corrupt profile data cannot make an ordinary log look rare.
	if not hasNonemptyText(key) then
		return false
	end

	if type(value) == "string" then
		return hasNonemptyText(value)
	elseif type(value) == "number" then
		return value == value and value > -math.huge and value < math.huge
	elseif type(value) == "boolean" then
		return value
	end

	return false
end

function SpeciesVisuals.IsRareLog(logRecord)
	if type(logRecord) ~= "table" or type(logRecord.Mutations) ~= "table" then
		return false
	end

	for key, value in pairs(logRecord.Mutations) do
		if isValidMutationEntry(key, value) then
			return true
		end
	end

	return false
end

local function configurePart(part)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = true
	OakLogAppearance.SetSmoothSurfaces(part)
	return part
end

local function addEndGrain(cap, direction, length, diameter, sizeScale, palette, isOak)
	local layers = OakLogAppearance.GetEndGrainLayerDefinitions(direction, length, diameter, sizeScale, palette, isOak)
	for _, layer in ipairs(layers) do
		local grain = configurePart(Instance.new("Part"))
		grain.Name = layer.Name
		grain.Shape = Enum.PartType.Cylinder
		grain.Size = layer.Size
		grain.CFrame = CFrame.new(layer.Position)
		grain.Color = layer.Color
		grain.Material = Enum.Material.Plastic
		grain.TopSurface = Enum.SurfaceType.Smooth
		grain.BottomSurface = Enum.SurfaceType.Smooth
		if isOak then
			OakLogAppearance.SetSmoothSurfaces(grain)
		end
		grain.Parent = cap

		local weld = Instance.new("WeldConstraint")
		weld.Name = "LogGrowthRingWeld"
		weld.Part0 = cap
		weld.Part1 = grain
		weld.Parent = grain
	end
end

local function addBarkStrips(handle, length, diameter, sizeScale, palette, isOak)
	local faces = OakLogAppearance.GetBarkStripDefinitions(length, diameter, sizeScale, palette, isOak)
	for _, definition in ipairs(faces) do
		local strip = configurePart(Instance.new("Part"))
		strip.Name = definition.Name
		strip.Size = definition.Size
		strip.CFrame = CFrame.new(definition.Position)
		strip.Color = definition.Color
		strip.Material = Enum.Material.Plastic
		strip.TopSurface = Enum.SurfaceType.Smooth
		strip.BottomSurface = Enum.SurfaceType.Smooth
		if isOak then
			OakLogAppearance.SetSmoothSurfaces(strip)
		end
		strip.Parent = handle

		local weld = Instance.new("WeldConstraint")
		weld.Name = "LogBarkWeld"
		weld.Part0 = handle
		weld.Part1 = strip
		weld.Parent = strip
	end
end

local function addOakPickupBoundsProxy(handle, length, diameter, sizeScale)
	-- Keep the pre-refinement ground model bounds used by pickup distance checks
	-- while the visible Oak details use fewer parts.
	local proxy = configurePart(Instance.new("Part"))
	proxy.Name = "OakLogBoundsProxy"
	proxy.Size = Vector3.new(
		length + 9 * 0.012 * sizeScale,
		diameter + 0.7 * 0.045 * sizeScale,
		diameter + 0.7 * 0.045 * sizeScale
	)
	proxy.CFrame = handle.CFrame
	proxy.Transparency = 1
	proxy.CastShadow = false
	OakLogAppearance.SetSmoothSurfaces(proxy)
	proxy.Parent = handle

	local weld = Instance.new("WeldConstraint")
	weld.Name = "OakLogBoundsProxyWeld"
	weld.Part0 = handle
	weld.Part1 = proxy
	weld.Parent = proxy
end

-- Creates a server-built wood assembly for an ordinary world drop. The optional
-- visualScale affects only this disposable model; inventory records deliberately
-- have no presentation-scale field.
-- Returns a direct-child Handle plus the direct-child decorative end caps.
function SpeciesVisuals.CreateLogParts(logRecord, handleName, visualScale, physicalDimensions)
	assert(type(logRecord) == "table", "A server-owned log record is required")
	local palette = SpeciesVisuals.GetPalette(logRecord.SpeciesId)
	local modelMultiplier = if type(visualScale) == "number" and visualScale > 0 then visualScale else 1
	local geometryScale = SpeciesVisuals.GetCarryVisualScale(logRecord.SpeciesId) * modelMultiplier
	-- Ground drops use this same carry-log shape multiplied by the caller's
	-- visualScale. A scale of four therefore makes the true body and cap
	-- dimensions exactly four times the unchanged back-stack dimensions.
	local length = CARRY_LOG_LENGTH * geometryScale
	local diameter = CARRY_LOG_DIAMETER * geometryScale
	local height = diameter
	if physicalDimensions then
		local l, w, h = MaterialGeometry.Dimensions(logRecord.SpeciesId, logRecord.SizeScale)
		if l then
			length, diameter, height = l, w, h
			geometryScale = diameter / CARRY_LOG_DIAMETER
		end
	end
	local isOak = logRecord.SpeciesId == "Oak"
	local plainSapwood = logRecord.SpeciesId == "Sapwood"

	local handle = configurePart(Instance.new("Part"))
	handle.Name = handleName or "Handle"
	-- Oak uses the smooth layered treatment approved for standardized logs;
	-- existing non-Oak surface styles and the matching cut ends are preserved.
	handle.Size = Vector3.new(length, height, diameter)
	handle.CFrame = CFrame.new()
	handle.Color = palette.Bark
	handle.Material = Enum.Material.Plastic
	OakLogAppearance.SetSmoothSurfaces(handle)
	handle:SetAttribute("ItemType", "Log")
	handle:SetAttribute("SpeciesId", logRecord.SpeciesId)
	if not plainSapwood then addBarkStrips(handle, length, diameter, geometryScale, palette, isOak) end
	if isOak then
		addOakPickupBoundsProxy(handle, length, diameter, geometryScale)
	end

	local caps = {}
	local capThickness = CARRY_CAP_THICKNESS * geometryScale
	for index, direction in ipairs({ -1, 1 }) do
		local cap = configurePart(Instance.new("Part"))
		cap.Name = "CutEnd" .. index
		cap.Shape = Enum.PartType.Cylinder
		cap.Size = Vector3.new(capThickness, diameter * CARRY_CAP_DIAMETER_RATIO, diameter * CARRY_CAP_DIAMETER_RATIO)
		cap.CFrame = CFrame.new(direction * (length * 0.5 - capThickness * 0.5), 0, 0)
		cap.Color = palette.CutEnd
		cap.Material = Enum.Material.Plastic
		cap.TopSurface = Enum.SurfaceType.Smooth
		cap.BottomSurface = Enum.SurfaceType.Smooth
		if isOak then
			OakLogAppearance.SetSmoothSurfaces(cap)
		end

		local weld = Instance.new("WeldConstraint")
		weld.Name = "LogCutWeld"
		weld.Part0 = handle
		weld.Part1 = cap
		weld.Parent = cap
		if plainSapwood then
			cap.Transparency = 1
			cap.CastShadow = false
		else
			addEndGrain(cap, direction, length, diameter, geometryScale, palette, isOak)
		end
		table.insert(caps, cap)
	end

	return handle, caps
end

-- Physical dimensions compressed uniformly for back cargo. The caller
-- positions and welds the roots to the cargo anchor; Oak details follow.
function SpeciesVisuals.GetBackpackDimensions(logRecord)
	local length, width, height = MaterialGeometry.Dimensions(logRecord.SpeciesId, logRecord.SizeScale or 1)
	if not length then
		local scale = SpeciesVisuals.GetCarryVisualScale(logRecord.SpeciesId)
		return CARRY_LOG_LENGTH * scale, CARRY_LOG_DIAMETER * scale, CARRY_LOG_DIAMETER * scale
	end
	local compression = MaterialGeometry.BACKPACK_COMPRESSION
	return length * compression, width * compression, height * compression
end

function SpeciesVisuals.GetBackpackLayoutScale(logRecord)
	local _, width, height = SpeciesVisuals.GetBackpackDimensions(logRecord)
	return math.max(width, height) / CARRY_LOG_DIAMETER
end
function SpeciesVisuals.CreateCarryLogParts(logRecord, harvestedAppearance, slotCFrame)
	assert(type(logRecord) == "table", "A server-owned log record is required")
	local palette = SpeciesVisuals.GetPalette(logRecord.SpeciesId)
	local length, diameter, height = SpeciesVisuals.GetBackpackDimensions(logRecord)
	local carryScale = SpeciesVisuals.GetBackpackLayoutScale(logRecord)
	local capThickness = CARRY_CAP_THICKNESS * diameter / CARRY_LOG_DIAMETER
	local isOak = logRecord.SpeciesId == "Oak"
	local plainSapwood = logRecord.SpeciesId == "Sapwood"

	local body = configurePart(Instance.new("Part"))
	body.Name = "CarryLogBody"
	body.Size = Vector3.new(length, height, diameter)
	body.CFrame = CFrame.new()
	body.Color = palette.Bark
	body.Material = Enum.Material.Plastic
	OakLogAppearance.SetSmoothSurfaces(body)
	local harvestedParts
	if harvestedAppearance then
		local ok,parts=pcall(function()
			local fit=HarvestLogAppearance.FitScale(harvestedAppearance,body.Size)
			-- Construct the copied parts directly in the final slot frame.
			-- Avoid moving a pre-welded assembly part by part afterwards.
			body.CFrame=slotCFrame or CFrame.identity
			return HarvestLogAppearance.Build(harvestedAppearance,body,body.CFrame,fit,false)
		end)
		if ok and #parts>0 then
			harvestedParts=parts
			body:SetAttribute("HarvestedAppearanceBuilt",true)
			body.Transparency=1
			body.CastShadow=false
		else
			-- A cosmetic failure must not prevent the cargo from appearing.
			for _,child in ipairs(body:GetChildren()) do child:Destroy() end
			harvestedAppearance=nil
			body.CFrame=CFrame.identity
		end
	end
	body:SetAttribute("SpeciesId", logRecord.SpeciesId)
	body:SetAttribute("ItemType", "Log")
	body:SetAttribute("CarryVisualScale", carryScale)

	local caps = {}
	for index, direction in ipairs({ -1, 1 }) do
		local cap = configurePart(Instance.new("Part"))
		cap.Name = "CarryLogCutEnd" .. index
		cap.Shape = Enum.PartType.Cylinder
		cap.Size = Vector3.new(capThickness, diameter * CARRY_CAP_DIAMETER_RATIO, diameter * CARRY_CAP_DIAMETER_RATIO)
		cap.CFrame = CFrame.new(direction * (length * 0.5 - capThickness * 0.5), 0, 0)
		cap.Color = palette.CutEnd
		cap.Material = Enum.Material.Plastic
		cap.TopSurface = Enum.SurfaceType.Smooth
		cap.BottomSurface = Enum.SurfaceType.Smooth
		OakLogAppearance.SetSmoothSurfaces(cap)
		if harvestedAppearance or plainSapwood then
			cap.Transparency = 1
			cap.CastShadow = false
		else
			addEndGrain(cap, direction, length, diameter, diameter/CARRY_LOG_DIAMETER, palette, isOak)
		end
		cap:SetAttribute("SpeciesId", logRecord.SpeciesId)
		cap:SetAttribute("ItemType", "Log")
		table.insert(caps, cap)
	end
	if harvestedParts then
		for _, entry in ipairs(harvestedParts) do
			-- Explicit local rotation/offset; do not rely on a constraint
			-- inferring the rest pose when the assembly enters Workspace.
			local weld=Instance.new("Weld")
			weld.Name="HarvestAppearanceWeld"
			weld.C0=body.CFrame:ToObjectSpace(entry.Part.CFrame)
			weld.C1=CFrame.identity
			weld.Part0=body
			weld.Part1=entry.Part
			weld.Parent=entry.Part
		end
	elseif not plainSapwood then
		addBarkStrips(body, length, diameter, diameter/CARRY_LOG_DIAMETER, palette, isOak)
	end

	return body, caps
end

return SpeciesVisuals
