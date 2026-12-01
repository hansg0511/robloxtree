-- Studio trail renderer. One continuous, closed MeshPart, with a baked
-- low-contrast polygon texture. No uploaded asset ID or tile overlays.
-- The caller retains the native route as collision and visual fallback.
local AssetService = game:GetService("AssetService")
local Trail = {}

local function bakeTexture(width, length, baseColor, seed, facetSize, resources, pattern, boundsMin, routeLength, amplitude, routeWidth)
	-- Planar UV projection: texture density stays consistent along the curve.
	local nx = math.clamp(math.ceil(width * 8), 64, 512)
	local ny = math.clamp(math.ceil(length * 8), 64, 1024)
	local size = Vector2.new(nx,ny)
	local image = assert(AssetService:CreateEditableImage({Size=size}), "EditableImage budget exhausted")
	table.insert(resources,image)
	local pixels = buffer.create(nx*ny*4)
	local random = Random.new(seed)
	local function rgba(color)
		local r,g,b = math.round(color.R*255),math.round(color.G*255),math.round(color.B*255)
		return r+g*256+b*65536+255*16777216
	end
	if pattern=="WavySand" then
		-- Broad, soft ripples in world-stud coordinates, with smoothly warped
		-- ridges and gently varying spacing. No height displacement or decals.
		local phase = seed * 0.071
		local dark = Color3.fromRGB(194,163,91)
		local light = Color3.fromRGB(255,239,181)
		for y=0,ny-1 do
			local z = (y+0.5)/ny*length
			for x=0,nx-1 do
				local u = (x+0.5)/nx*width
				local warp = 0.95*math.noise(u*0.12,z*0.08,phase)
					+ 0.38*math.noise(u*0.27,z*0.15,phase+11)
				local wave = (z*0.29 + u*0.15 + warp
					+ 0.15*math.sin(u*0.42+z*0.095))*math.pi*2
				local ripple = math.sin(wave) + 0.22*math.sin(2*wave+0.9)
				local softness = 0.72+0.28*math.noise(u*0.19,z*0.17,phase+21)
				local tone = math.clamp(ripple*softness*0.52
					+0.33*math.noise(u*0.36,z*0.29,phase+31),-1,1)
				local color = if tone<0 then baseColor:Lerp(dark,-tone*0.56)
					else baseColor:Lerp(light,tone*0.58)
				buffer.writeu32(pixels,(y*nx+x)*4,rgba(color))
			end
		end
	else
		local base = rgba(baseColor)
		for i=0,nx*ny-1 do buffer.writeu32(pixels,i*4,base) end
		-- Jitter a regular grid, triangulate each cell along alternating diagonals.
		-- This gives broad irregular facets across the entire UV surface, rather
		-- than polygons repeated at each geometric path segment.
		local cols = math.max(2,math.ceil(width/facetSize))
		local rows = math.max(2,math.ceil(length/facetSize))
		local grid = {}
		for j=0,rows do
			grid[j+1]={}
			for i=0,cols do
				local x = (i + (if i==0 or i==cols then 0 else random:NextNumber(-0.30,0.30)))/cols*nx
				local y = (j + (if j==0 or j==rows then 0 else random:NextNumber(-0.30,0.30)))/rows*ny
				grid[j+1][i+1]=Vector2.new(x,y)
			end
		end
		local tones = {-0.075,-0.04,-0.017,0,0.025,0.052,0.085}
		local function paint(a,b,c)
			local tone = tones[random:NextInteger(1,#tones)]
			if pattern=="WornGoldenSand" then tone*=0.36 end
			local color = Color3.new(math.clamp(baseColor.R*(1+tone),0,1),
				math.clamp(baseColor.G*(1+tone),0,1),math.clamp(baseColor.B*(1+tone),0,1))
			local value = rgba(color)
			local den = (b.Y-c.Y)*(a.X-c.X)+(c.X-b.X)*(a.Y-c.Y)
			if math.abs(den)<0.00001 then return end
			for y=math.max(0,math.floor(math.min(a.Y,b.Y,c.Y))),math.min(ny-1,math.ceil(math.max(a.Y,b.Y,c.Y))) do
				for x=math.max(0,math.floor(math.min(a.X,b.X,c.X))),math.min(nx-1,math.ceil(math.max(a.X,b.X,c.X))) do
					local u=((b.Y-c.Y)*(x+0.5-c.X)+(c.X-b.X)*(y+0.5-c.Y))/den
					local v=((c.Y-a.Y)*(x+0.5-c.X)+(a.X-c.X)*(y+0.5-c.Y))/den
					if u>=-0.00001 and v>=-0.00001 and u+v<=1.00001 then
						buffer.writeu32(pixels,(y*nx+x)*4,value)
					end
				end
			end
		end
		for j=1,rows do
			for i=1,cols do
				local a,b,c,d=grid[j][i],grid[j][i+1],grid[j+1][i],grid[j+1][i+1]
				if random:NextInteger(0,1)==0 then paint(a,b,c);paint(b,d,c)
				else paint(a,b,d);paint(a,d,c) end
			end
		end
	end
	-- Layer the worn surface on top of the broad polygon base, not on extra
	-- geometry. All sampling is in studs and follows the actual curved route.
	if pattern=="WornGoldenSand" then
		local phase = seed*0.031
		local function center(z)
			local t=math.clamp(z/routeLength,0,1)
			return amplitude*math.sin(2*math.pi*t)*math.sin(math.pi*t)
		end
		local function wearAt(x,z)
			local drift=math.noise(z*0.065,phase,12)*3.3
			local halfWidth=3.7+math.noise(z*0.09,phase,22)*2.2
			local cross=(x-center(z)-drift)/math.max(1.2,halfWidth)
			local edge=math.clamp(1-math.abs(cross),0,1)
			local patches=math.clamp((math.noise(x*0.19,z*0.15,phase)+0.39)*2.8,0,1)
			local breaks=math.clamp((math.noise(z*0.075,phase,31)+0.30)*3.0,0,1)
			return edge*patches*breaks
		end
		local function readColor(index)
			local v=buffer.readu32(pixels,index)
			return Color3.fromRGB(bit32.band(v,255),bit32.band(bit32.rshift(v,8),255),
				bit32.band(bit32.rshift(v,16),255))
		end
		local compacted=baseColor:Lerp(Color3.fromRGB(161,110,55),0.66)
		for y=0,ny-1 do
			local z=boundsMin.Y+(y+0.5)/ny*length
			for x=0,nx-1 do
				local u=boundsMin.X+(x+0.5)/nx*width
				local wear=wearAt(u,z)
				if wear>0 then
					local index=(y*nx+x)*4
					buffer.writeu32(pixels,index,rgba(readColor(index):Lerp(compacted,wear*0.92)))
				end
			end
		end

		-- Small rounded scuffs/embedded sand grains in irregular pockets.
		-- Vary size, opacity, and ovalness; no repeated stamp or dark outline.
		local marks=Random.new(seed+1829)
		local function spot(u,z,rx,rz,opacity,shade)
			local px=(u-boundsMin.X)/width*nx
			local py=(z-boundsMin.Y)/length*ny
			local sx,sy=rx/width*nx,rz/length*ny
			for y=math.max(0,math.floor(py-sy)),math.min(ny-1,math.ceil(py+sy)) do
				for x=math.max(0,math.floor(px-sx)),math.min(nx-1,math.ceil(px+sx)) do
					local dx,dy=(x+0.5-px)/sx,(y+0.5-py)/sy
					local d=dx*dx+dy*dy
					if d<1 then
						local coverage=math.clamp((1-d)*2.4,0,1)*opacity
						local index=(y*nx+x)*4
						buffer.writeu32(pixels,index,rgba(readColor(index):Lerp(shade,coverage)))
					end
				end
			end
		end
		local z=marks:NextNumber(3,7)
		while z<routeLength-3 do
			local u=center(z)+marks:NextNumber(-3.5,3.5)
			local spread=marks:NextNumber(0.7,1.9)
			for j=1,marks:NextInteger(4,10) do
				local a=marks:NextNumber(0,math.pi*2)
				local d=math.sqrt(marks:NextNumber())*spread
				local x=u+math.cos(a)*d
				local pz=z+math.sin(a)*d*1.35
				local rx=marks:NextNumber(0.25,0.56)
				local rz=rx*marks:NextNumber(0.58,1.05)
				if pz>0.5 and pz<routeLength-0.5 and math.abs(x-center(pz))+rx<routeWidth*0.40 then
					local shade=baseColor:Lerp(Color3.fromRGB(152,110,65),marks:NextNumber(0.56,0.78))
					spot(x,pz,rx,rz,marks:NextNumber(0.66,0.88),shade)
					if marks:NextNumber()<0.25 then
						spot(x+rx*0.6,pz+rz*0.7,rx*0.43,rz*0.38,0.22,baseColor:Lerp(Color3.fromRGB(255,237,173),0.60))
					end
				end
			end
			z+=marks:NextNumber(2.8,9.4)
		end
	end
	image:WritePixelsBuffer(Vector2.zero,size,pixels)
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(image))
	assert(result==Enum.CreateContentResult.Success,"Dirt texture bake failed: "..tostring(result))
	return content,image
end

function Trail.Create(parent, name, startPosition, endPosition, width, topY, thickness, amplitude, options)
	options = options or {}
	local resources={}
	local part
	local success,result=pcall(function()
		local delta=Vector3.new(endPosition.X-startPosition.X,0,endPosition.Z-startPosition.Z)
		local length=delta.Magnitude
		assert(length>0 and width>0 and thickness>0 and math.abs(amplitude)<=length/8,"Invalid trail dimensions")
		local forward=delta.Unit
		local across=Vector3.new(forward.Z,0,-forward.X)
		local n=math.max(12,math.ceil(length/0.75))
		local points={}
		local lo=Vector2.new(math.huge,math.huge)
		local hi=Vector2.new(-math.huge,-math.huge)
		-- Local x is across the route; local z is forward along it.
		for i=0,n do
			local t=i/n
			local offset=amplitude*math.sin(2*math.pi*t)*math.sin(math.pi*t)
			local derivative=amplitude*(2*math.pi*math.cos(2*math.pi*t)*math.sin(math.pi*t)
				+math.pi*math.sin(2*math.pi*t)*math.cos(math.pi*t))/length
			local normal=Vector2.new(1,-derivative).Unit
			local center=Vector2.new(offset,t*length)
			for _,p in ipairs({center-normal*width/2,center+normal*width/2}) do
				table.insert(points,p)
				lo=Vector2.new(math.min(lo.X,p.X),math.min(lo.Y,p.Y))
				hi=Vector2.new(math.max(hi.X,p.X),math.max(hi.Y,p.Y))
			end
		end
		local span=hi-lo
		local midpoint=(lo+hi)/2
		local mesh=assert(AssetService:CreateEditableMesh(),"EditableMesh budget exhausted")
		table.insert(resources,mesh)
		local top,bottom,uv={},{},{}
		for i,p in ipairs(points) do
			local q=p-midpoint
			top[i]=mesh:AddVertex(Vector3.new(q.X,thickness/2,q.Y))
			bottom[i]=mesh:AddVertex(Vector3.new(q.X,-thickness/2,q.Y))
			uv[i]=mesh:AddUV(Vector2.new((p.X-lo.X)/span.X,(p.Y-lo.Y)/span.Y))
		end
		local up=mesh:AddNormal(Vector3.yAxis)
		local down=mesh:AddNormal(-Vector3.yAxis)
		local function face(a,b,c,ua,ub,uc,normal)
			local id=mesh:AddTriangle(a,b,c)
			mesh:SetFaceUVs(id,{uv[ua],uv[ub],uv[uc]})
			mesh:SetFaceNormals(id,{normal,normal,normal})
		end
		for i=1,n do
			local a,b,c,d=2*i-1,2*i,2*i+1,2*i+2
			-- X/Z plane: (right then forward) points down, reverse top winding.
			face(top[a],top[c],top[b],a,c,b,up)
			face(top[b],top[c],top[d],b,c,d,up)
			face(bottom[a],bottom[b],bottom[c],a,b,c,down)
			face(bottom[b],bottom[d],bottom[c],b,d,c,down)
		end
		local perimeter={}
		for i=1,#points,2 do table.insert(perimeter,i) end
		for i=#points,2,-2 do table.insert(perimeter,i) end
		for i,a in ipairs(perimeter) do
			local b=perimeter[i%#perimeter+1]
			local edge=points[b]-points[a]
			local normal=mesh:AddNormal(Vector3.new(-edge.Y,0,edge.X).Unit)
			face(top[a],bottom[a],bottom[b],a,a,b,normal)
			face(top[a],bottom[b],top[b],a,b,b,normal)
		end
		local baked,meshContent=AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(baked==Enum.CreateContentResult.Success,"Trail mesh bake failed: "..tostring(baked))
		local texture,colorImage=bakeTexture(span.X,span.Y,options.Color or Color3.fromRGB(187,119,76),
			options.Seed or 504,options.FacetSize or 5.2,resources,options.Pattern,lo,length,amplitude,width)
		-- Keep the long, thin ribbon at full fidelity even when camera distance
		-- changes; automatic simplification can distort its silhouette.
		part=AssetService:CreateMeshPartAsync(meshContent,{
			CollisionFidelity=Enum.CollisionFidelity.Box,
			RenderFidelity=Enum.RenderFidelity.Precise,
		})
		assert(part,"Trail MeshPart creation failed")
		part.Name=name
		part.Anchored=true
		part.CanCollide=false
		part.CanTouch=false
		part.CanQuery=false
		part.CastShadow=false
		part.Color=Color3.new(1,1,1)
		part.Material=Enum.Material.SmoothPlastic
		part.TextureContent=texture
		if options.Pattern=="WornGoldenSand" then
			-- Keep the baked texture as a fallback. The PBR appearance uses
			-- full roughness and zero metalness, local to this mesh only.
			part.Material=Enum.Material.Sand
			part.Reflectance=0
			local appearance
			local matteOk,matteError=pcall(function()
				local function solidMap(value)
					local image=assert(AssetService:CreateEditableImage({Size=Vector2.new(16,16)}),"Matte map budget exhausted")
					table.insert(resources,image)
					local bytes=buffer.create(16*16*4)
					local packed=value+value*256+value*65536+255*16777216
					for i=0,255 do buffer.writeu32(bytes,i*4,packed) end
					image:WritePixelsBuffer(Vector2.zero,image.Size,bytes)
					return image
				end
				local roughness=solidMap(255)
				local metalness=solidMap(0)
				appearance=AssetService:CreateSurfaceAppearanceAsync({
					ColorMap=Content.fromObject(colorImage),
					RoughnessMap=Content.fromObject(roughness),
					MetalnessMap=Content.fromObject(metalness),
				})
				assert(appearance,"Matte appearance creation failed")
				appearance.Name="MatteSandAppearance"
				appearance.Parent=part
			end)
			if not matteOk then
				if appearance then appearance:Destroy() end
				warn("Sapwood matte PBR unavailable; using sand material: "..tostring(matteError))
			end
			part:SetAttribute("MatteSurfaceStatus",if matteOk then "RoughNonMetallic" else "SandMaterialFallback")
		end
		-- Separate the visible top from neighboring native route surfaces,
		-- especially the overlapping WestFork entrance. Collision stays put.
		local visualLift = options.VisualLift or 0.04
		local center=Vector3.new(startPosition.X,topY-thickness/2+visualLift,startPosition.Z)
			+across*midpoint.X+forward*midpoint.Y
		part.CFrame=CFrame.fromMatrix(center,across,Vector3.yAxis,forward)
		part:SetAttribute("WorldLayoutOwned",true)
		part:SetAttribute("ForestKitAsset","ContinuousTexturedDirtTrail")
		part:SetAttribute("SurfaceTreatment",if options.Pattern=="WornGoldenSand" then "BakedWornGoldenSand" elseif options.Pattern=="WavySand" then "BakedWavySand" else "BakedPolygonDirt")
		part.Parent=parent
		return part
	end)
	for _,resource in ipairs(resources) do resource:Destroy() end
	if not success then
		if part then part:Destroy() end
		return nil,tostring(result)
	end
	return result
end

return table.freeze(Trail)
