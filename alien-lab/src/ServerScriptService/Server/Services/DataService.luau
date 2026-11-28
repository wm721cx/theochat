--!nonstrict
-- Player data: DataStore persistence with a simple session lock, autosave, and
-- server-authoritative currency/XP helpers. Falls back to in-memory data (with a
-- warning) when DataStores are unavailable, e.g. Studio without API access.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LabConfig = require(Shared.LabConfig)
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)

local DataService = {}
DataService.Name = "DataService"

local STORE_NAME = "AlienLab_Player_v1"
local AUTOSAVE_INTERVAL = 120
local LOCK_TIMEOUT = 1800

local TEMPLATE = {
	version = 1,
	credits = Config.StartingCredits,
	xp = 0,
	level = 1,
	stats = {
		arrests = 0,
		escapes = 0,
		captures = 0,
		experiments = 0,
		deliveries = 0,
		safe = 0,
		secrets = 0,
		missions = 0,
		breakouts = 0,
	},
	forms = { Basic = true },
	currentForm = "Basic",
	skin = "",
	weapons = {}, -- earned weapon ids -> true
	missions = { completed = {}, active = nil },
	secrets = {}, -- secretId -> true
	clues = {}, -- clueId -> true
	lab = {
		level = 1,
		xp = 0,
		activeSlot = 1,
		slots = { { items = {} } },
		permissions = {}, -- userId(string) -> true
		nextUid = 1,
	},
	settings = { music = true, sfx = true, lowGfx = false },
	tutorial = {}, -- teamKey -> true
	playTime = 0,
	lastTeam = "",
}

local store = nil
local useMemory = false
local profiles = {} -- [Player] = data
local loaded = {} -- [Player] = true once ready
local waiting = {} -- [Player] = {threads}
local dirty = {}

local services

local function warnMemory(reason)
	if not useMemory then
		useMemory = true
		warn("[DataService] DataStores unavailable (" .. tostring(reason) .. "). Using in-memory data; progress will NOT persist. Enable 'Studio Access to API Services' to test saving.")
	end
end

local function key(userId)
	return "Player_" .. tostring(userId)
end

local function retry(fn, attempts)
	local lastErr
	for i = 1, attempts or 4 do
		local ok, a, b = pcall(fn)
		if ok then
			return true, a, b
		end
		lastErr = a
		task.wait(1.5 * i)
	end
	return false, lastErr
end

local function loadData(player)
	if useMemory or not store then
		return Util.DeepCopy(TEMPLATE)
	end
	local jobId = game.JobId ~= "" and game.JobId or "studio"
	local result
	local stolen = false
	for attempt = 1, 6 do
		local ok, err = pcall(function()
			store:UpdateAsync(key(player.UserId), function(old)
				old = old or Util.DeepCopy(TEMPLATE)
				local lock = old._lock
				if lock and lock.job ~= jobId and (os.time() - (lock.time or 0)) < LOCK_TIMEOUT and attempt < 6 then
					result = "locked"
					return nil -- cancel write
				end
				if lock and lock.job ~= jobId then
					stolen = true
				end
				old._lock = { job = jobId, time = os.time() }
				result = old
				return old
			end)
		end)
		if not ok then
			if tostring(err):find("API") or tostring(err):find("403") or tostring(err):find("Studio") then
				warnMemory(err)
				return Util.DeepCopy(TEMPLATE)
			end
			warn("[DataService] load error", err)
			result = nil
		end
		if type(result) == "table" then
			break
		end
		if not player.Parent then
			return nil
		end
		task.wait(attempt < 3 and 2 or 5)
	end
	if type(result) ~= "table" then
		return nil
	end
	if stolen then
		warn("[DataService] took over a stale session lock for", player.Name)
	end
	result._lock = nil
	return Util.Reconcile(result, TEMPLATE)
end

local function saveData(player, release)
	local data = profiles[player]
	if not data then
		return true
	end
	if useMemory or not store then
		return true
	end
	local jobId = game.JobId ~= "" and game.JobId or "studio"
	local copy = Util.DeepCopy(data)
	copy._lock = (not release) and { job = jobId, time = os.time() } or nil
	local ok, err = retry(function()
		store:UpdateAsync(key(player.UserId), function(old)
			if old and old._lock and old._lock.job ~= jobId then
				-- Another server owns this profile now; don't clobber it.
				return nil
			end
			return copy
		end)
	end, 3)
	if not ok then
		warn("[DataService] save failed for", player.Name, err)
	end
	return ok
end

-- ---------------------------------------------------------------- public API

function DataService.Get(player)
	return profiles[player]
end

function DataService.IsReady(player)
	return loaded[player] == true
end

function DataService.WaitForData(player, timeout)
	if loaded[player] then
		return profiles[player]
	end
	local thread = coroutine.running()
	waiting[player] = waiting[player] or {}
	table.insert(waiting[player], thread)
	local timer = task.delay(timeout or 60, function()
		if coroutine.status(thread) == "suspended" then
			task.spawn(thread, nil)
		end
	end)
	local result = coroutine.yield()
	task.cancel(timer)
	return result
end

function DataService.MarkDirty(player)
	dirty[player] = true
end

-- Send the client a snapshot (whole profile or listed keys)
function DataService.Sync(player, keys)
	local data = profiles[player]
	if not data or not player.Parent then
		return
	end
	local payload = {}
	if keys then
		for _, k in ipairs(keys) do
			payload[k] = data[k]
		end
	else
		for k, v in pairs(data) do
			payload[k] = v
		end
	end
	Remotes.Get("DataSync"):FireClient(player, payload)
end

local function creditMultiplier(player)
	local mult = 1
	if services and services.ShopService and services.ShopService.HasPass(player, "VIP") then
		mult += require(Shared.GamepassConfig).VipCreditBonus
	end
	return mult
end

function DataService.AddCredits(player, amount, reason)
	local data = profiles[player]
	if not data then
		return 0
	end
	if amount > 0 then
		amount = math.floor(amount * creditMultiplier(player) + 0.5)
	end
	data.credits = math.max(0, data.credits + math.floor(amount))
	player:SetAttribute("Credits", data.credits)
	dirty[player] = true
	DataService.Sync(player, { "credits" })
	return amount
end

function DataService.SpendCredits(player, amount)
	local data = profiles[player]
	if not data or amount < 0 or data.credits < amount then
		return false
	end
	data.credits -= amount
	player:SetAttribute("Credits", data.credits)
	dirty[player] = true
	DataService.Sync(player, { "credits" })
	return true
end

function DataService.AddXp(player, amount)
	local data = profiles[player]
	if not data or amount <= 0 then
		return
	end
	data.xp += math.floor(amount)
	local leveled = false
	while data.xp >= Config.XpForLevel(data.level) do
		data.xp -= Config.XpForLevel(data.level)
		data.level += 1
		leveled = true
	end
	player:SetAttribute("Level", data.level)
	dirty[player] = true
	DataService.Sync(player, { "xp", "level" })
	if leveled then
		Remotes.Get("Notify"):FireClient(player, {
			text = ("LEVEL UP! You are now level %d"):format(data.level),
			color = Config.Palette.Gold,
			kind = "reward",
			duration = 4,
		})
		if services and services.CharacterService then
			services.CharacterService.RefreshNameplate(player)
		end
	end
end

function DataService.AddLabXp(player, amount)
	local data = profiles[player]
	if not data or amount <= 0 then
		return
	end
	local lab = data.lab
	lab.xp += math.floor(amount)
	local leveled = false
	while lab.level < LabConfig.MaxLevel and lab.xp >= LabConfig.XpForLevel(lab.level) do
		lab.xp -= LabConfig.XpForLevel(lab.level)
		lab.level += 1
		leveled = true
	end
	if lab.level >= LabConfig.MaxLevel then
		lab.xp = math.min(lab.xp, LabConfig.XpForLevel(lab.level))
	end
	dirty[player] = true
	DataService.Sync(player, { "lab" })
	if leveled then
		Remotes.Get("Notify"):FireClient(player, {
			text = ("YOUR LAB REACHED LEVEL %d — new items & space unlocked!"):format(lab.level),
			color = Config.Palette.Accent,
			kind = "reward",
			duration = 5,
		})
		if services and services.LabService then
			services.LabService.OnLabLevelChanged(player)
		end
	end
end

-- Grants a reward table {credits, xp, labXp}; returns the actual credits granted.
function DataService.Grant(player, reward, reason)
	if not reward then
		return 0
	end
	local got = 0
	if reward.credits and reward.credits > 0 then
		got = DataService.AddCredits(player, reward.credits, reason)
	end
	if reward.xp then
		DataService.AddXp(player, reward.xp)
	end
	if reward.labXp then
		DataService.AddLabXp(player, reward.labXp)
	end
	return got
end

function DataService.IncStat(player, stat, n)
	local data = profiles[player]
	if not data then
		return
	end
	data.stats[stat] = (data.stats[stat] or 0) + (n or 1)
	dirty[player] = true
	DataService.Sync(player, { "stats" })
	if services and services.TeamService then
		services.TeamService.RefreshTier(player)
	end
end

function DataService.Save(player)
	return saveData(player, false)
end

-- ---------------------------------------------------------------- lifecycle

local function onPlayerAdded(player)
	local data = loadData(player)
	if not player.Parent then
		return
	end
	if not data then
		player:Kick("Your ALIEN LAB data could not be loaded right now. Please rejoin in a minute.")
		return
	end
	profiles[player] = data
	loaded[player] = true
	player:SetAttribute("Credits", data.credits)
	player:SetAttribute("Level", data.level)
	player:SetAttribute("DataReady", true)
	DataService.Sync(player)
	local list = waiting[player]
	waiting[player] = nil
	if list then
		for _, th in ipairs(list) do
			task.spawn(th, data)
		end
	end
end

local function onPlayerRemoving(player)
	if loaded[player] then
		saveData(player, true)
	end
	profiles[player] = nil
	loaded[player] = nil
	dirty[player] = nil
	waiting[player] = nil
end

function DataService.Init(registry)
	services = registry
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warnMemory(result)
	end
end

function DataService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end

	-- playtime + autosave loop
	task.spawn(function()
		local lastSave = os.clock()
		while true do
			task.wait(1)
			for player, data in pairs(profiles) do
				data.playTime += 1
				if data.playTime % Config.Rewards.PlaytimeEvery == 0 then
					DataService.Grant(player, Config.Rewards.Playtime, "playtime")
					Remotes.Get("Notify"):FireClient(player, {
						text = "Playtime bonus! +" .. Config.Rewards.Playtime.credits .. " credits",
						color = Config.Palette.Gold,
						kind = "reward",
					})
				end
			end
			if os.clock() - lastSave >= AUTOSAVE_INTERVAL then
				lastSave = os.clock()
				for player in pairs(dirty) do
					dirty[player] = nil
					task.spawn(saveData, player, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and useMemory then
			return
		end
		local pending = 0
		for player in pairs(profiles) do
			pending += 1
			task.spawn(function()
				saveData(player, true)
				pending -= 1
			end)
		end
		local t = os.clock()
		while pending > 0 and os.clock() - t < 25 do
			task.wait(0.2)
		end
	end)
end

DataService.Template = TEMPLATE

return DataService
