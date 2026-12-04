-- Studio-only import of free Creator Store candidates. No purchases.
-- Never parent the downloaded model or run/require its scripts. Rebuild
-- animation data from a strict allowlist; discard everything else.
local RunService=game:GetService("RunService")
if not RunService:IsStudio() then return end
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local AssetService=game:GetService("AssetService")
local InsertService=game:GetService("InsertService")
local MarketplaceService=game:GetService("MarketplaceService")
local catalog=Instance.new("Folder")
catalog.Name="DevFreeAnimationClips";catalog:SetAttribute("Status","Loading");catalog.Parent=ReplicatedStorage
-- Native authored clip; no external animation permissions needed for local preview.
local authored=Instance.new("Folder");authored.Name="Authored dagger combo";authored:SetAttribute("Status","Ready");authored.Parent=catalog
local Config=require(script.Parent.Config)
local function addAuthored(module,approved)
	local ok,clip=pcall(function() return require(module).BuildSequence() end)
	if not ok then
		warn("[AuthoredAnimation] "..module.Name..": "..tostring(clip))
		return
	end
	clip:SetAttribute("Rig","R15");clip:SetAttribute("AuthoredDaggerCombo",true)
	if approved then clip:SetAttribute("ApprovedDaggerMaster",true) end
	clip.Parent=authored
end
-- Prioritize the approved master; a historical clip failure must not
-- prevent it from becoming available.
addAuthored(ReplicatedStorage.Shared.DevDaggerFinalCombo,true)
addAuthored(ReplicatedStorage.Shared.DevAuthoredDaggerCombo,false)
addAuthored(ReplicatedStorage.Shared.DevDaggerImpactCombo,false)
authored:SetAttribute("ClipCount",#authored:GetChildren())
-- Separate failures and wait times for each class; a failed asset or
-- module must not prevent other clips from becoming available.
local function loadAttacks(folderName,moduleName,kinds)
	local folder=Instance.new("Folder");folder.Name=folderName;folder.Parent=catalog
	folder:SetAttribute("Status","Loading")
	task.spawn(function()
		local ok,module=pcall(function()
			local source=ReplicatedStorage.Shared:WaitForChild(moduleName,5)
			assert(source,"Missing "..moduleName)
			return require(source)
		end)
		if not ok then
			folder:SetAttribute("Status","Failed")
			warn("[DevAnimation] "..moduleName..": "..tostring(module));return
		end
		for _,kind in ipairs(kinds) do
			local built,clip=pcall(module.BuildSequence,kind)
			if built then clip.Parent=folder else warn("[DevAnimation] "..moduleName.." "..kind..": "..tostring(clip)) end
		end
		local count=#folder:GetChildren()
		folder:SetAttribute("ClipCount",count)
		folder:SetAttribute("Status",if count==#kinds then "Ready" elseif count>0 then "Partial" else "Failed")
	end)
end
loadAttacks("Dagger single attacks","DevDaggerAttacks",{"Right","Left","Special"})
loadAttacks("Axe single attacks","DevAxeAttacks",{"Special","Normal"})
-- Do not wait on external Creator Store requests during focused tests.
local candidates=if Config.ArenaOnly then {} else {
	{Id=1056028080,Name="Dual Axes AzureWrath"},
}
local function copyPose(src,parent,budget)
	if budget.Count>=24000 then error("Pose limit exceeded") end
	budget.Count+=1
	local pose=Instance.new("Pose")
	pose.Name=src.Name;pose.CFrame=src.CFrame;pose.Weight=src.Weight
	pose.EasingStyle=src.EasingStyle;pose.EasingDirection=src.EasingDirection
	pose.Parent=parent
	for _,child in ipairs(src:GetChildren()) do
		if child:IsA("Pose") then copyPose(child,pose,budget) end
	end
end
local function copySequence(src)
	local frames=src:GetKeyframes()
	if #frames==0 or #frames>600 then return nil end
	local sequence=Instance.new("KeyframeSequence")
	local ok,err=pcall(function()
		sequence.Name=src.Name;sequence.Loop=false;sequence.Priority=Enum.AnimationPriority.Action4
		local budget={Count=0}
		for _,original in ipairs(frames) do
			if original.Time<0 or original.Time>30 then error("Invalid preview duration") end
			local key=Instance.new("Keyframe");key.Name=original.Name;key.Time=original.Time;key.Parent=sequence
			for _,child in ipairs(original:GetChildren()) do
				if child:IsA("Pose") then copyPose(child,key,budget) end
			end
		end
	end)
	if not ok then sequence:Destroy();warn("[FreeAnimation] "..tostring(err));return nil end
	return sequence
end
local function rigFor(sequence)
	for _,p in ipairs(sequence:GetDescendants()) do
		if p:IsA("Pose") then
			if p.Name=="RightUpperArm" or p.Name=="LeftUpperArm" or p.Name=="UpperTorso" then return "R15" end
			if p.Name=="Right Arm" or p.Name=="Left Arm" then return "R6" end
		end
	end
	return "Unknown"
end
local function import(spec)
	local folder=Instance.new("Folder");folder.Name=spec.Name;folder:SetAttribute("SourceId",spec.Id);folder:SetAttribute("Status","Loading");folder.Parent=catalog
	-- Price verification, not an acquisition call. Public free models
	-- have no positive price; refuse any positive-priced candidate.
	local infoOK,info=pcall(MarketplaceService.GetProductInfo,MarketplaceService,spec.Id,Enum.InfoType.Asset)
	if not infoOK or type(info)~="table" then
		folder:SetAttribute("Status","Price lookup failed");return
	end
	if type(info.PriceInRobux)=="number" and info.PriceInRobux>0 then
		folder:SetAttribute("Status","Skipped paid asset");return
	end
	local ok,raw=pcall(AssetService.LoadAssetAsync,AssetService,spec.Id)
	if not ok then ok,raw=pcall(InsertService.LoadAsset,InsertService,spec.Id) end
	if not ok or typeof(raw)~="Instance" then
		folder:SetAttribute("Status","Import blocked: asset permission / third-party loading")
		warn("[FreeAnimation] "..spec.Name..": "..tostring(raw));return
	end
	local count=0;local seen={}
	local extracted,reason=pcall(function()
		for _,node in ipairs(raw:GetDescendants()) do
			if count>=30 then break end
			local clip,rig
			if node:IsA("Animation") then
				local id=node.AnimationId:match("^rbxassetid://(%d+)$") or node.AnimationId:match("^https?://www%.roblox%.com/asset/%?id=(%d+)$")
				if id and not seen[id] then
					seen[id]=true;clip=Instance.new("Animation");clip.Name=node.Name;clip.AnimationId="rbxassetid://"..id;rig="Unknown"
				end
			elseif node:IsA("KeyframeSequence") then
				clip=copySequence(node)
				if clip then rig=rigFor(clip) end
			end
			if clip then
				count+=1;clip.Name=("%02d %s"):format(count,clip.Name)
				clip:SetAttribute("Rig",rig);clip:SetAttribute("SourceId",spec.Id);clip.Parent=folder
			end
		end
	end)
	raw:Destroy()
	folder:SetAttribute("ClipCount",count)
	folder:SetAttribute("Status",if not extracted then "Partial extraction" elseif count==0 then "No Animation or KeyframeSequence objects" else "Ready")
	if not extracted then warn("[FreeAnimation] "..spec.Name..": "..tostring(reason)) end
end
for _,spec in ipairs(candidates) do
	local ok,err=pcall(import,spec)
	if not ok then warn("[FreeAnimation] "..spec.Name..": "..tostring(err)) end
end
catalog:SetAttribute("Status","Finished")
