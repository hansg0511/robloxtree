-- Studio smoke: timeline bounds, mirrored tracks, contact windows.
local C=require(game.StarterPlayer.StarterPlayerScripts.DevDaggerCombo)
assert(C.Duration==1.35)
for _,side in ipairs({"Right","Left"}) do
	local a,b,c,d=C.Pose(side,0);assert(a==0 and b==0 and c==0 and d==0)
	local e,f,g,h=C.Pose(side,C.Duration);assert(e==0 and f==0 and g==0 and h==0)
	assert(C.Strike(side,0)==nil and C.Strike(side,C.Duration)==nil)
end
assert(C.Strike("Right",0.20)==1 and C.Strike("Left",0.20)==nil)
assert(C.Strike("Left",0.57)==2 and C.Strike("Right",0.57)==nil)
assert(C.Strike("Right",1.03)==3 and C.Strike("Left",1.03)==4)
assert(C.Beat(1.30)=="Recovery")
local y,p=C.Body(C.Duration);assert(y==0 and p==0)
print("DevDaggerCombo smoke passed")
