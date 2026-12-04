-- Studio smoke: each preview is an exact clone of its final source.
local shared=game.ReplicatedStorage.Shared
local A=require(shared.DevAxeAttacks)
local function compare(a,b)
	assert(a.ClassName==b.ClassName)
	if a:IsA("Keyframe") then assert(a.Time==b.Time and a.Name==b.Name)
	elseif a:IsA("Pose") then
		assert(a.Name==b.Name and a.CFrame==b.CFrame and a.Weight==b.Weight)
		assert(a.EasingStyle==b.EasingStyle and a.EasingDirection==b.EasingDirection)
	elseif a:IsA("KeyframeMarker") then assert(a.Name==b.Name and a.Value==b.Value) end
	local ac,bc=a:GetChildren(),b:GetChildren()
	assert(#ac==#bc,"Source child count changed")
	for i,child in ipairs(ac) do compare(child,bc[i]) end
end
for _,kind in ipairs(A.Order) do
	local source=shared:FindFirstChild(A.Specs[kind].Source)
	assert(source,"Missing synced final "..kind)
	local original=if source:IsA("KeyframeSequence") then source else source:FindFirstChildWhichIsA("KeyframeSequence",true)
	assert(original)
	local clip=A.BuildSequence(kind)
	compare(original,clip)
	local duration=clip:GetAttribute("AttackDuration")
	assert(duration>0)
	assert(clip:GetAttribute("AxeAttackKind")==kind)
	assert(clip:GetAttribute("ActiveStart")>=0)
	assert(clip:GetAttribute("ActiveStart")<=clip:GetAttribute("ImpactTime"))
	assert(clip:GetAttribute("ImpactTime")<=clip:GetAttribute("ActiveEnd"))
	assert(clip:GetAttribute("ActiveEnd")<=duration)
	clip:Destroy()
end
print("DevAxeAttacks final source smoke passed")
