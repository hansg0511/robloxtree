-- Studio preview: two-handed hammer pose layer, independent of live combat.
-- Coordinates are torso-local (X right, Y up, -Z forward). The grip frame
-- is the weapon's authored pivot; +Y points along shaft, +X is strike face.
local H={}
H.Specs={
	Normal={Duration=1.10,ActiveStart=0.40,ActiveEnd=0.76,Impact=0.58},
	Special={Duration=1.48,ActiveStart=0.63,ActiveEnd=0.98,Impact=0.85},
}
local function pose(t,p,y,x,pitch,yaw,roll)
	local shaft=y.Unit
	local strike=(x-shaft*x:Dot(shaft)).Unit
	return {T=t,Frame=CFrame.fromMatrix(p,strike,shaft,strike:Cross(shaft)),
		Body=Vector3.new(pitch or 0,yaw or 0,roll or 0)}
end
local V=Vector3.new
local ready=pose(0,V(0,-0.33,-0.97),V(0.78,0.63,0.06),V(0,0,-1),0,0,0)
local function at(t,p,y,x,pitch,yaw,roll) return pose(t,p,y,x,pitch,yaw,roll) end
local function rest(t) return {T=t,Frame=ready.Frame,Body=ready.Body} end
-- Slow load on the right, accelerating diagonal cut across the chest,
-- then a pronounced follow-through on the left before recovering.
local normal={
	rest(0),
	at(0.18,V(0.30,-0.13,-0.83),V(0.90,0.38,0.18),V(0,0,-1),-5,-18,-4),
	at(0.36,V(0.47,0.18,-0.72),V(0.67,0.69,0.30),V(0.05,0,-1),-9,-32,-7),
	at(0.49,V(0.23,0.02,-1.13),V(0.48,0.35,-0.80),V(-0.6,-0.55,-0.35),8,-8,0),
	at(0.60,V(-0.17,-0.36,-1.12),V(-0.65,-0.25,-0.72),V(-0.45,-0.8,0.25),14,18,6),
	at(0.76,V(-0.40,-0.47,-0.83),V(-0.93,-0.34,0.12),V(0,-0.7,-0.7),10,33,9),
	at(0.91,V(-0.15,-0.40,-0.88),V(0.30,0.73,-0.62),V(0,-0.6,-0.8),3,9,2),
	rest(1.10),
}
-- Lift centrally above the head, pause, then drive both hands and the
-- striking face vertically down. No sideways sweep in the special.
local special={
	rest(0),
	at(0.19,V(0,-0.03,-1.00),V(0.33,0.92,-0.20),V(0,-0.15,-1),-6,0,0),
	at(0.43,V(0,0.77,-0.60),V(0,0.90,0.44),V(0,0.44,-0.90),-13,0,0),
	at(0.60,V(0,0.98,-0.32),V(0,0.45,0.89),V(0,0.89,-0.45),-16,0,0),
	at(0.67,V(0,0.94,-0.49),V(0,0.96,0.28),V(0,0.28,-0.96),-10,0,0),
	at(0.77,V(0,0.12,-1.06),V(0,0.25,-0.97),V(0,-0.97,-0.25),17,0,0),
	at(0.85,V(0,-0.78,-0.99),V(0,-0.54,-0.84),V(0,-0.84,0.54),35,0,0),
	at(0.98,V(0,-0.77,-0.96),V(0,-0.54,-0.84),V(0,-0.84,0.54),31,0,0),
	at(1.18,V(0,-0.46,-1.01),V(0,0.35,-0.94),V(0,-0.94,-0.35),12,0,0),
	rest(1.48),
}
local function sample(keys,t)
	for i=2,#keys do
		local a,b=keys[i-1],keys[i]
		if t<=b.T then
			local u=math.clamp((t-a.T)/(b.T-a.T),0,1)
			-- smooth at authored beats; release still accelerates because
			-- the windup intervals are substantially longer than the strike.
			u=u*u*(3-2*u)
			return a.Frame:Lerp(b.Frame,u),a.Body:Lerp(b.Body,u)
		end
	end
	return ready.Frame,ready.Body
end
function H.Sample(kind,t,phase,movement)
	if kind then return sample(if kind=="Special" then special else normal,t) end
	-- Keep the stock locomotion lower-body tracks. Only the carry layer
	-- bounces: slow breathing when idle, restrained step jiggle on the run.
	local bob=math.sin(phase)*(0.016+0.045*movement)
	local sway=math.sin(phase*0.5)*0.035*movement
	return CFrame.new(sway,bob,0)*ready.Frame*CFrame.Angles(0,0,math.rad(2*movement*math.sin(phase))),
		Vector3.new(2*movement,0,math.sin(phase*0.5)*2*movement)
end
return H
