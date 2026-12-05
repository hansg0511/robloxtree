-- Read-only cosmetic snapshot of a server-owned harvested model. The
-- inventory/physics contract is independent of this data. No instances,
-- joints, scripts or unbounded geometry are sent across the pickup remote.
local Appearance = {}
local MAX_PARTS = 64
local MAX_SURFACES = 24
local FACES = {"TopSurface","BottomSurface","FrontSurface","BackSurface","LeftSurface","RightSurface"}

function Appearance.Capture(model)
	if not model or not model:IsA("Model") then return nil end
	local basis = model:GetPivot()
	-- Measure the actual visible geometry below. An authored-section marker
	-- is not a reliable indication of which axis its current pivot uses.
	local pieces = {}
	local low = Vector3.new(math.huge,math.huge,math.huge)
	local high = -low
	local surfaceCount = 0
	for _,part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			if #pieces >= MAX_PARTS or not part:IsA("Part") then return nil end
			local relative = basis:ToObjectSpace(part.CFrame)
			local size = part.Size
			local half = (Vector3.new(math.abs(relative.RightVector.X),math.abs(relative.RightVector.Y),math.abs(relative.RightVector.Z))*size.X
				+Vector3.new(math.abs(relative.UpVector.X),math.abs(relative.UpVector.Y),math.abs(relative.UpVector.Z))*size.Y
				+Vector3.new(math.abs(relative.LookVector.X),math.abs(relative.LookVector.Y),math.abs(relative.LookVector.Z))*size.Z)/2
			local a,b = relative.Position-half,relative.Position+half
			low = Vector3.new(math.min(low.X,a.X),math.min(low.Y,a.Y),math.min(low.Z,a.Z))
			high = Vector3.new(math.max(high.X,b.X),math.max(high.Y,b.Y),math.max(high.Z,b.Z))
			local surfaces = {}
			for _,child in ipairs(part:GetChildren()) do
				if child:IsA("Texture") or child:IsA("Decal") then
					surfaceCount += 1
					if surfaceCount > MAX_SURFACES then return nil end
					local surface = {Class=child.ClassName,Texture=child.Texture,Face=child.Face,
						Color3=child.Color3,Transparency=child.Transparency}
					if child:IsA("Texture") then
						surface.StudsPerTileU=child.StudsPerTileU
						surface.StudsPerTileV=child.StudsPerTileV
						surface.OffsetStudsU=child.OffsetStudsU
						surface.OffsetStudsV=child.OffsetStudsV
					end
					table.insert(surfaces,surface)
				elseif child:IsA("DataModelMesh") or child:IsA("SurfaceAppearance") then
					return nil -- Unsupported assets use the canonical species fallback.
				end
			end
			local faceTypes = {}
			for _,face in ipairs(FACES) do faceTypes[face]=part[face] end
			table.insert(pieces,{Name=part.Name,Size=size,Frame=relative,Shape=part.Shape,
				Color=part.Color,Material=if part.Material==Enum.Material.SmoothPlastic then Enum.Material.Plastic else part.Material,
				MaterialVariant=part.MaterialVariant,Transparency=part.Transparency,Reflectance=0,
				CastShadow=part.CastShadow,
				FaceTypes=faceTypes,Surfaces=surfaces})
		end
	end
	if #pieces==0 then return nil end
	local center=(low+high)/2
	local dimensions=high-low
	-- Every carry slot expects the long axis along local X. Normalize the
	-- measured longest axis, rather than blindly rotating authored drops.
	-- Apply the inverse to all parts and the forward rotation to the
	-- world source frame, preserving their exact initial pose.
	local correction=CFrame.identity
	if dimensions.Y>dimensions.X and dimensions.Y>=dimensions.Z then
		correction=CFrame.Angles(0,0,math.pi/2)
		dimensions=Vector3.new(dimensions.Y,dimensions.X,dimensions.Z)
	elseif dimensions.Z>dimensions.X and dimensions.Z>dimensions.Y then
		correction=CFrame.Angles(0,-math.pi/2,0)
		dimensions=Vector3.new(dimensions.Z,dimensions.Y,dimensions.X)
	end
	for _,piece in ipairs(pieces) do
		piece.Frame=correction:ToObjectSpace(piece.Frame-center)
	end
	return {Pieces=pieces,Dimensions=dimensions},basis*CFrame.new(center)*correction
end

function Appearance.FitScale(recipe,targetSize)
	local size=recipe.Dimensions
	return math.min(targetSize.X/math.max(size.X,0.001),
		targetSize.Y/math.max(size.Y,0.001),targetSize.Z/math.max(size.Z,0.001))
end

-- Build exactly the same visible pieces, with only a uniform size change.
-- Parent/welding/animation remain the responsibility of each caller.
function Appearance.Build(recipe,parent,frame,scale,anchored)
	local parts={}
	for _,piece in ipairs(recipe.Pieces) do
		local part=Instance.new("Part")
		part.Name=piece.Name
		part.Shape=piece.Shape
		part.Material=piece.Material
		part.MaterialVariant=piece.MaterialVariant
		part.Color=piece.Color
		part.Transparency=piece.Transparency
		part.Reflectance=piece.Reflectance
		part.Anchored=anchored
		part.Massless=true
		part.CanCollide=false
		part.CanTouch=false
		part.CanQuery=false
		part.CastShadow=piece.CastShadow~=false
		for _,face in ipairs(FACES) do part[face]=piece.FaceTypes[face] end
		part.Size=piece.Size*scale
		part.CFrame=frame*CFrame.new(piece.Frame.Position*scale)*piece.Frame.Rotation
		local textures={}
		for _,surface in ipairs(piece.Surfaces) do
			local texture=Instance.new(surface.Class)
			texture.Texture=surface.Texture
			texture.Face=surface.Face
			texture.Color3=surface.Color3
			texture.Transparency=surface.Transparency
			if texture:IsA("Texture") then
				texture.StudsPerTileU=surface.StudsPerTileU*scale
				texture.StudsPerTileV=surface.StudsPerTileV*scale
				texture.OffsetStudsU=surface.OffsetStudsU*scale
				texture.OffsetStudsV=surface.OffsetStudsV*scale
				table.insert(textures,{Instance=texture,Source=surface})
			end
			texture.Parent=part
		end
		part.Parent=parent
		table.insert(parts,{Part=part,Source=piece,Textures=textures})
	end
	return parts
end

function Appearance.Transform(parts,frame,scale)
	for _,entry in ipairs(parts) do
		local piece=entry.Source
		entry.Part.Size=piece.Size*scale
		entry.Part.CFrame=frame*CFrame.new(piece.Frame.Position*scale)*piece.Frame.Rotation
		for _,texture in ipairs(entry.Textures) do
			local instance,source=texture.Instance,texture.Source
			instance.StudsPerTileU=source.StudsPerTileU*scale
			instance.StudsPerTileV=source.StudsPerTileV*scale
			instance.OffsetStudsU=source.OffsetStudsU*scale
			instance.OffsetStudsV=source.OffsetStudsV*scale
		end
	end
end

return table.freeze(Appearance)
