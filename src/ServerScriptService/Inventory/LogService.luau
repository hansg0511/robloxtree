-- Server-authoritative unique log inventory, ground pickups, and selling.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ProfileCache = require(game.ServerScriptService.PlayerProfile.ProfileService.ProfileDataCache)
local EconomyManager = require(game.ServerScriptService.Economy.EconomyManager)
local AxeShopCatalog = require(game.ServerScriptService.Economy.AxeShopCatalog)
local MaterialDefinitions = require(game.ServerScriptService.Economy.MaterialDefinitions)
local LogStorageRules = require(script.Parent.LogStorageRules)
local StudioForgeSandbox = require(game.ServerScriptService.Economy.StudioForgeSandbox)
local SpeciesVisuals = require(game.ServerStorage:WaitForChild("SpeciesVisuals"))
local BaseStationAccess = require(game.ServerScriptService.WorldLayout.BaseStationAccess)
local LogCarryVisualService = require(game.ServerScriptService.Inventory.LogCarryVisualService)
local LogPickupBounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LogPickupBounds"))
local HarvestLogAppearance = require(ReplicatedStorage.Shared.HarvestLogAppearance)

local LogService = {}
local logsChangedEvent = Instance.new("BindableEvent")
LogService.LogsChanged = logsChangedEvent.Event

local DEFAULT_CAPACITY_KG = AxeShopCatalog.DEFAULT_CAPACITY_KG
local MAX_CAPACITY_KG = AxeShopCatalog.MAX_CAPACITY_KG
-- This physical-record ceiling is independent of weight. 40 kg supports up to
-- 80 Bamboo records at 0.5 kg each; spare room keeps the limit forward-safe.
local MAX_OWNED_LOGS = 96
local MAX_STORED_LOGS = LogStorageRules.MAX_STORED_LOGS
local MAX_HARVEST_LOGS = require(ReplicatedStorage.Shared.WeaponSubstatConfig).MaxHarvestLogs
local MAX_STANDARD_TREE_LOGS = 3
-- Uncollected rewards are bounded by model count, not the player's kg bag.
local MAX_GROUND_LOG_DROPS_PER_PLAYER = 96
local OWNER_RESERVATION_SECONDS = 60
-- Overflow is deliberately short-lived. The owner has the full lifetime to
-- free a slot and recover the exact UID; it is not converted into a public
-- loot race after the reservation expires.
local GROUND_LOG_LIFETIME_SECONDS = 60
local PILE_LIFETIME_1_LOG_SECONDS = 15
local PILE_LIFETIME_2_LOGS_SECONDS = 25
local PILE_LIFETIME_3_TO_5_LOGS_SECONDS = 45
local PILE_LIFETIME_6_TO_12_LOGS_SECONDS = 75
local PILE_LIFETIME_13_PLUS_LOGS_SECONDS = 120
local MAX_PICKUP_DISTANCE = 15
-- Maximum physical records processed per request, independent of kg capacity.
local MAX_PICKUP_BATCH = 24
local CAPACITY_TOLERANCE_KG = 1e-5
local PICKUP_POP_DURATION = 0.10
local PICKUP_HOMING_SPEED = 24
local PICKUP_HOMING_UPDATE_RATE = 15
local PICKUP_HOMING_UPDATE_INTERVAL = 1 / PICKUP_HOMING_UPDATE_RATE
local PICKUP_HOMING_ARRIVAL_RADIUS = 2.5
local PICKUP_HOMING_TIMEOUT = 20
local OVERFLOW_HOMING_SPEED = 24
local OVERFLOW_HOMING_ACCELERATION_DELAY = 1.0
local OVERFLOW_HOMING_ACCELERATION = 4.0
local OVERFLOW_HOMING_MAX_SPEED = 60
-- Safety bound for a live player's long-running overflow trail.
local OVERFLOW_HOMING_TIMEOUT = 180
local CARRY_FINAL_SETTLE_DURATION = 0.16
local OVERFLOW_FINAL_SETTLE_DURATION = 0.28
local GROUND_LOG_REVEAL_DURATION = 0.36
local GROUND_LOG_REVEAL_ARC_HEIGHT = 2.5
local GROUND_LOG_READABLE_PAUSE = 0.2
local OVERFLOW_MERGE_RADIUS = 24
local OVERFLOW_PLAYER_SIDE_OFFSET = 2.8
local OVERFLOW_PLAYER_BACK_OFFSET = 2.0
local PILE_LOGS_PER_LAYER = 12
local PILE_COLUMNS_PER_ROW = 3
local PILE_ROW_LENGTH_FACTOR = 0.48
local PILE_COLUMN_DIAMETER_FACTOR = 1.08
local PILE_LAYER_HEIGHT_FACTOR = 0.70
local PILE_SLOT_GAP = 0.08
local PILE_SLOT_YAW_VARIATION = 0.025
-- Keep pickup rejection diagnostics quiet in normal play. Enable temporarily
-- when investigating why a server rejected a ground-log pickup request.
local DEBUG_GROUND_PICKUP_DIAGNOSTICS = true
local DEBUG_PICKUP_HOMING = false
local DEBUG_PILE_LIFETIME = false
local DEBUG_PILE_TIMER = true
local DEBUG_PILE_RADIUS = true
local PILE_RADIUS_DEBUG_SEGMENT_COUNT = 32
local PILE_RADIUS_DEBUG_HEIGHT_OFFSET = 0.08
-- Ground geometry is an exact fourfold copy of the carry/back-stack geometry.
-- This is a visual-only scale; it never affects inventory or log value.
local GROUND_DROP_VISUAL_SCALE = 4
local STANDARD_GROUND_VISUAL_ATTRIBUTE = "LogServiceStandardGroundVisual"
local REMOTE_INTERVALS = {
	Sell = 1,
	Lock = 0.15,
	Pickup = 0.08,
	Transfer = 0.18,
	AutoKeep = 0.3,
}

local economyRemotes = ReplicatedStorage:WaitForChild("Economy")
local GetLogsDataRF = economyRemotes:WaitForChild("GetLogsDataRF")
local GetSellSummaryRF = economyRemotes:WaitForChild("GetSellSummaryRF")
local SellUnlockedLogsRE = economyRemotes:WaitForChild("SellUnlockedLogsRE")
local SetLogLockedRE = economyRemotes:WaitForChild("SetLogLockedRE")
local PickupGroundLogRE = economyRemotes:WaitForChild("PickupGroundLogRE")
local PickupLogFXRE = economyRemotes:WaitForChild("PickupLogFXRE")
local TransferLogRE = economyRemotes:WaitForChild("TransferLogRE")
local UpdateAutoKeepRE = economyRemotes:WaitForChild("UpdateAutoKeepRE")
local LogProcessingFXRE = economyRemotes:WaitForChild("LogProcessingFXRE")
local EconomyStateUpdated = economyRemotes:WaitForChild("EconomyStateUpdated")

local profileLoaded = game.ServerScriptService.PlayerProfile.ProfileInit.ProfileLoadedEvent
local activeGroundDrops = {}
local pendingGroundDropByUserId = {}
-- Server-only ownership and layout index. Ground entries remain the source of
-- truth; these pile maps only group their UIDs into stable species-specific slots.
local pilesByPlayer = {}
local pileTimerUpdaterStarted = false
local remoteBudgetByPlayer = {}
local pendingCarryArrivalUids = {}
local deferredCarryRecords = {}
-- One bounded registry owns server-side logical motion and resolution state.
-- Client cosmetics follow the same speed but never choose an outcome or target.
local pickupHomingsByUid = {}
local homingUpdateAccumulator = 0
local MAX_HOMING_PICKUPS_PER_PLAYER = MAX_OWNED_LOGS + MAX_GROUND_LOG_DROPS_PER_PLAYER
local recoverOverflowHoming
local cancelPickupHoming
local scheduleGroundDropExpiry
local refreshPileExpiry
local schedulePileExpiry
local expireOverflowPile
local isRegisteredPile

local function isFinitePositive(number)
	return type(number) == "number"
		and number == number
		and number > 0
		and number < math.huge
end

local function isValidUid(uid)
	return type(uid) == "string" and #uid > 0 and #uid <= 80
end

local function debugPickupRejection(player, uid, reason)
	if not DEBUG_GROUND_PICKUP_DIAGNOSTICS then return end
	local playerLabel = if player then string.format("%s (%d)", player.Name, player.UserId) else "<unknown>"
	local speciesId = "unknown"
	local state = "unregistered"
	local pickupEnabled = "unknown"
	local distance = "unknown"
	if type(uid) == "string" then
		for _, drop in pairs(activeGroundDrops) do
			local entry = drop and drop.LogRecordsByUid and drop.LogRecordsByUid[uid]
			if entry then
				speciesId = tostring(entry.LogRecord and entry.LogRecord.SpeciesId or "unknown")
				state = tostring(entry.State or "unknown")
				pickupEnabled = tostring(entry.PickupEnabled == true)
				local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and entry.Model then
					local ok, boundsCFrame, boundsSize = pcall(function()
						return LogPickupBounds.GetBoundingBox(entry.Model)
					end)
					if ok then
						local localPosition = boundsCFrame:PointToObjectSpace(root.Position)
						local halfSize = boundsSize * 0.5
						local nearestLocal = Vector3.new(
							math.clamp(localPosition.X, -halfSize.X, halfSize.X),
							math.clamp(localPosition.Y, -halfSize.Y, halfSize.Y),
							math.clamp(localPosition.Z, -halfSize.Z, halfSize.Z)
						)
						distance = string.format("%.2f", (root.Position - boundsCFrame:PointToWorldSpace(nearestLocal)).Magnitude)
					end
				end
				break
			end
		end
	end
	print(string.format(
		"[LogService] Ground pickup rejected: %s; player=%s; species=%s; uid=%s; state=%s; enabled=%s; distance=%s",
		reason,
		playerLabel,
		speciesId,
		tostring(uid),
		state,
		pickupEnabled,
		distance
	))
end

local function getDistanceToModelBounds(worldPosition, model)
	if typeof(worldPosition) ~= "Vector3" or not model or not model:IsA("Model") then
		return math.huge
	end
	local ok, boundsCFrame, boundsSize = pcall(function()
		return LogPickupBounds.GetBoundingBox(model)
	end)
	if not ok then return math.huge end
	local localPosition = boundsCFrame:PointToObjectSpace(worldPosition)
	local halfSize = boundsSize * 0.5
	local nearestLocal = Vector3.new(
		math.clamp(localPosition.X, -halfSize.X, halfSize.X),
		math.clamp(localPosition.Y, -halfSize.Y, halfSize.Y),
		math.clamp(localPosition.Z, -halfSize.Z, halfSize.Z)
	)
	return (worldPosition - boundsCFrame:PointToWorldSpace(nearestLocal)).Magnitude
end

local function debugGroundPickup(stage, entry, uid, detail)
	if not DEBUG_GROUND_PICKUP_DIAGNOSTICS then return end
	local record = entry and entry.LogRecord
	local suffix = if type(detail) == "string" and detail ~= "" then " " .. detail else ""
	print(string.format(
		"[GroundPickup] %s species=%s uid=%s state=%s enabled=%s%s",
		stage,
		tostring(record and record.SpeciesId or "unknown"),
		tostring(uid),
		tostring(entry and entry.State or "unregistered"),
		tostring(entry and entry.PickupEnabled == true or false),
		suffix
	))
end

function LogService.DebugHarvestPickupLifecycle(stage, speciesId, detail)
	if not DEBUG_GROUND_PICKUP_DIAGNOSTICS then return end
	print(string.format(
		"[GroundPickup] %s species=%s uid=none state=none %s",
		tostring(stage),
		tostring(speciesId or "unknown"),
		tostring(detail or "")
	))
end

local function debugMissingGroundReward(speciesId, reason)
	LogService.DebugHarvestPickupLifecycle("NO_REWARD_CREATED", speciesId, "reason=" .. tostring(reason))
end

local function debugPickupHoming(action, uid, detail, entryOverride)
	if not DEBUG_PICKUP_HOMING and not DEBUG_GROUND_PICKUP_DIAGNOSTICS then return end
	local pickup = pickupHomingsByUid[uid]
	local entry = entryOverride or (pickup and pickup.Entry)
	if not entry then
		for _, drop in pairs(activeGroundDrops) do
			entry = drop and drop.LogRecordsByUid and drop.LogRecordsByUid[uid]
			if entry then break end
		end
	end
	local suffix = if detail and detail ~= "" then " " .. detail else ""
	print(string.format(
		"[PickupHoming] %s species=%s uid=%s state=%s%s",
		action,
		tostring(entry and entry.LogRecord and entry.LogRecord.SpeciesId or "unknown"),
		tostring(uid),
		tostring(entry and entry.State or "unregistered"),
		suffix
	))
end

local function getPileLifetimeSeconds(itemCount)
	if itemCount <= 1 then
		return PILE_LIFETIME_1_LOG_SECONDS
	elseif itemCount == 2 then
		return PILE_LIFETIME_2_LOGS_SECONDS
	elseif itemCount <= 5 then
		return PILE_LIFETIME_3_TO_5_LOGS_SECONDS
	elseif itemCount <= 12 then
		return PILE_LIFETIME_6_TO_12_LOGS_SECONDS
	end
	return PILE_LIFETIME_13_PLUS_LOGS_SECONDS
end

local function debugPileLifetime(action, pile, detail)
	if not DEBUG_PILE_LIFETIME then return end
	local suffix = if detail and detail ~= "" then " " .. detail else ""
	print(string.format(
		"[PileLifetime] %s pile=%s count=%d%s",
		action,
		tostring(pile.PileId),
		pile.ItemCount,
		suffix
	))
end

local function isFiniteVector3(value)
	return typeof(value) == "Vector3"
		and value.X == value.X and value.Y == value.Y and value.Z == value.Z
		and math.abs(value.X) < math.huge
		and math.abs(value.Y) < math.huge
		and math.abs(value.Z) < math.huge
end

local function countPlayerHomingPickups(player)
	local count = 0
	for _, pickup in pairs(pickupHomingsByUid) do
		if pickup.Player == player then count += 1 end
	end
	return count
end

local function copyMutations(mutations)
	local result = {}
	if type(mutations) == "table" then
		for key, mutation in pairs(mutations) do
			if type(key) == "string"
				and (type(mutation) == "string" or type(mutation) == "number" or type(mutation) == "boolean") then
				result[key] = mutation
			end
		end
	end
	return result
end

local function cloneCraftMutationValue(value, seen)
	local valueType = type(value)
	if valueType == "string" or valueType == "number" or valueType == "boolean" then
		return value
	end
	if valueType ~= "table" or seen[value] then return nil end

	local clone = {}
	seen[value] = true
	for key, child in pairs(value) do
		local keyType = type(key)
		if keyType == "string" or keyType == "number" then
			local childClone = cloneCraftMutationValue(child, seen)
			if childClone ~= nil then
				clone[key] = childClone
			end
		end
	end
	seen[value] = nil
	return clone
end

local function copyCraftMutations(mutations)
	if type(mutations) ~= "table" then return {} end
	return cloneCraftMutationValue(mutations, {}) or {}
end

local function normalizeLogRecord(logRecord, seenUids)
	if type(logRecord) ~= "table"
		or (logRecord.ItemType ~= nil and logRecord.ItemType ~= "Log")
		or type(logRecord.SpeciesId) ~= "string"
		or #logRecord.SpeciesId == 0
		or #logRecord.SpeciesId > 80 then
		return nil
	end

	local speciesId = logRecord.SpeciesId
	local uid = logRecord.UID
	if not isValidUid(uid) or seenUids[uid] then
		-- Preserve the legacy record-repair behavior instead of silently
		-- discarding an owned item due to an invalid or duplicated UID.
		warn("[LogService] Repairing an invalid/duplicate log UID in profile")
		uid = HttpService:GenerateGUID(false)
	end
	seenUids[uid] = true

	local createdAt = logRecord.CreatedAt
	if type(createdAt) ~= "number" or createdAt ~= createdAt or math.abs(createdAt) == math.huge then
		createdAt = 0
	end
	local locked = logRecord.Locked == true
	local sizeScale = LogStorageRules.SizeScale(logRecord)
	local groveSource = logRecord.SourceType == "Grove"
		and isValidUid(logRecord.SourceGroveTreeUID)
		and isValidUid(logRecord.SourceSaplingUID)
		and logRecord.SourceGroveTreeUID ~= logRecord.SourceSaplingUID
	local groveTreeUID = if groveSource then logRecord.SourceGroveTreeUID else nil
	local saplingUID = if groveSource then logRecord.SourceSaplingUID else nil

	-- Rewrite in place so legacy WeightKg/SizeScale and stale fields disappear
	-- from the profile without replacing the owned record itself.
	local mutations = copyMutations(logRecord.Mutations)
	table.clear(logRecord)
	logRecord.UID = uid
	logRecord.ItemType = "Log"
	logRecord.SpeciesId = speciesId
	logRecord.Mutations = mutations
	logRecord.Locked = locked
	logRecord.CreatedAt = createdAt
	logRecord.SizeScale = sizeScale
	if groveSource then
		logRecord.SourceType = "Grove"
		logRecord.SourceGroveTreeUID = groveTreeUID
		logRecord.SourceSaplingUID = saplingUID
	end
	return logRecord
end

local function normalizeLogs(data)
	local rawBag = type(data.Logs) == "table" and data.Logs or {}
	local rawStored = type(data.StoredLogs) == "table" and data.StoredLogs or {}
	LogStorageRules.NormalizeSettings(data)
	local carry = {}
	local stored = {}
	local seenUids = {}
	-- Protected ownership comes first. An old locked log in the bag moves to
	-- storage if there is room, and remains locked in the bag otherwise.
	for _, record in ipairs(rawStored) do
		local normalized = normalizeLogRecord(record, seenUids)
		if normalized then
			if #stored < MAX_STORED_LOGS then
				normalized.Locked = false
				table.insert(stored, normalized)
			else
				normalized.Locked = true
				table.insert(carry, normalized)
			end
		end
	end
	for _, record in ipairs(rawBag) do
		local normalized = normalizeLogRecord(record, seenUids)
		if normalized then
			if normalized.Locked and #stored < MAX_STORED_LOGS then
				normalized.Locked = false
				table.insert(stored, normalized)
			else
				table.insert(carry, normalized)
			end
		end
	end
	data.Logs = carry
	data.StoredLogs = stored
end

local function getPlayerData(player)
	local profile = ProfileCache.GetProfile(player)
	if not profile or type(profile.Data) ~= "table" then return nil end
	normalizeLogs(profile.Data)
	ProfileCache.NormalizeCarryCapacity(profile.Data)
	if type(profile.Data.Coins) ~= "number"
		or profile.Data.Coins ~= profile.Data.Coins
		or profile.Data.Coins < 0
		or profile.Data.Coins == math.huge then
		profile.Data.Coins = 0
	end
	return profile.Data
end

-- Craft validation reads the authoritative list without normalization so a
-- malformed or duplicate stored UID cannot be silently rewritten before the
-- exact-UID transaction checks it.
local function getRawCraftData(player)
	local profile = ProfileCache.GetProfile(player)
	if not profile or type(profile.Data) ~= "table" or type(profile.Data.Logs) ~= "table"
		or type(profile.Data.StoredLogs) ~= "table" then
		return nil
	end
	return profile.Data
end

local function getMaterialDefinition(speciesId)
	local definition = MaterialDefinitions.Get(speciesId)
	if not definition
		or not isFinitePositive(definition.CapacityKg)
		or not isFinitePositive(definition.SellValue)
		or not isFinitePositive(definition.CarryVisualScale) then
		return nil
	end
	return definition
end

local function getLogValue(logRecord)
	if type(logRecord) ~= "table" or logRecord.ItemType ~= "Log" then return nil end
	local definition = getMaterialDefinition(logRecord.SpeciesId)
	if not definition then return nil end
	local size = LogStorageRules.SizeScale(logRecord)
	return math.max(1, math.floor(definition.SellValue * size * size + 0.5))
end

local function getRecordCapacityKg(logRecord)
	if type(logRecord) ~= "table" or logRecord.ItemType ~= "Log" then return nil end
	local definition = getMaterialDefinition(logRecord.SpeciesId)
	local capacityKg = definition and definition.CapacityKg
	if not isFinitePositive(capacityKg) then return nil end
	return capacityKg
end

-- Unknown species make the bag full until the server knows their fixed cost.
-- This lets old/corrupt records remain visible without ever becoming free.
local function calculateCapacityMetrics(data)
	local capacityKg = ProfileCache.NormalizeCarryCapacity(data)
	local usedKg = 0
	local hasUnknownMaterial = false
	for _, logRecord in ipairs(data.Logs) do
		local logCapacityKg = getRecordCapacityKg(logRecord)
		if logCapacityKg then
			usedKg += logCapacityKg
		else
			hasUnknownMaterial = true
		end
	end
	if hasUnknownMaterial then
		usedKg = math.max(capacityKg, usedKg)
	end
	local remainingKg = if hasUnknownMaterial then 0 else math.max(0, capacityKg - usedKg)
	return {
		ItemCount = #data.Logs,
		UsedKg = usedKg,
		CarryCapacityKg = capacityKg,
		RemainingKg = remainingKg,
		HasUnknownMaterial = hasUnknownMaterial,
	}
end

-- Piled models are considered by AutoPickup only when one item can currently
-- fit. This replicated attribute is a request gate, never the server's final
-- capacity decision. Refreshes run only after inventory/capacity mutations.
local function refreshPiledLogPickupEligibility(player, data)
	local ownerPiles = pilesByPlayer[player.UserId]
	if not ownerPiles then return end
	data = data or getPlayerData(player)
	local metrics = data and calculateCapacityMetrics(data) or nil
	for _, pile in pairs(ownerPiles) do
		for uid, entry in pairs(pile.ItemsByUid) do
			if entry.State ~= "Piled" then
				continue
			end
			local capacityKg = getRecordCapacityKg(entry.LogRecord)
			local active = entry.OwnerUserId == player.UserId
				and entry.PileId == pile.PileId
				and entry.Drop ~= nil
				and activeGroundDrops[entry.Bundle] == entry.Drop
				and entry.Drop.LogRecordsByUid[uid] == entry
				and entry.Model ~= nil
				and entry.Model.Parent == entry.Bundle
			local enabled = active
				and metrics ~= nil
				and ((LogStorageRules.ShouldStore(entry.LogRecord, data.AutoKeep)
					and #data.StoredLogs < MAX_STORED_LOGS)
					or (not metrics.HasUnknownMaterial
						and #data.Logs < MAX_OWNED_LOGS
						and capacityKg ~= nil
						and metrics.RemainingKg + CAPACITY_TOLERANCE_KG >= capacityKg))
			if entry.PickupEnabled ~= enabled then
				entry.PickupEnabled = enabled
				if active then
					entry.Model:SetAttribute("PickupEnabled", enabled)
				end
			end
		end
	end
end

local function snapshotLog(record)
	if not isValidUid(record.UID) then return nil end
	local value = getLogValue(record) or 0
	return {
		UID = record.UID,
		ItemType = "Log",
		SpeciesId = record.SpeciesId,
		Mutations = copyMutations(record.Mutations),
		Locked = record.Locked == true,
		CreatedAt = type(record.CreatedAt) == "number" and record.CreatedAt or 0,
		SizeScale = LogStorageRules.SizeScale(record),
		SourceType = record.SourceType,
		SourceGroveTreeUID = record.SourceGroveTreeUID,
		SourceSaplingUID = record.SourceSaplingUID,
		LogValue = value,
		EstimatedSellValue = value,
		CapacityKg = getRecordCapacityKg(record),
	}
end

local function makeClientSnapshot(player)
	local PremiumConfig=require(game.ReplicatedStorage.Shared.PremiumEconomyConfig)
	local data = getPlayerData(player)
	if not data then return nil end
	local logs, stored = {}, {}
	for _, record in ipairs(data.Logs) do
		local item = snapshotLog(record)
		if item then table.insert(logs, item) end
	end
	for _, record in ipairs(data.StoredLogs) do
		local item = snapshotLog(record)
		if item then table.insert(stored, item) end
	end
	local metrics = calculateCapacityMetrics(data)
	return {
		Logs = logs,
		StoredLogs = stored,
		StorageCount = #stored,
		StorageCapacity = MAX_STORED_LOGS,
		AutoKeep = table.clone(data.AutoKeep),
		ItemCount = metrics.ItemCount,
		UsedKg = metrics.UsedKg,
		CarryCapacityKg = metrics.CarryCapacityKg,
		RemainingKg = metrics.RemainingKg,
		HasUnknownMaterial = metrics.HasUnknownMaterial,
		Coins = data.Coins,
		PremiumBalance = data.MaterialBalances and data.MaterialBalances[PremiumConfig.PREMIUM] or 0,
		CrystalBalance = data.MaterialBalances and data.MaterialBalances[PremiumConfig.CRYSTAL] or 0,
	}
end

function LogService.GetCapacitySnapshot(player)
	local data = getPlayerData(player)
	if not data then return nil end
	local metrics = calculateCapacityMetrics(data)
	return {
		ItemCount = metrics.ItemCount,
		UsedKg = metrics.UsedKg,
		CarryCapacityKg = metrics.CarryCapacityKg,
		RemainingKg = metrics.RemainingKg,
		HasUnknownMaterial = metrics.HasUnknownMaterial,
		Coins = data.Coins,
		StorageCount = #data.StoredLogs,
		StorageCapacity = MAX_STORED_LOGS,
	}
end

-- Returns sanitized copies for server systems such as the back-cargo renderer.
-- Callers cannot mutate the authoritative profile records through this API.
function LogService.GetOwnedLogs(player)
	local snapshot = makeClientSnapshot(player)
	return snapshot and snapshot.Logs or nil
end

local function getDenseArrayLength(value)
	if type(value) ~= "table" then return nil end
	local count = 0
	local maxIndex = 0
	for key in pairs(value) do
		if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then return nil end
		count += 1
		maxIndex = math.max(maxIndex, key)
	end
	if count ~= maxIndex then return nil end
	return count
end

local function isCraftEligibleLog(record, fromStorage)
	if type(record) ~= "table" or record.ItemType ~= "Log"
		or not isValidUid(record.UID)
		or (not fromStorage and record.Locked ~= false) then
		return false
	end
	local definition = MaterialDefinitions.Get(record.SpeciesId)
	return definition ~= nil
		and type(definition.CraftPowerBonus) == "number"
		and definition.CraftPowerBonus == definition.CraftPowerBonus
		and math.abs(definition.CraftPowerBonus) < math.huge
end

local function validateCraftUIDs(data)
	if not getDenseArrayLength(data.Logs) or not getDenseArrayLength(data.StoredLogs) then return nil end
	local seen = {}
	for _, container in ipairs({ data.Logs, data.StoredLogs }) do
		for _, record in ipairs(container) do
			if type(record) ~= "table" or not isValidUid(record.UID) or seen[record.UID] then
				return nil
			end
			seen[record.UID] = true
		end
	end
	return seen
end

-- Explicit source identity is returned for previews; client inputs remain UID
-- only and never choose the authoritative location for a forge transaction.
function LogService.GetEligibleCraftLogs(player)
	local data = getRawCraftData(player)
	if not data or not validateCraftUIDs(data) then return {} end
	local pending = pendingCarryArrivalUids[player]
	local eligible = {}
	for _, source in ipairs({ "Bag", "Storage" }) do
		local container = if source == "Bag" then data.Logs else data.StoredLogs
		for _, record in ipairs(container) do
			local definition = MaterialDefinitions.Get(record.SpeciesId)
			if isCraftEligibleLog(record, source == "Storage")
				and not (source == "Bag" and pending and pending[record.UID])
				and definition then
				table.insert(eligible, {
					UID = record.UID,
					SpeciesId = record.SpeciesId,
					CraftPowerBonus = definition.CraftPowerBonus,
					SizeScale = LogStorageRules.SizeScale(record),
					Mutations = copyCraftMutations(record.Mutations),
					Source = source,
				})
			end
		end
	end
	return eligible
end

-- Returns the exact taken records AND their original source-by-UID map, so
-- a failed forge can return items to the same inventory without loss.
function LogService.TakeCraftLogUIDs(player, logUids, expectedCount)
	if type(expectedCount) ~= "number" or expectedCount < 1 or expectedCount % 1 ~= 0
		or getDenseArrayLength(logUids) ~= expectedCount then return nil end
	local data = getRawCraftData(player)
	if not data or not validateCraftUIDs(data) then return nil end
	local requested = {}
	for _, uid in ipairs(logUids) do
		if not isValidUid(uid) or requested[uid] then return nil end
		requested[uid] = true
	end

	local found, sources = {}, {}
	local pending = pendingCarryArrivalUids[player]
	for _, source in ipairs({ "Bag", "Storage" }) do
		local container = if source == "Bag" then data.Logs else data.StoredLogs
		for _, record in ipairs(container) do
			if requested[record.UID] then
				if not isCraftEligibleLog(record, source == "Storage")
					or (source == "Bag" and pending and pending[record.UID]) then
					return nil
				end
				found[record.UID] = record
				sources[record.UID] = source
			end
		end
	end

	local removed = {}
	for _, uid in ipairs(logUids) do
		if not found[uid] then return nil end
		table.insert(removed, found[uid])
	end
	for _, container in ipairs({ data.Logs, data.StoredLogs }) do
		for index = #container, 1, -1 do
			if requested[container[index].UID] then table.remove(container, index) end
		end
	end
	return removed, sources
end

function LogService.RestoreCraftLogRecords(player, records, sources)
	local count = getDenseArrayLength(records)
	if not count or count == 0 then return false end
	local data = getRawCraftData(player)
	if not data or not validateCraftUIDs(data) then return false end
	local existing = validateCraftUIDs(data)
	local restoring = {}
	for _, record in ipairs(records) do
		if type(record) ~= "table" or record.ItemType ~= "Log"
			or not isValidUid(record.UID) or existing[record.UID] or restoring[record.UID] then
			return false
		end
		restoring[record.UID] = true
	end
	for _, record in ipairs(records) do
		local location = type(sources) == "table" and sources[record.UID] or nil
		if location == "Storage" then
			record.Locked = false
			-- A concurrent pickup may fill storage during the forge call;
			-- restoration takes precedence over the configured capacity.
			table.insert(data.StoredLogs, record)
		else
			table.insert(data.Logs, record)
		end
	end
	return true
end

-- Compatibility wrappers for older server call sites. Standard forging uses
-- the species-agnostic exact-UID API above.
function LogService.GetCraftableLogUIDs(player, speciesId, count)
	if type(speciesId) ~= "string" or type(count) ~= "number" or count < 1 or count % 1 ~= 0 then
		return nil
	end
	local selected = {}
	for _, logRecord in ipairs(LogService.GetEligibleCraftLogs(player)) do
		if logRecord.SpeciesId == speciesId then
			table.insert(selected, logRecord.UID)
			if #selected == count then return selected end
		end
	end
	return nil
end

function LogService.CountCraftableLogs(player, speciesId)
	if type(speciesId) ~= "string" then return 0 end
	local count = 0
	for _, logRecord in ipairs(LogService.GetEligibleCraftLogs(player)) do
		if logRecord.SpeciesId == speciesId then count += 1 end
	end
	return count
end

function LogService.TakeCraftableLogUIDs(player, speciesId, logUids)
	local requestedCount = getDenseArrayLength(logUids)
	if type(speciesId) ~= "string" or not requestedCount or requestedCount == 0 then return nil end
	local allowed = {}
	for _, logRecord in ipairs(LogService.GetEligibleCraftLogs(player)) do
		if logRecord.SpeciesId == speciesId then allowed[logRecord.UID] = true end
	end
	for _, uid in ipairs(logUids) do
		if not allowed[uid] then return nil end
	end
	return LogService.TakeCraftLogUIDs(player, logUids, requestedCount)
end

LogService.RestoreCraftableLogRecords = LogService.RestoreCraftLogRecords

function LogService.ConsumeCraftableLogUIDs(player, speciesId, logUids)
	local removedRecords = LogService.TakeCraftableLogUIDs(player, speciesId, logUids)
	if not removedRecords then return false end
	LogService.NotifyState(player)
	return true
end

local Passives = require(game.ServerScriptService.PassiveStats)
local extraLogRng = Random.new()

local function makeSellSummary(player)
	local data = getPlayerData(player)
	if not data then return nil end

	local eligibleCount = 0
	local totalValue = 0
	local pending = pendingCarryArrivalUids[player]
	for _, logRecord in ipairs(data.Logs) do
		local value = getLogValue(logRecord)
		if value and logRecord.Locked ~= true and not (pending and pending[logRecord.UID]) then
			eligibleCount += 1
			totalValue += value
		end
	end

	local capacityMetrics = calculateCapacityMetrics(data)
	return {
		EligibleCount = eligibleCount,
		TotalValue = Passives.SaleValue(player,data,totalValue,os.time()),
		Coins = data.Coins,
		ItemCount = capacityMetrics.ItemCount,
		UsedKg = capacityMetrics.UsedKg,
		CarryCapacityKg = capacityMetrics.CarryCapacityKg,
		RemainingKg = capacityMetrics.RemainingKg,
		HasUnknownMaterial = capacityMetrics.HasUnknownMaterial,
	}
end

-- Only the server-side Grove harvest callback calls this method. Return
-- nil without modifying the Grove when protected storage is full. This makes
-- the unique log reward an atomic prerequisite for regrowth.
function LogService.GrantGroveHarvestLog(player, harvest)
	if type(harvest) ~= "table"
		or type(harvest.SpeciesId) ~= "string"
		or not getMaterialDefinition(harvest.SpeciesId)
		or not isValidUid(harvest.SourceGroveTreeUID)
		or not isValidUid(harvest.SourceSaplingUID)
		or harvest.SourceGroveTreeUID == harvest.SourceSaplingUID
		or type(harvest.SizeScale) ~= "number"
		or harvest.SizeScale ~= harvest.SizeScale
		or harvest.SizeScale < LogStorageRules.MIN_SIZE_SCALE
		or harvest.SizeScale > LogStorageRules.MAX_SIZE_SCALE then
		return nil
	end
	local data = getPlayerData(player)
	if not data or #data.StoredLogs >= MAX_STORED_LOGS then return nil end
	local uid
	for _ = 1, 8 do
		local candidate = HttpService:GenerateGUID(false)
		local found = false
		for _, list in ipairs({ data.Logs, data.StoredLogs, data.Saplings, data.GroveTrees, data.GroveMaterials }) do
			for _, record in ipairs(type(list) == "table" and list or {}) do
				if record.UID == candidate then found = true break end
			end
			if found then break end
		end
		if not found then uid = candidate break end
	end
	if not uid then return nil end
	table.insert(data.StoredLogs, {
		UID = uid, ItemType = "Log", SpeciesId = harvest.SpeciesId,
		Mutations = copyMutations(harvest.Mutations),
		SizeScale = harvest.SizeScale,
		SourceType = "Grove",
		SourceGroveTreeUID = harvest.SourceGroveTreeUID,
		SourceSaplingUID = harvest.SourceSaplingUID,
		Locked = false, CreatedAt = os.time(),
	})
	require(game.ServerScriptService.LifetimeStatsRules).RecordLog(data,harvest.SizeScale)
	return uid
end

function LogService.NotifyState(player)
	local data = getPlayerData(player)
	if data then
		-- A successful craft consumes real unique log UIDs. In Studio, restore
		-- the missing test fixtures with NEW UIDs before publishing snapshots.
		StudioForgeSandbox.Refill(player, data)
		refreshPiledLogPickupEligibility(player, data)
	end
	local snapshot = makeClientSnapshot(player)
	if snapshot and player:IsDescendantOf(Players) then
		logsChangedEvent:Fire(player, snapshot.Logs)
		EconomyStateUpdated:FireClient(player, snapshot)
	end
	return snapshot
end

local function rebuildCarryVisuals(player, records)
	if player:IsDescendantOf(Players) then
		LogCarryVisualService.RebuildCarryVisuals(player, records)
	end
end

local function getVisibleCarryRecords(player, includePendingUid)
	local records = LogService.GetOwnedLogs(player)
	if not records then return nil end

	local pendingUids = pendingCarryArrivalUids[player]
	if not pendingUids then return records end

	local visibleRecords = {}
	for _, logRecord in ipairs(records) do
		if not pendingUids[logRecord.UID] or logRecord.UID == includePendingUid then
			table.insert(visibleRecords, logRecord)
		end
	end
	return visibleRecords
end

LogService.LogsChanged:Connect(function(player, records)
	local pendingUids = pendingCarryArrivalUids[player]
	if pendingUids and next(pendingUids) ~= nil then
		deferredCarryRecords[player] = records
		return
	end
	rebuildCarryVisuals(player, records)
end)

local function findStoredLog(data, uid)
	for index, record in ipairs(data.StoredLogs) do
		if type(record) == "table" and record.UID == uid and record.ItemType == "Log" then
			return record, index
		end
	end
	return nil
end

local function findLog(data, uid)
	for index, logRecord in ipairs(data.Logs) do
		if type(logRecord) == "table" and logRecord.UID == uid and logRecord.ItemType == "Log" then
			return logRecord, index
		end
	end
	return nil
end

local function logCount(data)
	return #data.Logs
end

local function consumeRemoteBudget(player, action)
	local now = os.clock()
	local budget = remoteBudgetByPlayer[player]
	if not budget then
		budget = {}
		remoteBudgetByPlayer[player] = budget
	end
	if now < (budget[action] or 0) then return false end
	budget[action] = now + REMOTE_INTERVALS[action]
	return true
end

function LogService.CanSellAtBase(player)
	return BaseStationAccess.CanUseLumberDepot(player)
end

local function getGroundDropFolder()
	local folder = Workspace:FindFirstChild("WorldLogDrops")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "WorldLogDrops"
		folder.Parent = Workspace
	end
	return folder
end

local function cleanupDisabledPileTimerDebugAnchors()
	if DEBUG_PILE_TIMER then return end

	local folder = Workspace:FindFirstChild("WorldLogDrops")
	if not folder or not folder:IsA("Folder") then return end

	-- Timer anchors are direct children of WorldLogDrops. Match the explicit tag
	-- used by new anchors and the old distinctive name so a hot reload also cleans
	-- anchors created before the tag existed, without scanning normal drop models.
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("BasePart")
			and (child:GetAttribute("DebugPileTimerAnchor") == true or child.Name == "PileTimerDebugAnchor") then
			child:Destroy()
		end
	end
end

cleanupDisabledPileTimerDebugAnchors()

local function cleanupDisabledPileRadiusDebugModels()
	if DEBUG_PILE_RADIUS then return end

	local folder = Workspace:FindFirstChild("WorldLogDrops")
	if not folder or not folder:IsA("Folder") then return end

	-- Radius rings are direct child Models with an explicit marker.
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model")
			and child:GetAttribute("DebugPileRadiusModel") == true then
			child:Destroy()
		end
	end
end

cleanupDisabledPileRadiusDebugModels()

local function formatPileTimerCountdown(seconds)
	local wholeSeconds = math.floor(math.max(0, seconds))
	local minutes = math.floor(wholeSeconds / 60)
	local remainingSeconds = wholeSeconds % 60
	return string.format("%02d:%02d", minutes, remainingSeconds)
end

local function getPileTimerAnchorHeight(pile)
	local material = getMaterialDefinition(pile.SpeciesId)
	if not material then return nil end

	local visualScale = math.clamp(material.CarryVisualScale, 0.05, 4) * GROUND_DROP_VISUAL_SCALE
	local logDiameter = 0.48 * visualScale
	local highestLayerIndex = math.floor((pile.ItemCount - 1) / PILE_LOGS_PER_LAYER)
	local pileTop = logDiameter * 0.5 + 0.08
		+ highestLayerIndex * logDiameter * PILE_LAYER_HEIGHT_FACTOR
		+ logDiameter * 0.5
	-- Add clear space above the tallest geometry-based layer so the readout does
	-- not sit on the pile or follow an individual log model.
	return pileTop + 3
end

local function updatePileTimerDebug(pile)
	if not DEBUG_PILE_TIMER
		or not isRegisteredPile(pile)
		or pile.ItemCount <= 0
		or type(pile.ExpiresAt) ~= "number"
		or not pile.DebugPileTimerLabel
		or not pile.DebugPileTimerAnchor then
		return
	end
	local height = getPileTimerAnchorHeight(pile)
	if height then
		pile.DebugPileTimerAnchor.CFrame = pile.OriginCFrame * CFrame.new(0, height, 0)
	end

	local lifetimeTier = getPileLifetimeSeconds(pile.ItemCount)
	local logText = if pile.ItemCount == 1
		then "1 log"
		else string.format("%d logs", pile.ItemCount)
	pile.DebugPileTimerLabel.Text = string.format(
		"%s\n%s\nTier: %ds",
		logText,
		formatPileTimerCountdown(pile.ExpiresAt - os.clock()),
		lifetimeTier
	)
end

local function updateRegisteredPileTimerDebug()
	if not DEBUG_PILE_TIMER then return end

	-- Snapshot references first, then revalidate each one before touching it. Pile
	-- expiry/removal callbacks may invalidate registry entries between updates.
	local registeredPiles = {}
	for _, ownerPiles in pairs(pilesByPlayer) do
		for _, pile in pairs(ownerPiles) do
			table.insert(registeredPiles, pile)
		end
	end
	for _, pile in ipairs(registeredPiles) do
		if isRegisteredPile(pile) then
			updatePileTimerDebug(pile)
		end
	end
end

local function startPileTimerDebugUpdater()
	if not DEBUG_PILE_TIMER or pileTimerUpdaterStarted then return end
	pileTimerUpdaterStarted = true
	task.spawn(function()
		while DEBUG_PILE_TIMER do
			task.wait(1)
			updateRegisteredPileTimerDebug()
		end
		pileTimerUpdaterStarted = false
	end)
end

local function destroyPileTimerDebug(pile)
	local billboard = pile.DebugPileTimerBillboard
	local anchor = pile.DebugPileTimerAnchor
	pile.DebugPileTimerBillboard = nil
	pile.DebugPileTimerLabel = nil
	pile.DebugPileTimerAnchor = nil
	if billboard then billboard:Destroy() end
	if anchor then anchor:Destroy() end
end

local function ensurePileTimerDebug(pile)
	if not DEBUG_PILE_TIMER
		or not isRegisteredPile(pile)
		or pile.ItemCount <= 0
		or type(pile.ExpiresAt) ~= "number" then
		return
	end

	if pile.DebugPileTimerAnchor and pile.DebugPileTimerAnchor.Parent
		and pile.DebugPileTimerBillboard and pile.DebugPileTimerBillboard.Parent == pile.DebugPileTimerAnchor
		and pile.DebugPileTimerLabel and pile.DebugPileTimerLabel.Parent == pile.DebugPileTimerBillboard then
		updatePileTimerDebug(pile)
		startPileTimerDebugUpdater()
		return
	end
	destroyPileTimerDebug(pile)

	local anchor = Instance.new("Part")
	anchor.Name = "PileTimerDebugAnchor"
	anchor:SetAttribute("DebugPileTimerAnchor", true)
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	local height = getPileTimerAnchorHeight(pile)
	if not height then
		anchor:Destroy()
		return
	end
	anchor.CFrame = pile.OriginCFrame * CFrame.new(0, height, 0)
	anchor.Parent = getGroundDropFolder()

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PileTimerDebugBillboard"
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 160
	billboard.Size = UDim2.fromOffset(176, 72)
	billboard.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Name = "TimerText"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(28, 34, 30)
	label.BackgroundTransparency = 0.12
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(245, 255, 245)
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.6
	label.TextSize = 15
	label.TextWrapped = true
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = billboard

	pile.DebugPileTimerAnchor = anchor
	pile.DebugPileTimerBillboard = billboard
	pile.DebugPileTimerLabel = label
	updatePileTimerDebug(pile)
	startPileTimerDebugUpdater()
end

local function destroyPileRadiusDebug(pile)
	local model = pile.DebugPileRadiusModel
	pile.DebugPileRadiusModel = nil
	if model then model:Destroy() end
end

local function ensurePileRadiusDebug(pile)
	if not DEBUG_PILE_RADIUS or not isRegisteredPile(pile) or pile.ItemCount <= 0 then
		return
	end

	local folder = getGroundDropFolder()
	local existingModel = pile.DebugPileRadiusModel
	if existingModel and existingModel.Parent == folder
		and existingModel:GetAttribute("DebugPileRadiusModel") == true then
		return
	end
	destroyPileRadiusDebug(pile)

	local model = Instance.new("Model")
	model.Name = "PileMergeRadiusDebug"
	model:SetAttribute("DebugPileRadiusModel", true)
	model:SetAttribute("DebugMergeRadius", OVERFLOW_MERGE_RADIUS)
	model:SetAttribute("DebugPileId", pile.PileId)

	local radius = OVERFLOW_MERGE_RADIUS
	local segmentLength = 2 * radius * math.sin(math.pi / PILE_RADIUS_DEBUG_SEGMENT_COUNT)
	local origin = pile.OriginCFrame.Position
	for index = 0, PILE_RADIUS_DEBUG_SEGMENT_COUNT - 1 do
		local angle = 2 * math.pi * index / PILE_RADIUS_DEBUG_SEGMENT_COUNT
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		local center = origin
			+ radial * radius
			+ Vector3.new(0, PILE_RADIUS_DEBUG_HEIGHT_OFFSET, 0)

		local segment = Instance.new("Part")
		segment.Name = string.format("RadiusSegment%02d", index + 1)
		segment.Size = Vector3.new(segmentLength, 0.07, 0.10)
		segment.CFrame = CFrame.fromMatrix(center, tangent, Vector3.yAxis, tangent:Cross(Vector3.yAxis))
		segment.Anchored = true
		segment.CanCollide = false
		segment.CanTouch = false
		segment.CanQuery = false
		segment.CastShadow = false
		segment.Material = Enum.Material.Neon
		segment.Color = Color3.fromRGB(255, 92, 64)
		segment.Transparency = 0.18
		segment.Parent = model
	end

	model.Parent = folder
	pile.DebugPileRadiusModel = model
end

local function getGroundHeight(position)
	local ground = Workspace:FindFirstChild("BaseGround")
	if ground and ground:IsA("BasePart") then
		return ground.Position.Y + ground.Size.Y * 0.5
	end
	return position.Y
end

local function normalizeHorizontal(vector)
	if typeof(vector) ~= "Vector3" then return nil end
	if vector.X ~= vector.X or vector.Z ~= vector.Z
		or math.abs(vector.X) == math.huge or math.abs(vector.Z) == math.huge then
		return nil
	end
	local horizontal = Vector3.new(vector.X, 0, vector.Z)
	if horizontal.Magnitude <= 1e-4 then return nil end
	return horizontal.Unit
end

local function getPileSlotCFrame(pile, slotIndex, carryVisualScale)
	if type(slotIndex) ~= "number" or slotIndex % 1 ~= 0 or slotIndex < 1 then return nil end
	local scale = math.clamp(carryVisualScale, 0.05, 4) * GROUND_DROP_VISUAL_SCALE
	local logLength = 2.15 * scale
	local logDiameter = 0.48 * scale
	local zeroBased = slotIndex - 1
	local layerIndex = math.floor(zeroBased / PILE_LOGS_PER_LAYER)
	local inLayer = zeroBased % PILE_LOGS_PER_LAYER
	local rowIndex = math.floor(inLayer / PILE_COLUMNS_PER_ROW)
	local columnIndex = inLayer % PILE_COLUMNS_PER_ROW
	local localX = (rowIndex - 1.5) * logLength * PILE_ROW_LENGTH_FACTOR
	local localZ = (columnIndex - 1) * (logDiameter * PILE_COLUMN_DIAMETER_FACTOR + PILE_SLOT_GAP)
	-- A deterministic slight offset keeps the heap from reading as a perfect
	-- warehouse grid while preserving one stable overall pile orientation.
	local stagger = if (rowIndex + columnIndex) % 2 == 0 then 0.045 else -0.045
	local localY = logDiameter * 0.5 + 0.08 + layerIndex * logDiameter * PILE_LAYER_HEIGHT_FACTOR
	local yawStep = ((slotIndex * 37) % 7 - 3) * PILE_SLOT_YAW_VARIATION / 3
	return pile.OriginCFrame
		* CFrame.new(localX + stagger, localY, localZ)
		* CFrame.Angles(0, yawStep, 0)
end

local function getOwnerPiles(ownerUserId)
	local ownerPiles = pilesByPlayer[ownerUserId]
	if not ownerPiles then
		ownerPiles = {}
		pilesByPlayer[ownerUserId] = ownerPiles
	end
	return ownerPiles
end

isRegisteredPile = function(pile)
	local ownerPiles = pilesByPlayer[pile.OwnerUserId]
	return ownerPiles ~= nil and ownerPiles[pile.PileId] == pile
end

local function removePileFromRegistry(pile)
	pile.ExpiryGeneration = (pile.ExpiryGeneration or 0) + 1
	pile.ExpiresAt = nil
	destroyPileTimerDebug(pile)
	destroyPileRadiusDebug(pile)
	local ownerPiles = pilesByPlayer[pile.OwnerUserId]
	if ownerPiles and ownerPiles[pile.PileId] == pile then
		ownerPiles[pile.PileId] = nil
		if next(ownerPiles) == nil then
			pilesByPlayer[pile.OwnerUserId] = nil
		end
	end
end

schedulePileExpiry = function(pile, generation)
	if not isRegisteredPile(pile) or pile.ItemCount <= 0 or type(pile.ExpiresAt) ~= "number" then
		return
	end
	task.delay(math.max(0, pile.ExpiresAt - os.clock()), function()
		if pile.ExpiryGeneration ~= generation or not isRegisteredPile(pile) then return end
		if pile.ItemCount <= 0 or type(pile.ExpiresAt) ~= "number" then return end

		local now = os.clock()
		if now < pile.ExpiresAt then
			-- Delayed tasks can wake slightly early; retain this generation and
			-- schedule only the remaining portion of its authoritative deadline.
			schedulePileExpiry(pile, generation)
			return
		end
		expireOverflowPile(pile, generation)
	end)
end

refreshPileExpiry = function(pile, action, now)
	if not isRegisteredPile(pile)
		or pile.ItemCount <= 0
		or type(pile.LastAddedAt) ~= "number" then
		return false
	end

	now = now or os.clock()
	local previousExpiry = if type(pile.ExpiresAt) == "number" then pile.ExpiresAt else 0
	local proposedExpiry = now + getPileLifetimeSeconds(pile.ItemCount)
	pile.ExpiresAt = math.max(previousExpiry, proposedExpiry)
	local expiryExtended = pile.ExpiresAt > previousExpiry
	for _, entry in pairs(pile.ItemsByUid) do
		if entry and entry.PileId == pile.PileId and entry.OwnerUserId == pile.OwnerUserId then
			entry.ExpiresAt = pile.ExpiresAt
			entry.ReservedUntil = pile.ExpiresAt
			if entry.Model then
				entry.Model:SetAttribute("OwnerReservationSeconds", math.max(0, pile.ExpiresAt - now))
			end
		end
	end
	if expiryExtended then
		pile.ExpiryGeneration = (pile.ExpiryGeneration or 0) + 1
		schedulePileExpiry(pile, pile.ExpiryGeneration)
	end
	ensurePileTimerDebug(pile)
	ensurePileRadiusDebug(pile)
	debugPileLifetime(action, pile, string.format("expiresIn=%.1f", pile.ExpiresAt - now))
	return true
end

local function findCompatiblePile(ownerUserId, speciesId, position)
	local ownerPiles = pilesByPlayer[ownerUserId]
	if not ownerPiles then return nil end
	local bestPile = nil
	local bestDistance = math.huge
	for _, pile in pairs(ownerPiles) do
		if pile.SpeciesId == speciesId and pile.ItemCount > 0 then
			local distance = (pile.OriginCFrame.Position - position).Magnitude
			if distance <= OVERFLOW_MERGE_RADIUS
				and (distance < bestDistance
					or (math.abs(distance - bestDistance) <= 1e-4 and pile.PileId < bestPile.PileId)) then
				bestPile = pile
				bestDistance = distance
			end
		end
	end
	return bestPile
end

local function createPlayerPile(player, speciesId, root)
	local forward = normalizeHorizontal(root.CFrame.LookVector) or Vector3.zAxis
	local right = normalizeHorizontal(root.CFrame.RightVector) or Vector3.xAxis
	local position = root.Position + right * OVERFLOW_PLAYER_SIDE_OFFSET - forward * OVERFLOW_PLAYER_BACK_OFFSET
	position = Vector3.new(position.X, getGroundHeight(position), position.Z)
	local originCFrame = CFrame.fromMatrix(position, right, Vector3.yAxis, right:Cross(Vector3.yAxis))
	local pileId = HttpService:GenerateGUID(false)
	local createdAt = os.clock()
	local pile = {
		PileId = pileId,
		OwnerUserId = player.UserId,
		SpeciesId = speciesId,
		OriginCFrame = originCFrame,
		ItemsByUid = {},
		Slots = {},
		ItemCount = 0,
		CreatedAt = createdAt,
		LastAddedAt = createdAt,
		ExpiresAt = nil,
		ExpiryGeneration = 0,
	}
	getOwnerPiles(player.UserId)[pileId] = pile
	return pile
end

local function getOrCreateOverflowPile(player, speciesId, root)
	local nearest = findCompatiblePile(player.UserId, speciesId, root.Position)
	if nearest then return nearest end
	return createPlayerPile(player, speciesId, root)
end

local function getAvailablePileSlot(pile)
	for slotIndex = 1, MAX_GROUND_LOG_DROPS_PER_PLAYER do
		if not pile.Slots[slotIndex] then return slotIndex end
	end
	return nil
end

local function assignOverflowPileAtArrival(player, entry, root)
	local material = getMaterialDefinition(entry.LogRecord.SpeciesId)
	if not material then return nil end
	if not root or not root:IsA("BasePart") or not isFiniteVector3(root.Position) then return nil end
	local pile = getOrCreateOverflowPile(player, entry.LogRecord.SpeciesId, root)
	local slotIndex = getAvailablePileSlot(pile)
	local targetCFrame = slotIndex and getPileSlotCFrame(pile, slotIndex, material.CarryVisualScale)
	if not slotIndex or typeof(targetCFrame) ~= "CFrame" then return nil end
	local isFirstMembership = pile.ItemCount == 0

	-- Pile membership begins as soon as server homing catches a player moving
	-- no faster than the overflow log.
	entry.State = "OverflowSettling"
	entry.PileId = pile.PileId
	entry.PileSlot = slotIndex
	entry.PileTargetCFrame = targetCFrame
	entry.GroundCFrame = targetCFrame
	entry.PickupEnabled = false
	entry.Model:SetAttribute("GroundLogState", entry.State)
	entry.Model:SetAttribute("PileId", pile.PileId)
	entry.Model:SetAttribute("PileSlot", slotIndex)
	entry.Model:SetAttribute("PickupEnabled", false)
	pile.ItemsByUid[entry.LogRecord.UID] = entry
	pile.Slots[slotIndex] = entry
	pile.ItemCount += 1
	local now = os.clock()
	pile.LastAddedAt = now
	-- Invalidate the Fresh-entry timer before it can consume a member now owned
	-- by the pile lifecycle.
	entry.ExpiryGeneration = (entry.ExpiryGeneration or 0) + 1
	refreshPileExpiry(pile, if isFirstMembership then "CREATE" else "REFRESH", now)
	return pile
end

local function unregisterPileMembership(ownerUserId, uid, entry)
	local pileId = entry and entry.PileId
	if type(pileId) ~= "string" then return false end
	local ownerPiles = pilesByPlayer[ownerUserId]
	local pile = ownerPiles and ownerPiles[pileId]
	local removed = false
	if pile and pile.ItemsByUid[uid] == entry then
		pile.ItemsByUid[uid] = nil
		if pile.Slots[entry.PileSlot] == entry then
			pile.Slots[entry.PileSlot] = nil
		end
		pile.ItemCount = math.max(0, pile.ItemCount - 1)
		removed = true
		if pile.ItemCount == 0 then
			debugPileLifetime("REMOVE_EMPTY", pile)
			removePileFromRegistry(pile)
		else
			-- Shrinking is not activity. Preserve the earned deadline and let its
			-- existing generation-safe callback remain authoritative.
			debugPileLifetime("SHRINK", pile, string.format("remaining=%.1f", pile.ExpiresAt - os.clock()))
		end
	end
	if entry and entry.PileId == pileId then
		entry.PileId = nil
		entry.PileSlot = nil
		entry.PileTargetCFrame = nil
	end
	return removed
end

local function getFallPlacement(tree, fallRotation)
	local model = tree and tree.model
	local primary = model and model:IsA("Model") and model.PrimaryPart
	local pivot
	if model and model:IsA("Model") then
		pivot = model:GetPivot()
	elseif tree and typeof(tree.CFrame) == "CFrame" then
		pivot = tree.CFrame
	end

	local origin
	if pivot then
		origin = pivot.Position
	elseif tree and tree.InteractionPart and tree.InteractionPart:IsA("BasePart") then
		origin = tree.InteractionPart.Position
	else
		origin = Vector3.zero
	end

	-- The fall rotation is generated once by Tree:Die and is also used to rotate
	-- the tree. Rotating its up axis gives the direction the crown travels.
	local direction
	if typeof(fallRotation) == "CFrame" then
		direction = normalizeHorizontal(fallRotation:VectorToWorldSpace(Vector3.yAxis))
	end
	if not direction and pivot then
		direction = normalizeHorizontal(pivot.LookVector)
	end
	if not direction and primary then
		direction = normalizeHorizontal(primary.CFrame.LookVector)
	end
	if not direction then direction = Vector3.xAxis end

	-- PrimaryPart.Size.Y already includes the server-applied tree scale. The
	-- main trunk is assembled from roughly two vertical sections in current tree
	-- models, so use twice that height as the ground-projected fall path.
	local trunkLength = primary and primary:IsA("BasePart") and primary.Size.Y * 2 or 0
	if not isFinitePositive(trunkLength) or trunkLength < 6 then
		local modelHeight = model and model:IsA("Model") and model:GetExtentsSize().Y
		trunkLength = if isFinitePositive(modelHeight) and modelHeight >= 6 then modelHeight * 0.55 else 18
	end
	trunkLength = math.clamp(trunkLength, 8, 48)

	return {
		Origin = origin,
		Direction = direction,
		Perpendicular = Vector3.new(-direction.Z, 0, direction.X),
		TrunkLength = trunkLength,
	}
end

local function getFallPathPosition(fallPlacement, index, totalCount)
	local count = math.max(1, math.floor(tonumber(totalCount) or 1))
	local rank = math.clamp(math.floor(tonumber(index) or 1), 1, count)
	-- Keep the drops over the fallen trunk and distribute them along its length.
	-- A tiny alternating offset separates chunky logs without ejecting them sideways.
	local fraction = if count == 1 then 0.5 else 0.2 + 0.6 * ((rank - 1) / (count - 1))
	local lateralOffset = if count == 1 then 0 else (rank % 2 == 0 and 0.2 or -0.2)
	return fallPlacement.Origin
		+ fallPlacement.Direction * (fallPlacement.TrunkLength * fraction)
		+ fallPlacement.Perpendicular * lateralOffset
end

local function createLogVisualModel(name, logRecord, visualScale, hidden, physicalDimensions)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute(STANDARD_GROUND_VISUAL_ATTRIBUTE, not physicalDimensions)
	model:SetAttribute("PhysicalLogDimensions", physicalDimensions == true)
	local handle, caps = SpeciesVisuals.CreateLogParts(logRecord, "LogHandle", visualScale, physicalDimensions)
	local revealTransparencyByPart = {}
	handle.Parent = model
	for _, cap in ipairs(caps) do
		cap.Parent = model
	end
	model.PrimaryPart = handle
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			if hidden then
				revealTransparencyByPart[descendant] = descendant.Transparency
				descendant.Transparency = 1
			end
		end
	end
	return model, handle, revealTransparencyByPart
end

local function isStandardGroundVisual(entry, model)
	return entry.StandardGroundVisual == true
		and model ~= nil
		and model:GetAttribute(STANDARD_GROUND_VISUAL_ATTRIBUTE) == true
end

-- Overflow remains ground-owned, so replace adopted/custom visuals with the
-- SpeciesVisuals geometry at the same source footprint before homing begins.
-- The server-only flag and model marker make repeated recovery idempotent.
local function ensureStandardOverflowGroundVisual(entry, targetCFrame, hidden)
	local currentModel = entry.Model
	local modelAlive = currentModel ~= nil and currentModel:IsDescendantOf(game)
	if modelAlive and isStandardGroundVisual(entry, currentModel) then
		if currentModel.Parent ~= entry.Bundle then currentModel.Parent = entry.Bundle end
		if typeof(targetCFrame) == "CFrame" then
			currentModel:PivotTo(targetCFrame)
		end
		return currentModel, false
	end

	local newModel, _, transparencies = createLogVisualModel(
		"DroppedLog",
		entry.LogRecord,
		GROUND_DROP_VISUAL_SCALE,
		hidden
	)
	local replacementCFrame = targetCFrame
		or (modelAlive and currentModel:GetPivot())
	if typeof(replacementCFrame) == "CFrame" then
		newModel:PivotTo(replacementCFrame)
	end
	if modelAlive then
		for attributeName, attributeValue in pairs(currentModel:GetAttributes()) do
			newModel:SetAttribute(attributeName, attributeValue)
		end
		currentModel:Destroy()
	end
	newModel:SetAttribute(STANDARD_GROUND_VISUAL_ATTRIBUTE, true)
	newModel.Parent = entry.Bundle
	entry.Model = newModel
	entry.StandardGroundVisual = true
	entry.RevealPartTransparencies = nil
	entry.TransitPartTransparencies = if hidden then transparencies else nil
	if typeof(replacementCFrame) == "CFrame" then
		entry.GroundCFrame = replacementCFrame
	end
	return newModel, true
end

local function finishCarryArrival(player, uid)
	local pendingUids = pendingCarryArrivalUids[player]
	if pendingUids then
		pendingUids[uid] = nil
		if next(pendingUids) == nil then
			pendingCarryArrivalUids[player] = nil
		end
	end

	local visibleRecords = getVisibleCarryRecords(player)
	if visibleRecords then
		rebuildCarryVisuals(player, visibleRecords)
	end
end

local function cancelGroundDropReveal(entry)
	local reveal = entry and entry.ActiveGroundLogReveal
	if reveal then
		reveal.Cancelled = true
		entry.ActiveGroundLogReveal = nil
	end
end

-- Snapshot the actual server-owned visible ground model before the claim
-- destroys or standardizes it. Failure to capture remains cosmetic only.
local function capturePickupAppearance(claim)
	local ok,recipe,frame=pcall(HarvestLogAppearance.Capture,claim.Model)
	if ok and recipe then
		claim.HarvestedAppearance=recipe
		claim.VisualSourceCFrame=frame
	else
		claim.HarvestedAppearance=nil
	end
end

local function makePickupHomingPayload(claim, outcome)
	local logRecord = claim.Entry.LogRecord
	local material = getMaterialDefinition(logRecord.SpeciesId)
	if not material then return nil end
	local palette = SpeciesVisuals.GetPalette(logRecord.SpeciesId)
	local payload = {
		Mode = "Homing",
		Outcome = outcome,
		OwnerUserId = claim.OwnerUserId,
		UID = claim.UID,
		SpeciesId = logRecord.SpeciesId,
		Mutations = copyMutations(logRecord.Mutations),
		SourceCFrame = claim.StartCFrame,
		BarkColor = palette.Bark,
		CutEndColor = palette.CutEnd,
		VisualPalette = palette,
		HarvestedAppearance = claim.HarvestedAppearance,
		VisualSourceCFrame = claim.VisualSourceCFrame,
		CarryVisualScale = material.CarryVisualScale,
		PopDuration = PICKUP_POP_DURATION,
		LaunchDelay = 0,
		HomingSpeed = if outcome == "Overflow" then OVERFLOW_HOMING_SPEED else PICKUP_HOMING_SPEED,
		ArrivalRadius = PICKUP_HOMING_ARRIVAL_RADIUS,
		StartVisualScale = material.CarryVisualScale * GROUND_DROP_VISUAL_SCALE,
		GroundToCarryScale = GROUND_DROP_VISUAL_SCALE,
	}
	if claim.HarvestedAppearance and outcome=="Carry" then
		local length,width,height=SpeciesVisuals.GetBackpackDimensions(logRecord)
		payload.HarvestedCarryScale=HarvestLogAppearance.FitScale(claim.HarvestedAppearance,Vector3.new(length,height,width))
	end
	if outcome == "Overflow" then
		payload.HomingAccelerationDelay = OVERFLOW_HOMING_ACCELERATION_DELAY
		payload.HomingAcceleration = OVERFLOW_HOMING_ACCELERATION
		payload.MaxHomingSpeed = OVERFLOW_HOMING_MAX_SPEED
	end
	return payload
end

local function makeCarryResolutionPayload(pickup, finalTargetOffset)
	if type(finalTargetOffset) ~= "table" then return nil end
	return {
		Mode = "CarryResolve",
		Outcome = "Carry",
		OwnerUserId = pickup.Player.UserId,
		UID = pickup.UID,
		FinalTargetOffset = finalTargetOffset,
		FinalSettleDuration = CARRY_FINAL_SETTLE_DURATION,
	}
end

local function makeOverflowResolutionPayload(pickup)
	if typeof(pickup.Entry.PileTargetCFrame) ~= "CFrame" then return nil end
	return {
		Mode = "OverflowResolve",
		Outcome = "Overflow",
		OwnerUserId = pickup.Player.UserId,
		UID = pickup.UID,
		PileTargetCFrame = pickup.Entry.PileTargetCFrame,
		FinalSettleDuration = OVERFLOW_FINAL_SETTLE_DURATION,
	}
end

local function broadcastPickupFx(payload)
	if not payload then return false end
	local fired, err = pcall(function()
		PickupLogFXRE:FireAllClients(payload)
	end)
	if not fired then
		warn("Could not broadcast picked-up log cosmetic", err)
	end
	return fired
end

local function clearPickupHoming(pickup)
	if pickupHomingsByUid[pickup.UID] == pickup then
		pickupHomingsByUid[pickup.UID] = nil
	end
end

local function sendPickupHomingCancel(pickup)
	broadcastPickupFx({
		Mode = "Cancel",
		Outcome = pickup.Outcome,
		OwnerUserId = pickup.Player.UserId,
		UID = pickup.UID,
	})
end

local function restoreOverflowPartTransparencies(entry)
	local intendedTransparencies = entry.RevealPartTransparencies
	local transitTransparencies = entry.TransitPartTransparencies or {}
	for part, transparency in pairs(transitTransparencies) do
		if intendedTransparencies then
			transparency = intendedTransparencies[part] or transparency
		end
		if part.Parent then part.Transparency = transparency end
	end
	for part, transparency in pairs(intendedTransparencies or {}) do
		if part.Parent then part.Transparency = transparency end
	end
	entry.TransitPartTransparencies = nil
	entry.RevealPartTransparencies = nil
end

local function getOwnerReservationSeconds(entry, state)
	if state == "OverflowSettling" or state == "Piled" then
		return math.max(0, (entry.ReservedUntil or os.clock()) - os.clock())
	end
	return OWNER_RESERVATION_SECONDS
end

local function ensureOverflowGroundRegistration(pickup)
	local entry = pickup.Entry
	local uid = pickup.UID
	local bundle = pickup.Bundle
	local drop = pickup.Drop
	local registeredBundle
	local registeredDrop
	local duplicates = {}
	for candidateBundle, candidateDrop in pairs(activeGroundDrops) do
		local records = type(candidateDrop) == "table" and candidateDrop.LogRecordsByUid
		local candidateEntry = type(records) == "table" and records[uid]
		if candidateEntry == entry then
			registeredBundle = candidateBundle
			registeredDrop = candidateDrop
		elseif candidateEntry then
			table.insert(duplicates, {
				Bundle = candidateBundle,
				Drop = candidateDrop,
				Entry = candidateEntry,
			})
		end
	end
	for _, duplicate in ipairs(duplicates) do
		local duplicateDrop = duplicate.Drop
		if duplicateDrop.LogRecordsByUid[uid] == duplicate.Entry then
			duplicateDrop.LogRecordsByUid[uid] = nil
			duplicateDrop.Count = math.max(0, duplicateDrop.Count - 1)
			unregisterPileMembership(duplicateDrop.OwnerUserId, uid, duplicate.Entry)
			if duplicate.Entry.Model and duplicate.Entry.Model.Parent then
				duplicate.Entry.Model:Destroy()
			end
			if duplicateDrop.Count == 0 and next(duplicateDrop.LogRecordsByUid) == nil then
				activeGroundDrops[duplicate.Bundle] = nil
				if pendingGroundDropByUserId[duplicateDrop.OwnerUserId] == duplicate.Bundle then
					pendingGroundDropByUserId[duplicateDrop.OwnerUserId] = nil
				end
				if duplicate.Bundle.Parent then duplicate.Bundle:Destroy() end
			end
		end
	end

	if registeredBundle and registeredDrop then
		bundle = registeredBundle
		drop = registeredDrop
	end
	if type(drop) ~= "table" or type(drop.LogRecordsByUid) ~= "table" then
		drop = {
			OwnerUserId = entry.OwnerUserId,
			LogRecordsByUid = {},
			Count = 0,
		}
	end
	local bundleDrop = bundle and activeGroundDrops[bundle]
	if bundleDrop and bundleDrop ~= drop then
		-- Do not overwrite another live bundle's registry entry if the original
		-- per-UID mapping was removed. Reconnect this retained drop table under
		-- a fresh bundle instead.
		bundle = nil
	end
	if not bundle or not bundle:IsDescendantOf(game) then
		local replacement = Instance.new("Folder")
		replacement.Name = "OwnerGroundLogDrops"
		replacement:SetAttribute("OwnerUserId", entry.OwnerUserId)
		replacement.Parent = getGroundDropFolder()
		if bundle and activeGroundDrops[bundle] == drop then
			activeGroundDrops[bundle] = nil
		end
		if pendingGroundDropByUserId[entry.OwnerUserId] == bundle then
			pendingGroundDropByUserId[entry.OwnerUserId] = replacement
		end
		bundle = replacement
	elseif bundle.Parent ~= getGroundDropFolder() then
		bundle.Parent = getGroundDropFolder()
	end

	drop.OwnerUserId = entry.OwnerUserId
	if drop.LogRecordsByUid[uid] ~= entry then
		drop.LogRecordsByUid[uid] = entry
	end
	local count = 0
	for _, registeredEntry in pairs(drop.LogRecordsByUid) do
		count += 1
		registeredEntry.Bundle = bundle
		registeredEntry.Drop = drop
		local model = registeredEntry.Model
		if model and model:IsDescendantOf(game) then
			registeredEntry.GroundCFrame = model:GetPivot()
		end
		if not model or not model:IsDescendantOf(game) then
			local hidden = registeredEntry.State == "HomingOverflow"
				or registeredEntry.State == "OverflowSettling"
			local newModel, _, transparencies = createLogVisualModel(
				"DroppedLog",
				registeredEntry.LogRecord,
				GROUND_DROP_VISUAL_SCALE,
				hidden,
				registeredEntry.State == "Fresh"
			)
			registeredEntry.Model = newModel
			registeredEntry.StandardGroundVisual = registeredEntry.State ~= "Fresh"
			registeredEntry.RevealPartTransparencies = nil
			registeredEntry.TransitPartTransparencies = if hidden then transparencies else nil
			model = newModel
		end
		if model.Parent ~= bundle then model.Parent = bundle end
		local targetCFrame = registeredEntry.PileTargetCFrame
			or registeredEntry.HomingStartCFrame
			or registeredEntry.GroundCFrame
			or (registeredEntry == entry and pickup.SourceCFrame)
		if typeof(targetCFrame) == "CFrame" then model:PivotTo(targetCFrame) end
		model:SetAttribute("UID", registeredEntry.LogRecord.UID)
		model:SetAttribute("ItemType", "Log")
		model:SetAttribute("SpeciesId", registeredEntry.LogRecord.SpeciesId)
		model:SetAttribute("OwnerUserId", registeredEntry.OwnerUserId)
		model:SetAttribute("OwnerReservationSeconds", getOwnerReservationSeconds(registeredEntry, registeredEntry.State))
		model:SetAttribute("HarvestBatchId", registeredEntry.HarvestBatchId)
		model:SetAttribute("GroundLogState", registeredEntry.State)
		model:SetAttribute("PileId", registeredEntry.PileId)
		model:SetAttribute("PileSlot", registeredEntry.PileSlot)
		model:SetAttribute("PickupEnabled", registeredEntry.PickupEnabled == true)
	end
	drop.Count = count
	activeGroundDrops[bundle] = drop
	pickup.Bundle = bundle
	pickup.Drop = drop
	entry.Bundle = bundle
	entry.Drop = drop
	local pendingBundle = pendingGroundDropByUserId[entry.OwnerUserId]
	if not pendingBundle or activeGroundDrops[pendingBundle] == nil then
		pendingGroundDropByUserId[entry.OwnerUserId] = bundle
	end
	return true
end

local function ensureOverflowGroundModel(pickup, state, targetCFrame, pickupEnabled)
	local entry = pickup.Entry
	local bundle = pickup.Bundle
	local drop = pickup.Drop
	local uid = pickup.UID
	if not entry or not ensureOverflowGroundRegistration(pickup) then return false end
	bundle = pickup.Bundle
	drop = pickup.Drop

	local worldDropFolder = getGroundDropFolder()
	if bundle.Parent ~= worldDropFolder then
		bundle.Parent = worldDropFolder
	end

	local model = ensureStandardOverflowGroundVisual(entry, targetCFrame, true)
	if not model then return false end
	model:SetAttribute("UID", uid)
	model:SetAttribute("ItemType", "Log")
	model:SetAttribute("SpeciesId", entry.LogRecord.SpeciesId)
	model:SetAttribute("OwnerUserId", entry.OwnerUserId)
	model:SetAttribute("OwnerReservationSeconds", getOwnerReservationSeconds(entry, state))
	model:SetAttribute("HarvestBatchId", entry.HarvestBatchId)
	model:SetAttribute("GroundLogState", state)
	model:SetAttribute("PileId", entry.PileId)
	model:SetAttribute("PileSlot", entry.PileSlot)
	model:SetAttribute("PickupEnabled", pickupEnabled == true)
	entry.PickupEnabled = pickupEnabled == true
	entry.State = state
	return true
end

local function finishCarryHoming(pickup)
	if pickupHomingsByUid[pickup.UID] ~= pickup or pickup.Status ~= "Homing" then return false end
	local player = pickup.Player
	local data = getPlayerData(player)
	local logRecord = data and findLog(data, pickup.UID)
	local finalTargetOffset = data and logRecord
		and LogCarryVisualService.GetTargetOffset(data.Logs, pickup.UID) or nil
	if not logRecord or type(finalTargetOffset) ~= "table" then
		debugPickupHoming("CLEANUP", pickup.UID, "reason=carry-record-missing", pickup.Entry)
		sendPickupHomingCancel(pickup)
		clearPickupHoming(pickup)
		finishCarryArrival(player, pickup.UID)
		return false
	end

	pickup.Status = "CarrySettling"
	pickup.SettleUntil = os.clock() + CARRY_FINAL_SETTLE_DURATION
	debugPickupHoming("ARRIVED", pickup.UID, nil, pickup.Entry)
	debugPickupHoming("RESOLVE_CARRY", pickup.UID, nil, pickup.Entry)
	broadcastPickupFx(makeCarryResolutionPayload(pickup, finalTargetOffset))
	return true
end

local function finishOverflowPileSettle(pickup)
	if pickupHomingsByUid[pickup.UID] ~= pickup or pickup.Status ~= "OverflowSettling" then return false end
	local entry = pickup.Entry
	local pile = pilesByPlayer[entry.OwnerUserId] and pilesByPlayer[entry.OwnerUserId][entry.PileId]
	if not pile or pile.ItemsByUid[pickup.UID] ~= entry or pile.Slots[entry.PileSlot] ~= entry
		or typeof(entry.PileTargetCFrame) ~= "CFrame"
		or not ensureOverflowGroundModel(pickup, "Piled", entry.PileTargetCFrame, false) then
		unregisterPileMembership(entry.OwnerUserId, pickup.UID, entry)
		pickup.Status = "Homing"
		recoverOverflowHoming(pickup, "pile-finalize-failed")
		return false
	end

	restoreOverflowPartTransparencies(entry)
	entry.Model:PivotTo(entry.PileTargetCFrame)
	entry.GroundCFrame = entry.PileTargetCFrame
	entry.Model:SetAttribute("GroundLogState", "Piled")
	entry.Model:SetAttribute("PickupEnabled", false)
	entry.PickupEnabled = false
	entry.HomingStartCFrame = nil
	entry.ExpiresAt = pile.ExpiresAt
	entry.ReservedUntil = pile.ExpiresAt
	clearPickupHoming(pickup)
	debugPickupHoming("SETTLE_COMPLETE", pickup.UID, "mode=Overflow", entry)
	local owner = Players:GetPlayerByUserId(entry.OwnerUserId)
	if owner then refreshPiledLogPickupEligibility(owner) end
	return true
end

recoverOverflowHoming = function(pickup, reason)
	if pickupHomingsByUid[pickup.UID] ~= pickup then return false end
	if pickup.Status == "OverflowSettling" then
		-- Once pile membership has been assigned, finish that authoritative
		-- ground-owned state immediately if the player disappears or dies.
		sendPickupHomingCancel(pickup)
		return finishOverflowPileSettle(pickup)
	end

	pickup.Cancelled = true
	local entry = pickup.Entry
	if entry.PileId ~= nil or entry.PileSlot ~= nil then
		unregisterPileMembership(entry.OwnerUserId, pickup.UID, entry)
	end
	if not ensureOverflowGroundModel(
		pickup,
		"Fresh",
		pickup.SourceCFrame,
		os.clock() <= entry.ReservedUntil
	) then
		-- The registered entry is still the UID owner even if its model was
		-- externally removed. Leave it recoverable in the registry and make one
		-- best-effort attempt to restore the replicated visual on its source.
		entry.State = "Fresh"
		entry.PileId = nil
		entry.PileSlot = nil
		entry.PileTargetCFrame = nil
		entry.PickupEnabled = false
		entry.Model = nil
	end
	entry.PileId = nil
	entry.PileSlot = nil
	entry.PileTargetCFrame = nil
	entry.GroundCFrame = pickup.SourceCFrame
	entry.HomingStartCFrame = nil
	restoreOverflowPartTransparencies(entry)
	if entry.Model then
		entry.Model:SetAttribute("GroundLogState", "Fresh")
		entry.Model:SetAttribute("PileId", nil)
		entry.Model:SetAttribute("PileSlot", nil)
		entry.Model:SetAttribute("PickupEnabled", entry.PickupEnabled == true)
	end
	entry.State = "Fresh"
	local homingDuration = math.max(0, os.clock() - pickup.StartedAt)
	entry.ExpiresAt = (pickup.OriginalExpiresAt or pickup.StartedAt) + homingDuration
	entry.ReservedUntil = (pickup.OriginalReservedUntil or pickup.StartedAt) + homingDuration
	clearPickupHoming(pickup)
	sendPickupHomingCancel(pickup)
	if reason == "timeout" then
		debugPickupHoming("TIMEOUT", pickup.UID, nil, entry)
	else
		debugPickupHoming("CLEANUP", pickup.UID, "reason=" .. tostring(reason), entry)
	end
	scheduleGroundDropExpiry(pickup.Bundle, pickup.UID, entry)
	local owner = Players:GetPlayerByUserId(entry.OwnerUserId)
	if owner then refreshPiledLogPickupEligibility(owner) end
	return true
end

local function cancelCarryHoming(pickup, reason, leaving)
	if pickupHomingsByUid[pickup.UID] ~= pickup then return false end
	clearPickupHoming(pickup)
	sendPickupHomingCancel(pickup)
	debugPickupHoming("CLEANUP", pickup.UID, "reason=" .. tostring(reason), pickup.Entry)
	if not leaving then
		-- The UID is already in the profile. Releasing its pending-visual marker
		-- makes the existing carried-stack renderer the safe recovery path.
		finishCarryArrival(pickup.Player, pickup.UID)
	end
	return true
end

cancelPickupHoming = function(pickup, reason, leaving)
	if pickup.Outcome == "Overflow" then
		if pickup.Status == "OverflowSettling" then
			sendPickupHomingCancel(pickup)
			return finishOverflowPileSettle(pickup)
		end
		return recoverOverflowHoming(pickup, reason)
	end
	return cancelCarryHoming(pickup, reason, leaving)
end

local function beginCarryHoming(player, claim, now)
	if pickupHomingsByUid[claim.UID] then return nil end
	cancelGroundDropReveal(claim.Entry)
	local pickup = {
		UID = claim.UID,
		Player = player,
		Outcome = "Carry",
		Status = "Homing",
		HomingSpeed = PICKUP_HOMING_SPEED,
		Entry = claim.Entry,
		SourceCFrame = claim.StartCFrame,
		LogicalPosition = claim.StartCFrame.Position,
		StartedAt = now,
		MotionStartsAt = now + PICKUP_POP_DURATION,
		LastUpdateAt = now,
		Deadline = now + PICKUP_HOMING_TIMEOUT,
	}
	claim.Entry.State = "HomingCarry"
	pickupHomingsByUid[claim.UID] = pickup
	debugPickupHoming("START", claim.UID, "mode=Carry", claim.Entry)
	return pickup
end

local function beginOverflowHoming(player, claim, now)
	if pickupHomingsByUid[claim.UID] then return nil end
	local entry = claim.Entry
	if entry.State ~= "Fresh" or entry.PileId ~= nil or entry.PileSlot ~= nil
		or entry.PileTargetCFrame ~= nil then
		return nil
	end
	cancelGroundDropReveal(entry)
	local pickup = {
		UID = claim.UID,
		Player = player,
		Outcome = "Overflow",
		Status = "Homing",
		HomingSpeed = OVERFLOW_HOMING_SPEED,
		Entry = entry,
		Bundle = entry.Bundle,
		Drop = entry.Drop,
		SourceCFrame = claim.StartCFrame,
		LogicalPosition = claim.StartCFrame.Position,
		StartedAt = now,
		MotionStartsAt = now + PICKUP_POP_DURATION,
		LastUpdateAt = now,
		Deadline = now + OVERFLOW_HOMING_TIMEOUT,
		OriginalExpiresAt = entry.ExpiresAt or (now + GROUND_LOG_LIFETIME_SECONDS),
		OriginalReservedUntil = entry.ReservedUntil or (now + OWNER_RESERVATION_SECONDS),
	}
	entry.HomingStartCFrame = claim.StartCFrame
	local _, replacedVisual = ensureStandardOverflowGroundVisual(entry, claim.StartCFrame, true)
	if not entry.Model then return nil end
	entry.State = "HomingOverflow"
	entry.PickupEnabled = false
	entry.PileId = nil
	entry.PileSlot = nil
	entry.PileTargetCFrame = nil
	if not replacedVisual then
		entry.TransitPartTransparencies = {}
		for _, descendant in ipairs(entry.Model:GetDescendants()) do
			if descendant:IsA("BasePart") then
				entry.TransitPartTransparencies[descendant] = descendant.Transparency
				descendant.Transparency = 1
			end
		end
	end
	entry.Model:SetAttribute("GroundLogState", entry.State)
	entry.Model:SetAttribute("PileId", nil)
	entry.Model:SetAttribute("PileSlot", nil)
	entry.Model:SetAttribute("PickupEnabled", false)
	-- Preserve the ground record while a long overflow trail is active, with a
	-- finite timeout above as the final safety bound.
	entry.ReservedUntil = math.max(entry.ReservedUntil, pickup.Deadline + OVERFLOW_FINAL_SETTLE_DURATION)
	pickupHomingsByUid[claim.UID] = pickup
	debugPickupHoming("START", claim.UID, "mode=Overflow", entry)
	return pickup
end

local function getPendingGroundDrop(ownerUserId)
	local bundle = pendingGroundDropByUserId[ownerUserId]
	if not bundle then return nil, nil end
	local drop = activeGroundDrops[bundle]
	if not drop then
		pendingGroundDropByUserId[ownerUserId] = nil
		return nil, nil
	end
	-- Reparent a server-owned registry bundle if an instance cleanup removed it
	-- from Workspace; do not discard its authoritative UID records.
	local worldDropFolder = getGroundDropFolder()
	if bundle.Parent ~= worldDropFolder then bundle.Parent = worldDropFolder end
	return bundle, drop
end

local function canSpawnGroundDrops(ownerUserId, incomingCount)
	if type(incomingCount) ~= "number" or incomingCount < 1 then return false end
	local _, drop = getPendingGroundDrop(ownerUserId)
	local existingCount = drop and drop.Count or 0
	return existingCount + incomingCount <= MAX_GROUND_LOG_DROPS_PER_PLAYER
end

local function clearGroundDropBundle(bundle, drop)
	activeGroundDrops[bundle] = nil
	if pendingGroundDropByUserId[drop.OwnerUserId] == bundle then
		pendingGroundDropByUserId[drop.OwnerUserId] = nil
	end
	for uid, entry in pairs(drop.LogRecordsByUid) do
		unregisterPileMembership(drop.OwnerUserId, uid, entry)
	end
	table.clear(drop.LogRecordsByUid)
	drop.Count = 0
	if bundle.Parent then bundle:Destroy() end
end

expireOverflowPile = function(pile, generation)
	if not isRegisteredPile(pile)
		or pile.ExpiryGeneration ~= generation
		or type(pile.ExpiresAt) ~= "number" then
		return false
	end
	local now = os.clock()
	if now < pile.ExpiresAt then
		schedulePileExpiry(pile, generation)
		return false
	end

	debugPileLifetime("EXPIRE", pile)
	local members = {}
	for uid, entry in pairs(pile.ItemsByUid) do
		table.insert(members, { UID = uid, Entry = entry })
	end

	-- Remove the registry identity up front. No delayed callback or re-entrant
	-- cleanup can treat this pile as current while its records are being removed.
	removePileFromRegistry(pile)
	local touchedDrops = {}
	for _, member in ipairs(members) do
		local uid = member.UID
		local entry = member.Entry
		if pile.ItemsByUid[uid] ~= entry then
			continue
		end

		pile.ItemsByUid[uid] = nil
		if pile.Slots[entry.PileSlot] == entry then
			pile.Slots[entry.PileSlot] = nil
		end
		pile.ItemCount = math.max(0, pile.ItemCount - 1)

		local pickup = pickupHomingsByUid[uid]
		if pickup and pickup.Entry == entry and pickup.Outcome == "Overflow" then
			pickup.Cancelled = true
			pickup.Resolved = true
			pickup.Status = "Expired"
			sendPickupHomingCancel(pickup)
			clearPickupHoming(pickup)
		end

		local bundle = entry.Bundle
		local drop = entry.Drop
		if type(drop) == "table" and type(drop.LogRecordsByUid) == "table"
			and drop.LogRecordsByUid[uid] == entry then
			drop.LogRecordsByUid[uid] = nil
			drop.Count = math.max(0, (drop.Count or 0) - 1)
			if bundle and activeGroundDrops[bundle] == drop then
				touchedDrops[bundle] = drop
			end
		else
			-- Repair only this exact UID if its bundle registration was rebuilt while
			-- the pile record retained older bundle references.
			for activeBundle, activeDrop in pairs(activeGroundDrops) do
				if activeDrop.LogRecordsByUid[uid] == entry then
					activeDrop.LogRecordsByUid[uid] = nil
					activeDrop.Count = math.max(0, (activeDrop.Count or 0) - 1)
					touchedDrops[activeBundle] = activeDrop
					break
				end
			end
		end

		entry.ExpiryGeneration = (entry.ExpiryGeneration or 0) + 1
		entry.ExpiresAt = nil
		entry.ReservedUntil = nil
		entry.PileId = nil
		entry.PileSlot = nil
		entry.PileTargetCFrame = nil
		entry.PickupEnabled = false
		entry.State = "Expired"
		if entry.Model then
			entry.Model:Destroy()
			entry.Model = nil
		end
	end

	table.clear(pile.ItemsByUid)
	table.clear(pile.Slots)
	pile.ItemCount = 0
	for bundle, drop in pairs(touchedDrops) do
		if drop.Count <= 0 and next(drop.LogRecordsByUid) == nil then
			clearGroundDropBundle(bundle, drop)
		end
	end
	return true
end

local function removeGroundDropLog(bundle, uid, expectedEntry)
	local drop = activeGroundDrops[bundle]
	local entry = drop and drop.LogRecordsByUid[uid]
	if not drop or not entry or (expectedEntry and entry ~= expectedEntry) then return false end
	-- Pile membership supersedes per-entry timers. This guard also makes any
	-- stale Fresh timer harmless after the UID has entered OverflowSettling.
	if entry.State == "OverflowSettling" or entry.State == "Piled" then return false end
	if entry.State ~= "Fresh" and entry.State ~= "HomingOverflow" then return false end
	local now = os.clock()
	local pickup = pickupHomingsByUid[uid]
	if pickup and pickup.Entry == entry and pickup.Status == "Homing" then
		-- The ground lifetime callback must never consume a UID mid-flight. Extend
		-- by the remaining bounded homing time while preserving whatever ground
		-- lifetime remained when the request began.
		local safeAfter = pickup.SettleUntil or pickup.Deadline
		local lifetimeRemaining = math.max(0, (pickup.OriginalExpiresAt or pickup.StartedAt) - pickup.StartedAt)
		scheduleGroundDropExpiry(bundle, uid, entry, safeAfter + lifetimeRemaining)
		return false
	end
	if entry.ExpiresAt and now < entry.ExpiresAt then
		scheduleGroundDropExpiry(bundle, uid, entry, entry.ExpiresAt)
		return false
	end

	-- Clear the UID before destroying its prompt/visual so repeated trigger or
	-- expiry callbacks cannot award the same record twice.
	drop.LogRecordsByUid[uid] = nil
	drop.Count -= 1
	unregisterPileMembership(drop.OwnerUserId, uid, entry)
	if entry.Model and entry.Model.Parent then entry.Model:Destroy() end
	if drop.Count <= 0 then
		clearGroundDropBundle(bundle, drop)
	end
	return true
end

scheduleGroundDropExpiry = function(bundle, uid, entry, expiryAt)
	if not entry then return end
	if entry.State == "OverflowSettling" or entry.State == "Piled" then return end
	entry.ExpiryGeneration = (entry.ExpiryGeneration or 0) + 1
	local generation = entry.ExpiryGeneration
	local dueAt = expiryAt or entry.ExpiresAt or (os.clock() + GROUND_LOG_LIFETIME_SECONDS)
	task.delay(math.max(0, dueAt - os.clock()), function()
		if entry.ExpiryGeneration ~= generation then return end
		if entry.State == "OverflowSettling" or entry.State == "Piled" then return end
		removeGroundDropLog(bundle, uid, entry)
	end)
end

local function rejectPickup(player, uid, reason)
	debugPickupRejection(player, uid, reason)
	return false
end

local function isActiveGroundDropEntry(bundle, drop, uid, entry)
	local worldDropFolder = Workspace:FindFirstChild("WorldLogDrops")
	local model = entry and entry.Model
	return worldDropFolder ~= nil
		and worldDropFolder:IsA("Folder")
		and worldDropFolder:IsDescendantOf(Workspace)
		and activeGroundDrops[bundle] == drop
		and drop.LogRecordsByUid[uid] == entry
		and bundle.Parent == worldDropFolder
		and model ~= nil
		and model.Parent == bundle
		and os.clock() <= entry.ReservedUntil
end

local function getLivePlayerRoot(player)
	if not player or not player:IsDescendantOf(Players) then return nil end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not character:IsDescendantOf(game)
		or not humanoid or humanoid.Health <= 0
		or not root or not root:IsA("BasePart") or not isFiniteVector3(root.Position) then
		return nil
	end
	return root
end

local function isValidOverflowHomingEntry(pickup, player)
	if not pickup or not player or pickupHomingsByUid[pickup.UID] ~= pickup
		or pickup.Player ~= player
		or pickup.Outcome ~= "Overflow"
		or pickup.Status ~= "Homing"
		or pickup.Resolved == true or pickup.Cancelled == true
		or not isValidUid(pickup.UID) then
		return false
	end

	local entry = pickup.Entry
	local bundle = pickup.Bundle
	local drop = pickup.Drop
	local record = entry and entry.LogRecord
	local model = entry and entry.Model
	return entry ~= nil
		and bundle ~= nil and drop ~= nil
		and entry.OwnerUserId == player.UserId
		and entry.Bundle == bundle and entry.Drop == drop
		and type(record) == "table" and record.ItemType == "Log" and record.UID == pickup.UID
		and entry.State == "HomingOverflow"
		and entry.PileId == nil and entry.PileSlot == nil and entry.PileTargetCFrame == nil
		and entry.PickupEnabled == false
		and model ~= nil
		and model:GetAttribute("UID") == pickup.UID
		and model:GetAttribute("OwnerUserId") == player.UserId
		and model:GetAttribute("SpeciesId") == record.SpeciesId
		and model:GetAttribute("GroundLogState") == "HomingOverflow"
		and model:GetAttribute("PileId") == nil and model:GetAttribute("PileSlot") == nil
		and model:GetAttribute("PickupEnabled") == false
		and isActiveGroundDropEntry(bundle, drop, pickup.UID, entry)
end

local function getOverflowHomingSpeed(pickup, now)
	local chaseAge = math.max(0, now - pickup.MotionStartsAt)
	local accelerationAge = math.max(0, chaseAge - OVERFLOW_HOMING_ACCELERATION_DELAY)
	return math.min(
		OVERFLOW_HOMING_SPEED + OVERFLOW_HOMING_ACCELERATION * accelerationAge,
		OVERFLOW_HOMING_MAX_SPEED
	)
end

local function resolveOverflowHoming(pickup, now)
	if pickupHomingsByUid[pickup.UID] ~= pickup
		or pickup.Outcome ~= "Overflow"
		or pickup.Status ~= "Homing"
		or pickup.Resolved == true or pickup.Cancelled == true then
		return false
	end

	local player = pickup.Player
	local entry = pickup.Entry
	if not isValidOverflowHomingEntry(pickup, player) then
		recoverOverflowHoming(pickup, "entry-invalid-at-catch")
		return false
	end
	if not ensureOverflowGroundModel(pickup, "HomingOverflow", pickup.SourceCFrame, false) then
		recoverOverflowHoming(pickup, "model-missing-at-catch")
		return false
	end
	-- Use only the live server root for both the speed test and pile position.
	local root = getLivePlayerRoot(player)
	if not root or not isValidOverflowHomingEntry(pickup, player) then
		recoverOverflowHoming(pickup, "player-or-entry-invalid-at-catch")
		return false
	end

	local velocity = root.AssemblyLinearVelocity
	if typeof(velocity) ~= "Vector3" then return false end
	local horizontalVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	local horizontalSpeed = horizontalVelocity.Magnitude
	local homingSpeed = getOverflowHomingSpeed(pickup, now)
	local finiteSpeed = horizontalSpeed == horizontalSpeed
		and horizontalSpeed >= 0
		and horizontalSpeed < math.huge
	if not finiteSpeed or horizontalSpeed > homingSpeed then
		-- A fast player is escaping. Keep this pickup homing; it can catch later
		-- if the player's server-observed horizontal speed falls to the current speed.
		return false
	end

	debugPickupHoming("OVERFLOW_CAUGHT", pickup.UID, string.format("speed=%.2f", horizontalSpeed))
	local pile = assignOverflowPileAtArrival(player, entry, root)
	if not pile then
		recoverOverflowHoming(pickup, "pile-assignment-failed")
		return false
	end

	pickup.Resolved = true
	pickup.Status = "OverflowSettling"
	pickup.SettleUntil = now + OVERFLOW_FINAL_SETTLE_DURATION
	debugPickupHoming("RESOLVE_PILE", pickup.UID, "pile=" .. tostring(pile.PileId))
	broadcastPickupFx(makeOverflowResolutionPayload(pickup))
	return true
end

local function updatePickupHomings(maxDeltaTime)
	local now = os.clock()
	for uid, pickup in pairs(pickupHomingsByUid) do
		if pickupHomingsByUid[uid] ~= pickup then
			continue
		end

		if pickup.Status == "CarrySettling" then
			if now >= pickup.SettleUntil then
				clearPickupHoming(pickup)
				finishCarryArrival(pickup.Player, pickup.UID)
				debugPickupHoming("SETTLE_COMPLETE", pickup.UID, "mode=Carry")
			end
			continue
		elseif pickup.Status == "OverflowSettling" then
			if now >= pickup.SettleUntil then
				finishOverflowPileSettle(pickup)
			end
			continue
		end

		if pickup.Status == "Homing" and now >= pickup.Deadline then
			cancelPickupHoming(pickup, "timeout", false)
			continue
		end
		local player = pickup.Player
		if not player:IsDescendantOf(Players) then
			cancelPickupHoming(pickup, "player-left", true)
			continue
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart")
			or not isFiniteVector3(root.Position) then
			cancelPickupHoming(pickup, "character-missing-or-dead", false)
			continue
		end

		if pickup.Outcome == "Overflow" then
			local entry = pickup.Entry
			local record = entry and entry.LogRecord
			local drop = pickup.Drop
			local active = entry ~= nil
				and type(record) == "table"
				and record.ItemType == "Log"
				and record.UID == pickup.UID
				and entry.OwnerUserId == player.UserId
				and pickup.Bundle ~= nil
				and type(drop) == "table"
				and type(drop.LogRecordsByUid) == "table"
				and activeGroundDrops[pickup.Bundle] == drop
				and drop.LogRecordsByUid[pickup.UID] == entry
				and entry.State == "HomingOverflow"
				and entry.PileId == nil and entry.PileSlot == nil and entry.PileTargetCFrame == nil
			if not active then
				recoverOverflowHoming(pickup, "entry-cleanup")
				continue
			end
			local model = entry.Model
			if not model or not model:IsDescendantOf(game) or model.Parent ~= pickup.Bundle
				or pickup.Bundle.Parent ~= Workspace:FindFirstChild("WorldLogDrops")
				or model:GetAttribute("UID") ~= pickup.UID
				or model:GetAttribute("OwnerUserId") ~= player.UserId
				or model:GetAttribute("SpeciesId") ~= record.SpeciesId
				or model:GetAttribute("GroundLogState") ~= "HomingOverflow"
				or model:GetAttribute("PileId") ~= nil or model:GetAttribute("PileSlot") ~= nil
				or model:GetAttribute("PickupEnabled") ~= false then
				if not ensureOverflowGroundModel(pickup, "HomingOverflow", pickup.SourceCFrame, false) then
					recoverOverflowHoming(pickup, "model-cleanup")
					continue
				end
			end
			if not isValidOverflowHomingEntry(pickup, player) then
				recoverOverflowHoming(pickup, "entry-invalid-during-homing")
				continue
			end
		end

		if now < pickup.MotionStartsAt then continue end
		local movementStart = math.max(pickup.LastUpdateAt, pickup.MotionStartsAt)
		local deltaTime = math.min(math.max(0, now - movementStart), maxDeltaTime)
		pickup.LastUpdateAt = now
		if deltaTime <= 0 then continue end

		local target = root.Position
		local offset = target - pickup.LogicalPosition
		local distance = offset.Magnitude
		if distance ~= distance or math.abs(distance) == math.huge then
			cancelPickupHoming(pickup, "invalid-homing-distance", false)
			continue
		end
		if distance <= PICKUP_HOMING_ARRIVAL_RADIUS then
			if pickup.Outcome == "Carry" then
				finishCarryHoming(pickup)
			else
				resolveOverflowHoming(pickup, now)
			end
			continue
		end

		local homingSpeed = if pickup.Outcome == "Overflow"
			then getOverflowHomingSpeed(pickup, now)
			else pickup.HomingSpeed
		if not isFinitePositive(homingSpeed) then
			cancelPickupHoming(pickup, "invalid-homing-speed", false)
			continue
		end
		local stepDistance = math.min(homingSpeed * deltaTime, distance)
		pickup.LogicalPosition += offset.Unit * stepDistance
		if (target - pickup.LogicalPosition).Magnitude <= PICKUP_HOMING_ARRIVAL_RADIUS then
			if pickup.Outcome == "Carry" then
				finishCarryHoming(pickup)
			else
				resolveOverflowHoming(pickup, now)
			end
		end
	end
end

RunService.Heartbeat:Connect(function(deltaTime)
	homingUpdateAccumulator += deltaTime
	if homingUpdateAccumulator < PICKUP_HOMING_UPDATE_INTERVAL then return end
	local elapsed = homingUpdateAccumulator
	homingUpdateAccumulator = 0
	-- A long server frame may advance the simulation, but must not produce an
	-- implausible single-step catch-up after a hitch.
	updatePickupHomings(math.min(elapsed, 0.5))
end)

local function isValidFreshGroundDropReveal(reveal)
	local entry = reveal.Entry
	local model = reveal.Model
	local record = entry and entry.LogRecord
	return entry ~= nil
		and model ~= nil
		and entry.State == "Fresh"
		and entry.ActiveGroundLogReveal == reveal
		and entry.Model == model
		and entry.Bundle == reveal.Bundle
		and entry.Drop == reveal.Drop
		and type(record) == "table"
		and record.ItemType == "Log"
		and record.UID == reveal.UID
		and model:GetAttribute("UID") == reveal.UID
		and model:GetAttribute("OwnerUserId") == entry.OwnerUserId
		and model:GetAttribute("GroundLogState") == "Fresh"
		and isActiveGroundDropEntry(reveal.Bundle, reveal.Drop, reveal.UID, entry)
end

local function animateGroundDropReveal(reveals)
	if #reveals == 0 then return end
	local startedAt = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - startedAt
		local alpha = math.clamp(elapsed / GROUND_LOG_REVEAL_DURATION, 0, 1)
		local eased = 1 - (1 - alpha) ^ 3
		local hasPendingReveal = false
		for _, reveal in ipairs(reveals) do
			if not reveal.Cancelled and not reveal.Completed then
				if not isValidFreshGroundDropReveal(reveal) then
					-- A claimed, replaced, or otherwise unregistered model must never
					-- resume this old reveal if its entry later returns to Fresh.
					reveal.Cancelled = true
					if reveal.Entry.ActiveGroundLogReveal == reveal then
						reveal.Entry.ActiveGroundLogReveal = nil
					end
				elseif alpha >= 1 then
					local entry = reveal.Entry
					local model = reveal.Model
					model:PivotTo(reveal.FinalCFrame)
					for part, finalTransparency in pairs(entry.RevealPartTransparencies or {}) do
						if part:IsDescendantOf(model) then
							part.Transparency = finalTransparency
						end
					end
					entry.RevealPartTransparencies = nil
					entry.ActiveGroundLogReveal = nil
					reveal.Completed = true
				else
					hasPendingReveal = true
					local entry = reveal.Entry
					local model = reveal.Model
					local position = reveal.StartPosition:Lerp(reveal.FinalCFrame.Position, eased)
					position += Vector3.yAxis * (math.sin(math.pi * alpha) * GROUND_LOG_REVEAL_ARC_HEIGHT)
					-- Keep the log aligned with its final ground orientation throughout
					-- the reveal. The arc supplies the motion; no spin or wobble is needed.
					model:PivotTo(CFrame.new(position) * reveal.FinalCFrame.Rotation)

					for part, finalTransparency in pairs(entry.RevealPartTransparencies or {}) do
						if part:IsDescendantOf(model) then
							part.Transparency = 1 - ((1 - finalTransparency) * eased)
						end
					end
				end
			end
		end

		if not hasPendingReveal then
			connection:Disconnect()
		end
	end)
end

-- Schedules one exact harvest batch for pickup after the fall fade and short
-- readable pause. For custom animations, call this after the animation completes;
-- adopted visuals remain disabled until this exact batch is released.
local function enableGroundLogBatchAfter(harvestBatchId, delaySeconds)
	if not isValidUid(harvestBatchId) then return false end
	task.delay(delaySeconds, function()
		local worldDropFolder = Workspace:FindFirstChild("WorldLogDrops")
		if not worldDropFolder or not worldDropFolder:IsA("Folder") then
			debugGroundPickup("BATCH_ENABLE_FAILED", nil, harvestBatchId, "reason=WorldLogDrops-missing")
			return
		end
		local matchedCount = 0
		local enabledCount = 0
		for bundle, drop in pairs(activeGroundDrops) do
			if drop and bundle.Parent == worldDropFolder then
				for uid, entry in pairs(drop.LogRecordsByUid) do
					if entry.HarvestBatchId == harvestBatchId then
						matchedCount += 1
						if entry.State == "Fresh"
							and entry.PickupEnabled == false
							and isActiveGroundDropEntry(bundle, drop, uid, entry) then
							-- Let the authored trunk breakup finish before replacing the
							-- harvested segment with its standardized physical log.
							-- Preserve the same UID, entry and reservation; no new reward.
							if entry.Model:GetAttribute("PhysicalLogDimensions") ~= true then
								local oldModel = entry.Model
								local oldPivot = oldModel:GetPivot()
								local newModel, handle = createLogVisualModel(
									"DroppedLog", entry.LogRecord, 1, false, true)
								local right = oldPivot.RightVector
								local direction = Vector3.new(right.X, 0, right.Z)
								if direction.Magnitude < 0.001 then direction = Vector3.xAxis end
								direction = direction.Unit
								local p = oldPivot.Position
								local cf = CFrame.fromMatrix(Vector3.new(p.X,
									getGroundHeight(p) + handle.Size.Y * 0.5 + 0.08, p.Z),
									direction, Vector3.yAxis, direction:Cross(Vector3.yAxis))
								for name, value in pairs(oldModel:GetAttributes()) do
									newModel:SetAttribute(name, value)
								end
								newModel:SetAttribute(STANDARD_GROUND_VISUAL_ATTRIBUTE, false)
								newModel:SetAttribute("PhysicalLogDimensions", true)
								newModel:PivotTo(cf)
								newModel.Parent = bundle
								entry.Model = newModel
								entry.GroundCFrame = cf
								entry.StandardGroundVisual = false
								oldModel:Destroy()
							end
							entry.PickupEnabled = true
							entry.Model:SetAttribute("PickupEnabled", true)
							enabledCount += 1
							debugGroundPickup("PICKUP_ENABLED", entry, uid, "batch=" .. harvestBatchId)
						elseif entry.PickupEnabled ~= true then
							debugGroundPickup("PICKUP_ENABLE_SKIPPED", entry, uid, "batch=" .. harvestBatchId)
						end
					end
				end
			end
		end
		if matchedCount == 0 then
			debugGroundPickup("BATCH_HAS_NO_REGISTERED_LOGS", nil, harvestBatchId)
		elseif enabledCount == 0 then
			debugGroundPickup("BATCH_ENABLED_NONE", nil, harvestBatchId, "matched=" .. matchedCount)
		end
	end)
	return true
end

function LogService.EnableGroundLogBatch(harvestBatchId)
	return enableGroundLogBatchAfter(harvestBatchId, GROUND_LOG_READABLE_PAUSE)
end

-- Standard reveal-mode drops animate independently of authored sections.
-- Keep them disabled until that reveal completes and the readable pause elapses.
function LogService.EnableGroundLogBatchAfterStandardReveal(harvestBatchId)
	return enableGroundLogBatchAfter(harvestBatchId, GROUND_LOG_REVEAL_DURATION + GROUND_LOG_READABLE_PAUSE)
end

local function tryPickupGroundLog(player, bundle, uid, visualModel)
	local drop = activeGroundDrops[bundle]
	local entry = drop and drop.LogRecordsByUid[uid]
	local model = entry and entry.Model
	local handle = model and model.PrimaryPart
	local groundDropFolder = Workspace:FindFirstChild("WorldLogDrops")
	if not drop or not entry or model ~= visualModel or not groundDropFolder or bundle.Parent ~= groundDropFolder
		or model.Parent ~= bundle or not handle
		or type(entry.LogRecord) ~= "table" or entry.LogRecord.ItemType ~= "Log" or entry.LogRecord.UID ~= uid
		or model:GetAttribute("UID") ~= uid
		or model:GetAttribute("OwnerUserId") ~= player.UserId
		or model:GetAttribute("SpeciesId") ~= entry.LogRecord.SpeciesId
		or model:GetAttribute("GroundLogState") ~= entry.State
		or entry.Bundle ~= bundle or entry.Drop ~= drop
		then
		return rejectPickup(player, uid, "invalid registry/model mismatch")
	end
	if entry.State ~= "Fresh" and entry.State ~= "Piled" then
		return rejectPickup(player, uid, "not pickup eligible state")
	end
	if entry.PickupEnabled ~= true or model:GetAttribute("PickupEnabled") ~= true then
		return rejectPickup(player, uid, "pickup disabled")
	end
	if player.UserId ~= drop.OwnerUserId or entry.OwnerUserId ~= player.UserId then
		return rejectPickup(player, uid, "wrong owner")
	end
	if os.clock() > entry.ReservedUntil then
		return rejectPickup(player, uid, "expired reservation")
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root then
		return rejectPickup(player, uid, "dead/missing character")
	end
	local distance = getDistanceToModelBounds(root.Position, model)
	if distance > MAX_PICKUP_DISTANCE then
		return rejectPickup(player, uid, string.format("too far distance=%.2f", distance))
	end

	local data = getPlayerData(player)
	if not data then return rejectPickup(player, uid, "profile unavailable") end
	local primaryCapacityKg = getRecordCapacityKg(entry.LogRecord)
	if not primaryCapacityKg then
		return rejectPickup(player, uid, "unknown material capacity")
	end
	if findLog(data, uid) or findStoredLog(data, uid) then
		return rejectPickup(player, uid, "duplicate UID already owned")
	end
	if not consumeRemoteBudget(player, "Pickup") then
		return rejectPickup(player, uid, "rate limited")
	end
	-- A protected log is collected directly into persistent storage and never
	-- joins the bag/cargo renderer. A full storage never auto-sells the log.
	local keep = LogStorageRules.ShouldStore(entry.LogRecord, data.AutoKeep)
	if keep and #data.StoredLogs < MAX_STORED_LOGS then
		if pickupHomingsByUid[uid] then return rejectPickup(player, uid, "already homing") end
		if entry.State == "Piled" then
			local ownerPiles = pilesByPlayer[player.UserId]
			local actualPile = ownerPiles and ownerPiles[entry.PileId]
			if not actualPile or actualPile.SpeciesId ~= entry.LogRecord.SpeciesId
				or actualPile.ItemsByUid[uid] ~= entry or actualPile.Slots[entry.PileSlot] ~= entry then
				return rejectPickup(player, uid, "invalid protected pile membership")
			end
			unregisterPileMembership(player.UserId, uid, entry)
		elseif entry.PileId ~= nil or entry.PileSlot ~= nil then
			return rejectPickup(player, uid, "fresh protected log with pile metadata")
		end
		cancelGroundDropReveal(entry)
		local sourceCFrame = model:GetPivot()
		drop.LogRecordsByUid[uid] = nil
		drop.Count -= 1
		entry.PickupEnabled = false
		entry.State = "Stored"
		entry.LogRecord.Locked = false
		table.insert(data.StoredLogs, entry.LogRecord)
		require(game.ServerScriptService.LifetimeStatsRules).RecordLog(data,entry.LogRecord.SizeScale)
		if drop.Count <= 0 then clearGroundDropBundle(bundle, drop) end
		LogService.NotifyState(player)
		LogProcessingFXRE:FireAllClients({
			Mode = "StoragePickup", OwnerUserId = player.UserId,
			SourceCFrame = sourceCFrame, SpeciesId = entry.LogRecord.SpeciesId,
		})
		model:Destroy()
		return true
	end
	-- Fail-safe when protected storage is full: any carried fallback stays
	-- locked, never included in bulk processor sales.
	if keep then
		entry.LogRecord.Locked = true
		LogProcessingFXRE:FireClient(player, {
			Mode = "StorageNotice",
			Message = "PROTECTED STORAGE FULL — CLEAR SPACE. THIS LOG WILL NOT AUTO-SELL.",
		})
	end
	if logCount(data) >= MAX_OWNED_LOGS and entry.State == "Piled" then
		refreshPiledLogPickupEligibility(player, data)
		return rejectPickup(player, uid, "physical item limit")
	end
	local capacityMetrics = calculateCapacityMetrics(data)
	if capacityMetrics.HasUnknownMaterial then
		return rejectPickup(player, uid, "unknown material blocks capacity calculation")
	end

	local primaryState = entry.State
	local pile
	if primaryState == "Piled" then
		local ownerPiles = pilesByPlayer[player.UserId]
		pile = ownerPiles and ownerPiles[entry.PileId]
		if not pile or pile.SpeciesId ~= entry.LogRecord.SpeciesId
			or pile.ItemsByUid[uid] ~= entry or pile.Slots[entry.PileSlot] ~= entry then
			return rejectPickup(player, uid, "invalid pile membership")
		end
	elseif entry.PileId ~= nil or entry.PileSlot ~= nil then
		return rejectPickup(player, uid, "fresh log has pile metadata")
	end
	local availableHomingSlots = MAX_HOMING_PICKUPS_PER_PLAYER - countPlayerHomingPickups(player)
	if availableHomingSlots <= 0 then
		return rejectPickup(player, uid, "homing registry limit")
	end

	-- The client nominates only the first registered model. Fresh batches are
	-- resolved from the same harvest; a piled request only batches members of
	-- that server-owned pile. No client can nominate additional UIDs or amounts.
	local nearby = {}
	for candidateUid, candidateEntry in pairs(drop.LogRecordsByUid) do
		local candidateModel = candidateEntry and candidateEntry.Model
		local candidateHandle = candidateModel and candidateModel.PrimaryPart
		local candidateLogRecord = candidateEntry and candidateEntry.LogRecord
		local candidateCapacityKg = getRecordCapacityKg(candidateLogRecord)
		local sameGroup = if primaryState == "Fresh"
			then candidateEntry.HarvestBatchId == entry.HarvestBatchId
			else candidateEntry.PileId == entry.PileId
		local candidatePileMember = primaryState ~= "Piled"
			or (pile.ItemsByUid[candidateUid] == candidateEntry
				and pile.Slots[candidateEntry.PileSlot] == candidateEntry)
		if candidateUid ~= uid
			and type(candidateLogRecord) == "table"
			and candidateLogRecord.ItemType == "Log"
			and candidateLogRecord.UID == candidateUid
			and candidateEntry.State == primaryState
			and candidateEntry.OwnerUserId == player.UserId
			and candidateEntry.Bundle == bundle
			and candidateEntry.Drop == drop
			and sameGroup
			and candidatePileMember
			and candidateEntry.PickupEnabled == true
			and candidateModel
			and candidateModel.Parent == bundle
			and candidateModel:GetAttribute("UID") == candidateUid
			and candidateModel:GetAttribute("OwnerUserId") == player.UserId
			and candidateModel:GetAttribute("SpeciesId") == candidateLogRecord.SpeciesId
			and candidateModel:GetAttribute("GroundLogState") == primaryState
			and candidateModel:GetAttribute("PickupEnabled") == true
			and candidateHandle
			and candidateCapacityKg
			and os.clock() <= candidateEntry.ReservedUntil
			and getDistanceToModelBounds(root.Position, candidateModel) <= MAX_PICKUP_DISTANCE
			and not findLog(data, candidateUid)
			and not findStoredLog(data, candidateUid)
			and not LogStorageRules.ShouldStore(candidateLogRecord, data.AutoKeep) then
			local candidateDistance = getDistanceToModelBounds(root.Position, candidateModel)
			table.insert(nearby, {
				UID = candidateUid,
				Entry = candidateEntry,
				Model = candidateModel,
				CapacityKg = candidateCapacityKg,
				Distance = candidateDistance,
			})
		end
	end
	table.sort(nearby, function(left, right)
		if math.abs(left.Distance - right.Distance) <= 0.001 then
			return left.UID < right.UID
		end
		return left.Distance < right.Distance
	end)

	local claims = {
		{
			UID = uid,
			Entry = entry,
			Model = model,
			State = primaryState,
			CapacityKg = primaryCapacityKg,
			StartCFrame = model:GetPivot(),
			OwnerUserId = player.UserId,
		},
	}
	local overflowCandidates = {}
	local remainingKg = capacityMetrics.RemainingKg
	local maximumInventoryAdds = math.max(0, MAX_OWNED_LOGS - logCount(data))
	local maximumSelectedLogs = math.min(MAX_PICKUP_BATCH, availableHomingSlots)
	local processedCount = 1
	if maximumInventoryAdds > 0
		and primaryCapacityKg <= remainingKg + CAPACITY_TOLERANCE_KG then
		remainingKg = math.max(0, remainingKg - primaryCapacityKg)
	elseif primaryState == "Fresh" then
		table.insert(overflowCandidates, claims[1])
		claims = {}
	else
		refreshPiledLogPickupEligibility(player, data)
		return rejectPickup(player, uid, "insufficient kg capacity for piled log")
	end

	for _, candidate in ipairs(nearby) do
		if processedCount >= maximumSelectedLogs then break end
		processedCount += 1
		local candidateClaim = {
			UID = candidate.UID,
			Entry = candidate.Entry,
			Model = candidate.Model,
			State = primaryState,
			CapacityKg = candidate.CapacityKg,
			StartCFrame = candidate.Model:GetPivot(),
			OwnerUserId = player.UserId,
		}
		if #claims < maximumInventoryAdds
			and candidate.CapacityKg <= remainingKg + CAPACITY_TOLERANCE_KG then
			table.insert(claims, {
				UID = candidateClaim.UID,
				Entry = candidateClaim.Entry,
				Model = candidateClaim.Model,
				State = candidateClaim.State,
				CapacityKg = candidateClaim.CapacityKg,
				StartCFrame = candidateClaim.StartCFrame,
				OwnerUserId = candidateClaim.OwnerUserId,
			})
			remainingKg = math.max(0, remainingKg - candidate.CapacityKg)
		elseif primaryState == "Fresh" then
			table.insert(overflowCandidates, candidateClaim)
		end
	end

	local now = os.clock()
	local overflowClaims = {}
	for _, overflow in ipairs(overflowCandidates) do
		capturePickupAppearance(overflow)
		if beginOverflowHoming(player, overflow, now) then
			table.insert(overflowClaims, overflow)
		end
	end
	if #claims == 0 and #overflowClaims == 0 then
		if primaryState == "Piled" then
			refreshPiledLogPickupEligibility(player, data)
		end
		return rejectPickup(player, uid, "no eligible log fits or can overflow")
	end

	-- Atomically claim every selected UID before any visual delay or profile
	-- mutation. Repeated remotes cannot award or animate the same record twice.
	local pendingUids = pendingCarryArrivalUids[player]
	if #claims > 0 and not pendingUids then
		pendingUids = {}
		pendingCarryArrivalUids[player] = pendingUids
	end
	LogCarryVisualService.PrunePickupAppearances(player,data.Logs)
	for _, claim in ipairs(claims) do
		capturePickupAppearance(claim)
		LogCarryVisualService.RememberPickupAppearance(player,claim.UID,claim.HarvestedAppearance)
		drop.LogRecordsByUid[claim.UID] = nil
		drop.Count -= 1
		if claim.State == "Piled" then
			unregisterPileMembership(player.UserId, claim.UID, claim.Entry)
		end
		pendingUids[claim.UID] = true
		table.insert(data.Logs, claim.Entry.LogRecord)
		require(game.ServerScriptService.LifetimeStatsRules).RecordLog(data,claim.Entry.LogRecord.SizeScale)
		claim.Homing = beginCarryHoming(player, claim, now)
		debugGroundPickup("PICKUP_ACCEPTED", claim.Entry, claim.UID, "mode=Carry")
	end
	for _, overflow in ipairs(overflowClaims) do
		debugGroundPickup("PICKUP_ACCEPTED", overflow.Entry, overflow.UID, "mode=Overflow")
	end

	if drop.Count <= 0 then
		clearGroundDropBundle(bundle, drop)
	end
	LogService.NotifyState(player)
	for _, claim in ipairs(claims) do
		broadcastPickupFx(makePickupHomingPayload(claim, "Carry"))
		claim.Model:Destroy()
	end
	for _, overflow in ipairs(overflowClaims) do
		broadcastPickupFx(makePickupHomingPayload(overflow, "Overflow"))
	end
	return true
end

local function validatePreparedGroundLogVisuals(preparedVisuals, expectedCount)
	if preparedVisuals == nil then return true end
	if getDenseArrayLength(preparedVisuals) ~= expectedCount then return false end

	local seen = {}
	for _, visual in ipairs(preparedVisuals) do
		if typeof(visual) ~= "Instance" or not visual:IsA("Model") or seen[visual] then
			return false
		end
		seen[visual] = true

		local ancestor = visual.Parent
		while ancestor do
			if activeGroundDrops[ancestor] then return false end
			ancestor = ancestor.Parent
		end

		for priorVisual in pairs(seen) do
			if priorVisual ~= visual
				and (visual:IsDescendantOf(priorVisual) or priorVisual:IsDescendantOf(visual)) then
				return false
			end
		end

		local hasBasePart = false
		for _, descendant in ipairs(visual:GetDescendants()) do
			if descendant:IsA("BasePart") then
				hasBasePart = true
				break
			end
		end
		if not hasBasePart then return false end
	end
	return true
end

local function spawnGroundDrops(logRecords, ownerUserId, fallPlacement, harvestBatchId, firstIndex, batchCount, revealMode, preparedVisuals)
	if #logRecords == 0 then return true end
	if not canSpawnGroundDrops(ownerUserId, #logRecords) then return false end
	if not validatePreparedGroundLogVisuals(preparedVisuals, #logRecords) then return false end

	local bundle, drop = getPendingGroundDrop(ownerUserId)
	if not bundle then
		bundle = Instance.new("Folder")
		bundle.Name = "OwnerGroundLogDrops"
		bundle:SetAttribute("OwnerUserId", ownerUserId)
		bundle.Parent = getGroundDropFolder()
		drop = {
			OwnerUserId = ownerUserId,
			LogRecordsByUid = {},
			Count = 0,
		}
		activeGroundDrops[bundle] = drop
		pendingGroundDropByUserId[ownerUserId] = bundle
	end

	local reveals = {}
	for index, logRecord in ipairs(logRecords) do
		local model = preparedVisuals and preparedVisuals[index] or nil
		local isPreparedVisual = model ~= nil
		local hiddenUntilReveal = revealMode == true and model == nil
		local pickupEnabled = revealMode ~= true and model == nil
		local revealTransparencyByPart
		local groundCFrame
		if model then
			-- Adopt the visible breakup segment itself. It is already at the intended
			-- final footprint; registering it avoids a second model appearing over it.
			if not model.PrimaryPart then
				model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
			end
			groundCFrame = model:GetPivot()
			model.Name = "DroppedLog"
		else
			local handle
			model, handle, revealTransparencyByPart = createLogVisualModel(
				"DroppedLog",
				logRecord,
				GROUND_DROP_VISUAL_SCALE,
				hiddenUntilReveal,
				true
			)
			local revealIndex = (firstIndex or 1) + index - 1
			local revealCount = batchCount or #logRecords
			local landingPosition = getFallPathPosition(fallPlacement, revealIndex, revealCount)
			groundCFrame = CFrame.fromMatrix(
				Vector3.new(
					landingPosition.X,
					getGroundHeight(landingPosition) + handle.Size.Y * 0.5 + 0.08,
					landingPosition.Z
				),
				-- Log geometry's long local X axis follows the fallen trunk, not its
				-- crosswise perpendicular. Drops remain flat on the ground.
				fallPlacement.Direction,
				Vector3.yAxis,
				fallPlacement.Direction:Cross(Vector3.yAxis)
			)
		end
		-- Start at the final footprint position. The reveal animation adds only a
		-- vertical pop, so logs settle in place along the trunk without flying sideways.
		local startPosition = groundCFrame.Position
		if not isPreparedVisual then
			model:PivotTo(groundCFrame)
		end
		model:SetAttribute("UID", logRecord.UID)
		model:SetAttribute("ItemType", "Log")
		model:SetAttribute("SpeciesId", logRecord.SpeciesId)
		model:SetAttribute("OwnerUserId", ownerUserId)
		model:SetAttribute("OwnerReservationSeconds", OWNER_RESERVATION_SECONDS)
		model:SetAttribute("HarvestBatchId", harvestBatchId)
		model:SetAttribute("GroundLogState", "Fresh")
		model:SetAttribute("PileId", nil)
		model:SetAttribute("PileSlot", nil)
		model:SetAttribute("PickupEnabled", pickupEnabled)
		model.Parent = bundle

		local createdAt = os.clock()
		local entry = {
			LogRecord = logRecord,
			Model = model,
			Bundle = bundle,
			Drop = drop,
			OwnerUserId = ownerUserId,
			HarvestBatchId = harvestBatchId,
			ReservedUntil = createdAt + OWNER_RESERVATION_SECONDS,
			ExpiresAt = createdAt + GROUND_LOG_LIFETIME_SECONDS,
			State = "Fresh",
			StandardGroundVisual = false, -- fresh physical drops are distinct from compressed overflow models
			PileId = nil,
			PileSlot = nil,
			GroundCFrame = groundCFrame,
			PickupEnabled = pickupEnabled,
			RevealPartTransparencies = if hiddenUntilReveal then revealTransparencyByPart else nil,
		}
		drop.LogRecordsByUid[logRecord.UID] = entry
		drop.Count += 1
		debugGroundPickup(
			"REGISTERED",
			entry,
			logRecord.UID,
			string.format(
				"owner=%d batch=%s model=%s primary=%s",
				ownerUserId,
				tostring(harvestBatchId),
				model.Name,
				tostring(model.PrimaryPart ~= nil)
			)
		)
		if hiddenUntilReveal then
			local reveal = {
				Bundle = bundle,
				Drop = drop,
				UID = logRecord.UID,
				Entry = entry,
				Model = model,
				StartPosition = startPosition,
				FinalCFrame = groundCFrame,
			}
			entry.ActiveGroundLogReveal = reveal
			table.insert(reveals, reveal)
		end

		scheduleGroundDropExpiry(bundle, logRecord.UID, entry)
	end
	if revealMode == true then
		task.spawn(animateGroundDropReveal, reveals)
	end
	return true
end

local function createLogRecord(tree)
	return {
		UID = HttpService:GenerateGUID(false),
		ItemType = "Log",
		SpeciesId = tree.SpeciesId,
		Mutations = copyMutations(tree.Mutations),
		SizeScale = LogStorageRules.SizeScale(tree),
		Locked = false,
		CreatedAt = os.time(),
	}
end

function LogService.GetTreeLogYieldCount(tree)
	local configuredYield = tree and tree.LogYield
	if configuredYield ~= nil then
		if not isFinitePositive(configuredYield) or configuredYield % 1 ~= 0
			or configuredYield > MAX_HARVEST_LOGS then
			return nil
		end
		return configuredYield
	end
	local sizeScale = tree and tree.SizeScale
	if not isFinitePositive(sizeScale) then return nil end

	-- These thresholds match the server-owned rollTreeScale bands: small trees
	-- yield one log, ordinary trees two, and the largest trees three.
	if sizeScale < 0.7 then
		return 1
	elseif sizeScale < 1.3 then
		return 2
	end
	return MAX_STANDARD_TREE_LOGS
end

function LogService.CaptureTreeLogAward(tree, contributions, fallRotation)
	if not tree or tree.YieldsLog ~= true or not getMaterialDefinition(tree.SpeciesId) then return nil end

	local contributionSnapshot = {}
	for userId, contribution in pairs(contributions or {}) do
		if type(contribution) == "table" then
			contributionSnapshot[userId] = {
				Player = contribution.Player,
				Damage = contribution.Damage,
			}
		end
	end

	-- Snapshot the extra-log roll once at death, not during visual retries.
	local baseCount=LogService.GetTreeLogYieldCount(tree)
	if not baseCount then return nil end
	local winner=LogService.GetTreeAwardWinner(contributionSnapshot)
	local data=winner and getPlayerData(winner)
	local extra=0
	if data then
		extra=Passives.RollExtraLogs(Passives.ForPlayer(winner,data,os.time()).ExtraLogs,extraLogRng)
	end
	local rewardCount=math.min(MAX_HARVEST_LOGS,baseCount+extra)
	return {
		YieldsLog = tree.YieldsLog,
		BaseLogYield = baseCount,
		SpeciesId = tree.SpeciesId,
		LogYield = rewardCount,
		SizeScale = tree.SizeScale,
		-- A wild tree's logs inherit the same server-owned mutation visible
		-- on the tree. Sapling discovery remains an independent rare reward;
		-- the Grove supplies renewable wood from planted mutations.
		Mutations = copyMutations(tree.Mutations),
		Contributions = contributionSnapshot,
		FallPlacement = getFallPlacement(tree, fallRotation),
	}
end

-- Shared authoritative wild-tree reward winner selection. Sapling discovery
-- uses this exact rule so it cannot diverge from normal log ownership.
function LogService.GetTreeAwardWinner(contributions)
	local winner
	local winnerUserId
	local winnerDamage = -1
	for userId, contribution in pairs(contributions or {}) do
		local player = Players:GetPlayerByUserId(userId)
		if player and contribution.Player == player and isFinitePositive(contribution.Damage)
			and (contribution.Damage > winnerDamage
				or (contribution.Damage == winnerDamage and (not winnerUserId or userId < winnerUserId))) then
			winner = player
			winnerUserId = userId
			winnerDamage = contribution.Damage
		end
	end
	return winner
end

-- options.PreparedVisuals may provide one pre-positioned Model per yielded log,
-- in reward order. LogService adopts those instances as the authoritative UID
-- visuals and keeps pickup disabled. After a caller's breakup animation ends,
-- it should release the returned batch id with EnableGroundLogBatch.
function LogService.AwardTreeLog(awardSnapshot, options)
	local revealMode = type(options) == "table" and options.Reveal == true
	local preparedVisuals = if type(options) == "table" then options.PreparedVisuals else nil
	local harvestBatchId = HttpService:GenerateGUID(false)
	local speciesId = type(awardSnapshot) == "table" and awardSnapshot.SpeciesId or nil
	if type(harvestBatchId) ~= "string" or #harvestBatchId == 0 then
		debugMissingGroundReward(speciesId, "batch-id-generation-failed")
		return false
	end
	if type(awardSnapshot) ~= "table" or awardSnapshot.YieldsLog ~= true then
		debugMissingGroundReward(speciesId, "invalid-award-snapshot")
		return false
	end
	if type(awardSnapshot.SpeciesId) ~= "string" or not getMaterialDefinition(awardSnapshot.SpeciesId) then
		debugMissingGroundReward(speciesId, "unknown-species")
		return false
	end
	local rewardCount = LogService.GetTreeLogYieldCount(awardSnapshot)
	if not rewardCount or rewardCount > MAX_HARVEST_LOGS then
		debugMissingGroundReward(speciesId, "invalid-yield-count")
		return false
	end
	if not validatePreparedGroundLogVisuals(preparedVisuals, rewardCount) then
		debugMissingGroundReward(speciesId, "invalid-prepared-visuals")
		return false
	end

	local winner = LogService.GetTreeAwardWinner(awardSnapshot.Contributions)
	if not winner then
		debugMissingGroundReward(speciesId, "no-valid-award-winner")
		return false
	end

	local data = getPlayerData(winner)
	if not data then
		debugMissingGroundReward(speciesId, "winner-profile-unavailable")
		return false
	end
	local logRecords = {}
	for index = 1, rewardCount do
		table.insert(logRecords, createLogRecord({ SpeciesId = awardSnapshot.SpeciesId, SizeScale = awardSnapshot.SizeScale, Mutations = awardSnapshot.Mutations }))
	end

	local fallPlacement = awardSnapshot.FallPlacement
	if type(fallPlacement) ~= "table" then
		debugMissingGroundReward(speciesId, "fall-placement-unavailable")
		return false
	end

	-- Every tree reward remains a physical, owner-reserved drop until the winner
	-- approaches it. Preflight the bounded registry so a harvest is never partial.
	if not canSpawnGroundDrops(winner.UserId, #logRecords) then
		debugMissingGroundReward(speciesId, "ground-drop-capacity-exhausted")
		return false
	end
	if not spawnGroundDrops(
		logRecords,
		winner.UserId,
		fallPlacement,
		harvestBatchId,
		1,
		rewardCount,
		revealMode,
		preparedVisuals
	) then
		debugMissingGroundReward(speciesId, "ground-drop-registration-failed")
		return false
	end

	-- The unique batch id is also the narrow handle used by the delayed pickup
	-- release API. Returning it prevents a caller from releasing another tree's
	-- drops when several trees are falling in parallel.
	return harvestBatchId
end

LogService.DEFAULT_CAPACITY_KG = DEFAULT_CAPACITY_KG
LogService.MAX_CAPACITY_KG = MAX_CAPACITY_KG
LogService.MAX_OWNED_LOGS = MAX_OWNED_LOGS
LogService.MAX_STORED_LOGS = MAX_STORED_LOGS
LogService.MAX_PICKUP_BATCH = MAX_PICKUP_BATCH
LogService.MAX_GROUND_LOG_DROPS_PER_PLAYER = MAX_GROUND_LOG_DROPS_PER_PLAYER
LogService.CAPACITY_TIERS_KG = AxeShopCatalog.CAPACITY_TIERS_KG

GetLogsDataRF.OnServerInvoke = function(player, ...)
	if select("#", ...) ~= 0 then return nil end
	return makeClientSnapshot(player)
end

GetSellSummaryRF.OnServerInvoke = function(player, ...)
	if select("#", ...) ~= 0 then return nil end
	return makeSellSummary(player)
end

SellUnlockedLogsRE.OnServerEvent:Connect(function(player, ...)
	if select("#", ...) ~= 0 or not consumeRemoteBudget(player, "Sell") then return end
	if not LogService.CanSellAtBase(player) then return end
	local data = getPlayerData(player)
	if not data then return end

	local remaining, sold = {}, {}
	local total = 0
	local pending = pendingCarryArrivalUids[player]
	for _, record in ipairs(data.Logs) do
		local value = getLogValue(record)
		if value and record.Locked ~= true and not (pending and pending[record.UID]) then
			total += value
			table.insert(sold, { SpeciesId = record.SpeciesId, SizeScale = LogStorageRules.SizeScale(record) })
		else
			table.insert(remaining, record)
		end
	end
	if #sold == 0 or total <= 0 then return end

	-- Commit ownership and coins before any client-only cosmetic animation.
	data.Logs = remaining
	EconomyManager.Add(player, "Coins", Passives.SaleValue(player,data,total,os.time()))
	require(game.ServerScriptService.LifetimeStatsRules).RecordSale(data,#sold)
	LogService.NotifyState(player)
	local displaySold = {}
	for index = 1, math.min(#sold, 20) do
		displaySold[index] = sold[index]
	end
	-- The public visual is limited to 20 cosmetic logs. Coin payout and
	-- inventory ownership remain private, authoritative server mutations.
	LogProcessingFXRE:FireAllClients({
		Mode = "ProcessSale", OwnerUserId = player.UserId,
		Sold = displaySold, SoldCount = #sold,
	})
end)

-- The result is a server-owned UI notice, never a client-authored
-- achievement or resource event.
local function storageNotice(player, message)
	LogProcessingFXRE:FireClient(player, { Mode = "StorageNotice", Message = message })
end

-- Explicit, per-UID manual transfer. No client-supplied item records or
-- weights are trusted. Bag capacity is validated before removing from storage.
TransferLogRE.OnServerEvent:Connect(function(player, uid, destination, ...)
	if select("#", ...) ~= 0 or not consumeRemoteBudget(player, "Transfer") then return end
	if not isValidUid(uid) or (destination ~= "Bag" and destination ~= "Storage") then return end
	local data = getPlayerData(player)
	if not data then return end
	if destination == "Storage" then
		if #data.StoredLogs >= MAX_STORED_LOGS then
			storageNotice(player, "SAVED STORAGE FULL — MOVE OR USE SOME LOGS FIRST.")
			return
		end
		local record, index = findLog(data, uid)
		if not record or (pendingCarryArrivalUids[player] and pendingCarryArrivalUids[player][uid])
			or findStoredLog(data, uid) then return end
		table.remove(data.Logs, index)
		record.Locked = false
		table.insert(data.StoredLogs, record)
	else
		if #data.Logs >= MAX_OWNED_LOGS then
			storageNotice(player, "BAG ITEM LIMIT REACHED.")
			return
		end
		local record, index = findStoredLog(data, uid)
		if not record or findLog(data, uid) then return end
		local cost = getRecordCapacityKg(record)
		local metrics = calculateCapacityMetrics(data)
		if not cost or metrics.HasUnknownMaterial
			or cost > metrics.RemainingKg + CAPACITY_TOLERANCE_KG then
			storageNotice(player, "NOT ENOUGH SPACE IN CARRY BAG.")
			return
		end
		table.remove(data.StoredLogs, index)
		record.Locked = false
		table.insert(data.Logs, record)
	end
	LogService.NotifyState(player)
end)

UpdateAutoKeepRE.OnServerEvent:Connect(function(player, mutations, oversized, threshold, ...)
	if select("#", ...) ~= 0 or not consumeRemoteBudget(player, "AutoKeep") then return end
	if type(mutations) ~= "boolean" or type(oversized) ~= "boolean"
		or type(threshold) ~= "number" or threshold ~= threshold
		or math.abs(threshold) == math.huge
		or threshold < LogStorageRules.MIN_THRESHOLD
		or threshold > LogStorageRules.MAX_THRESHOLD then return end
	local data = getPlayerData(player)
	if not data then return end
	data.AutoKeep = {
		Mutations = mutations,
		Oversized = oversized,
		SizeThreshold = math.floor(threshold * 10 + 0.5) / 10,
	}
	LogService.NotifyState(player)
end)

SetLogLockedRE.OnServerEvent:Connect(function(player, uid, locked, ...)
	if select("#", ...) ~= 0 or not consumeRemoteBudget(player, "Lock") then return end
	if not isValidUid(uid) or type(locked) ~= "boolean" then return end
	local data = getPlayerData(player)
	if not data then return end
	local logRecord = findLog(data, uid)
	if not logRecord then return end
	logRecord.Locked = locked
	LogService.NotifyState(player)
end)

PickupGroundLogRE.OnServerEvent:Connect(function(player, visualModel, uid, ...)
	if select("#", ...) ~= 0 or typeof(visualModel) ~= "Instance"
		or not visualModel:IsA("Model") or not isValidUid(uid) then
		debugPickupRejection(player, uid, "invalid registry/model mismatch")
		return
	end

	local bundle = visualModel.Parent
	if not bundle or not bundle:IsA("Folder") then
		debugPickupRejection(player, uid, "invalid registry/model mismatch")
		return
	end
	tryPickupGroundLog(player, bundle, uid, visualModel)
end)

profileLoaded.Event:Connect(function(player)
	getPlayerData(player)
	LogService.NotifyState(player)
end)

Players.PlayerRemoving:Connect(function(player)
	local leavingHomings = {}
	for _, pickup in pairs(pickupHomingsByUid) do
		if pickup.Player == player then
			table.insert(leavingHomings, pickup)
		end
	end
	for _, pickup in ipairs(leavingHomings) do
		cancelPickupHoming(pickup, "player-left", true)
	end
	-- Keep owner-reserved ground UIDs in their registry. Fresh and recovered
	-- homing entries retain per-log expiry; established piles keep their own
	-- generation-safe pile deadline while a quick rejoin remains possible.
	remoteBudgetByPlayer[player] = nil
	pendingCarryArrivalUids[player] = nil
	deferredCarryRecords[player] = nil
end)

return LogService
