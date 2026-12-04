-- Edit-mode bake of the user's hammer_normal draft. No runtime IK.
-- Right-hand choreography and waist through the authored windup stay intact.
-- The offhand follows the exact relative hand frame of the approved idle.
local H={}
local V=Vector3.new
local CHILDREN={UpperTorso="LowerTorso",RightUpperArm="UpperTorso",RightLowerArm="RightUpperArm",RightHand="RightLowerArm",LeftUpperArm="UpperTorso",LeftLowerArm="LeftUpperArm",LeftHand="LeftLowerArm"}
local NAMES={"UpperTorso","RightUpperArm","RightLowerArm","RightHand","LeftUpperArm","LeftLowerArm","LeftHand"}
local function sequence(name)
	local source=assert(game.ReplicatedStorage.Shared:FindFirstChild(name),"Missing synced "..name)
	return assert(if source:IsA("KeyframeSequence") then source else source:FindFirstChildWhichIsA("KeyframeSequence",true),"No keyframe sequence in "..name)
end
local function tracks(clip)
	local result={}
	for _,key in ipairs(clip:GetKeyframes()) do
		for _,p in ipairs(key:GetDescendants()) do
			if p:IsA("Pose") and CHILDREN[p.Name] then
				result[p.Name]=result[p.Name] or {}
				table.insert(result[p.Name],{Time=key.Time,CF=p.CFrame})
			end
		end
	end
	for _,track in pairs(result) do table.sort(track,function(a,b) return a.Time<b.Time end) end
	return result
end
local function sample(track,t,cutoff)
	if not track or #track==0 then return CFrame.identity end
	local prev=track[1]
	for i=2,#track do
		local next=track[i]
		if cutoff and next.Time>cutoff+0.0001 then break end
		if t<=next.Time then
			return prev.CF:Lerp(next.CF,math.clamp((t-prev.Time)/math.max(0.00001,next.Time-prev.Time),0,1))
		end
		prev=next
	end
	return prev.CF
end
local function readAt(data,t,cutoff)
	local p={}
	for _,name in ipairs(NAMES) do p[name]=sample(data[name],t,cutoff) end
	return p
end
local function joints(rig)
	local result={}
	for _,j in ipairs(rig:GetDescendants()) do
		if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then
			local child,parent=j.Part1,j.Part0
			if child and parent and CHILDREN[child.Name]==parent.Name then result[child.Name]=j end
		end
	end
	for _,name in ipairs(NAMES) do assert(result[name],"Missing rig joint "..name) end
	return result
end
local function fk(j,parent,pose)
	return parent*j.C0*pose*j.C1:Inverse()
end
local function arm(j,side)
	local s,e,w=j[side.."UpperArm"],j[side.."LowerArm"],j[side.."Hand"]
	local upper=e.C0.Position-s.C1.Position
	local lower=w.C0.Position-e.C1.Position
	assert(upper.Magnitude>0.05 and lower.Magnitude>0.05,"Invalid "..side.." arm lengths")
	return {Side=side,S=s,E=e,W=w,Upper=upper,Lower=lower,
		Names={side.."UpperArm",side.."LowerArm",side.."Hand"}}
end
local function armFK(a,pose)
	local u=fk(a.S,CFrame.identity,pose[a.Names[1]])
	local l=fk(a.E,u,pose[a.Names[2]])
	local h=fk(a.W,l,pose[a.Names[3]])
	return u,l,h
end
local function align(rotation,axis,target)
	local from=rotation:VectorToWorldSpace(axis.Unit)
	local to=target.Unit
	local cross=from:Cross(to)
	local dot=math.clamp(from:Dot(to),-1,1)
	if cross.Magnitude>0.00001 then
		return CFrame.fromAxisAngle(cross.Unit,math.acos(dot))*rotation
	elseif dot<0 then
		local n=from:Cross(Vector3.yAxis)
		if n.Magnitude<0.00001 then n=from:Cross(Vector3.xAxis) end
		return CFrame.fromAxisAngle(n.Unit,math.pi)*rotation
	end
	return rotation
end
local function transform(j,parent,child)
	return j.C0:Inverse()*parent:ToObjectSpace(child*j.C1)
end
local function solve(a,target,preferred,out)
	local s,e,w=a.S,a.E,a.W
	local oldU,oldL=armFK(a,preferred)
	local shoulder=s.C0.Position
	local wanted=(target*w.C1).Position
	local delta=wanted-shoulder
	local d=if delta.Magnitude>0.00001 then delta.Unit else -Vector3.zAxis
	local l1,l2=a.Upper.Magnitude,a.Lower.Magnitude
	local length=math.clamp(delta.Magnitude,math.abs(l1-l2)+0.002,l1+l2-0.002)
	local pole=(oldU*e.C0).Position-shoulder
	local bend=pole-d*pole:Dot(d)
	if bend.Magnitude<0.0001 then
		pole=V(if a.Side=="Right" then 1 else -1,-0.65,-0.15)
		bend=pole-d*pole:Dot(d)
	end
	if bend.Magnitude<0.0001 then bend=d:Cross(Vector3.yAxis) end
	if bend.Magnitude<0.0001 then bend=d:Cross(Vector3.xAxis) end
	local along=(l1*l1-l2*l2+length*length)/(2*length)
	local ep=shoulder+d*along+bend.Unit*math.sqrt(math.max(0,l1*l1-along*along))
	local wp=shoulder+d*length
	local ur=align(oldU.Rotation,a.Upper,ep-shoulder)
	local u=CFrame.new(shoulder-ur:VectorToWorldSpace(s.C1.Position))*ur
	local lr=align(oldL.Rotation,a.Lower,wp-ep)
	local l=CFrame.new(ep-lr:VectorToWorldSpace(e.C1.Position))*lr
	local hr=target.Rotation
	local h=CFrame.new(wp-hr:VectorToWorldSpace(w.C1.Position))*hr
	out[a.Names[1]]=transform(s,CFrame.identity,u)
	out[a.Names[2]]=transform(e,u,l)
	out[a.Names[3]]=transform(w,l,h)
	return (h.Position-target.Position).Magnitude
end
local function smooth(t) t=math.clamp(t,0,1);return t*t*(3-2*t) end
local function between(t,a,b) return smooth((t-a)/(b-a)) end
local function basis(shaft,strike)
	local y=shaft.Unit
	local x=(strike-y*strike:Dot(y)).Unit
	return CFrame.fromMatrix(Vector3.zero,x,y,x:Cross(y))
end
function H.Build(rig)
	local idleSource=sequence("DevHammerIdleSource")
	local draft=sequence("DevHammerNormalDraftSource")
	local data=tracks(draft)
	local idle=readAt(tracks(idleSource),0)
	local j=joints(rig)
	local right,left=arm(j,"Right"),arm(j,"Left")
	local _,_,rh0=armFK(right,idle)
	local _,_,lh0=armFK(left,idle)
	local relative=rh0:ToObjectSpace(lh0)
	local weapons=assert(rig:FindFirstChild("AnimationWorkshopWeapons"),"Equip Battlehammer on the selected rig first")
	local weapon=assert(weapons:FindFirstChild("RightBattlehammer"),"Equip Battlehammer first")
	local anchor=assert(weapon.PrimaryPart,"Missing hammer handle")
	local weld=assert(anchor:FindFirstChild("WorkshopGrip"),"Missing hammer grip weld")
	local grip=weld.C0*weld.C1:Inverse()
	local idleWeapon=rh0*grip
	local midpointOffset=idleWeapon:PointToObjectSpace((rh0.Position+lh0.Position)*0.5)
	local windEnd=11/30
	local duration=1.10
	local wind=readAt(data,windEnd,windEnd)
	local _,_,rhWind=armFK(right,wind)
	local windWeapon=rhWind*grip
	local side=if windWeapon.UpVector.X>=0 then 1 else -1
	-- Use the authored direction of the raised head, not a hard-coded
	-- handed swing. Reverse the torso turn through the release.
	local _,yaw=wind.UpperTorso:ToOrientation()
	local twist=if math.abs(yaw)>0.05 then -math.sign(yaw) else side
	local width=math.abs(right.S.C0.Position.X-left.S.C0.Position.X)
	local unit=math.max(0.75,width/1.6)
	local function frame(mid,shaft,strike)
		local rot=basis(shaft,strike)
		return CFrame.new(mid*unit-rot:VectorToWorldSpace(midpointOffset))*rot
	end
	local passing=frame(V(side*0.16,0.03,-1.12),V(side*0.45,0.32,-1),V(-side,-0.35,0))
	local impact=frame(V(-side*0.10,-0.28,-1.15),V(-side*0.32,-0.18,-1),V(-side,-0.60,0))
	local follow=frame(V(-side*0.38,-0.51,-0.86),V(-side,-0.38,-0.32),V(0,-0.75,-1))
	local function sharedTarget(cf)
		-- Project the common handle into the intersection of arm reaches.
		-- Keep their relative rotation/spacing rather than dragging hands
		-- independently along the weapon.
		for _=1,18 do
			for _,a in ipairs({right,left}) do
				local target=cf*grip:Inverse()
				if a==left then target=target*relative end
				local delta=(target*a.W.C1).Position-a.S.C0.Position
				local reach=a.Upper.Magnitude+a.Lower.Magnitude-0.012
				if delta.Magnitude>reach then cf=cf-delta.Unit*(delta.Magnitude-reach) end
			end
		end
		return cf
	end
	local template
	for _,k in ipairs(idleSource:GetKeyframes()) do
		if not template or k.Time<template.Time then template=k end
	end
	assert(template,"Idle has no keyframes")
	local clip=draft:Clone()
	clip.Name="hammer_normal_completed"
	clip.Loop=false
	clip.Priority=Enum.AnimationPriority.Action
	for _,k in ipairs(clip:GetKeyframes()) do k:Destroy() end
	local maxWindGap,maxReleaseGap=0,0
	for i=0,33 do
		local t=i/30
		local p
		if i==0 or i==33 then
			p=table.clone(idle)
		elseif t<=windEnd+0.0001 then
			p=readAt(data,t,windEnd)
			local _,_,rh=armFK(right,p)
			maxWindGap=math.max(maxWindGap,solve(left,rh*relative,p,p))
		else
			local prefer={}
			local recover=between(t,0.70,duration)
			for _,name in ipairs(NAMES) do prefer[name]=wind[name]:Lerp(idle[name],recover) end
			p=table.clone(prefer)
			local target
			local releaseBody=CFrame.Angles(math.rad(13),twist*math.rad(28),math.rad(-side*7))
			if t<=0.47 then
				local a=between(t,windEnd,0.47)
				target=windWeapon:Lerp(passing,a)
				p.UpperTorso=wind.UpperTorso:Lerp(releaseBody,a*0.55)
			elseif t<=0.57 then
				local a=between(t,0.47,0.57)
				target=passing:Lerp(impact,a)
				p.UpperTorso=wind.UpperTorso:Lerp(releaseBody,0.55+0.45*a)
			elseif t<=0.70 then
				local a=between(t,0.57,0.70)
				target=impact:Lerp(follow,a)
				p.UpperTorso=releaseBody:Lerp(sample(data.UpperTorso,0.70),a)
			else
				target=follow:Lerp(idleWeapon,recover)
				p.UpperTorso=sample(data.UpperTorso,0.70):Lerp(idle.UpperTorso,recover)
			end
			target=sharedTarget(target)
			local rh=target*grip:Inverse()
			local errR=solve(right,rh,prefer,p)
			local _,_,actual=armFK(right,p)
			local errL=solve(left,actual*relative,prefer,p)
			maxReleaseGap=math.max(maxReleaseGap,errR,errL)
		end
		local key=template:Clone()
		key.Name="Keyframe";key.Time=t
		for _,m in ipairs(key:GetMarkers()) do m:Destroy() end
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and p[pose.Name] then
				pose.CFrame=p[pose.Name]
				pose.Weight=1
				pose.EasingStyle=Enum.PoseEasingStyle.Linear
			end
		end
		if i==17 then
			local marker=Instance.new("KeyframeMarker")
			marker.Name="Impact";marker.Parent=key
		end
		key.Parent=clip
	end
	clip:SetAttribute("WindupMaxGripError",maxWindGap)
	clip:SetAttribute("ReleaseMaxGripError",maxReleaseGap)
	print(("[HammerAttackWorkshop] 34 baked keys, windup offhand reach error %.3f studs, release %.3f studs"):format(maxWindGap,maxReleaseGap))
	if maxWindGap>0.10 then warn("[HammerAttackWorkshop] Some authored windup poses exceed offhand reach. Right-hand windup preserved; inspect those frames.") end
	return clip
end
return H
