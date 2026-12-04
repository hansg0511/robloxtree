-- Axe normal uses the approved export; special v3 is baked against the exported R15
-- attachment chain and fixed axe grip. No live IK or root motion.
local A={}
A.BaseInterval=0.90
A.Order={"Normal","Special"}
A.Specs={
	Normal={Name="Axe Diagonal Chop Final",ActiveStart=0.30,ActiveEnd=0.47,Impact=0.39,Side="Right"},
	Special={Name="Axe Slam Dunk v4",ActiveStart=0.535,ActiveEnd=0.65,Impact=0.59,Side="Right"},
}
local FRAMES={
	Normal={
		{Time=0,Name="Ready",Pose={UpperTorso={0,0,0,1,0,0,0,1,0,0,0,1},RightUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},RightLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},RightHand={0,0,0,1,0,0,0,1,0,0,0,1},LeftUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.11,Name="Gather",Pose={UpperTorso={0,0,0,0.978147601,0,-0.207911691,-0.007256013,0.999390827,-0.034136859,0.207785037,0.034899497,0.97755174},RightUpperArm={0,0,0,0.999937723,-0.010317523,0.004254183,0.008816094,0.496537867,-0.867970289,0.00684294,0.86795374,0.496597904},RightLowerArm={0,0,0,0.964732723,-0.241136822,-0.105564226,0.252789519,0.960531588,0.116088449,0.073404574,-0.138679856,0.987613116},RightHand={0,0,0,0.990502869,0.077840234,-0.113335629,-0.013221655,0.874411582,0.485004715,0.136854867,-0.478900077,0.867136357},LeftUpperArm={0,0,0,0.994521895,0.104528463,0,-0.104515568,0.994399204,0.015707317,0.001641862,-0.015621271,0.999876632},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.25,Name="Windup",Pose={UpperTorso={0,0,0,0.881737544,0.046209907,-0.469471563,-0.084912268,0.99448299,-0.061591311,0.464035355,0.094171266,0.880796777},RightUpperArm={0,0,0,0.267857261,-0.87495955,0.40335874,0.526844651,-0.217501718,-0.821661558,0.806651846,0.43259541,0.402708344},RightLowerArm={0,0,0,0.965943257,-0.243287569,-0.088118004,0.250719435,0.964209494,0.086254376,0.063979599,-0.105409729,0.992368581},RightHand={0,0,0,0.990363157,0.078392427,-0.114172876,-0.013336822,0.874534951,0.484779072,0.137851178,-0.478584629,0.8671527},LeftUpperArm={0,0,0,0.994521895,0.104528463,0,-0.104476885,0.994031159,0.031410759,0.003283318,-0.031238688,0.99950656},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.3,Name="Release",Pose={UpperTorso={0,0,0,0.938404805,0.049179712,-0.342020143,-0.064224047,0.997396497,-0.0327948,0.339516854,0.052740715,0.939120185},RightUpperArm={0,0,0,0.668246697,-0.39835188,0.628300988,0.625791956,-0.155697133,-0.764292373,0.402281966,0.903921558,0.145241307},RightLowerArm={0,0,0,0.964065367,-0.239841949,-0.114253259,0.253930738,0.95831728,0.130947211,0.078084238,-0.155254085,0.984783743},RightHand={0,0,0,0.99057217,0.077564669,-0.112918099,-0.013164367,0.874350387,0.485116584,0.136357891,-0.479056493,0.86712825},LeftUpperArm={0,0,0,0.994521895,0.104528463,0,-0.104515568,0.994399204,0.015707317,0.001641862,-0.015621271,0.999876632},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.39,Name="AttackImpact",Pose={UpperTorso={0,0,0,0.97755174,-0.034136859,0.207911691,0.012988863,0.994674519,0.102244266,-0.210294759,-0.097248523,0.972789206},RightUpperArm={0,0,0,0.953751469,0.124574039,0.273567987,0.251837354,0.165752633,-0.95346946,-0.164122156,0.978267537,0.126714421},RightLowerArm={0,0,0,0.963356885,-0.238401256,-0.122916042,0.255142285,0.955853609,0.145761084,0.082740116,-0.171781023,0.981654396},RightHand={0,0,0,0.990641114,0.077289419,-0.112501236,-0.013107266,0.874289508,0.485227839,0.135861628,-0.479212064,0.867120185},LeftUpperArm={0,0,0,0.994521895,0.104528463,0,-0.104412424,0.993417852,-0.047106451,-0.004923965,0.046848397,0.998889875},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.47,Name="FollowThrough",Pose={UpperTorso={0,0,0,0.89756228,-0.047039246,0.438371147,-0.024477172,0.987442044,0.156073948,-0.440207702,-0.150816175,0.885139345},RightUpperArm={0,0,0,0.684230473,0.615745152,0.390751286,0.061903751,0.484840923,-0.872408852,-0.726633736,0.621117692,0.293625999},RightLowerArm={0,0,0,0.964065367,-0.239841949,-0.114253259,0.253930738,0.95831728,0.130947211,0.078084238,-0.155254085,0.984783743},RightHand={0,0,0,0.99057217,0.077564669,-0.112918099,-0.013164367,0.874350387,0.485116584,0.136357891,-0.479056493,0.86712825},LeftUpperArm={0,0,0,0.994521895,0.104528463,0,-0.104206237,0.991456116,-0.078459096,-0.008201209,0.078029289,0.996917334},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.54,Name="Settle",Pose={UpperTorso={0,0,0,0.89756228,-0.047039246,0.438371147,-0.016790761,0.989923757,0.140602366,-0.440567842,-0.133559965,0.8877284},RightUpperArm={0,0,0,0.61406965,0.657796968,0.436144028,0.006915304,0.548098927,-0.836384926,-0.789221542,0.516614668,0.332022051},RightLowerArm={0,0,0,0.96535875,-0.242285478,-0.09685159,0.251718976,0.962495858,0.101189325,0.06870255,-0.122063383,0.990141652},RightHand={0,0,0,0.990433201,0.078116143,-0.113753872,-0.013279138,0.8744731,0.484892216,0.137352611,-0.478742796,0.867144507},LeftUpperArm={0,0,0,0.994521895,0.104528463,0,-0.104267434,0.992038372,-0.070626986,-0.00738253,0.070240084,0.997502796},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.72,Name="Recover",Pose={UpperTorso={0,0,0,0.994521895,0,0.104528463,-0.003647991,0.999390827,0.034708314,-0.104464787,-0.034899497,0.99391606},RightUpperArm={0,0,0,0.985016875,0.171341951,0.019588043,-0.151733048,0.915020111,-0.373785069,-0.081968516,0.365212447,0.927308487},RightLowerArm={0,0,0,0.965943257,-0.243287569,-0.088118004,0.250719435,0.964209494,0.086254376,0.063979599,-0.105409729,0.992368581},RightHand={0,0,0,0.996677169,0.038773661,-0.071632558,-0.016342171,0.956739039,0.290488115,0.079796952,-0.288352241,0.954193603},LeftUpperArm={0,0,0,0.994521895,0.104528463,0,-0.104515568,0.994399204,-0.015707317,-0.001641862,0.015621271,0.999876632},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.9,Name="Ready",Pose={UpperTorso={0,0,0,1,0,0,0,1,0,0,0,1},RightUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},RightLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},RightHand={0,0,0,1,0,0,0,1,0,0,0,1},LeftUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
	},
	Special={
		{Time=0,Name="Ready",Pose={UpperTorso={0,0,0,1,0,0,0,1,0,0,0,1},RightUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},RightLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},RightHand={0,0,0,1,0,0,0,1,0,0,0,1},LeftUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.1,Name="SideGather",Pose={UpperTorso={0,0,0,0.933877673,0.147911693,-0.325568154,-0.17304922,0.983669274,-0.049484619,0.312932036,0.102551896,0.944222775},RightUpperArm={0,0,0,0.92971895,-0.362751544,-0.063513711,0.148687402,0.52752883,-0.836424169,0.336919473,0.768195711,0.544390134},RightLowerArm={0,0,0,0.965943257,-0.243287569,-0.088118004,0.250719435,0.964209494,0.086254376,0.063979599,-0.105409729,0.992368581},RightHand={0,0,0,0.999836083,0.006742429,-0.016803176,-0.005635872,0.997865914,0.065052703,0.01720593,-0.06494734,0.997740347},LeftUpperArm={0,0,0,0.984807753,0.173648178,0,-0.171958246,0.975223672,0.139173101,0.024167155,-0.137058749,0.990268069},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.21,Name="SideLift",Pose={UpperTorso={0,0,0,0.896761055,0.174312691,-0.406736643,-0.244518829,0.961272969,-0.127140954,0.368822658,0.213469824,0.904654896},RightUpperArm={0,0,0,0.908843772,-0.315161122,0.27326995,0.164904983,-0.330288643,-0.929363093,0.383157077,0.889709435,-0.248209136},RightLowerArm={0,0,0,0.96535875,-0.242285478,-0.09685159,0.251718976,0.962495858,0.101189325,0.06870255,-0.122063383,0.990141652},RightHand={0,0,0,0.994080119,0.056496347,-0.092805604,-0.016375576,0.922324667,0.38606871,0.10740837,-0.382263484,0.917789775},LeftUpperArm={0,0,0,0.945518576,0.325568154,0,-0.312956196,0.90889079,0.275637356,0.089738745,-0.26062024,0.961261696},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.33,Name="Rise",Pose={UpperTorso={0,0,0,0.981060262,0.085831651,-0.173648178,-0.13872656,0.936993302,-0.320622043,0.13518766,0.33863916,0.931154024},RightUpperArm={0,0,0,0.981317487,-0.043175057,0.187488411,0.059795906,-0.857792411,-0.510506248,0.182867272,0.512179747,-0.839185002},RightLowerArm={0,0,0,0.964732723,-0.241136822,-0.105564226,0.252789519,0.960531588,0.116088449,0.073404574,-0.138679856,0.987613116},RightHand={0,0,0,0.990613034,0.077219448,-0.112796156,-0.013350438,0.875868393,0.482365343,0.136042573,-0.476331518,0.86867756},LeftUpperArm={0,0,0,0.906307787,0.422618262,0,-0.365998151,0.784885567,0.5,0.211309131,-0.453153894,0.866025404},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.44,Name="OverheadStretch",Pose={UpperTorso={0,0,0,1,0,0,0,0.874619707,-0.48480962,0,0.48480962,0.874619707},RightUpperArm={0,0,0,0.905397879,0.406135699,0.123727425,0.409466987,-0.758278454,-0.507297322,-0.112211712,0.509968215,-0.852842864},RightLowerArm={0,0,0,0.964065367,-0.239841949,-0.114253259,0.253930738,0.95831728,0.130947211,0.078084238,-0.155254085,0.984783743},RightHand={0,0,0,0.995734861,0.045673786,-0.08016228,-0.016539167,0.943156267,0.331937813,0.090766414,-0.329196235,0.939888981},LeftUpperArm={0,0,0,0.882947593,0.469471563,0,-0.348885363,0.656157935,0.669130606,0.314137791,-0.590807258,0.743144825},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.48,Name="Apex",Pose={UpperTorso={0,0,0,1,0,0,0,0.857167301,-0.515038075,0,0.515038075,0.857167301},RightUpperArm={0,0,0,0.905397879,0.406135699,0.123727425,0.405301418,-0.740018897,-0.536752077,-0.126433547,0.536121093,-0.834618914},RightLowerArm={0,0,0,0.964065367,-0.239841949,-0.114253259,0.253930738,0.95831728,0.130947211,0.078084238,-0.155254085,0.984783743},RightHand={0,0,0,0.995734861,0.045673786,-0.08016228,-0.016539167,0.943156267,0.331937813,0.090766414,-0.329196235,0.939888981},LeftUpperArm={0,0,0,0.882947593,0.469471563,0,-0.348885363,0.656157935,0.669130606,0.314137791,-0.590807258,0.743144825},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.535,Name="VerticalRelease",Pose={UpperTorso={0,0,0,1,0,0,0,0.978147601,-0.207911691,0,0.207911691,0.978147601},RightUpperArm={0,0,0,0.897269876,0.400338597,0.1861069,0.393323264,-0.533436391,-0.748827368,-0.200508305,0.745100413,-0.636098888},RightLowerArm={0,0,0,0.963356885,-0.238401256,-0.122916042,0.255142285,0.955853609,0.145761084,0.082740116,-0.171781023,0.981654396},RightHand={0,0,0,0.990641114,0.077289419,-0.112501236,-0.013107266,0.874289508,0.485227839,0.135861628,-0.479212064,0.867120185},LeftUpperArm={0,0,0,0.965925826,0.258819045,0,-0.243210347,0.907673371,0.342020143,0.088521327,-0.33036609,0.939692621},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.59,Name="AttackImpact",Pose={UpperTorso={0,0,0,1,0,0,0,0.920504853,0.390731128,0,-0.390731128,0.920504853},RightUpperArm={0,0,0,0.899230527,0.376655264,0.22252027,0.308412199,-0.185063169,-0.933077456,-0.310268229,0.907679699,-0.28257953},RightLowerArm={0,0,0,0.963356885,-0.238401256,-0.122916042,0.255142285,0.955853609,0.145761084,0.082740116,-0.171781023,0.981654396},RightHand={0,0,0,0.990641114,0.077289419,-0.112501236,-0.013107266,0.874289508,0.485227839,0.135861628,-0.479212064,0.867120185},LeftUpperArm={0,0,0,0.939692621,0.342020143,0,-0.309975519,0.85165074,-0.422618262,-0.144543958,0.397131262,0.906307787},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.65,Name="SlamFinish",Pose={UpperTorso={0,0,0,1,0,0,0,0.777145961,0.629320391,0,-0.629320391,0.777145961},RightUpperArm={0,0,0,0.898758825,0.373725933,0.229262953,0.167797338,0.189898861,-0.967358504,-0.405063733,0.907891706,0.10796306},RightLowerArm={0,0,0,0.964065367,-0.239841949,-0.114253259,0.253930738,0.95831728,0.130947211,0.078084238,-0.155254085,0.984783743},RightHand={0,0,0,0.99057217,0.077564669,-0.112918099,-0.013164367,0.874350387,0.485116584,0.136357891,-0.479056493,0.86712825},LeftUpperArm={0,0,0,0.913545458,0.406736643,0,-0.320512849,0.719883645,-0.615661475,-0.250412082,0.562434744,0.788010754},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.7,Name="ImpactHold",Pose={UpperTorso={0,0,0,1,0,0,0,0.777145961,0.629320391,0,-0.629320391,0.777145961},RightUpperArm={0,0,0,0.898758825,0.373725933,0.229262953,0.167797338,0.189898861,-0.967358504,-0.405063733,0.907891706,0.10796306},RightLowerArm={0,0,0,0.964065367,-0.239841949,-0.114253259,0.253930738,0.95831728,0.130947211,0.078084238,-0.155254085,0.984783743},RightHand={0,0,0,0.99057217,0.077564669,-0.112918099,-0.013164367,0.874350387,0.485116584,0.136357891,-0.479056493,0.86712825},LeftUpperArm={0,0,0,0.913545458,0.406736643,0,-0.320512849,0.719883645,-0.615661475,-0.250412082,0.562434744,0.788010754},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.81,Name="Recover",Pose={UpperTorso={0,0,0,1,0,0,0,0.974370065,0.224951054,0,-0.224951054,0.974370065},RightUpperArm={0,0,0,0.985607259,0.112529119,0.126156757,-0.025009218,0.835110001,-0.549514172,-0.167191116,0.538450075,0.825904745},RightLowerArm={0,0,0,0.965943257,-0.243287569,-0.088118004,0.250719435,0.964209494,0.086254376,0.063979599,-0.105409729,0.992368581},RightHand={0,0,0,0.996334888,0.041278288,-0.074919244,-0.016536156,0.952282777,0.304768876,0.083924643,-0.302412988,0.949475139},LeftUpperArm={0,0,0,0.990268069,0.139173101,0,-0.137058749,0.975223672,-0.173648178,-0.024167155,0.171958246,0.984807753},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
		{Time=0.9,Name="Ready",Pose={UpperTorso={0,0,0,1,0,0,0,1,0,0,0,1},RightUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},RightLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},RightHand={0,0,0,1,0,0,0,1,0,0,0,1},LeftUpperArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftLowerArm={0,0,0,1,0,0,0,1,0,0,0,1},LeftHand={0,0,0,1,0,0,0,1,0,0,0,1}}},
	},
}
local function pose(parent,name,cf,weight)
	local p=Instance.new("Pose");p.Name=name;p.Weight=weight
	p.CFrame=if cf then CFrame.new(table.unpack(cf)) else CFrame.identity
	p.EasingStyle=Enum.PoseEasingStyle.Linear;p.EasingDirection=Enum.PoseEasingDirection.In
	p.Parent=parent;return p
end
-- The approved normal is mounted directly from the exported binary model.
-- Never reconstruct its poses or add markers to the user's source.
local function buildApprovedNormal(spec,sourceOverride)
	local shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
	local source=sourceOverride or shared:FindFirstChild("DevAxeNormalSource") or shared:WaitForChild("DevAxeNormalSource",5)
	assert(source,"Missing Shared.DevAxeNormalSource; sync Rojo before testing normal axe")
	local original=if source:IsA("KeyframeSequence") then source else source:FindFirstChildWhichIsA("KeyframeSequence",true)
	assert(original,"Axe normal export has no KeyframeSequence")
	local clip=original:Clone()
	clip.Name=spec.Name
	local duration,impactTime,trailStart,trailEnd=0,nil,nil,nil
	for _,k in ipairs(clip:GetKeyframes()) do
		duration=math.max(duration,k.Time)
		for _,m in ipairs(k:GetMarkers()) do
			local name=string.lower(m.Name)
			if name=="impact" or name=="attackimpact" then impactTime=k.Time
			elseif name=="trailstart" then trailStart=k.Time
			elseif name=="trailend" then trailEnd=k.Time end
		end
	end
	assert(duration>0,"Empty axe normal animation")
	local impact=impactTime or duration*(0.39/0.90)
	local first=trailStart or math.max(0,impact-duration*0.10)
	local last=trailEnd or math.min(duration,impact+duration*0.10)
	clip:SetAttribute("Rig","R15");clip:SetAttribute("AxeAttackKind","Normal")
	clip:SetAttribute("AttackDuration",duration)
	clip:SetAttribute("ActiveStart",math.min(first,impact));clip:SetAttribute("ActiveEnd",math.max(last,impact))
	clip:SetAttribute("ImpactTime",impact)
	return clip
end
local function buildDraft(kind)
	local spec=assert(A.Specs[kind],"Unknown axe attack")
	local seq=Instance.new("KeyframeSequence")
	seq.Name=spec.Name;seq.Priority=Enum.AnimationPriority.Action4;seq.Loop=false
	for _,row in ipairs(FRAMES[kind]) do
		local k=Instance.new("Keyframe");k.Name=row.Name;k.Time=row.Time;k.Parent=seq
		local root=pose(k,"HumanoidRootPart",nil,0)
		local lower=pose(root,"LowerTorso",nil,0)
		local torso=pose(lower,"UpperTorso",row.Pose.UpperTorso,1)
		for _,s in ipairs({"Right","Left"}) do
			local upper=pose(torso,s.."UpperArm",row.Pose[s.."UpperArm"],1)
			local arm=pose(upper,s.."LowerArm",row.Pose[s.."LowerArm"],1)
			pose(arm,s.."Hand",row.Pose[s.."Hand"],1)
		end
		if row.Name=="AttackImpact" then
			local m=Instance.new("KeyframeMarker");m.Name="AttackImpact";m.Parent=k
		end
	end
	seq:SetAttribute("Rig","R15");seq:SetAttribute("AxeAttackKind",kind)
	seq:SetAttribute("AttackDuration",A.BaseInterval)
	seq:SetAttribute("ActiveStart",spec.ActiveStart);seq:SetAttribute("ActiveEnd",spec.ActiveEnd)
	return seq
end
-- The normal clip is the source of truth. Preserve its actual initial
-- frames, normalized to the same 0.90 s playback interval as F.
-- Select the strongest authored waist twist in the early windup.
local function waistYaw(key)
	local p=key:FindFirstChild("UpperTorso",true)
	if p and p:IsA("Pose") and p.Weight>0 then
		local _,y,_z=p.CFrame:ToOrientation()
		return y
	end
	return nil
end
local function stripMarkers(key)
	for _,marker in ipairs(key:GetMarkers()) do marker:Destroy() end
end
local function buildSpecial(sourceOverride)
	local normal=buildApprovedNormal(A.Specs.Normal,sourceOverride)
	local duration=normal:GetAttribute("AttackDuration")
	local scale=A.BaseInterval/duration
	local frames=normal:GetKeyframes()
	table.sort(frames,function(a,b) return a.Time<b.Time end)
	assert(#frames>0,"Empty normal source")
	local initialYaw=waistYaw(frames[1]) or 0
	local function delta(y) return math.atan2(math.sin(y-initialYaw),math.cos(y-initialYaw)) end
	-- Branch before the normal hit and before the overhead lift.
	-- The maximum twist criterion avoids hardcoding a source frame number.
	local latest=math.min(0.28,normal:GetAttribute("ActiveStart")*scale-0.015)
	latest=math.max(0,latest)
	local branch=frames[1]
	local best=-1
	local lastYaw=initialYaw
	local branchYaw=initialYaw
	for _,key in ipairs(frames) do
		local t=key.Time*scale
		if t>latest+0.00001 then break end
		lastYaw=waistYaw(key) or lastYaw
		if t>=0.08 then
			local score=math.abs(delta(lastYaw))
			if score>=best then best=score;branch=key;branchYaw=lastYaw end
		elseif best<0 then branch=key;branchYaw=lastYaw end
	end
	local branchTime=branch.Time*scale
	local clip=buildDraft("Special")
	for _,key in ipairs(clip:GetKeyframes()) do
		if key.Time<0.33-0.00001 or key.Time>=A.BaseInterval-0.00001 then key:Destroy() end
	end
	for _,key in ipairs(frames) do
		if key.Time>branch.Time+0.00001 then break end
		local copy=key:Clone()
		copy.Time=key.Time*scale;stripMarkers(copy);copy.Parent=clip
	end
	-- At Rise deepen the normal's torso turn in the same direction;
	-- then unwind into the centered overhead stretch and vertical slam.
	local turn=delta(branchYaw)
	local direction=if math.abs(turn)>math.rad(1) then math.sign(turn) else -1
	local extraYaw=initialYaw+direction*math.min(math.rad(75),math.max(math.rad(35),math.abs(turn)+math.rad(22)))
	local rise=clip:FindFirstChild("Rise")
	local torso=rise and rise:FindFirstChild("UpperTorso",true)
	if torso and torso:IsA("Pose") then
		local pitch,_,roll=torso.CFrame:ToOrientation()
		torso.CFrame=CFrame.new(torso.CFrame.Position)*CFrame.fromOrientation(pitch,extraYaw,roll)
	end
	-- Return to the actual authored start, not an assumed neutral rig.
	local ready=frames[1]:Clone();ready.Time=A.BaseInterval;ready.Name="Ready";stripMarkers(ready);ready.Parent=clip
	clip:SetAttribute("SharedWindupEnd",branchTime)
	clip:SetAttribute("SharedWindupSourceTime",branch.Time)
	clip:SetAttribute("SharedWindupSourceName",branch.Name)
	clip:SetAttribute("WindupYawDegrees",math.deg(extraYaw))
	normal:Destroy()
	return clip
end
function A.BuildSequence(kind,sourceOverride)
	local spec=assert(A.Specs[kind],"Unknown axe attack")
	if kind=="Normal" then return buildApprovedNormal(spec,sourceOverride) end
	return buildSpecial(sourceOverride)
end
return A
