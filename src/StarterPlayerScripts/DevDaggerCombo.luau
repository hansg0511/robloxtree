-- Studio dagger animation study. Seconds, degrees, and local body axes.
-- Pose: time, shoulder pitch, inward yaw, outward roll, elbow bend.
-- Yaw/roll are mirrored for the left hand at playback.
local Combo={}
Combo.Duration=1.35
Combo.Windows={
	Right={{Id=1,Start=0.13,Finish=0.30},{Id=3,Start=0.91,Finish=1.11}},
	Left={{Id=2,Start=0.49,Finish=0.67},{Id=4,Start=0.95,Finish=1.15}},
}
local TRACKS={
	Right={
		{0,0,0,0,0},
		{0.11,18,-42,28,24},
		{0.20,43,5,8,12},
		{0.30,32,43,-14,20},
		{0.43,12,10,8,10},
		{0.60,10,-14,15,12},
		{0.77,20,-30,28,23},
		{0.88,26,-42,32,26},
		{1.01,49,12,4,14},
		{1.11,36,39,-13,20},
		{1.20,17,19,1,10},
		{1.35,0,0,0,0},
	},
	Left={
		{0,0,0,0,0},
		{0.15,9,-10,12,12},
		{0.32,14,-18,18,16},
		{0.46,22,-42,29,26},
		{0.57,46,4,7,12},
		{0.67,32,43,-14,20},
		{0.77,13,10,8,12},
		{0.91,19,-42,31,25},
		{1.05,33,12,7,16},
		{1.15,24,39,-12,22},
		{1.23,12,16,3,10},
		{1.35,0,0,0,0},
	},
}
local BODY={
	{0,0,0},{0.11,-13,-3},{0.30,13,4},
	{0.46,14,-3},{0.67,-13,4},{0.88,0,-6},
	{1.06,0,10},{1.17,0,5},{1.35,0,0},
}
local function sample(track,t)
	t=math.clamp(t,0,Combo.Duration)
	for i=2,#track do
		local a,b=track[i-1],track[i]
		if t<=b[1] then
			local u=math.clamp((t-a[1])/(b[1]-a[1]),0,1)
			-- Smooth acceleration at each authored pose. Keyframe spacing,
			-- rather than a uniform sine, controls strike/recovery speed.
			u=u*u*(3-2*u)
			local values={}
			for j=2,#a do values[j-1]=a[j]+(b[j]-a[j])*u end
			return table.unpack(values)
		end
	end
	return table.unpack(track[#track],2)
end
function Combo.Pose(side,t)
	return sample(TRACKS[side],t)
end
function Combo.Body(t)
	return sample(BODY,t)
end
function Combo.Strike(side,t)
	for _,window in ipairs(Combo.Windows[side]) do
		if t>=window.Start and t<=window.Finish then return window.Id end
	end
	return nil
end
function Combo.Beat(t)
	if t<0.38 then return "Right slash" elseif t<0.76 then return "Left slash"
	elseif t<1.17 then return "Cross-slash" else return "Recovery" end
end
return Combo
