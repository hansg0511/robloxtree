-- Studio backdrop experiment: watertight, faceted rock and turf meshes.
-- Batch one rock and one grass MeshPart per boundary tile; no asset upload.
-- Existing collision envelopes and junction markers remain authoritative.
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Cliff = {}
local ROCK = Color3.fromRGB(181,143,106)
local TURF = Color3.fromRGB(113,173,83)

function Cliff.Enabled(origin)
	-- Keep this trial around the Sapwood corridor and out of published worlds.
	return RunService:IsStudio() and origin.Z < 390 and origin.Z > -40
		and origin.X < 60 and origin.X > -300
end

local function addTriangle(data,a,b,c,outward)
	local cross=(b-a):Cross(c-a)
	if cross.Magnitude<0.0001 then return end
	if cross:Dot(outward)<0 then b,c=c,b end
	table.insert(data,{a,b,c})
end

local function ring(points,anchor,y,scale,phase,wobble)
	local result={}
	for i,p in ipairs(points) do
		local factor=scale*(1+wobble*math.sin(i*1.73+phase))
		local v=anchor+(p-anchor)*factor
		result[i]=Vector3.new(v.X,y,v.Z)
	end
	return result
end

local function shell(data,lower,upper,anchor)
	for i,a in ipairs(lower) do
		local j=i%#lower+1
		local b=lower[j]
		local outward=Vector3.new((a.X+b.X)/2-anchor.X,0,(a.Z+b.Z)/2-anchor.Z)
		addTriangle(data,a,b,upper[j],outward)
		addTriangle(data,a,upper[j],upper[i],outward)
	end
end

local function close(data,points,anchor,up)
	local center=Vector3.new(anchor.X,points[1].Y,anchor.Z)
	for i,p in ipairs(points) do
		addTriangle(data,center,p,points[i%#points+1],if up then Vector3.yAxis else -Vector3.yAxis)
	end
end

local function bake(triangles,name,color)
	local lo=Vector3.new(math.huge,math.huge,math.huge)
	local hi=-lo
	for _,t in ipairs(triangles) do
		for _,v in ipairs(t) do
			lo=Vector3.new(math.min(lo.X,v.X),math.min(lo.Y,v.Y),math.min(lo.Z,v.Z))
			hi=Vector3.new(math.max(hi.X,v.X),math.max(hi.Y,v.Y),math.max(hi.Z,v.Z))
		end
	end
	local center=(lo+hi)/2
	local mesh=assert(AssetService:CreateEditableMesh(),"EditableMesh budget exhausted")
	local part
	local ok,err=pcall(function()
		local vertices={}
		local function vertex(v)
			local id=vertices[v]
			if not id then id=mesh:AddVertex(v-center);vertices[v]=id end
			return id
		end
		for _,t in ipairs(triangles) do
			local a,b,c=t[1],t[2],t[3]
			local face=mesh:AddTriangle(vertex(a),vertex(b),vertex(c))
			local normal=mesh:AddNormal((b-a):Cross(c-a).Unit)
			mesh:SetFaceNormals(face,{normal,normal,normal})
		end
		local result,content=AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(result==Enum.CreateContentResult.Success,"cliff bake failed: "..tostring(result))
		part=assert(AssetService:CreateMeshPartAsync(content,{
			CollisionFidelity=Enum.CollisionFidelity.Box,
			RenderFidelity=Enum.RenderFidelity.Precise,
		}),"cliff MeshPart failed")
		part.Name=name
		part.CFrame=CFrame.new(center)
		part.Color=color
		part.Material=Enum.Material.Plastic
		part.Reflectance=0
		part.Anchored=true
		part.CanCollide=false
		part.CanTouch=false
		part.CanQuery=false
		part:SetAttribute("WorldLayoutOwned",true)
		part:SetAttribute("WorldDecoration","World1MixedMesa")
		part:SetAttribute("VisualOnly",true)
	end)
	mesh:Destroy()
	if not ok then if part then part:Destroy() end; error(err,2) end
	return part
end

function Cliff.Apply(tile,formations)
	if #formations==0 then return end
	local rocks,grass={},{}
	for _,entry in ipairs(formations) do
		local base,anchor=entry.Base,entry.Anchor
		local y=entry.FloorY
		-- Broad low silhouettes; retain the old base footprint and vary
		-- shoulder/upper taper. Highest outcrops still provide some rhythm.
		local height=math.clamp(7+entry.Height*0.27,12,26)
		local phase=entry.Phase
		local lower=ring(base,anchor,y,1,phase,0)
		local middle=ring(base,anchor,y+height*0.42,0.91,phase,0.065)
		local neck=ring(base,anchor,y+height-2.0,0.72,phase+0.4,0.075)
		local lip=ring(base,anchor,y+height-0.65,0.79,phase+0.4,0.06)
		local top=ring(base,anchor,y+height,0.73,phase+0.4,0.055)
		shell(rocks,lower,middle,anchor)
		shell(rocks,middle,neck,anchor)
		close(rocks,lower,anchor,false)
		close(rocks,neck,anchor,true)
		shell(grass,neck,lip,anchor)
		shell(grass,lip,top,anchor)
		close(grass,neck,anchor,false)
		close(grass,top,anchor,true)
		entry.NewHeight=height
	end
	local rock,turf
	local ok,err=pcall(function()
		rock=bake(rocks,"FacetedSandstoneCliff",ROCK)
		turf=bake(grass,"BeveledGrassTurf",TURF)
	end)
	if not ok then
		if rock then rock:Destroy() end
		if turf then turf:Destroy() end
		tile:SetAttribute("BackdropRenderStatus","NativeFallback")
		warn("[CliffBackdrop] "..tile.Name..": "..tostring(err))
		return
	end
	-- Swap only after both meshes succeeded. Keep core markers for junction
	-- placement and original collision envelopes; don't modify their transforms.
	for _,entry in ipairs(formations) do
		for _,part in ipairs(entry.Model:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency<1 then
				if part:GetAttribute("ProductionMesaCoreGeometry")==true then
					part.Transparency=1
					part.CastShadow=false
				else
					-- Old vegetation no longer fits the narrower cap, so remove it
					-- with the obsolete panels. New silhouettes are deliberately clean.
					part:Destroy()
				end
			end
		end
		entry.Model:SetAttribute("BackdropVisualHeight",entry.NewHeight)
	end
	rock.Parent=tile
	turf.Parent=tile
	tile:SetAttribute("BackdropRenderStatus","BakedMesh")
end
return Cliff
