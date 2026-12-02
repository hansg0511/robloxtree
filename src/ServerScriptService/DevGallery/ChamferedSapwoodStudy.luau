-- Shared gallery tree geometry: original proportions, genuine single-segment
-- chamfers with actual raised studs and recessed inlets for the brick treatment.
-- No third-party mesh read permission required. Studio visual only.
local AssetService=game:GetService("AssetService")
local Study={}
local AXES={Vector3.xAxis,Vector3.yAxis,Vector3.zAxis}

local function classify(p)
	if not p:IsA("Part") or p.Shape~=Enum.PartType.Block or p.Transparency>=1 then return nil end
	if p.Name=="SapwoodLowerTrunk" or p.Name=="SapwoodUpperTrunk" then return "Trunk" end
	if string.match(p.Name,"^Leaf%d+$") then return "Leaf" end
	return nil
end

function Study.Select(forest,ground)
	local landing=ground.Position+Vector3.new(0,0,-49)
	local best,bestScore,bestKey
	for _,model in ipairs(forest:GetChildren()) do
		if model:IsA("Model") and model:GetAttribute("DefinitionId")=="SapwoodTree" then
			local pos=model:GetPivot().Position
			local n=0
			for _,p in ipairs(model:GetDescendants()) do if classify(p) then n+=1 end end
			if n>=5 then
				local score=(Vector3.new(pos.X,landing.Y,pos.Z)-landing).Magnitude
				local key=string.format("%.5f:%.5f:%.5f",pos.X,pos.Y,pos.Z)
				if not best or score<bestScore or (score==bestScore and key<bestKey) then
					best,bestScore,bestKey=model,score,key
				end
			end
		end
	end
	return best
end

local function buildPart(source,offset,color,kind,studded)
	local resources={}
	local part
	local ok,err=pcall(function()
		local half=source.Size/2
		local minimum=math.min(half.X,half.Y,half.Z)
		local isLeaf=kind=="Leaf" or kind=="BambooLeaf"
		local bevel=math.min(minimum*(if isLeaf then 0.19 else 0.13),
			if isLeaf then 0.28 else 0.11)
		local h={half.X,half.Y,half.Z}
		local inner={h[1]-bevel,h[2]-bevel,h[3]-bevel}
		local mesh=assert(AssetService:CreateEditableMesh(),"Study mesh budget exhausted")
		table.insert(resources,mesh)
		local vertices={}
		local function vertex(v)
			local id=vertices[v]
			if not id then id=mesh:AddVertex(v);vertices[v]=id end
			return id
		end
		local function point(axis,a,b,sign,sa,sb)
			return AXES[axis]*(sign*h[axis])+AXES[a]*(sa*inner[a])+AXES[b]*(sb*inner[b])
		end
		local plainUV=mesh:AddUV(Vector2.new(0.5,0.5))
		-- Record actual bounds including relief for correct world scale and
		-- placement when MeshPart centers the baked mesh.
		local lo=Vector3.new(math.huge,math.huge,math.huge)
		local hi=-lo
		local function polygon(points,normal,uvs)
			for _,v in ipairs(points) do
				lo=Vector3.new(math.min(lo.X,v.X),math.min(lo.Y,v.Y),math.min(lo.Z,v.Z))
				hi=Vector3.new(math.max(hi.X,v.X),math.max(hi.Y,v.Y),math.max(hi.Z,v.Z))
			end
			local n=mesh:AddNormal(normal.Unit)
			for i=2,#points-1 do
				local a,b,c=1,i,i+1
				if (points[b]-points[a]):Cross(points[c]-points[a]):Dot(normal)<0 then b,c=c,b end
				local id=mesh:AddTriangle(vertex(points[a]),vertex(points[b]),vertex(points[c]))
				mesh:SetFaceNormals(id,{n,n,n})
				mesh:SetFaceUVs(id,if uvs then {uvs[a],uvs[b],uvs[c]} else {plainUV,plainUV,plainUV})
			end
		end
		local studs,inlets=0,0
		-- Replace each decorated planar face with a grid of closed relief
		-- cells: flat surround, a short sloped rim, and a square plateau
		-- or recessed floor. No decals, texture illusion, or extra Parts.
		-- The outer grid edge is exactly the original chamfer boundary.
		local function surface(axis,a,b,sign,treatment)
			local normal=AXES[axis]*sign
			local function at(u,v,d)
				return normal*(h[axis]+d)+AXES[a]*u+AXES[b]*v
			end
			local function rect(u0,v0,u1,v1,d)
				return {at(u0,v0,d),at(u1,v0,d),at(u1,v1,d),at(u0,v1,d)}
			end
			local function band(outer,inside)
				for i=1,4 do
					local j=i%4+1
					local points={outer[i],outer[j],inside[j],inside[i]}
					local n=(points[2]-points[1]):Cross(points[3]-points[1])
					if n:Dot(normal)<0 then n=-n end
					polygon(points,n)
				end
			end
			local width,height=2*inner[a],2*inner[b]
			if treatment=="Smooth" or math.min(width,height)<0.28 then
				polygon(rect(-inner[a],-inner[b],inner[a],inner[b],0),normal)
				return
			end
			local pitch=1.0
			-- Cap relief complexity even for an unusually large source tree.
			local cols=math.clamp(math.floor(width/pitch+0.5),1,12)
			local rows=math.clamp(math.floor(height/pitch+0.5),1,12)
			local dx,dy=width/cols,height/rows
			local rim=math.min(dx,dy)*0.285
			local cap=rim*0.79
			local relief=math.min(0.085,math.min(dx,dy)*0.09,minimum*0.14)
			local d=if treatment=="Studs" then relief else -relief
			for col=1,cols do
				local u0=-inner[a]+(col-1)*dx
				local u1=if col==cols then inner[a] else -inner[a]+col*dx
				local u=(u0+u1)/2
				for row=1,rows do
					local v0=-inner[b]+(row-1)*dy
					local v1=if row==rows then inner[b] else -inner[b]+row*dy
					local v=(v0+v1)/2
					local outer=rect(u0,v0,u1,v1,0)
					local shoulder=rect(u-rim,v-rim,u+rim,v+rim,0)
					local top=rect(u-cap,v-cap,u+cap,v+cap,d)
					band(outer,shoulder)
					band(shoulder,top)
					polygon(top,normal)
					if treatment=="Studs" then studs+=1 else inlets+=1 end
				end
			end
		end
		for axis=1,3 do
			local a=axis%3+1
			local b=(axis+1)%3+1
			for _,sign in ipairs({-1,1}) do
				local treatment="Smooth"
				if studded then
					if kind=="Trunk" then
						-- Keep cut ends plain; alternate side pairs.
						if axis==1 then treatment="Studs" elseif axis==3 then treatment="Inlets" end
					elseif kind=="BambooLeaf" then
						if axis==2 and sign==1 then treatment="Studs" end
					elseif kind=="Leaf" and (axis==1 or (axis==2 and sign==1)) then
						treatment="Studs"
					elseif kind=="Leaf" and axis==3 then
						treatment="Inlets"
					end
				end
				surface(axis,a,b,sign,treatment)
			end
		end
		-- Twelve planar edge chamfers, sharing positions with central faces.
		for a=1,2 do
			for b=a+1,3 do
				local c=6-a-b
				for _,sa in ipairs({-1,1}) do
					for _,sb in ipairs({-1,1}) do
						polygon({point(a,b,c,sa,sb,-1),point(a,b,c,sa,sb,1),
							point(b,a,c,sb,sa,1),point(b,a,c,sb,sa,-1)},AXES[a]*sa+AXES[b]*sb)
					end
				end
			end
		end
		-- Eight triangular corner faces complete the closed beveled cuboid.
		for _,x in ipairs({-1,1}) do
			for _,y in ipairs({-1,1}) do
				for _,z in ipairs({-1,1}) do
					polygon({point(1,2,3,x,y,z),point(2,1,3,y,x,z),point(3,1,2,z,x,y)},
						Vector3.new(x,y,z))
				end
			end
		end
		local result,content=AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(result==Enum.CreateContentResult.Success,"Study mesh bake failed: "..tostring(result))
		part=assert(AssetService:CreateMeshPartAsync(content,{
			CollisionFidelity=Enum.CollisionFidelity.Box,RenderFidelity=Enum.RenderFidelity.Precise,
		}),"Study MeshPart failed")
		part.Name=source.Name
		-- The matte core keeps the original dimensions. Relief is extra
		-- depth only; compensate for the asymmetric raised top on foliage.
		part.Size=hi-lo
		part.CFrame=(source.CFrame+offset)*CFrame.new((lo+hi)/2)
		part.Material=Enum.Material.Plastic
		part.Reflectance=0
		part.Color=color
		part:SetAttribute("RaisedStudCount",studs)
		part:SetAttribute("RecessedInletCount",inlets)
		part.Anchored=true
		part.CanCollide=false
		part.CanTouch=false
		part.CanQuery=false
		part.CastShadow=source.CastShadow
		part:SetAttribute("DevOnly",true)
		part:SetAttribute("VisualOnly",true)
		part:SetAttribute("NonHarvestable",true)
		part:SetAttribute("ChamferWidth",bevel)
	end)
	for _,resource in ipairs(resources) do resource:Destroy() end
	if not ok then
		if part then part:Destroy() end
		error(err,2)
	end
	return part
end

-- A scene-local template cache avoids rebaking identical nodes, leaves and
-- trunks for every tree. Only Bamboo stalk height is bucketed for the template;
-- cloned meshes are scaled back to the exact authored size and center.
function Study.CreatePart(source,offset,color,kind,studded,cache)
	if not cache then return buildPart(source,offset,color,kind,studded) end
	local size=source.Size
	local templateSize=size
	if kind=="Trunk" and string.match(source.Name,"^Stalk%d+$") then
		templateSize=Vector3.new(size.X,math.max(0.25,math.round(size.Y*4)/4),size.Z)
	end
	local key=string.format("%s:%s:%.5f:%.5f:%.5f",kind,tostring(studded),templateSize.X,templateSize.Y,templateSize.Z)
	local entry=cache[key]
	if not entry then
		local ok,result=pcall(buildPart,{Name=source.Name,Size=templateSize,CFrame=CFrame.new(),CastShadow=source.CastShadow},
			Vector3.zero,Color3.new(1,1,1),kind,studded)
		entry=if ok then {Part=result} else {Error=tostring(result)}
		cache[key]=entry
	end
	if not entry.Part then error(entry.Error,2) end
	local template=entry.Part
	local ratio=size/templateSize
	local part=assert(template:Clone(),"Unable to clone baked chamfer template")
	part.Name=source.Name
	part.Size=template.Size*ratio
	part.CFrame=(source.CFrame+offset)*CFrame.new(template.Position*ratio)
	part.Color=color
	part.CastShadow=source.CastShadow
	return part
end

function Study.DestroyCache(cache)
	for _,entry in pairs(cache) do
		if entry.Part then entry.Part:Destroy() end
	end
	table.clear(cache)
end

function Study.Build(source,offset,studded,palette,cache)
	local model=Instance.new("Model")
	model.Name=if studded then "ChamferedSapwood_Studded" else "ChamferedSapwood_Matte"
	model:SetAttribute("DevOnly",true)
	model:SetAttribute("VisualOnly",true)
	model:SetAttribute("NonHarvestable",true)
	local ok,err=pcall(function()
		local count=0
		for _,p in ipairs(source:GetDescendants()) do
			local kind=classify(p)
			if kind then
				local part=Study.CreatePart(p,offset,if palette then palette(p) else p.Color,kind,studded,cache)
				part.Parent=model
				count+=1
			end
		end
		assert(count>=5,"Study tree missing original visible cuboids")
		model:SetAttribute("ChamferedPartCount",count)
		model:SetAttribute("SurfaceTreatment",if studded then "GeometricStudsAndInlets" else "MattePlastic")
	end)
	if not ok then
		model:Destroy()
		warn("[ChamferedSapwoodStudy] "..tostring(err))
		return nil,tostring(err)
	end
	return model,"Ready"
end

return Study
