local A=require(game.ReplicatedStorage.Shared.DevAxeAttacks)
for _,kind in ipairs(A.Order) do
	local clip=A.BuildSequence(kind)
	local frames=clip:GetKeyframes()
	table.sort(frames,function(a,b) return a.Time<b.Time end)
	local duration=clip:GetAttribute("AttackDuration")
	assert(#frames>0 and duration>0)
	assert(math.abs(frames[#frames].Time-duration)<0.0001)
	assert(clip:GetAttribute("ActiveStart")<=clip:GetAttribute("ActiveEnd"))
	if kind=="Special" then
		assert(frames[1].Time==0 and math.abs(duration-A.BaseInterval)<0.0001)
		local count=0
		for i,k in ipairs(frames) do
			assert(i==1 or k.Time>frames[i-1].Time)
			for _,m in ipairs(k:GetMarkers()) do
				if m.Name=="AttackImpact" then count+=1;assert(math.abs(k.Time-A.Specs[kind].Impact)<0.0001) end
			end
		end
		assert(count==1)
		local normal=A.BuildSequence("Normal")
		local sourceTime=clip:GetAttribute("SharedWindupSourceTime")
		local scale=A.BaseInterval/normal:GetAttribute("AttackDuration")
		local copied=0
		for _,original in ipairs(normal:GetKeyframes()) do
			if original.Time<=sourceTime+0.00001 then
				local match=nil
				for _,candidate in ipairs(frames) do
					if math.abs(candidate.Time-original.Time*scale)<0.0001 then match=candidate;break end
				end
				assert(match,"Missing source windup frame")
				for _,p in ipairs(original:GetDescendants()) do
					if p:IsA("Pose") then
						local q=match:FindFirstChild(p.Name,true)
						assert(q and q:IsA("Pose") and q.CFrame==p.CFrame and q.Weight==p.Weight,"Source windup changed")
					end
				end
				copied+=1
			end
		end
		assert(copied>0)
		normal:Destroy()
	end
	clip:Destroy()
end
print("DevAxeAttacks smoke passed")
