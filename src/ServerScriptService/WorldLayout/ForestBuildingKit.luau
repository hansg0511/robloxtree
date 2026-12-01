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
		-- Same matte base as the Sapwood floor; keep the approved cartoon
		-- overlay instead of Roblox's realistic native Grass material.
		p.Material = Enum.Material.Sand
		p.Reflectance = 0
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
local function tuft(parent, position, yaw, scale, shade, highlight, heightScale)
	local heights = {0.83, 1.12, 0.70, 0.98, 0.78}
	local widths = {0.25, 0.29, 0.21, 0.27, 0.23}
	local leans = {0.36, 0.26, 0.43, 0.32, 0.40}
	for i = 1, 5 do
		local angle = yaw + (i - 1) * 2.4
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local sideways = Vector3.new(-direction.Z, 0, direction.X)
		local root = position + direction * (0.12 + (i % 3) * 0.055) * scale
		local halfWidth = widths[i] * scale * 0.5
		local tip = root + (direction * leans[i] + Vector3.new(0, heights[i] * (heightScale or 1), 0)) * scale
		-- Keep the blade rooted at ground level, with a sharp tip and a
		-- slightly varied green tone. No thick rectangular wedge profiles.
		local color = shade:Lerp(highlight, (i % 3) * 0.18)
		trianglePrism(parent, "KitGrassBlade" .. i,
			root - sideways * halfWidth, root + sideways * halfWidth, tip,
			0.075 * scale, color, false)
	end
end

-- Broader roadside grass: a tight fan of differently sized, outward-leaning
-- leaves rather than long thin radial needles. Keep the original meadow
-- tuft as-is, since its smaller silhouette was previously approved.
local function roadsideTuft(parent, position, yaw, scale, shade, highlight)
	-- angle offset, height, full base width, lean, root offset
	local blades = {
		{0.10,1.32,0.49,0.46,0.045},
		{2.68,1.12,0.53,0.58,0.065},
		{4.65,0.91,0.54,0.58,0.09},
		{1.35,0.83,0.46,0.47,0.08},
		{3.68,0.62,0.48,0.41,0.11},
		{5.56,0.54,0.44,0.40,0.12},
		{2.02,0.70,0.40,0.35,0.07},
	}
	-- Angle-dependent variation is deterministic and consumes no scatter RNG.
	local variant = 0.88+0.22*(0.5+0.5*math.sin(yaw*3.7))
	for i,b in ipairs(blades) do
		local angle = yaw+b[1]
		local direction = Vector3.new(math.cos(angle),0,math.sin(angle))
		local across = Vector3.new(-direction.Z,0,direction.X)
		local root = position+direction*b[5]*scale
		local left = root-across*b[3]*scale*0.5
		local right = root+across*b[3]*scale*0.5
		local tip = root+(direction*b[4]+Vector3.new(0,b[2]*variant,0))*scale
		-- Two shallow folded faces provide a readable broad blade from
		-- different camera angles, with a subtle center ridge.
		local crease = root+direction*0.08*scale
		local color = shade:Lerp(highlight,0.15+((i*3)%5)*0.13)
		trianglePrism(parent,"RoadsideGrass"..i.."L",left,crease,tip,
			0.075*scale,color:Lerp(shade,0.22),false)
		trianglePrism(parent,"RoadsideGrass"..i.."R",crease,right,tip,
			0.075*scale,color,false)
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
function ForestBuildingKit.CurvedTrail(parent, name, startPosition, endPosition, width, topY, thickness, amplitude, color, material, cartoonDirtPattern)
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
	local pattern = Instance.new("Folder")
	pattern.Name = "CartoonDirtFacets"
	local random = Random.new(40521)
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
			if cartoonDirtPattern then
				-- Source-built stylized dirt: broad, low-contrast patches, not
				-- realistic grit or the green grass texture recoloured brown.
				-- Interpolate within each ribbon quad so patches never spill
				-- over its edges, even on the curved sections.
				local function at(u, v)
					local p = previousLeft:Lerp(previousRight,u):Lerp(left:Lerp(right,u),v)
					return Vector3.new(p.X,topY+0.006,p.Z)
				end
				for j = 1, random:NextInteger(2,3) do
					local u = random:NextNumber(0.13,0.87)
					local du = random:NextNumber(0.055,0.105)
					local v = random:NextNumber(0.27,0.73)
					local dv = random:NextNumber(0.16,0.25)
					local shade = if random:NextNumber() < 0.65
						then color:Lerp(Color3.fromRGB(156,110,62),random:NextNumber(0.15,0.28))
						else color:Lerp(Color3.fromRGB(255,236,183),random:NextNumber(0.18,0.42))
					local a = at(u-du,v-dv)
					local b = at(u+du,v+random:NextNumber(-0.08,0.09))
					local c = at(u+du*random:NextNumber(-0.7,0.4),v+dv)
					trianglePrism(pattern,"DirtFacet"..i.."_"..j,a,b,c,0.010,shade,false)
				end
			end
		end
		previousLeft, previousRight = left, right
	end
	for _, part in ipairs(model:GetChildren()) do
		part.Material = material
		part:SetAttribute("HarvestLandingSurface", true)
		part:SetAttribute("Route", "Forests1To5")
	end
	if cartoonDirtPattern then
		for _, facet in ipairs(pattern:GetChildren()) do
			facet.CastShadow = false
			facet:SetAttribute("ForestKitAsset", "CartoonDirtFacet")
		end
		pattern.Parent = model
		model:SetAttribute("SurfaceTreatment", "CartoonDirtFacets")
	else
		pattern:Destroy()
	end
	model.Parent = parent
	return model
end

-- Original approved Terrain Kit 03 rock_cluster.glb geometry.
-- Seven-point maximum-width rings extracted from the actual GLB in Roblox
-- Y-up coordinates, centered per rock; the four ring profiles reproduce the
-- source mesh (within rounding). No external mesh upload required for Studio.
local SCULPTED_ROCKS = {
	{ Height = 3.1, Ring = {{2.6997,0},{1.5900,-1.5666},{-0.6722,-2.3140},{-2.5391,-0.9608},{-2.4387,0.9227},{-0.6111,2.1035},{1.6963,1.6713}},
		Shades = {130,133,129,143,140,135,145} },
	{ Height = 1.8, Ring = {{1.8690,0},{1.1290,-1.2492},{-0.3451,-1.3341},{-1.6775,-0.7128},{-1.4674,0.6235},{-0.4106,1.5872},{0.9685,1.0716}},
		Shades = {133,144,131,137,134,142,130} },
	{ Height = 1.3, Ring = {{1.0295,0},{0.5972,-0.6127},{-0.2475,-0.8871},{-0.9255,-0.3646},{-0.9338,0.3679},{-0.2250,0.8067},{0.7360,0.7551}},
		Shades = {135,134,138,136,138,140,135} },
}

-- Four rings: broad rounded lower shoulder, asymmetric upper shoulder and
-- a smaller flat crown. Each face is reconstructed as a thin native prism
-- for the Studio study. All geometry is decorative and non-queryable.
function ForestBuildingKit.SculptedRock(parent, position, yaw, scale, variant, flatten)
	local spec = SCULPTED_ROCKS[variant]
	assert(spec, "Unknown sculpted rock variant")
	local model = Instance.new("Model")
	model.Name = "SculptedRock" .. variant
	model:SetAttribute("WorldLayoutOwned", true)
	model:SetAttribute("ForestKitAsset", "TerrainKit03Rock")
	local frame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	local rings = {}
	local profiles = {
		{0.72, 0, 0}, {1, 0.23, 0}, {0.90, 0.72, 0.10}, {0.58, 1, 0.14},
	}
	for j, profile in ipairs(profiles) do
		local ring = {}
		for i, v in ipairs(spec.Ring) do
			ring[i] = frame:PointToWorldSpace(Vector3.new(
				(v[1] * profile[1] + profile[3]) * scale,
				spec.Height * profile[2] * scale * (flatten or 1),
				(v[2] * profile[1] - profile[3]) * scale))
		end
		rings[j] = ring
	end
	local thickness = math.max(0.05, 0.06 * scale)
	local function face(name, a, b, c, color)
		-- The visible face lies on the original mesh plane. Use the same
		-- winding as the exported GLB (outward normals).
		local n = (b-a):Cross(c-a).Unit
		local inset = n * thickness * 0.5
		trianglePrism(model, name, a-inset, b-inset, c-inset, thickness, color, false)
	end
	for j = 1, 3 do
		local lower, upper = rings[j], rings[j+1]
		for i = 1, 7 do
			local k = i % 7 + 1
			local red = math.round(spec.Shades[i] * ({0.90,1,1.04})[j])
			local color = Color3.fromRGB(red, math.round(red*1.06), math.round(red*1.12))
			face("Facet"..j.."_"..i.."a", lower[i],lower[k],upper[k],color)
			face("Facet"..j.."_"..i.."b", lower[i],upper[k],upper[i],color)
		end
	end
	local top = rings[4]
	local center = Vector3.zero
	for _, v in ipairs(top) do center += v end
	center /= #top
	for i = 1, 7 do
		face("Crown"..i, center,top[i],top[i%7+1],Color3.fromRGB(140,149,158))
	end
	model.Parent = parent
	return model
end

-- Keep the exact three-stone arrangement from the approved cluster available.
function ForestBuildingKit.SculptedRockCluster(parent, position, yaw, scale)
	local frame = CFrame.new(position) * CFrame.Angles(0,yaw,0)
	ForestBuildingKit.SculptedRock(parent, position, yaw, scale, 1)
	ForestBuildingKit.SculptedRock(parent, frame:PointToWorldSpace(Vector3.new(3,0,1)*scale), yaw, scale, 2)
	ForestBuildingKit.SculptedRock(parent, frame:PointToWorldSpace(Vector3.new(-2.6,0,1.4)*scale), yaw, scale, 3)
end

-- Mesh-derived Rock Kit 04b. Reconstruct the exact saved silhouette as
-- noninteractive face prisms for Studio; actual MeshParts are a future import.
local Rock04Data = require(script.Parent.RockKit04Data)
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function digit(s, i)
	return string.find(alphabet, string.sub(s,i,i),1,true) - 1
end
local function coordinate(s,i)
	return (digit(s,i)*64 + digit(s,i+1) - 2048) / 500
end

-- Exact rotated horizontal footprint samples, for placing rocks against
-- curved trail boundaries without guessing from the bounding circle.
function ForestBuildingKit.Rock04FootprintOffsets(name, yaw, scale)
	local data = assert(Rock04Data[name], "Unknown Rock Kit 04 asset")
	local rotation = CFrame.Angles(0,yaw,0)
	local offsets = {}
	local vertices = data[1]
	for i = 1, #vertices, 6 do
		local v = rotation:VectorToWorldSpace(Vector3.new(
			coordinate(vertices,i),0,coordinate(vertices,i+4))*scale)
		table.insert(offsets,Vector2.new(v.X,v.Z))
	end
	return offsets
end

function ForestBuildingKit.Rock04(parent, position, yaw, scale, name, baseColor)
	local data = assert(Rock04Data[name], "Unknown Rock Kit 04 asset")
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("WorldLayoutOwned", true)
	model:SetAttribute("ForestKitAsset", "RockKit04b")
	local frame = CFrame.new(position) * CFrame.Angles(0,yaw,0)
	local vertices, faces = data[1], data[2]
	local points = {}
	for i = 1, #vertices, 6 do
		table.insert(points, frame:PointToWorldSpace(Vector3.new(
			coordinate(vertices,i),coordinate(vertices,i+2),coordinate(vertices,i+4))*scale))
	end
	local thickness = math.max(0.015, math.min(0.045,scale*0.025))
	for i = 1, #faces, 4 do
		local a,b,c = points[digit(faces,i)+1], points[digit(faces,i+1)+1], points[digit(faces,i+2)+1]
		local cross = (b-a):Cross(c-a)
		if cross.Magnitude > 0.000001 then
			local inset = cross.Unit * thickness * 0.5
			local red = digit(faces,i+3)+110
			local color = if baseColor then Color3.new(
				math.clamp(baseColor.R*red/139,0,1),
				math.clamp(baseColor.G*red/139,0,1),
				math.clamp(baseColor.B*red/139,0,1))
				else Color3.fromRGB(red,math.round(red*143/139),math.round(red*153/139))
			trianglePrism(model, "Face"..i, a-inset,b-inset,c-inset,thickness,color,false)
		end
	end
	model.Parent = parent
	return model
end

-- Approved cuboid bush concepts 1 and 4. Native Parts suit the intentionally
-- rectangular silhouettes and avoid the old rock-like faceted mound.
-- Each record is x, baseY, z, width, height, depth, palette shade.
-- Keep the envelope within the existing tree-pocket radius (2.05 studs).
local BUSH_BLOCKS = {
	{
		{-0.48,0.19,0.04,1.45,0.94,1.35,2},
		{0.60,0.18,0.02,1.42,0.98,1.38,2},
		{-1.00,0.44,-0.08,1.20,0.79,1.18,3},
		{0.97,0.50,0.13,1.20,0.73,1.20,3},
		{-0.18,0.43,0.77,1.33,0.79,0.92,3},
		{0.16,0.49,-0.70,1.42,0.75,0.93,2},
		{-0.66,0.94,-0.27,1.12,0.67,1.06,3},
		{0.58,0.99,-0.28,1.10,0.63,1.02,2},
		{0.11,1.05,0.30,1.27,0.67,1.12,4},
		{-0.15,1.52,-0.10,1.18,0.48,0.91,4},
		{-0.79,0.70,0.58,0.77,0.47,0.64,4},
		{0.77,0.76,-0.57,0.70,0.43,0.76,4},
	},
	{
		{-0.50,0,-0.06,1.56,0.88,1.42,1},
		{0.61,0,-0.05,1.43,0.83,1.34,1},
		{-1.00,0.26,0.09,1.18,0.82,1.20,2},
		{0.99,0.34,-0.11,1.16,0.78,1.20,2},
		{0.04,0.15,0.77,1.25,0.78,0.88,2},
		{-0.53,0.63,-0.42,1.04,0.63,0.94,2},
		{0.65,0.65,-0.43,0.98,0.58,0.89,2},
		{-0.10,0.73,-0.02,1.57,0.83,1.16,3},
	},
}

function ForestBuildingKit.Bush(parent, position, yaw, scale, variant, color)
	variant=variant or 1
	local blocks=assert(BUSH_BLOCKS[variant],"Unknown bush variant")
	color=color or Color3.fromRGB(91,162,79)
	local mid=color:Lerp(Color3.fromRGB(97,166,39),0.48)
	local palette={
		mid:Lerp(Color3.fromRGB(36,91,32),0.42),
		mid:Lerp(Color3.fromRGB(42,108,33),0.20),
		mid:Lerp(Color3.fromRGB(143,194,53),0.30),
		mid:Lerp(Color3.fromRGB(166,211,63),0.57),
	}
	local frame=CFrame.new(position)*CFrame.Angles(0,yaw,0)
	local model=Instance.new("Model")
	model.Name=if variant==1 then "CuboidClusterBush" else "CuboidHedgeBush"
	model:SetAttribute("WorldLayoutOwned",true)
	model:SetAttribute("ForestKitAsset","CuboidBush")
	model:SetAttribute("BushVariant",variant)
	local function block(name,x,y,z,w,h,d,c)
		return prop(model,name,Vector3.new(w,h,d)*scale,
			frame*CFrame.new(x*scale,(y+h/2)*scale,z*scale),c)
	end
	if variant==1 then
		-- Two short stems peek out beneath the dense leaf canopy.
		for i=1,3 do
			local x=(i-2)*0.30
			prop(model,"Twig"..i,Vector3.new(0.16,0.52,0.18)*scale,
				frame*CFrame.new(x*scale,0.25*scale,(i%2)*0.10*scale)
					*CFrame.Angles(0,0,math.rad((2-i)*19)),
				Color3.fromRGB(104,77,41))
		end
	end
	for i,spec in ipairs(blocks) do
		local x,y,z,w,h,d,t=table.unpack(spec)
		if variant==1 then
			block("LeafBlock"..i,x,y,z,w,h,d,palette[t])
		else
			-- Hedge concept: bright flat tops and angular leaf fringes.
			-- The cap replaces the top of the body; no coplanar top faces.
			local capH=h*0.24
			local edgeY=y+h-capH
			local capColor=palette[math.min(4,t+1)]
			block("HedgeBody"..i,x,y,z,w,h-capH,d,palette[t])
			block("HedgeCap"..i,x,edgeY,z,w,capH,d,capColor)
			if t>=2 then
				for side=1,4 do
					local half=if side%2==1 then w/2 else d/2
					local depth=if side%2==1 then d/2 else w/2
					local rotation=CFrame.Angles(0,(side-1)*math.pi/2,0)
					local faceFrame=frame*CFrame.new(x*scale,edgeY*scale,z*scale)*rotation
					local function point(u,v)
						return faceFrame:PointToWorldSpace(Vector3.new(u*scale,v*scale,(depth+0.015)*scale))
					end
					for leaf=1,2 do
						local l=-half+(leaf-1)*half
						local r=l+half
						local tip=l+half*(if (i+leaf+side)%2==0 then 0.35 else 0.67)
						trianglePrism(model,"LeafFringe"..i.."_"..side.."_"..leaf,
							point(l,0),point(r,0),point(tip,-h*(0.16+0.04*((i+leaf)%3))),
							0.03*scale,capColor,false)
					end
				end
			end
		end
	end
	model.Parent=parent
	return model
end

ForestBuildingKit.ApplyCartoonTexture = applyCartoonTexture
ForestBuildingKit.CartoonTextureId = CARTOON_TEXTURE
ForestBuildingKit.PolygonLayer = layer
ForestBuildingKit.FacetedRock = detailRock
ForestBuildingKit.DecorativePart = prop
ForestBuildingKit.GrassTuft = tuft
ForestBuildingKit.RoadsideGrassTuft = roadsideTuft
ForestBuildingKit.Flower = flower
ForestBuildingKit.FlowerColors = table.freeze(FLOWER_COLORS)
return table.freeze(ForestBuildingKit)
