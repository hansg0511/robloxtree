-- Studio appearance experiment. Volumes are absolute physical wood
-- volumes, not log count, quality, rarity, or material strength.
local Rules={}
local ORDER={"Sapwood","Bamboo","Oak","Candybark"}
local VARIANTS={
	Sapwood={"Natural","Honey","Chestnut"},
	Bamboo={"Natural","Jade","Emerald"},
	Oak={"Natural","Amber","Darkwood"},
	Candybark={"Natural","Lavender","Mint"},
}
function Rules.Weights(logs)
	local sums,total={},0
	for _,log in ipairs(logs) do
		local id,v=log.SpeciesId,log.Volume
		if not VARIANTS[id] or type(v)~="number" or v~=v or v<=0 or v==math.huge then return nil end
		sums[id]=(sums[id] or 0)+v
		total+=v
	end
	if total<=0 or total==math.huge then return nil end
	local weights={}
	for _,id in ipairs(ORDER) do
		if sums[id] then table.insert(weights,{SpeciesId=id,Volume=sums[id],Probability=sums[id]/total}) end
	end
	return weights
end
local function pick(weights,draw,exclude)
	local total=0
	for _,w in ipairs(weights) do if w.SpeciesId~=exclude then total+=w.Volume end end
	if total<=0 then return nil end
	local remaining=math.clamp(draw,0,1)*total
	local last
	for _,w in ipairs(weights) do
		if w.SpeciesId~=exclude then
			last=w.SpeciesId
			if remaining<w.Volume then return last end
			remaining-=w.Volume
		end
	end
	return last
end
function Rules.Roll(logs,rng)
	local weights=Rules.Weights(logs)
	if not weights then return nil end
	local primary=pick(weights,rng:NextNumber(),nil)
	local variants=VARIANTS[primary]
	-- Each palette has three curated variants, sampled uniformly.
	local variant=variants[rng:NextInteger(1,#variants)]
	local secondary=pick(weights,rng:NextNumber(),primary)
	return {Primary=primary,Variant=variant,Secondary=secondary,Weights=weights}
end
return Rules
