-- Final authored axe clips. Both sources are byte-identical copies of
-- the user's exports under assets/animations/axe, synced by Rojo.
local A={}
A.BaseInterval=0.90
A.Order={"Normal","Special"}
A.Specs={
	Normal={Name="Axe Diagonal Chop Final",Source="DevAxeNormalSource",ActiveStart=0.30,ActiveEnd=0.47,Impact=0.39,Side="Right"},
	Special={Name="Axe Slam Dunk Final",Source="DevAxeSpecialSource",ActiveStart=0.535,ActiveEnd=0.65,Impact=0.59,Side="Right"},
}
function A.BuildSequence(kind,sourceOverride)
	local spec=assert(A.Specs[kind],"Unknown axe attack")
	local shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
	local source=sourceOverride or shared:FindFirstChild(spec.Source) or shared:WaitForChild(spec.Source,5)
	assert(source,"Missing Shared."..spec.Source.."; sync Rojo before testing axe")
	local original=if source:IsA("KeyframeSequence") then source else source:FindFirstChildWhichIsA("KeyframeSequence",true)
	assert(original,"Axe "..kind.." export has no KeyframeSequence")
	local clip=original:Clone()
	clip.Name=spec.Name
	local duration,impactTime,trailStart,trailEnd=0,nil,nil,nil
	for _,k in ipairs(clip:GetKeyframes()) do
		duration=math.max(duration,k.Time)
		for _,m in ipairs(k:GetMarkers()) do
			local name=string.lower(m.Name):gsub("[%s_%-]","")
			if name=="impact" or name=="attackimpact" then impactTime=k.Time
			elseif name=="trailstart" then trailStart=k.Time
			elseif name=="trailend" then trailEnd=k.Time end
		end
	end
	assert(duration>0,"Empty axe "..kind.." animation")
	-- Existing authored events override the provisional normalized
	-- windows. Never edit the source poses, easing, timing or markers.
	local impact=impactTime or duration*(spec.Impact/A.BaseInterval)
	local first=trailStart or (if impactTime then math.max(0,impact-duration*0.10) else duration*(spec.ActiveStart/A.BaseInterval))
	local last=trailEnd or (if impactTime then math.min(duration,impact+duration*0.10) else duration*(spec.ActiveEnd/A.BaseInterval))
	clip:SetAttribute("Rig","R15");clip:SetAttribute("AxeAttackKind",kind)
	clip:SetAttribute("AttackDuration",duration)
	clip:SetAttribute("ActiveStart",math.clamp(math.min(first,impact),0,duration))
	clip:SetAttribute("ActiveEnd",math.clamp(math.max(last,impact),0,duration))
	clip:SetAttribute("ImpactTime",impact)
	clip:SetAttribute("AuthoredImpactMarker",impactTime~=nil)
	return clip
end
return A
