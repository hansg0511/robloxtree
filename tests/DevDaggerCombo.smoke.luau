-- Timeline/path invariant smoke; pose solver itself requires a Studio rig.
local C=require(game.StarterPlayer.StarterPlayerScripts.DevDaggerCombo)
assert(C.Duration==1.40)
for _,side in ipairs({"Right","Left"}) do
	assert(C.Pose(side,0).Weight==0 and C.Pose(side,C.Duration).Weight==0)
	assert(C.Strike(side,0)==nil and C.Strike(side,C.Duration)==nil)
	local start=if side=="Right" then 0.15 else 0.51
	local finish=if side=="Right" then 0.34 else 0.70
	local a,b=C.Pose(side,start),C.Pose(side,finish)
	assert(a.X>1 and b.X<0 and a.Y>0 and b.Y<0)
	assert(a.Palm==1 and b.Palm==1)
	local crossStart,crossEnd=C.Pose(side,0.95),C.Pose(side,1.17)
	assert(crossStart.X<0 and crossEnd.X>1)
	assert(crossStart.Palm==-1 and crossEnd.Palm==-1)
	assert(crossStart.Z<-0.8 and crossStart.Blade.Z<-0.9)
	assert(crossEnd.X>crossStart.X and crossEnd.Blade.Z<0)
	assert(b.Z<-0.6)
end
assert(C.Pose("Right",0.95).Y>C.Pose("Right",1.17).Y)
assert(C.Pose("Left",0.95).Y<C.Pose("Left",1.17).Y)
assert(C.Strike("Right",0.24)==1 and C.Strike("Left",0.24)==nil)
assert(C.Strike("Left",0.60)==2 and C.Strike("Right",0.60)==nil)
assert(C.Strike("Right",1.06)==3 and C.Strike("Left",1.06)==4)
assert(C.Beat(1.30)=="Recovery")
local y,p=C.Body(C.Duration);assert(y==0 and p==0)
print("DevDaggerCombo smoke passed")
