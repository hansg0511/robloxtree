-- Run in Studio with the repository's test harness or command bar.
local R=require(game.ServerScriptService.DevGallery.WeaponAppearanceRoll)
local function near(a,b) return math.abs(a-b)<1e-9 end
local function rng(a,b,c)
	local calls=0
	return {NextNumber=function() calls+=1;return if calls==1 then a else c end,NextInteger=function() return b end}
end
local logs={{SpeciesId="Candybark",Volume=16},{SpeciesId="Bamboo",Volume=4},{SpeciesId="Oak",Volume=4}}
local weights=assert(R.Weights(logs))
assert(#weights==3 and weights[1].SpeciesId=="Bamboo" and near(weights[1].Probability,1/6))
assert(weights[2].SpeciesId=="Oak" and near(weights[2].Probability,1/6))
assert(weights[3].SpeciesId=="Candybark" and near(weights[3].Probability,2/3))
assert(R.Roll(logs,rng(0.05,2,0)).Primary=="Bamboo")
assert(R.Roll(logs,rng(0.20,2,0)).Primary=="Oak")
local candy=R.Roll(logs,rng(0.70,2,0.90))
assert(candy.Primary=="Candybark" and candy.Variant=="Lavender" and candy.Secondary=="Oak")
local pure=R.Roll({{SpeciesId="Candybark",Volume=7}},rng(0.99,3,0.2))
assert(pure.Primary=="Candybark" and pure.Variant=="Mint" and pure.Secondary==nil)
assert(R.Weights({})==nil and R.Weights({{SpeciesId="Candybark",Volume=0}})==nil)
assert(R.Weights({{SpeciesId="Unknown",Volume=1}})==nil)
assert(near(R.Weights({{SpeciesId="Oak",Volume=2},{SpeciesId="Oak",Volume=3},{SpeciesId="Bamboo",Volume=5}})[2].Probability,0.5))
print("WeaponAppearanceRoll smoke passed")
