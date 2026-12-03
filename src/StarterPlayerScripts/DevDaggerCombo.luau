-- Explicit body-relative hand paths. Character's right is +X.
-- X is mirrored by side; X<0 crosses the body's centreline.
-- Y/Z are offsets from shoulder height/depth, normalized by arm reach.
-- Pose: seconds, x (shoulder-width units), y, z, blade x/y/z,
-- palm direction (+1 up / -1 down), blend from animated ready pose.
local Combo={}
Combo.Duration=1.40
Combo.Windows={
	Right={{Id=1,Start=0.16,Finish=0.34},{Id=3,Start=0.96,Finish=1.17}},
	Left={{Id=2,Start=0.52,Finish=0.70},{Id=4,Start=0.96,Finish=1.17}},
}
local TRACKS={
	Right={
		{0,1,0,0,0,0,-1,1,0},
		{0.15,1.23,0.52,-0.43,0.44,0.65,-0.72,1,1},
		{0.24,0.08,0.05,-0.77,-0.40,0.20,-0.89,1,1},
		{0.34,-0.45,-0.43,-0.48,-0.74,-0.25,-0.63,1,1},
		{0.46,-0.30,-0.39,-0.44,-0.67,-0.15,-0.73,1,1},
		{0.70,0.62,-0.48,-0.38,0.30,-0.23,-0.92,1,0.85},
		{0.84,-0.43,0.22,-0.52,-0.70,0.32,-0.64,-1,1},
		{0.95,-0.52,0.24,-0.50,-0.75,0.32,-0.58,-1,1},
		{1.06,0.52,0.02,-0.75,0.22,-0.12,-0.96,-1,1},
		{1.17,1.53,-0.27,-0.45,0.83,-0.24,-0.49,-1,1},
		{1.24,1.28,-0.34,-0.38,0.55,-0.22,-0.80,-1,0.75},
		{1.40,1,0,0,0,0,-1,-1,0},
	},
	Left={
		{0,1,0,0,0,0,-1,1,0},
		{0.34,1,0,0,0,0,-1,1,0},
		{0.51,1.23,0.52,-0.43,0.44,0.65,-0.72,1,1},
		{0.60,0.08,0.05,-0.77,-0.40,0.20,-0.89,1,1},
		{0.70,-0.45,-0.43,-0.48,-0.74,-0.25,-0.63,1,1},
		-- Lower starting hand for a shallow diagonal X, not identical
		-- parallel sweeps. Both palms pronate BEFORE the finisher.
		{0.84,-0.43,-0.04,-0.65,-0.70,-0.12,-0.70,-1,1},
		{0.95,-0.52,-0.06,-0.63,-0.75,-0.18,-0.61,-1,1},
		{1.06,0.52,0.12,-0.76,0.22,0.12,-0.96,-1,1},
		{1.17,1.53,0.34,-0.45,0.83,0.24,-0.49,-1,1},
		{1.24,1.28,0.18,-0.38,0.55,0.15,-0.80,-1,0.75},
		{1.40,1,0,0,0,0,-1,-1,0},
	},
}
local BODY={{0,0,0},{0.15,-9,-3},{0.34,12,4},{0.51,9,-3},{0.70,-12,4},
	{0.95,0,-5},{1.17,0,6},{1.40,0,0}}
local function sample(track,t)
	t=math.clamp(t,0,Combo.Duration)
	for i=2,#track do
		local a,b=track[i-1],track[i]
		if t<=b[1] then
			local u=math.clamp((t-a[1])/(b[1]-a[1]),0,1)
			-- Continuous linear motion during the release; easing belongs
			-- to the approach/recovery, not every point on the cutting path.
			local values={}
			for j=2,#a do values[j-1]=a[j]+(b[j]-a[j])*u end
			return table.unpack(values)
		end
	end
	return table.unpack(track[#track],2)
end
function Combo.Pose(side,t)
	local x,y,z,bx,by,bz,palm,weight=sample(TRACKS[side],t)
	return {X=x,Y=y,Z=z,Blade=Vector3.new(bx,by,bz).Unit,Palm=palm,Weight=weight}
end
function Combo.Body(t) return sample(BODY,t) end
function Combo.Strike(side,t)
	for _,window in ipairs(Combo.Windows[side]) do
		if t>=window.Start and t<=window.Finish then return window.Id end
	end
	return nil
end
function Combo.Beat(t)
	if t<0.36 then return "Right downward slash" elseif t<0.72 then return "Left downward slash"
	elseif t<1.24 then return "Cross-slash" else return "Recovery" end
end
return Combo
