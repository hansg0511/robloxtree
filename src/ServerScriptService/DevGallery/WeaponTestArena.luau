-- Studio-only arena, isolated from inventory, trees and live combat.
-- Reuse approved gallery meshes instead of rebaking all eighteen weapons.
local RunService=game:GetService("RunService")
local A={}
local CLASSES={"Dagger","Axe","Battlehammer"}
function A.Build(parent,center,source,H)
	assert(RunService:IsStudio(),"Arena is Studio-only")
	local model=Instance.new("Model");model.Name="WeaponTestArena"
	model.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	model:SetAttribute("DevGalleryOwner","Weapons");model:SetAttribute("BuildStatus","Building")
	H.Mark(model);model.Parent=parent
	local function block(name,size,pos,color,collide)
		return H.Block(model,name,size,CFrame.new(center+pos),color,collide)
	end
	local floor=block("WalkableWeaponFloor",Vector3.new(132,0.5,100),Vector3.new(0,-0.25,0),Color3.fromRGB(59,70,66),true)
	floor:SetAttribute("WalkableUtilitySurface",true)
	model:SetAttribute("ArenaCenter",center)
	local racks=Instance.new("Folder");racks.Name="PreviewWeapons";racks.Parent=model
	for ci,class in ipairs(CLASSES) do
		local z=-15-(ci-1)*13
		H.Sign(model,"RackClass",center+Vector3.new(-56,3,z),string.upper(class),15)
		for stage=1,6 do
			local original=assert(source:FindFirstChild("Candybark_"..class.."_Stage"..stage))
			local grip=original:GetAttribute("AuthoredGripFrame")
			assert(typeof(grip)=="CFrame","Missing authored grip frame")
			local weapon=original:Clone()
			weapon.Name=class.."_"..stage
			weapon.WorldPivot=grip
			local pos=center+Vector3.new(-40+(stage-1)*16,2.7,z)
			local rackGrip=CFrame.new(pos)
			weapon:PivotTo(rackGrip)
			weapon:SetAttribute("ArenaGripFrame",rackGrip)
			for _,p in ipairs(weapon:GetDescendants()) do
				if p:IsA("ParticleEmitter") or p:IsA("PointLight") then
					p:SetAttribute("ArenaOriginalEnabled",p.Enabled);p.Enabled=false
				end
			end
			weapon.Parent=racks
			block("RackPedestal",Vector3.new(11,0.65,8),Vector3.new(-40+(stage-1)*16,0.325,z),Color3.fromRGB(84,92,87),false)
			H.Sign(model,"StageLabel",center+Vector3.new(-40+(stage-1)*16,1.2,z+4.2),("STAGE %d"):format(stage),12)
		end
	end
	local targets=Instance.new("Folder");targets.Name="ArenaTargets";targets.Parent=model
	for i,x in ipairs({-36,-12,12,36}) do
		local target=Instance.new("Model");target.Name="Dummy"..i;H.Mark(target);target.Parent=targets
		local base=center+Vector3.new(x,0,18)
		local trunk=H.Block(target,"ContactTrunk",Vector3.new(7,2.8,2.8),CFrame.new(base+Vector3.new(0,3.5,0))*CFrame.Angles(0,0,math.pi/2),Color3.fromRGB(149,104,65),true)
		trunk.Shape=Enum.PartType.Cylinder
		trunk:SetAttribute("ArenaDummy",true)
		H.Block(target,"RootPad",Vector3.new(5,0.45,5),CFrame.new(base+Vector3.new(0,0.225,0)),Color3.fromRGB(104,79,55),true)
		for j=1,4 do
			local yy=0.70+j*1.30
			local rim=H.Block(target,"BarkBand",Vector3.new(0.09,2.85,2.85),CFrame.new(base+Vector3.new(0,yy,0))*CFrame.Angles(0,0,math.pi/2),Color3.fromRGB(114,74,46),false)
			rim.Shape=Enum.PartType.Cylinder
		end
		H.Sign(model,"DummyLabel",base+Vector3.new(0,8,0),"PRACTICE TRUNK",10)
	end
	H.Sign(model,"ArenaInstructions",center+Vector3.new(0,5,43),"SELECT CLASS + STAGE · F OR SWING · APPROACH A TRUNK",74)
	for _,v in ipairs({{-66,0,1,100},{66,0,1,100},{0,-50,132,1},{0,50,132,1}}) do
		local p=block("SafetyBoundary",Vector3.new(v[3],30,v[4]),Vector3.new(v[1],15,v[2]),Color3.fromRGB(59,70,66),true)
		p.Transparency=1;p.CastShadow=false
	end
	model:SetAttribute("NavigationDestinationCFrame",CFrame.lookAt(center+Vector3.new(-12,3.5,28),center+Vector3.new(-12,3.5,18)))
	model:SetAttribute("NavigationFocusPosition",center+Vector3.new(-12,3.5,18))
	model:SetAttribute("WeaponCount",18);model:SetAttribute("BuildStatus","Ready")
	return model
end
return A
