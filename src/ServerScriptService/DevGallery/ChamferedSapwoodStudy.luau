-- Shared C/D study: original Sapwood dimensions, genuine single-segment
-- chamfers and a custom, low-contrast UV stud atlas for the brick treatment.
-- No third-party mesh read permission required. Studio visual only.
local AssetService=game:GetService("AssetService")
local Study={}
local AXES={Vector3.xAxis,Vector3.yAxis,Vector3.zAxis}
local CELL=128
local ATLAS=Vector2.new(CELL*4,CELL*2)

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

local function rgba(c)
	return math.round(c.R*255)+math.round(c.G*255)*256+math.round(c.B*255)*65536+255*16777216
end

local function bakeAtlas(color,faces,kind,resources)
	local image=assert(AssetService:CreateEditableImage({Size=ATLAS}),"Study image budget exhausted")
	table.insert(resources,image)
	local pixels=buffer.create(ATLAS.X*ATLAS.Y*4)
	local base=rgba(color)
	for i=0,ATLAS.X*ATLAS.Y-1 do buffer.writeu32(pixels,i*4,base) end
	for index,f in ipairs(faces) do
		local active=if kind=="Trunk" then f.Axis~=2 else f.Axis==2 and f.Sign==1
		if active then
			-- Much less densely packed than native studs. Keep a blank
			-- border at every chamfer, with no studs on the beveled faces.
			local pitch=if kind=="Trunk" then 1.45 else 1.65
			local cols=math.max(1,math.floor(f.Width/pitch+0.15))
			local rows=math.max(1,math.floor(f.Height/pitch+0.15))
			local stepX,stepY=f.Width/cols,f.Height/rows
			local radius=math.min(stepX,stepY)*0.235
			local bevel=radius*0.22
			local dark=color:Lerp(Color3.new(0,0,0),0.12)
			local light=color:Lerp(Color3.new(1,1,1),0.15)
			local top=color:Lerp(Color3.new(1,1,1),0.035)
			local ox=((index-1)%4)*CELL
			local oy=math.floor((index-1)/4)*CELL
			for y=2,CELL-3 do
				local py=(y-2+0.5)/(CELL-4)*f.Height
				local dy=(py%stepY)-stepY/2
				for x=2,CELL-3 do
					local px=(x-2+0.5)/(CELL-4)*f.Width
					local dx=(px%stepX)-stepX/2
					if math.max(math.abs(dx),math.abs(dy))<=radius then
						local c=top
						if math.abs(dx)>radius-bevel or math.abs(dy)>radius-bevel then
							-- Subtle upper/left highlight and lower/right shadow.
							c=if dx+dy<0 then light else dark
						end
						buffer.writeu32(pixels,((oy+y)*ATLAS.X+ox+x)*4,rgba(c))
					end
				end
			end
		end
	end
	image:WritePixelsBuffer(Vector2.zero,ATLAS,pixels)
	local result,content=AssetService:CreateDataModelContentAsync(Content.fromObject(image))
	assert(result==Enum.CreateContentResult.Success,"Study atlas bake failed: "..tostring(result))
	return content
end

local function buildPart(source,offset,color,kind,studded)
	local resources={}
	local part
	local ok,err=pcall(function()
		local half=source.Size/2
		local minimum=math.min(half.X,half.Y,half.Z)
		local bevel=math.min(minimum*(if kind=="Leaf" then 0.19 else 0.13),
			if kind=="Leaf" then 0.28 else 0.11)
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
		local plainUV=mesh:AddUV(Vector2.new(2.5*CELL/ATLAS.X,1.5*CELL/ATLAS.Y))
		local function polygon(points,normal,uvs)
			local n=mesh:AddNormal(normal.Unit)
			for i=2,#points-1 do
				local a,b,c=1,i,i+1
				if (points[b]-points[a]):Cross(points[c]-points[a]):Dot(normal)<0 then b,c=c,b end
				local id=mesh:AddTriangle(vertex(points[a]),vertex(points[b]),vertex(points[c]))
				mesh:SetFaceNormals(id,{n,n,n})
				mesh:SetFaceUVs(id,if uvs then {uvs[a],uvs[b],uvs[c]} else {plainUV,plainUV,plainUV})
			end
		end
		local faces={}
		-- Six broad central faces, each with its own planar atlas rectangle.
		for axis=1,3 do
			local a=axis%3+1
			local b=(axis+1)%3+1
			for _,sign in ipairs({-1,1}) do
				local index=#faces+1
				local ox=((index-1)%4)*CELL
				local oy=math.floor((index-1)/4)*CELL
				local uvs={}
				for _,uv in ipairs({Vector2.new(0,1),Vector2.new(1,1),Vector2.new(1,0),Vector2.new(0,0)}) do
					table.insert(uvs,mesh:AddUV(Vector2.new((ox+2+uv.X*(CELL-4))/ATLAS.X,
						(oy+2+uv.Y*(CELL-4))/ATLAS.Y)))
				end
				polygon({point(axis,a,b,sign,-1,-1),point(axis,a,b,sign,1,-1),
					point(axis,a,b,sign,1,1),point(axis,a,b,sign,-1,1)},AXES[axis]*sign,uvs)
				table.insert(faces,{Axis=axis,Sign=sign,Width=2*inner[a],Height=2*inner[b]})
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
		part.Size=source.Size
		part.CFrame=source.CFrame+offset
		part.Material=Enum.Material.Plastic
		part.Reflectance=0
		part.Color=color
		if studded then
			part.TextureContent=bakeAtlas(color,faces,kind,resources)
			part.Color=Color3.new(1,1,1)
		end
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

function Study.Build(source,offset,studded,palette)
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
				local part=buildPart(p,offset,if palette then palette(p) else p.Color,kind,studded)
				part.Parent=model
				count+=1
			end
		end
		assert(count>=5,"Study tree missing original visible cuboids")
		model:SetAttribute("ChamferedPartCount",count)
		model:SetAttribute("SurfaceTreatment",if studded then "BakedSubtleStudAtlas" else "MattePlastic")
	end)
	if not ok then
		model:Destroy()
		warn("[ChamferedSapwoodStudy] "..tostring(err))
		return nil,tostring(err)
	end
	return model,"Ready"
end

return Study
