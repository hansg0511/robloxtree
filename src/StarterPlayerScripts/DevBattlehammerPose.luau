-- Authored hammer carry layer for the Studio arena. No arm IK.
-- Read the user's saved Pose.CFrames, which are joint-local transforms.
-- Apply only the waist and arm joints after the Animator; root/legs/head
-- continue to use the character's normal Roblox animation tracks.
local H={}
local RS=game:GetService("ReplicatedStorage")
local ARMS={"RightUpperArm","RightLowerArm","RightHand","LeftUpperArm","LeftLowerArm","LeftHand"}
local CHILDREN={UpperTorso="LowerTorso",RightUpperArm="UpperTorso",RightLowerArm="RightUpperArm",RightHand="RightLowerArm",LeftUpperArm="UpperTorso",LeftLowerArm="LeftUpperArm",LeftHand="LeftLowerArm"}
local function authored()
	local shared=RS:FindFirstChild("Shared")
	local source=shared and shared:FindFirstChild("DevHammerIdleSource")
	if not source then return nil,"Missing Shared.DevHammerIdleSource; sync Rojo" end
	local clip=if source:IsA("KeyframeSequence") then source else source:FindFirstChildWhichIsA("KeyframeSequence",true)
	if not clip then return nil,"hammer_idle.rbxm has no KeyframeSequence" end
	local keys=clip:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	for _,key in ipairs(keys) do
		local poses={}
		for _,p in ipairs(key:GetDescendants()) do
			if p:IsA("Pose") and CHILDREN[p.Name] then poses[p.Name]=p.CFrame end
		end
		if poses.RightUpperArm and poses.LeftUpperArm then
			return poses
		end
	end
	return nil,("hammer_idle.rbxm has %d keyframes but no complete two-arm pose; export the named saved clip, not Automatic Save"):format(#keys)
end
function H.Setup(character)
	local humanoid=character:FindFirstChildOfClass("Humanoid")
	local root=character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.RigType~=Enum.HumanoidRigType.R15 or not root then return nil,"Hammer carry requires R15" end
	local poses,err=authored()
	if not poses then return nil,err end
	local joints={}
	for _,joint in ipairs(character:GetDescendants()) do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			local child=joint.Part1
			local parent=joint.Part0
			if child and parent and CHILDREN[child.Name]==parent.Name then joints[child.Name]=joint end
		end
	end
	for _,name in ipairs(ARMS) do if not joints[name] then return nil,"Missing joint for "..name end end
	if not joints.UpperTorso then return nil,"Missing Waist joint" end
	return {Joints=joints,Poses=poses,Humanoid=humanoid,Root=root,Original={},Phase=0,Breath=0,Movement=0}
end
function H.Restore(rig)
	for joint,transform in pairs(rig.Original) do
		if joint.Parent then joint.Transform=transform end
	end
	table.clear(rig.Original)
end
function H.Step(rig,dt)
	if not rig.Root.Parent then return end
	H.Restore(rig)
	local vel=rig.Root.AssemblyLinearVelocity
	local speed=Vector3.new(vel.X,0,vel.Z).Magnitude
	local moving=if rig.Humanoid.MoveDirection.Magnitude>0.05 then math.clamp(speed/16,0,1) else 0
	rig.Movement+=(moving-rig.Movement)*(1-math.exp(-dt*8))
	local m=rig.Movement
	rig.Phase=(rig.Phase+dt*math.clamp(speed/4.5,0.65,3.5)*math.pi*2)%(math.pi*4)
	rig.Breath=(rig.Breath+dt*math.pi*2/3.4)%(math.pi*2)
	-- Move the whole upper torso and its children as one rigid carry
	-- pose, so breathing/bounce cannot pull the offhand off the shaft.
	local step=math.sin(rig.Phase)
	local sway=math.sin(rig.Phase*0.5)
	local breath=math.sin(rig.Breath)
	local jiggle=CFrame.new(0,0.012*breath*(1-m)+0.026*step*m,0)
		*CFrame.Angles(math.rad(0.65*breath*(1-m)+1.0*step*m),math.rad(0.8*sway*m),math.rad(1.35*sway*m))
	for name,joint in pairs(rig.Joints) do
		if joint.Parent then
			rig.Original[joint]=joint.Transform
			local base=rig.Poses[name] or CFrame.identity
			joint.Transform=if name=="UpperTorso" then base*jiggle else base
		end
	end
end
return H
