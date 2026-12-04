local A=require(game.ReplicatedStorage.Shared.DevAxeAttacks)
for _,kind in ipairs(A.Order) do
	local clip=A.BuildSequence(kind)
	local frames=clip:GetKeyframes()
	table.sort(frames,function(a,b) return a.Time<b.Time end)
	assert(frames[1].Time==0 and math.abs(frames[#frames].Time-A.BaseInterval)<0.0001)
	local count=0
	for i,k in ipairs(frames) do
		assert(i==1 or k.Time>frames[i-1].Time)
		for _,m in ipairs(k:GetMarkers()) do
			if m.Name=="AttackImpact" then count+=1;assert(math.abs(k.Time-A.Specs[kind].Impact)<0.0001) end
		end
	end
	assert(count==1);clip:Destroy()
end
print("DevAxeAttacks smoke passed")
