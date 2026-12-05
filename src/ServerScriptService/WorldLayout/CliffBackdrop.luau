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
-- A self-contained gallery boundary. Unlike a batch of overlapping mesas,
-- each run is a connected strip with shared cross-sections and closed ends.
-- The inner toe meets the field edge; all variation grows outward.
function Cliff.CreateGalleryRun(parent,name,startPoint,endPoint,inward,seed,options)
	options=options or {}
	local rockColor=options.RockColor or ROCK
	local turfColor=options.TurfColor or TURF
	local heightScale=options.HeightScale or 1
	local delta=endPoint-startPoint
	local length=delta.Magnitude
	assert(length>0.1,"Empty cliff run")
	local forward=delta.Unit
	local count=math.max(2,math.ceil(length/11))
	local random=Random.new(seed)
	local sections={}
	local rockFaces,turfFaces={},{}
	for i=0,count do
		local point=startPoint+forward*(length*i/count)
		local height=(15+3.1*math.sin(i*0.74+seed%7)+random:NextNumber(-1.2,1.2))*heightScale
		local depth=12+random:NextNumber(-1.1,1.1)
		-- Front and rear toes, broad faceted shoulders, and a thick turf lip.
		local function at(distance,y)
			return point-inward*distance+Vector3.yAxis*y
		end
		local shoulder=1.25+random:NextNumber(0,1.5)
		local topInset=3.2+random:NextNumber(-0.6,0.7)
		sections[i+1]={
			at(-0.20,-0.2),at(shoulder,height*0.47),
			at(topInset,height-2.0),at(depth-2.0,height-2.0),
			at(depth-0.8,height*0.46),at(depth,-0.2),
			at(topInset-0.45,height-0.65),at(topInset+0.25,height),
			at(depth-2.45,height),at(depth-1.65,height-0.65),
		}
	end
	local function quad(data,a,b,c,d,normal)
		addTriangle(data,a,b,c,normal)
		addTriangle(data,a,c,d,normal)
	end
	for i=1,count do
		local a,b=sections[i],sections[i+1]
		-- Rock cross-section: toe, front shoulder, neck, back and underside.
		for j=1,6 do
			local k=j%6+1
			local normal=if j<=2 then inward elseif j==3 then Vector3.yAxis elseif j<=5 then -inward else -Vector3.yAxis
			quad(rockFaces,a[j],b[j],b[k],a[k],normal)
		end
		-- Turf cross-section: lower front, bevel, crown, rear bevel, underside.
		local profile={3,7,8,9,10,4}
		for j=1,#profile do
			local k=j%#profile+1
			local u,v=profile[j],profile[k]
			local normal=if j<=2 then inward elseif j==3 then Vector3.yAxis elseif j<=5 then -inward else -Vector3.yAxis
			quad(turfFaces,a[u],b[u],b[v],a[v],normal)
		end
	end
	-- Triangulate the end polygons from an interior point; these cross
	-- sections are convex apart from the shoulder, so the fan stays inside.
	for _,index in ipairs({1,#sections}) do
		local points=sections[index]
		local normal=if index==1 then -forward else forward
		for _,spec in ipairs({{rockFaces,{1,2,3,4,5,6}},{turfFaces,{3,7,8,9,10,4}}}) do
			local data,ids=spec[1],spec[2]
			local middle=Vector3.zero
			for _,id in ipairs(ids) do middle+=points[id] end
			middle/=#ids
			for j,id in ipairs(ids) do
				addTriangle(data,middle,points[id],points[ids[j%#ids+1]],normal)
			end
		end
	end
	local rock,turf
	local ok,err=pcall(function()
		rock=bake(rockFaces,name.."_Rock",rockColor)
		turf=bake(turfFaces,name.."_Turf",turfColor)
	end)
	if ok then
		rock.Parent=parent
		turf.Parent=parent
		return true
	end
	if rock then rock:Destroy() end
	if turf then turf:Destroy() end
	-- Do not silently leave an empty backdrop if runtime meshes are denied.
	warn("[ForestD] "..name.." mesh unavailable; using solid native wall: "..tostring(err))
	local frame=CFrame.fromMatrix((startPoint+endPoint)/2,inward,Vector3.yAxis,inward:Cross(Vector3.yAxis))
	for _,spec in ipairs({
		{"RockFallback",Vector3.new(12,14,length),-5.8,6.8,rockColor},
		{"TurfFallback",Vector3.new(12.4,2,length),-5.8,14.8,turfColor},
	}) do
		local p=Instance.new("Part")
		p.Name=name.."_"..spec[1]
		p.Size=spec[2]
		p.CFrame=frame*CFrame.new(spec[3],spec[4],0)
		p.Color=spec[5]
		p.Material=Enum.Material.Plastic
		p.Reflectance=0
		p.Anchored=true
		p.CanCollide=false
		p.CanTouch=false
		p.CanQuery=false
		p.Parent=parent
	end
	return false
end

return Cliff
