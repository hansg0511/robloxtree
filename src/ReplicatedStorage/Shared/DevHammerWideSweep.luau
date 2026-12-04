-- One-time keyframe bake for the Studio weapon arena. The exported
-- master is immutable. No procedural pose override during playback.
local W={}
local V=Vector3.new
local CHILDREN={UpperTorso="LowerTorso",RightUpperArm="UpperTorso",RightLowerArm="RightUpperArm",RightHand="RightLowerArm",LeftUpperArm="UpperTorso",LeftLowerArm="LeftUpperArm",LeftHand="LeftLowerArm"}
local NAMES={"UpperTorso","RightUpperArm","RightLowerArm","RightHand","LeftUpperArm","LeftLowerArm","LeftHand"}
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

local function wrist(a,h) return (h*a.W.C1).Position end
local function radius(a) return a.Upper.Magnitude+a.Lower.Magnitude-0.012 end
function W.Apply(clip,rig,grip,contact)
	local j=joints(rig)
	local right,left=arm(j,"Right"),arm(j,"Left")
	local data=tracks(clip)
	local keys=clip:GetKeyframes()
	table.sort(keys,function(a,b) return a.Time<b.Time end)
	local extent=j.UpperTorso.Part1.Size*0.5
	local unit=math.max(0.65,(right.S.C0.Position-left.S.C0.Position).Magnitude/1.6)
	local ready=readAt(data,0)
	local _,_,r0=armFK(right,ready)
	local _,_,l0=armFK(left,ready)
	local idleRel=r0:ToObjectSpace(l0)
	local maxGap,maxHeadShift,maxRotation=0,0,0
	local peakTime=0.7333333333
	local prior=table.clone(ready)
	for _,key in ipairs(keys) do
		local t=key.Time
		local old=readAt(data,t)
		-- Start after the windup, sweep past the existing impact marker,
		-- and unwind into the original recovery. Do not touch the endpoints.
		local weight=between(t,0.4666666667,peakTime)*(1-between(t,0.80,1.10))
		if weight<0.00001 or not key:FindFirstChildWhichIsA("Pose",true) then
			prior=table.clone(old)
			continue
		end
		local _,_,rh=armFK(right,old)
		local _,_,lh=armFK(left,old)
		local oldRel=rh:ToObjectSpace(lh)
		-- Chest-space -Y yaw swings a left-facing shaft through forward
		-- toward character-right. Carry the full weapon frame, not just
		-- the wrist position. Use the original relative hand frame for
		-- continuity, blended to the approved rigid grip at maximum arc.
		local turn=CFrame.Angles(0,math.rad(-90)*weight,0)
		local rotation=turn*rh.Rotation
		local rel=oldRel:Lerp(idleRel,weight)
		-- Keep the grip in front and out from the chest. Rotate both
		-- hands around their midpoint instead of folding the right arm.
		local center=(wrist(right,rh)+wrist(left,lh))*0.5
		center=center+V(0.06*unit,-0.05*unit,-0.28*unit)*weight
		local offsetR=rotation:VectorToWorldSpace(right.W.C1.Position)
		local offsetL=(rotation*rel*left.W.C1).Position
		local target=CFrame.new(center-(offsetR+offsetL)*0.5)*rotation
		-- Allow a small axial slide toward the butt when the left
		-- shoulder needs more reach. Keep the right grip fixed.
		local axis=(target*grip).UpVector
		local baseLeft=target*rel
		local delta=wrist(left,baseLeft)-left.S.C0.Position
		local dot=delta:Dot(axis)
		local disc=dot*dot+radius(left)^2-delta:Dot(delta)
		local slide=0
		if disc>=0 then
			local root=math.sqrt(disc)
			local lo=math.max(-0.26*unit*weight,-dot-root)
			local hi=math.min(0,-dot+root)
			if lo<=hi then slide=math.clamp(0,lo,hi) end
		else
			slide=math.clamp(-dot,-0.26*unit*weight,0)
		end
		rel=CFrame.new(grip.UpVector*slide)*rel
		-- Project shared grip translation into the intersection of both
		-- physical arm reaches. No frame-by-frame orientation search.
		-- Also favor front clearance while both hands overlap the chest.
		for _=1,28 do
			for _,a in ipairs({right,left}) do
				local hand=if a==right then target else target*rel
				local pos=hand.Position
				if math.abs(pos.X)<extent.X+0.12 and math.abs(pos.Y)<extent.Y+0.15 then
					local intrusion=pos.Z+extent.Z+0.16
					if intrusion>0 then target=target-V(0,0,intrusion*weight) end
				end
				hand=if a==right then target else target*rel
				local d=wrist(a,hand)-a.S.C0.Position
				if d.Magnitude>radius(a) then target=target-d.Unit*(d.Magnitude-radius(a)) end
			end
		end
		local p=table.clone(old)
		local prefer=table.clone(old)
		for _,name in ipairs(right.Names) do prefer[name]=old[name]:Lerp(prior[name],0.35) end
		for _,name in ipairs(left.Names) do prefer[name]=old[name]:Lerp(prior[name],0.35) end
		local er=solve(right,target,prefer,p)
		local _,_,actual=armFK(right,p)
		local el=solve(left,actual*rel,prefer,p)
		maxGap=math.max(maxGap,er,el)
		local originalHead=(rh*grip):PointToWorldSpace(contact)
		local revisedHead=(actual*grip):PointToWorldSpace(contact)
		maxHeadShift=math.max(maxHeadShift,revisedHead.X-originalHead.X)
		local oldAxis=(rh*grip).UpVector
		local newAxis=(actual*grip).UpVector
		maxRotation=math.max(maxRotation,math.deg(math.acos(math.clamp(oldAxis:Dot(newAxis),-1,1))))
		prior=table.clone(p)
		for _,pose in ipairs(key:GetDescendants()) do
			if pose:IsA("Pose") and CHILDREN[pose.Name] and pose.Name~="UpperTorso" then
				pose.CFrame=p[pose.Name]
			end
		end
	end
	clip:SetAttribute("WideSweep",true)
	clip:SetAttribute("WideSweepHeadShift",maxHeadShift)
	clip:SetAttribute("WideSweepRotation",maxRotation)
	clip:SetAttribute("WideSweepGripError",maxGap)
	print(("[HammerWideSweep] additional shaft rotation %.1f deg; max rightward head shift %.2f studs; grip error %.3f studs"):format(maxRotation,maxHeadShift,maxGap))
	if maxGap>0.08 then warn("[HammerWideSweep] Some poses exceed the two-handed grip reach; inspect the preview.") end
	return clip
end
return W
