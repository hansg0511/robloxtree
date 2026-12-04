-- Run in Studio; validates source-derived clips without changing the master.
local shared=game.ReplicatedStorage.Shared
local D=require(shared.DevDaggerAttacks)
local M=require(shared.DevDaggerFinalCombo)
local master=M.BuildSequence()
local mf=master:GetKeyframes()
assert(#mf==25)
local EPS=0.0001
for _,kind in ipairs(D.Order) do
	local clip=D.BuildSequence(kind)
	local frames=clip:GetKeyframes()
	table.sort(frames,function(a,b) return a.Time<b.Time end)
	assert(math.abs(frames[1].Time)<EPS and math.abs(frames[#frames].Time-D.BaseInterval)<EPS)
	local count=0
	for i,k in ipairs(frames) do
		assert(i==1 or k.Time>frames[i-1].Time)
		for _,m in ipairs(k:GetMarkers()) do
			if m.Name=="AttackImpact" then
				count+=1
				assert(math.abs(k.Time-D.Specs[kind].Impact)<EPS)
			end
		end
	end
	assert(count==1)
	assert(clip:GetAttribute("DaggerAttackKind")==kind)
	for _,rate in ipairs({0.5,1,2,4}) do
		assert(math.abs(D.PlaybackRate(D.BaseInterval,D.BaseInterval/rate)-rate)<EPS)
	end
	clip:Destroy()
end
local first,nextSide=D.Choose("Right",false,false)
assert(first=="Right" and nextSide=="Left")
local proc,after=D.Choose(nextSide,false,true)
assert(proc=="Special" and after=="Left")
local second,nextAgain=D.Choose(after,false,false)
assert(second=="Left" and nextAgain=="Right")
local both,still=D.Choose(nextAgain,true,true)
assert(both=="Special" and still=="Right")
master:Destroy()
print("DevDaggerAttacks smoke passed")
