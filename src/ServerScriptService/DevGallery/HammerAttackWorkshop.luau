-- Edit-mode bake of the user's hammer_normal draft. No runtime IK.
-- Right-hand choreography and waist through the authored windup stay intact.
-- The offhand can slide toward the pommel during release; the whole weapon
-- is projected against reach and torso clearance before baking.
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
	local anchor=assert(rig:FindFirstChild("Handle") or weapon.PrimaryPart,"Missing hammer handle")
	local weld=assert(rig.RightHand:FindFirstChild("WorkshopGrip") or anchor:FindFirstChild("WorkshopGrip"),"Missing hammer grip joint")
	assert(weld.Part1==anchor,"Hammer grip points to the wrong handle")
	local grip=weld.C0*weld.C1:Inverse()
	local idleWeapon=rh0*grip
	local midpointOffset=idleWeapon:PointToObjectSpace((rh0.Position+lh0.Position)*0.5)
	local windEnd=11/30
	local duration=1.10
	local wind=readAt(data,windEnd,windEnd)
	local _,_,rhWind=armFK(right,wind)
	local windWeapon=rhWind*grip
	-- Character-local diagonal: upper left to lower right. Positive X is
	-- the character's right; negative Z is forward. A negative yaw
	-- turns the chest toward the right as the hammer comes through.
	local width=math.abs(right.S.C0.Position.X-left.S.C0.Position.X)
	local unit=math.max(0.75,width/1.6)
	local function frame(mid,shaft,strike)
		local rot=basis(shaft,strike)
		return CFrame.new(mid*unit-rot:VectorToWorldSpace(midpointOffset))*rot
	end
	-- Drive the hands out in front of the chest. The shaft sweeps from
	-- left/up, through a mostly lateral forward-facing blow, to right/down.
	-- Keep a mostly transverse shaft: a shaft pointed straight forward
	-- puts its long rear segment inside the torso on a close carry.
	local passing=frame(V(-0.34,0.26,-1.42),V(-0.86,0.43,-0.24),V(0,-0.55,-1))
	local impact=frame(V(0.24,-0.06,-1.60),V(0.75,-0.22,-0.58),V(0.45,-0.65,-1))
	local follow=frame(V(0.56,-0.53,-1.40),V(0.92,-0.32,-0.16),V(0,-0.8,-0.65))
	-- Preserve the idle hand rotation, but allow the left palm to slide
	-- along the actual shaft toward its butt. Never slide off the handle.
	local shaftPart=assert(weapon:FindFirstChild("Shaft",true),"Missing shaft geometry")
	local shaftLocal=anchor.CFrame:ToObjectSpace(shaftPart.CFrame)
	local half=shaftPart.Size.Y*0.5
	local shaftA=shaftLocal:PointToWorldSpace(V(0,-half,0))
	local shaftB=shaftLocal:PointToWorldSpace(V(0,half,0))
	if shaftA.Y>shaftB.Y then shaftA,shaftB=shaftB,shaftA end
	local leftSocket=left.W.Part1:FindFirstChild("LeftGripAttachment")
	local palmOffset=if leftSocket then leftSocket.Position else Vector3.zero
	local idleLeftOnShaft=idleWeapon:PointToObjectSpace(lh0:PointToWorldSpace(palmOffset))
	local rightSocket=right.W.Part1:FindFirstChild("RightGripAttachment")
	local rightPalm=if rightSocket then rightSocket.Position else Vector3.zero
	local idleRightOnShaft=idleWeapon:PointToObjectSpace(rh0:PointToWorldSpace(rightPalm))
	local slideMax=math.clamp(idleLeftOnShaft.Y-shaftA.Y-0.12,0,0.36*unit)
	-- If the left hand is above the right, stop the slide before the
	-- palms overlap. Otherwise sliding toward the butt separates them.
	if idleLeftOnShaft.Y>idleRightOnShaft.Y then
		local minGap=(left.W.Part1.Size.Y+right.W.Part1.Size.Y)*0.36
		slideMax=math.min(slideMax,math.max(0,idleLeftOnShaft.Y-idleRightOnShaft.Y-minGap))
	end
	local function leftRelative(slide)
		return CFrame.new(-grip.UpVector*slide)*relative
	end
	local torso=j.UpperTorso.Part1
	local extent=torso.Size*0.5
	local clearance=extent.Z+math.max(0.13,shaftPart.Size.X*0.65)
	local function intrusion(point,pad)
		-- Only enforce the front plane where the object overlaps the
		-- torso silhouette. Outside it, the ends can pass naturally.
		local dx=math.abs(point.X)/(extent.X+pad)
		local dy=math.abs(point.Y)/(extent.Y+pad)
		local weight=math.clamp((1.25-math.max(dx,dy))/0.25,0,1)
		return math.max(0,point.Z+clearance+pad)*weight
	end
	local function clipError(cf,rel)
		local worst=0
		for i=0,20 do
			worst=math.max(worst,intrusion(cf:PointToWorldSpace(shaftA:Lerp(shaftB,i/20)),0.04))
		end
		local rh=cf*grip:Inverse()
		local lh=rh*rel
		for _,hand in ipairs({rh,lh}) do
			worst=math.max(worst,intrusion(hand.Position,0.12))
		end
		return worst
	end
	local function reachError(cf,rel)
		local worst=0
		for _,a in ipairs({right,left}) do
			local target=cf*grip:Inverse()
			if a==left then target=target*rel end
			local d=((target*a.W.C1).Position-a.S.C0.Position).Magnitude
			worst=math.max(worst,d-(a.Upper.Magnitude+a.Lower.Magnitude-0.012))
		end
		return worst
	end
	local function sharedTarget(desired,slideAmount,clearWeight)
		local best,bestRel,bestCost=nil,nil,math.huge
		-- Search a small set of shaft pitches/yaws and sliding grips,
		-- then project to reachable space and away from the torso.
		for _,slideFraction in ipairs({0,0.5,1}) do
			local rel=leftRelative(slideMax*slideAmount*slideFraction)
			for _,yawAdjust in ipairs({0,-12,12,-24,24}) do
				local cf=CFrame.new(desired.Position)*CFrame.Angles(0,math.rad(yawAdjust*clearWeight),0)*desired.Rotation
				for _=1,24 do
					local gap=clipError(cf,rel)*clearWeight
					if gap>0.001 then cf=cf-V(0,0,gap*0.9) end
					for _,a in ipairs({right,left}) do
						local target=cf*grip:Inverse()
						if a==left then target=target*rel end
						local delta=(target*a.W.C1).Position-a.S.C0.Position
						local reach=a.Upper.Magnitude+a.Lower.Magnitude-0.012
						if delta.Magnitude>reach then cf=cf-delta.Unit*(delta.Magnitude-reach) end
					end
				end
				local collision=clipError(cf,rel)*clearWeight
				local reach=reachError(cf,rel)
				local cost=collision*30+reach*45+(cf.Position-desired.Position).Magnitude
					+math.abs(yawAdjust)*0.009+math.abs(slideFraction-0.7)*slideAmount*0.04
				if cost<bestCost then bestCost=cost;best=cf;bestRel=rel end
			end
		end
		return best,bestRel
	end
	local template
	for _,k in ipairs(idleSource:GetKeyframes()) do
		if not template or k.Time<template.Time then template=k end
	end
	assert(template,"Idle has no keyframes")
	local clip=draft:Clone()
	clip.Name="hammer_normal_completed_v2"
	clip.Loop=false
	clip.Priority=Enum.AnimationPriority.Action
	for _,k in ipairs(clip:GetKeyframes()) do k:Destroy() end
	local maxWindGap,maxReleaseGap,maxSwingClip=0,0,0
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
			-- Strong torso-led sweep: windup yaw to ~45 degrees toward
			-- the right, with the turn held through the follow-through.
			local releaseBody=CFrame.Angles(math.rad(12),math.rad(-42),math.rad(-9))
			local followBody=CFrame.Angles(math.rad(18),math.rad(-52),math.rad(-12))
			local load=between(t,windEnd,0.47)
			if t<=0.47 then
				target=windWeapon:Lerp(passing,load)
				p.UpperTorso=wind.UpperTorso:Lerp(releaseBody,load*0.62)
			elseif t<=0.57 then
				local a=between(t,0.47,0.57)
				target=passing:Lerp(impact,a)
				p.UpperTorso=wind.UpperTorso:Lerp(releaseBody,0.62+0.38*a)
			elseif t<=0.70 then
				local a=between(t,0.57,0.70)
				target=impact:Lerp(follow,a)
				p.UpperTorso=releaseBody:Lerp(followBody,a)
			else
				target=follow:Lerp(idleWeapon,recover)
				p.UpperTorso=followBody:Lerp(idle.UpperTorso,recover)
			end
			local clearWeight=between(t,windEnd,0.40)*(1-recover)
			local slideAmount=load*(1-recover)
			local rel
			target,rel=sharedTarget(target,slideAmount,clearWeight)
			local rh=target*grip:Inverse()
			local errR=solve(right,rh,prefer,p)
			local _,_,actual=armFK(right,p)
			local errL=solve(left,actual*rel,prefer,p)
			maxReleaseGap=math.max(maxReleaseGap,errR,errL)
			maxSwingClip=math.max(maxSwingClip,clipError(actual*grip,rel)*clearWeight)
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
	clip:SetAttribute("SwingMaxTorsoIntrusion",maxSwingClip)
	print(("[HammerAttackWorkshop] Swing clearance proxy %.3f studs; available offhand slide %.3f studs"):format(maxSwingClip,slideMax))
	print(("[HammerAttackWorkshop] 34 baked keys, windup offhand reach error %.3f studs, release %.3f studs"):format(maxWindGap,maxReleaseGap))
	if maxWindGap>0.10 then warn("[HammerAttackWorkshop] Some authored windup poses exceed offhand reach. Right-hand windup preserved; inspect those frames.") end
	return clip
end
-- Surgical revision: clone the actual accepted V2 keys from the local
-- animation saves. Do not regenerate them or rerun the V2 optimizer.
function H.BuildPocketRevision(rig,previous)
	assert(previous and previous:IsA("KeyframeSequence"),"Missing local hammer_normal_completed_v2")
	local keys=previous:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	assert(#keys>=16,"Expected at least 16 V2 keyframes")
	local cut=keys[15].Time
	assert(math.abs(cut-14/30)<0.02,"Unexpected V2 timing; use the original 34-key V2")
	local duration=keys[#keys].Time
	local idle=readAt(tracks(sequence("DevHammerIdleSource")),0)
	local data=tracks(previous)
	local good=readAt(data,cut)
	local j=joints(rig)
	local right,left=arm(j,"Right"),arm(j,"Left")
	local _,_,r0=armFK(right,good)
	local _,_,l0=armFK(left,good)
	local _,_,ri=armFK(right,idle)
	local _,_,li=armFK(left,idle)
	local relGood=r0:ToObjectSpace(l0)
	local relIdle=ri:ToObjectSpace(li)
	local width=math.abs(right.S.C0.Position.X-left.S.C0.Position.X)
	local unit=math.max(0.75,width/1.6)
	local torso=j.UpperTorso.Part1
	local shoulder=right.S.C0.Position
	-- Lower the right fist toward its own trouser pocket, slightly in
	-- front of the hip. No new shaft flip: the last approved hand
	-- orientation is carried by the existing torso rotation.
	local pocket=V(math.max(width*0.44,r0.X),-torso.Size.Y*0.58,-torso.Size.Z*0.5-0.32*unit)
	local function project(hand,rel)
		-- Translation only. Avoid the previous per-frame orientation search,
		-- which could select opposite solutions on adjacent frames.
		for _=1,12 do
			for _,a in ipairs({right,left}) do
				local wanted=if a==right then hand else hand*rel
				local delta=(wanted*a.W.C1).Position-a.S.C0.Position
				local reach=a.Upper.Magnitude+a.Lower.Magnitude-0.025
				if delta.Magnitude>reach then hand=hand-delta.Unit*(delta.Magnitude-reach) end
			end
		end
		return hand
	end
	local clip=previous:Clone()
	clip.Name="hammer_normal_completed_v3"
	local copy=clip:GetKeyframes()
	table.sort(copy,function(a,b) return a.Time<b.Time end)
	local maxGap=0
	local prior=table.clone(good)
	-- The first fifteen keys remain untouched, including easing and markers.
	for i=16,#copy do
		local key=copy[i]
		local t=key.Time
		local p
		if i==#copy then
			p=table.clone(idle)
		else
			local down=between(t,cut,0.67)
			local recover=between(t,0.70,duration)
			local hand=CFrame.new(r0.Position:Lerp(pocket,down))*r0.Rotation
			hand=hand:Lerp(ri,recover)
			local rel=relGood:Lerp(relIdle,recover)
			hand=project(hand,rel)
			p=table.clone(prior)
			p.UpperTorso=sample(data.UpperTorso,t)
			local er=solve(right,hand,prior,p)
			local _,_,actual=armFK(right,p)
			local el=solve(left,actual*rel,prior,p)
			maxGap=math.max(maxGap,er,el)
			-- Use the last solved arms as the elbow preference for the next
			-- frame, avoiding abrupt elbow branch changes.
			prior=table.clone(p)
		end
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and p[pose.Name] then pose.CFrame=p[pose.Name] end
		end
	end
	clip:SetAttribute("PocketRevisionGripError",maxGap)
	print(("[HammerAttackWorkshop] V3: copied first 15 keys exactly; pocket finish grip error %.3f studs"):format(maxGap))
	return clip
end
-- V4 is deliberately a local edit of the accepted V3 motion.
-- Keep the first 15 keys and final idle verbatim. Reduce only the late
-- waist yaw and extend the left elbow by translating the shared grip.
function H.BuildExtensionRevision(rig,previous)
	assert(previous and previous:IsA("KeyframeSequence"),"Missing local hammer_normal_completed_v3")
	local keys=previous:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	assert(#keys==34 and math.abs(keys[15].Time-14/30)<0.02,"Expected the 34-key V3")
	local cut,duration=keys[15].Time,keys[#keys].Time
	local j=joints(rig)
	local right,left=arm(j,"Right"),arm(j,"Left")
	local data=tracks(previous)
	local clip=previous:Clone()
	clip.Name="hammer_normal_completed_v4"
	local copy=clip:GetKeyframes()
	table.sort(copy,function(a,b) return a.Time<b.Time end)
	local function reach(a) return a.Upper.Magnitude+a.Lower.Magnitude end
	local function maxTravel(a,hand,dir)
		local delta=(hand*a.W.C1).Position-a.S.C0.Position
		-- Intersection of a translation ray and the arm's reach sphere.
		-- Never force either elbow past straight just to achieve extension.
		local radius=reach(a)-0.015
		local b=delta:Dot(dir)
		local disc=b*b+radius*radius-delta:Dot(delta)
		if disc<=0 then return 0 end
		return math.max(0,-b+math.sqrt(disc))
	end
	local maxGap,maxExtension,maxYawReduction=0,0,0
	for i=16,#copy-1 do
		local key=copy[i]
		local t=key.Time
		local old=readAt(data,t)
		local p=table.clone(old)
		-- Ease in only after the approved section; retain the original
		-- impact timing, pocket trajectory and recovery endpoint.
		local weight=between(t,cut,0.60)*(1-between(t,0.70,duration))
		local pitch,yaw,roll=old.UpperTorso:ToOrientation()
		local newYaw=yaw*(1-0.38*weight)
		p.UpperTorso=CFrame.new(old.UpperTorso.Position)*CFrame.fromOrientation(pitch,newYaw,roll)
		maxYawReduction=math.max(maxYawReduction,math.abs(math.deg(yaw-newYaw)))
		local _,_,rh=armFK(right,old)
		local _,_,lh=armFK(left,old)
		local rel=rh:ToObjectSpace(lh)
		local radial=(lh*left.W.C1).Position-left.S.C0.Position
		if weight>0.0001 and radial.Magnitude>0.0001 then
			local dir=radial.Unit
			-- A modest outward/downward reach of the whole grip straightens
			-- the left forearm without rotating the shaft or crossing hands.
			local desired=math.min(0.20*reach(left),math.max(0,0.96*reach(left)-radial.Magnitude))*weight
			local travel=math.min(desired,maxTravel(right,rh,dir),maxTravel(left,lh,dir))
			if travel>0.0001 then
				local target=rh+dir*travel
				local er=solve(right,target,old,p)
				local _,_,actual=armFK(right,p)
				local el=solve(left,actual*rel,old,p)
				local _,_,newLeft=armFK(left,p)
				local newDistance=((newLeft*left.W.C1).Position-left.S.C0.Position).Magnitude
				maxExtension=math.max(maxExtension,newDistance-radial.Magnitude)
				maxGap=math.max(maxGap,er,el)
			end
		end
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and p[pose.Name] then pose.CFrame=p[pose.Name] end
		end
	end
	clip:SetAttribute("V4MaxAddedLeftReach",maxExtension)
	clip:SetAttribute("V4MaxYawReductionDegrees",maxYawReduction)
	clip:SetAttribute("V4GripError",maxGap)
	print(("[HammerAttackWorkshop] V4: first 15 keys retained; yaw reduction %.1f deg; left reach +%.3f studs; grip error %.3f studs"):format(maxYawReduction,maxExtension,maxGap))
	return clip
end
-- V5: waist-only correction. The V4 arm keys, including the extra
-- left extension and their shared hammer grip, are never rewritten.
function H.BuildMomentumRevision(rig,previous)
	assert(previous and previous:IsA("KeyframeSequence"),"Missing local hammer_normal_completed_v4")
	local keys=previous:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	assert(#keys==34 and math.abs(keys[15].Time-14/30)<0.02,"Expected the 34-key V4")
	local cut,duration=keys[15].Time,keys[#keys].Time
	local w=joints(rig).UpperTorso
	local data=tracks(previous)
	local neutral=fk(w,CFrame.identity,sample(data.UpperTorso,duration)).Rotation
	-- Work in actual lower-torso axes, not assumed Motor6D Euler axes.
	-- +X is right, +Y up, -Z forward. Negative pitch tips the chest
	-- forward, negative roll dips the right shoulder. Modest negative
	-- yaw turns toward the right without the excessive V4 twist.
	local finish=CFrame.Angles(math.rad(-14),0,math.rad(-17))
		*CFrame.Angles(0,math.rad(-12),0)*neutral
	local finishTransform=w.C0.Rotation:Inverse()*finish*w.C1.Rotation
	local clip=previous:Clone()
	clip.Name="hammer_normal_completed_v5"
	local copy=clip:GetKeyframes()
	table.sort(copy,function(a,b) return a.Time<b.Time end)
	for i=16,#copy-1 do
		local key=copy[i]
		local t=key.Time
		-- Blend from the accepted windup into the dipped shoulder pose,
		-- hold through the follow-through, then let V4 recover to idle.
		local weight=between(t,cut,0.57)*(1-between(t,0.70,duration))
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and pose.Name=="UpperTorso" then
				local target=CFrame.new(pose.CFrame.Position)*finishTransform
				pose.CFrame=pose.CFrame:Lerp(target,weight)
			end
		end
	end
	clip:SetAttribute("V5WaistOnly",true)
	print("[HammerAttackWorkshop] V5: first 15 keys and all arm keys retained; follow-through target: 12 deg right yaw, 14 deg forward dip, 17 deg right shoulder dip")
	return clip
end
-- V6: finish the actual hammer arc while keeping the approved windup
-- and V5 waist motion. The right wrist leads; the left follows the
-- same rigid shaft with its existing per-frame grip spacing.
function H.BuildArcRevision(rig,previous)
	assert(previous and previous:IsA("KeyframeSequence"),"Missing local hammer_normal_completed_v5")
	local keys=previous:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	assert(#keys==34 and math.abs(keys[15].Time-14/30)<0.02,"Expected the 34-key V5")
	local cut,duration=keys[15].Time,keys[#keys].Time
	local j=joints(rig)
	local right,left=arm(j,"Right"),arm(j,"Left")
	local data=tracks(previous)
	local good=readAt(data,cut)
	local idle=readAt(data,duration)
	local _,_,r0=armFK(right,good)
	local _,_,l0=armFK(left,good)
	local _,_,ri=armFK(right,idle)
	local _,_,li=armFK(left,idle)
	local rel0=r0:ToObjectSpace(l0)
	local relIdle=ri:ToObjectSpace(li)
	local weapons=assert(rig:FindFirstChild("AnimationWorkshopWeapons"),"Equip Battlehammer first")
	local weapon=assert(weapons:FindFirstChild("RightBattlehammer"),"Equip Battlehammer first")
	local anchor=assert(rig:FindFirstChild("Handle") or weapon.PrimaryPart,"Missing hammer handle")
	local weld=assert(rig.RightHand:FindFirstChild("WorkshopGrip") or anchor:FindFirstChild("WorkshopGrip"),"Missing hammer grip joint")
	assert(weld.Part1==anchor,"Hammer grip points to the wrong handle")
	local grip=weld.C0*weld.C1:Inverse()
	local shaft0=(r0*grip).UpVector
	local reachR=right.Upper.Magnitude+right.Lower.Magnitude
	local reachL=left.Upper.Magnitude+left.Lower.Magnitude
	local function wrist(a,h) return (h*a.W.C1).Position end
	local function distance(a,h) return (wrist(a,h)-a.S.C0.Position).Magnitude end
	local startWrist=wrist(right,r0)
	-- Right arm extends diagonally down and forward, outside the ribs.
	-- Keep a slight elbow bend instead of snapping to a locked joint.
	local finishDir=V(0.34,-0.72,-0.62).Unit
	local finishWrist=right.S.C0.Position+finishDir*(reachR*0.96)
	-- Head must keep rotating after key 15. In torso coordinates aim
	-- the head down and forward, slightly toward the right. Avoid a
	-- full reversal of the shaft which would swap the two hands.
	local shaftGoal=V(0.25,-0.81,-0.53).Unit
	local arcAxis=shaft0:Cross(shaftGoal)
	local arcAngle=math.acos(math.clamp(shaft0:Dot(shaftGoal),-1,1))
	if arcAxis.Magnitude<0.0001 then
		arcAxis=shaft0:Cross(Vector3.zAxis)
		if arcAxis.Magnitude<0.0001 then arcAxis=shaft0:Cross(Vector3.xAxis) end
	end
	arcAxis=arcAxis.Unit
	-- Preserve the authored twist about the shaft: rotate the complete
	-- right-hand frame, not an independently chosen wrist orientation.
	local function rotate(amount)
		return CFrame.fromAxisAngle(arcAxis,arcAngle*amount)*r0.Rotation
	end
	local function project(hand,rel)
		-- Two reachable wrist spheres intersect at the shared grip.
		-- Translation only, no per-frame rotation search or hand swap.
		for _=1,20 do
			for _,a in ipairs({left,right}) do
				local target=if a==right then hand else hand*rel
				local delta=wrist(a,target)-a.S.C0.Position
				local radius=(if a==right then reachR else reachL)-0.012
				if delta.Magnitude>radius then hand=hand-delta.Unit*(delta.Magnitude-radius) end
			end
		end
		return hand
	end
	local function targetAt(t,amount)
		local down=between(t,cut,0.70)
		local recover=between(t,0.73,duration)
		local rot=rotate(amount)
		local wp=startWrist:Lerp(finishWrist,down)
		local hand=CFrame.new(wp-rot:VectorToWorldSpace(right.W.C1.Position))*rot
		hand=hand:Lerp(ri,recover)
		local old=readAt(data,t)
		local _,_,rh=armFK(right,old)
		local _,_,lh=armFK(left,old)
		local rel=rh:ToObjectSpace(lh)
		-- The first approved grip and last idle remain exact.
		rel=rel0:Lerp(rel,down):Lerp(relIdle,recover)
		return project(hand,rel),rel
	end
	local clip=previous:Clone()
	clip.Name="hammer_normal_completed_v6"
	local copy=clip:GetKeyframes()
	table.sort(copy,function(a,b) return a.Time<b.Time end)
	local prior=table.clone(good)
	local maxGap,minReach,maxArc=0,1,0
	for i=16,#copy-1 do
		local key=copy[i]
		local t=key.Time
		local p=readAt(data,t)
		local amount=between(t,cut,0.70)
		local hand,rel=targetAt(t,amount)
		local er=solve(right,hand,prior,p)
		local _,_,actual=armFK(right,p)
		local el=solve(left,actual*rel,prior,p)
		maxGap=math.max(maxGap,er,el)
		if t>=0.60 and t<=0.73 then
			minReach=math.min(minReach,distance(right,actual)/reachR)
			local shaft=(actual*grip).UpVector
			maxArc=math.max(maxArc,math.deg(math.acos(math.clamp(shaft0:Dot(shaft),-1,1))))
		end
		prior=table.clone(p)
		-- Keep V5 torso and all non-arm keys byte-for-byte.
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and CHILDREN[pose.Name] and pose.Name~="UpperTorso" then
				pose.CFrame=p[pose.Name]
			end
		end
	end
	clip:SetAttribute("V6GripError",maxGap)
	clip:SetAttribute("V6FinishRightReach",minReach)
	clip:SetAttribute("V6AdditionalArcDegrees",maxArc)
	print(("[HammerAttackWorkshop] V6: added shaft arc %.1f deg; finish right arm reach %.0f%%; grip error %.3f studs"):format(maxArc,minReach*100,maxGap))
	return clip
end
-- Match the offhand to the user's actual exported V6, including its
-- sparse final keys. Never rewrite right arm, waist, timing or markers.
function H.BuildV6Offhand(rig,sourceName,outputName)
	local source=sequence(sourceName or "DevHammerV6Source")
	local data=tracks(source)
	local keys=source:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	assert(#keys>1,"Empty hammer V6")
	local j=joints(rig)
	local right,left=arm(j,"Right"),arm(j,"Left")
	local weapons=assert(rig:FindFirstChild("AnimationWorkshopWeapons"),"Equip Battlehammer on this rig first")
	local weapon=assert(weapons:FindFirstChild("RightBattlehammer"),"Equip Battlehammer first")
	local anchor=assert(rig:FindFirstChild("Handle") or weapon.PrimaryPart,"Missing hammer handle")
	local weld=assert(rig.RightHand:FindFirstChild("WorkshopGrip") or anchor:FindFirstChild("WorkshopGrip"),"Missing hammer grip joint")
	assert(weld.Part1==anchor,"Hammer grip points to the wrong handle")
	local grip=weld.C0*weld.C1:Inverse()
	-- Calibrate against the first authored carry pose, using the actual
	-- workshop grip rather than an arbitrary left-hand wrist orientation.
	local ready=readAt(data,keys[1].Time)
	local _,_,rh0=armFK(right,ready)
	local _,_,lh0=armFK(left,ready)
	local weapon0=rh0*grip
	local handOnWeapon=weapon0:ToObjectSpace(lh0)
	local leftSocket=left.W.Part1:FindFirstChild("LeftGripAttachment")
	local rightSocket=right.W.Part1:FindFirstChild("RightGripAttachment")
	local lp=if leftSocket then leftSocket.Position else Vector3.zero
	local rp=if rightSocket then rightSocket.Position else Vector3.zero
	local leftPalmY=handOnWeapon:PointToWorldSpace(lp).Y
	local rightPalmY=grip:PointToObjectSpace(rp).Y
	local shaft=assert(weapon:FindFirstChild("Shaft",true),"Missing shaft")
	local shaftFrame=anchor.CFrame:ToObjectSpace(shaft.CFrame)
	local a=shaftFrame:PointToWorldSpace(V(0,-shaft.Size.Y*0.5,0)).Y
	local b=shaftFrame:PointToWorldSpace(V(0,shaft.Size.Y*0.5,0)).Y
	local minY,maxY=math.min(a,b),math.max(a,b)
	local minGap=math.min(0.22,math.abs(leftPalmY-rightPalmY)*0.8)
	local low=math.min(0,math.max(-0.45,minY+0.08-leftPalmY))
	local high=math.max(0,math.min(0.12,maxY-0.08-leftPalmY))
	if leftPalmY<=rightPalmY then
		high=math.min(high,rightPalmY-minGap-leftPalmY)
	else
		low=math.max(low,rightPalmY+minGap-leftPalmY)
	end
	-- Always allow the approved starting grip, even if its palm lies on
	-- a separately modeled grip component rather than the Shaft mesh.
	low=math.min(low,0);high=math.max(high,0)
	assert(low<=high,"Invalid grip range")
	local clip=source:Clone()
	clip.Name=outputName or "hammerv6_left_matched"
	local copy=clip:GetKeyframes()
	table.sort(copy,function(a,b) return a.Time<b.Time end)
	local prior=table.clone(ready)
	local previousSlide=0
	local reach=left.Upper.Magnitude+left.Lower.Magnitude-0.008
	local maxGap,missCount,minSlide,maxSlide=0,0,0,0
	for i,key in ipairs(copy) do
		local t=key.Time
		-- Marker-only keys must remain marker-only: inserting a torso
		-- hierarchy here would alter the authored right-arm interpolation.
		if not key:FindFirstChildWhichIsA("Pose",true) then continue end
		local old=readAt(data,t)
		local _,_,rh=armFK(right,old)
		local _,_,oldLeft=armFK(left,old)
		local hammer=rh*grip
		local base=hammer*handOnWeapon
		local axis=hammer.UpVector
		-- Analytic reach interval along the shaft: choose a nearby slide
		-- that keeps the left wrist within its actual reach sphere.
		local d=(base*left.W.C1).Position-left.S.C0.Position
		local dot=d:Dot(axis)
		local disc=dot*dot+reach*reach-d:Dot(d)
		local feasibleLow,feasibleHigh=low,high
		if disc>=0 then
			local root=math.sqrt(disc)
			feasibleLow=math.max(low,-dot-root)
			feasibleHigh=math.min(high,-dot+root)
		else
			feasibleLow,feasibleHigh=1,0
		end
		local oldPalm=hammer:PointToObjectSpace(oldLeft:PointToWorldSpace(lp))
		local desired=math.clamp(oldPalm.Y-leftPalmY,low,math.min(high,math.max(low,0)))
		local slide
		if feasibleLow<=feasibleHigh then
			slide=math.clamp(previousSlide*0.65+desired*0.35,feasibleLow,feasibleHigh)
		else
			slide=math.clamp(-dot,low,high)
			missCount+=1
		end
		if i==1 then slide=0 end
		previousSlide=slide
		minSlide,maxSlide=math.min(minSlide,slide),math.max(maxSlide,slide)
		local target=base+axis*slide
		local p=table.clone(old)
		-- Keep the authored elbow bend as a preference, but lean toward
		-- the previous solution on later frames for a continuous elbow.
		local prefer=table.clone(old)
		for _,name in ipairs(left.Names) do
			prefer[name]=old[name]:Lerp(prior[name],0.45)
		end
		if i>1 then
			maxGap=math.max(maxGap,solve(left,target,prefer,p))
		end
		prior=table.clone(p)
		-- Add missing left tracks to the existing torso pose only.
		-- No additional torso or right-hand keys are inserted.
		local torsoPose
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and pose.Name=="UpperTorso" then torsoPose=pose;break end
		end
		assert(torsoPose,"V6 key lacks UpperTorso at "..t)
		local parent=torsoPose
		for _,name in ipairs(left.Names) do
			local pose=parent:FindFirstChild(name)
			if not pose then
				pose=Instance.new("Pose")
				pose.Name=name
				pose.Parent=parent
			end
			assert(pose:IsA("Pose"),"Unexpected left pose child")
			if i>1 then
				pose.CFrame=p[name]
				pose.Weight=1
				pose.EasingStyle=Enum.PoseEasingStyle.Linear
			end
			parent=pose
		end
	end
	clip:SetAttribute("OffhandMaxReachError",maxGap)
	clip:SetAttribute("OffhandUnreachableKeys",missCount)
	print(("[HammerAttackWorkshop] V6 offhand: %d original keys; slide %.3f to %.3f studs; max gap %.3f studs; %d unreachable keys"):format(#copy,minSlide,maxSlide,maxGap,missCount))
	if missCount>0 or maxGap>0.06 then warn("[HammerAttackWorkshop] Some right-hand poses put the shaft beyond the left arm's reach. Right-hand choreography has been preserved.") end
	return clip
end
-- V7: preserve every non-left pose and marker in the uploaded master.
-- Append a short damped continuation and a two-handed return to idle.
function H.BuildV7Completion(rig)
	local clip=H.BuildV6Offhand(rig,"DevHammerV7Source","hammerv7_completed")
	local original=sequence("DevHammerV7Source")
	local sourceKeys=original:GetKeyframes()
	table.sort(sourceKeys,function(a,b) return a.Time<b.Time end)
	local endTime=sourceKeys[#sourceKeys].Time
	local data=tracks(clip)
	local j=joints(rig)
	local right,left=arm(j,"Right"),arm(j,"Left")
	local start=readAt(data,endTime)
	local idle=readAt(tracks(sequence("DevHammerIdleSource")),0)
	local _,_,rh=armFK(right,start)
	local _,_,lh=armFK(left,start)
	local _,_,ri=armFK(right,idle)
	local _,_,li=armFK(left,idle)
	local relEnd=rh:ToObjectSpace(lh)
	local relIdle=ri:ToObjectSpace(li)
	local earlier=readAt(data,math.max(0,endTime-4/30))
	local _,_,prevHand=armFK(right,earlier)
	-- Measure the incoming movement instead of inventing a second swing.
	-- Limit the extrapolation so it decelerates into the finish.
	local delta=rh.Position-prevHand.Position
	local travel=delta*0.25
	if travel.Magnitude>0.15 then travel=travel.Unit*0.15 end
	local ax,angle=(prevHand.Rotation:Inverse()*rh.Rotation):ToAxisAngle()
	local extraAngle=math.min(angle*0.25,math.rad(12))
	local finishRot=rh.Rotation*CFrame.fromAxisAngle(ax,extraAngle)
	local finishHand=CFrame.new(rh.Position+travel)*finishRot
	local reachR=right.Upper.Magnitude+right.Lower.Magnitude-0.01
	local reachL=left.Upper.Magnitude+left.Lower.Magnitude-0.01
	local function project(hand,rel)
		for _=1,24 do
			for _,a in ipairs({left,right}) do
				local target=if a==right then hand else hand*rel
				local delta=(target*a.W.C1).Position-a.S.C0.Position
				local radius=if a==right then reachR else reachL
				if delta.Magnitude>radius then hand=hand-delta.Unit*(delta.Magnitude-radius) end
			end
		end
		return hand
	end
	-- Use the actual corrected last grip. A short continuation follows
	-- the existing arc; the recovery then brings the weapon forward of
	-- the chest before easing toward the already-approved carry.
	local holdEnd=endTime+4/30
	local duration=endTime+18/30
	local torso=j.UpperTorso.Part1
	local template=sourceKeys[1]
	local prior=table.clone(start)
	local maxGap=0
	for step=1,18 do
		local t=endTime+step/30
		local p=table.clone(start)
		if step==18 then
			p=table.clone(idle)
		else
			local u=between(t,endTime,holdEnd)
			local recover=between(t,holdEnd,duration)
			-- Smooth deceleration of the right-hand extension and roll.
			local target=rh:Lerp(finishHand,u):Lerp(ri,recover)
			-- Small forward bow on the return avoids dragging the grip
			-- straight back through the ribs. Zero at both endpoints.
			if recover>0 then
				target=target+V(0,0,-math.sin(math.pi*recover)*math.min(0.20,torso.Size.Z*0.20))
			end
			local rel=relEnd:Lerp(relIdle,recover)
			target=project(target,rel)
			p.UpperTorso=start.UpperTorso:Lerp(idle.UpperTorso,recover)
			local er=solve(right,target,prior,p)
			local _,_,actual=armFK(right,p)
			local el=solve(left,actual*rel,prior,p)
			maxGap=math.max(maxGap,er,el)
			prior=table.clone(p)
		end
		local key=template:Clone()
		key.Name="Keyframe"
		key.Time=t
		for _,marker in ipairs(key:GetMarkers()) do marker:Destroy() end
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and p[pose.Name] then
				pose.CFrame=p[pose.Name]
				pose.Weight=1
				pose.EasingStyle=Enum.PoseEasingStyle.Linear
			end
		end
		key.Parent=clip
	end
	-- Verify existing non-left poses have not changed or been added.
	local function locked(key)
		local out={}
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and not string.match(pose.Name,"^Left") then
				out[pose.Name]=pose
			end
		end
		return out
	end
	local finalKeys=clip:GetKeyframes()
	table.sort(finalKeys,function(a,b) return a.Time<b.Time end)
	for i,key in ipairs(sourceKeys) do
		local before,after=locked(key),locked(finalKeys[i])
		assert(key.Time==finalKeys[i].Time,"V7 source key timing changed")
		for name,pose in pairs(before) do
			local match=after[name]
			assert(match and match.CFrame==pose.CFrame and match.Weight==pose.Weight and match.EasingStyle==pose.EasingStyle and match.EasingDirection==pose.EasingDirection,"V7 locked pose changed: "..name)
		end
		for name in pairs(after) do assert(before[name],"V7 locked pose added: "..name) end
	end
	clip.Loop=false
	clip:SetAttribute("V7AuthoredEnd",endTime)
	clip:SetAttribute("V7RecoveryGripError",maxGap)
	print(("[HammerAttackWorkshop] V7: %d original keys locked except left arm; follow-through to %.3fs; idle at %.3fs; recovery gap %.3f studs"):format(#sourceKeys,holdEnd,duration,maxGap))
	return clip
end
return H
