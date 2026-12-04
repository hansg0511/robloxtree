-- Studio arena playback of the final exported, user-approved hammer clip.
-- No procedural swing or fallback to an unfinished authoring draft.
local H={}
H.BaseInterval=37/30
H.Specs={Normal={Name="Hammer Diagonal Swing Final",Source="DevHammerNormalSource",ActiveStart=0.46,ActiveEnd=0.67,Impact=17/30,Side="Right"}}
function H.BuildSequence(kind)
	local spec=assert(H.Specs[kind],"Hammer special is not authored yet")
	local source=script.Parent:FindFirstChild(spec.Source)
	assert(source,"Export hammerv7_completed as src/ReplicatedStorage/Shared/DevHammerNormalSource.rbxm and sync Rojo")
	local original=if source:IsA("KeyframeSequence") then source else source:FindFirstChildWhichIsA("KeyframeSequence",true)
	assert(original,"Hammer normal export has no KeyframeSequence")
	local duration,impact,first,last=0,nil,nil,nil
	local count=0
	for _,key in ipairs(original:GetKeyframes()) do
		duration=math.max(duration,key.Time)
		count+=1
		for _,marker in ipairs(key:GetMarkers()) do
			local name=string.lower(marker.Name):gsub("[%s_%-]","")
			if name=="impact" or name=="attackimpact" then impact=key.Time
			elseif name=="trailstart" then first=key.Time
			elseif name=="trailend" then last=key.Time end
		end
	end
	assert(count>=2 and duration>=1.0,"Export the completed V7 with recovery, not the unfinished draft")
	impact=impact or spec.Impact
	first=first or math.max(0,impact-0.10)
	last=last or math.min(duration,impact+0.10)
	local clip=original:Clone()
	clip.Name=spec.Name
	clip.Loop=false
	clip:SetAttribute("Rig","R15")
	clip:SetAttribute("HammerAttackKind",kind)
	clip:SetAttribute("AttackDuration",duration)
	clip:SetAttribute("ActiveStart",math.clamp(math.min(first,impact),0,duration))
	clip:SetAttribute("ActiveEnd",math.clamp(math.max(last,impact),0,duration))
	clip:SetAttribute("ImpactTime",impact)
	-- Register the cloned sequence without changing any pose or key time.
	clip.Parent=script
	return clip
end
return H
