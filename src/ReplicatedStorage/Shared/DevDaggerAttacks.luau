-- Standalone attack clips derived from the locked Dagger Combo Final.
-- Never edit the master. Only neutral boundary poses and timing origins
-- change; the approved striking poses and their relative timing survive.
local Master=require(script.Parent.DevDaggerFinalCombo)
local D={}
D.BaseInterval=0.69
D.Order={"Right","Left","Special"}
D.Specs={
	Right={Name="Dagger Right Slash",SourceStart=0,SourceEnd=0.51,ActiveStart=0.30,ActiveEnd=0.51,Impact=0.35,Side="Right"},
	Left={Name="Dagger Left Slash",SourceStart=0.59,SourceEnd=1.10,ActiveStart=0.30,ActiveEnd=0.51,Impact=0.35,Side="Left"},
	Special={Name="Dagger Cross-Cut",SourceStart=1.10,SourceEnd=1.79,ActiveStart=0.22,ActiveEnd=0.38,Impact=0.29,Side="Both"},
}
local EPS=0.0001
-- Selection does not consume the normal-hand alternation on a special.
function D.Choose(nextNormal,isCritical,offensiveProc)
	assert(nextNormal=="Right" or nextNormal=="Left","Invalid normal attack side")
	if isCritical or offensiveProc then return "Special",nextNormal end
	return nextNormal,if nextNormal=="Right" then "Left" else "Right"
end
function D.PlaybackRate(clipDuration,attackInterval)
	assert(clipDuration>0 and attackInterval>0,"Attack timing must be positive")
	return clipDuration/attackInterval
end
local function marker(parent,name)
	local m=Instance.new("KeyframeMarker");m.Name=name;m.Value="";m.Parent=parent
end
local function stripOtherArm(frame,side)
	-- In the original combo the idle arm may still be recovering from
	-- the previous slash. Remove only that unrelated motion.
	for _,p in ipairs(frame:GetDescendants()) do
		if p:IsA("Pose") and p.Name==(if side=="Right" then "LeftUpperArm" else "RightUpperArm") then
			p:Destroy()
		end
	end
end
function D.BuildSequence(kind)
	local spec=assert(D.Specs[kind],"Unknown dagger attack")
	local master=Master.BuildSequence()
	local frames=master:GetKeyframes()
	table.sort(frames,function(a,b) return a.Time<b.Time end)
	local neutral=frames[1]
	local clip=Instance.new("KeyframeSequence")
	clip.Name=spec.Name;clip.Priority=master.Priority;clip.Loop=false
	local first=neutral:Clone();first.Time=0;first.Name="Ready";first.Parent=clip
	for _,source in ipairs(frames) do
		if source.Time>spec.SourceStart+EPS and source.Time<=spec.SourceEnd+EPS then
			local frame=source:Clone()
			if kind~="Special" then stripOtherArm(frame,spec.Side) end
			-- Left 1.08 was a right-arm reset. After stripping it,
			-- the frame has only zero-weight hierarchy nodes.
			local hasMotion=false
			for _,p in ipairs(frame:GetDescendants()) do
				if p:IsA("Pose") and p.Weight>0 then hasMotion=true;break end
			end
			if hasMotion then
				frame.Time=math.clamp(source.Time-spec.SourceStart,0,D.BaseInterval)
				frame.Parent=clip
			else frame:Destroy() end
		end
	end
	if kind~="Special" then
		local last=neutral:Clone();last.Time=D.BaseInterval;last.Name="Recovery";last.Parent=clip
	else
		-- The approved cross-cut already has a neutral recovery.
		for _,k in ipairs(clip:GetKeyframes()) do
			if math.abs(k.Time-D.BaseInterval)<EPS then k.Time=D.BaseInterval end
		end
	end
	-- Add one common impact marker to the existing strike keyframe.
	local hitFrame,closest=nil,math.huge
	for _,k in ipairs(clip:GetKeyframes()) do
		local delta=math.abs(k.Time-spec.Impact)
		if delta<closest then closest=delta;hitFrame=k end
	end
	assert(hitFrame and closest<EPS,"Missing approved strike keyframe")
	marker(hitFrame,"AttackImpact")
	master:Destroy()
	clip:SetAttribute("Rig","R15")
	clip:SetAttribute("DaggerAttackKind",kind)
	clip:SetAttribute("AttackDuration",D.BaseInterval)
	clip:SetAttribute("ActiveStart",spec.ActiveStart)
	clip:SetAttribute("ActiveEnd",spec.ActiveEnd)
	return clip
end
return D
