-- Studio-only premium weapon geometry. Mesh profiles are reusable across
-- species and both world comparisons. No native studs or inlets.
local AssetService=game:GetService("AssetService")
local G={}
-- Keep strong references to baked runtime Content for the Studio session.
-- The per-build template cache is disposable; mesh content is not.
local runtimeMeshContents={}
local runtimeMeshTemplates={}
local function bake(rings)
	local mesh=assert(AssetService:CreateEditableMesh(),"Weapon mesh budget exhausted")
	local part
	local ok,err=pcall(function()
		local ids,lo,hi={},Vector3.new(math.huge,math.huge,math.huge),Vector3.new(-math.huge,-math.huge,-math.huge)
		-- Explicitly center the vertex coordinates BEFORE baking. The
		-- template's CFrame carries the authored center exactly once.
		-- This avoids depending on MeshPart's implicit origin handling.
		for _,ring in ipairs(rings) do
			for _,v in ipairs(ring) do
				lo=Vector3.new(math.min(lo.X,v.X),math.min(lo.Y,v.Y),math.min(lo.Z,v.Z))
				hi=Vector3.new(math.max(hi.X,v.X),math.max(hi.Y,v.Y),math.max(hi.Z,v.Z))
			end
		end
		local origin=(lo+hi)/2
		local uv=mesh:AddUV(Vector2.new(0.5,0.5))
		local function id(v)
			if not ids[v] then ids[v]=mesh:AddVertex(v-origin) end
			return ids[v]
		end
		local function triangle(a,b,c,outward)
			local n=(b-a):Cross(c-a)
			if n.Magnitude<1e-7 then return end
			if n:Dot(outward)<0 then b,c=c,b;n=-n end
			local normal=mesh:AddNormal(n.Unit)
			local face=mesh:AddTriangle(id(a),id(b),id(c))
			mesh:SetFaceNormals(face,{normal,normal,normal})
			mesh:SetFaceUVs(face,{uv,uv,uv})
		end
		local function center(r)
			local sum=Vector3.zero
			for _,v in ipairs(r) do sum+=v end
			return sum/#r
		end
		for i=1,#rings-1 do
			local a,b=rings[i],rings[i+1]
			local mid=(center(a)+center(b))/2
			for j=1,#a do
				local k=j%#a+1
				local outward=(a[j]+a[k]+b[j]+b[k])/4-mid
				triangle(a[j],a[k],b[k],outward)
				triangle(a[j],b[k],b[j],outward)
			end
		end
		for _,i in ipairs({1,#rings}) do
			local ring=rings[i]
			local axis=center(ring)-center(rings[if i==1 then 2 else #rings-1])
			for j=2,#ring-1 do triangle(ring[1],ring[j],ring[j+1],axis) end
		end
		local result,content=AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(result==Enum.CreateContentResult.Success,"Weapon mesh bake failed: "..tostring(result))
		-- Do not rely on cloned MeshParts alone to keep runtime content alive.
		table.insert(runtimeMeshContents,content)
		part=assert(AssetService:CreateMeshPartAsync(content,{CollisionFidelity=Enum.CollisionFidelity.Box,RenderFidelity=Enum.RenderFidelity.Precise}))
		part.Size=hi-lo
		part.CFrame=CFrame.new(origin)
		part:SetAttribute("AuthoredProfileCenter",origin)
		part:SetAttribute("AuthoredProfileSize",hi-lo)
		part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
		part.Material=Enum.Material.Metal
		part.Reflectance=0.08
	end)
	mesh:Destroy()
	if not ok then if part then part:Destroy() end;error(err,2) end
	return part
end
local function cached(parent,name,key,rings,frame,color,material,cache)
	local entry=cache[key]
	if not entry then
		local ok,p=pcall(bake,rings)
		entry=if ok then {Part=p} else {Error=tostring(p)}
		cache[key]=entry
		if not ok then warn("[WeaponFinishGeometry] Mesh fallback "..key..": "..tostring(p)) end
	end
	if not entry.Part then
		parent:SetAttribute("PremiumMeshFallback",true)
		parent:SetAttribute("PremiumMeshFallbackCount",(parent:GetAttribute("PremiumMeshFallbackCount") or 0)+1)
		return nil
	end
	local p=entry.Part:Clone()
	p.Name=name;p.CFrame=frame*entry.Part.CFrame;p.Color=color
	p.Material=material;p.Reflectance=if material==Enum.Material.Metal then 0.08 else 0
	p:SetAttribute("DevOnly",true);p:SetAttribute("VisualOnly",true);p:SetAttribute("NonHarvestable",true)
	p.Parent=parent
	return p
end
-- Each row is {y,leftX,rightX,halfDepth}; the edge is a narrow
-- ridge at Z=0, not an extruded rectangular wall. Both faces bevel.
function G.Blade(parent,name,key,rows,frame,color,cache,fallback)
	local rings={}
	for _,r in ipairs(rows) do
		local y,l,h,d=r[1],r[2],r[3],r[4]
		local inset=(h-l)*0.22
		local edge=math.min(0.012,d*0.12)
		table.insert(rings,{
			Vector3.new(l,y,edge),Vector3.new(l+inset,y,d),Vector3.new(h-inset,y,d),Vector3.new(h,y,edge),
			Vector3.new(h,y,-edge),Vector3.new(h-inset,y,-d),Vector3.new(l+inset,y,-d),Vector3.new(l,y,-edge),
		})
	end
	local p=cached(parent,name,key,rings,frame,color,Enum.Material.Metal,cache)
	if not p and fallback then
		for i=1,#rows-1 do
			local a,b=rows[i],rows[i+1]
			fallback(parent,name,{{a[2],-a[1]},{a[3],-a[1]},{b[3],-b[1]},{b[2],-b[1]}},frame,0.08,color)
		end
	end
	return p
end
-- Octagonal or dodecagonal loft for grips, tapered fittings, gems,
-- and hammer strike heads. Profile is {axial position, radiusX, radiusZ}.
function G.Loft(parent,name,key,profile,frame,color,material,cache,H,sides)
	local rings={}
	for _,r in ipairs(profile) do
		local ring={}
		for j=0,sides-1 do
			local a=2*math.pi*(j+0.5)/sides
			table.insert(ring,Vector3.new(r[2]*math.cos(a),r[1],r[3]*math.sin(a)))
		end
		table.insert(rings,ring)
	end
	local p=cached(parent,name,key,rings,frame,color,material,cache)
	if not p then
		local rx,rz=0,0
		for _,r in ipairs(profile) do rx=math.max(rx,r[2]);rz=math.max(rz,r[3]) end
		local a,b=profile[1][1],profile[#profile][1]
		p=H.Block(parent,name,Vector3.new(b-a,rx*2,rz*2),frame*CFrame.new(0,(a+b)/2,0)*CFrame.Angles(0,0,math.pi/2),color,false)
		p.Shape=Enum.PartType.Cylinder;p.Material=material
	end
	return p
end
function G.Destroy(cache)
	-- Retain unparented templates as an additional content owner until the
	-- Studio session ends. Releasing a build cache must not release its meshes.
	for _,e in pairs(cache) do if e.Part then table.insert(runtimeMeshTemplates,e.Part) end end
	table.clear(cache)
end
return G
