--!nonstrict
-- Missions: accept/abandon, step tracking from interactions and gameplay events,
-- timed missions, rewards (credits/xp/lab xp/weapon unlocks), chain auto-advance.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local MissionConfig = require(Shared.MissionConfig)
local WeaponConfig = require(Shared.WeaponConfig)
local Remotes = require(Shared.Remotes)

local MissionService = {}
MissionService.Name = "MissionService"

local services

local function teamOk(def, teamKey)
	return def.team == "Any" or def.team == teamKey
end

function MissionService.IsAvailable(player, id)
	local def = MissionConfig.Missions[id]
	local data = services.DataService.Get(player)
	if not def or not data then
		return false, "Unknown mission"
	end
	if not teamOk(def, player:GetAttribute("TeamKey")) then
		return false, "Wrong team for this mission"
	end
	if def.requires and not data.missions.completed[def.requires] then
		return false, "Complete the previous mission first"
	end
	if def.hidden and next(data.clues) == nil then
		return false, "Locked"
	end
	if data.missions.completed[id] and not def.repeatable then
		return false, "Already completed"
	end
	return true
end

local function sync(player)
	services.DataService.Sync(player, { "missions" })
end

local function currentStep(active)
	local def = active and MissionConfig.Missions[active.id]
	return def and def.steps[active.step], def
end

function MissionService.Accept(player, id, silent)
	local ok, msg = MissionService.IsAvailable(player, id)
	if not ok then
		return false, msg
	end
	local data = services.DataService.Get(player)
	data.missions.active = {
		id = id,
		step = 1,
		progress = 0,
		alt = 0,
		seen = {},
		startedAt = workspace:GetServerTimeNow(),
	}
	services.DataService.MarkDirty(player)
	sync(player)
	if not silent then
		local def = MissionConfig.Missions[id]
		Remotes.Get("Notify"):FireClient(player, {
			text = "MISSION: " .. def.title,
			color = Config.Palette.Accent,
			kind = "objective",
			duration = 3,
		})
	end
	return true
end

function MissionService.Abandon(player)
	local data = services.DataService.Get(player)
	if not data or not data.missions.active then
		return false, "No active mission"
	end
	data.missions.active = nil
	services.DataService.MarkDirty(player)
	sync(player)
	return true
end

local function firstAvailable(player, chain, teamOnly)
	local best, bestOrder = nil, math.huge
	local data = services.DataService.Get(player)
	for id, def in pairs(MissionConfig.Missions) do
		local teamFilter = not teamOnly or def.team ~= "Any"
		if teamFilter and (not chain or def.chain == chain) and MissionService.IsAvailable(player, id) then
			local o = def.order or 99
			-- prefer missions never completed
			if data.missions.completed[id] then
				o += 100
			end
			if o < bestOrder then
				best, bestOrder = id, o
			end
		end
	end
	return best
end

local function complete(player)
	local data = services.DataService.Get(player)
	local active = data.missions.active
	local def = MissionConfig.Missions[active.id]
	local count = data.missions.completed[active.id] or 0
	local firstTime = count == 0
	data.missions.completed[active.id] = count + 1
	data.missions.active = nil

	local reward = def.reward or {}
	local mult = firstTime and 1 or MissionConfig.RepeatRewardMultiplier
	local granted = services.DataService.Grant(player, {
		credits = math.floor((reward.credits or 0) * mult),
		xp = math.floor((reward.xp or 0) * mult),
		labXp = reward.labXp and math.floor(reward.labXp * mult) or nil,
	}, "mission")
	services.DataService.IncStat(player, "missions", 1)

	local extra = ""
	if reward.weapon and firstTime and services.WeaponService then
		services.WeaponService.Unlock(player, reward.weapon)
		local w = WeaponConfig.Weapons[reward.weapon]
		extra = " • UNLOCKED: " .. (w and w.DisplayName or reward.weapon)
	end
	Remotes.Get("Notify"):FireClient(player, {
		text = ("MISSION COMPLETE: %s  +%d credits%s"):format(def.title, granted, extra),
		color = Config.Palette.Gold,
		kind = "mission",
		duration = 5,
	})
	Remotes.Get("Fx"):FireClient(player, { kind = "mission_complete", weapon = firstTime and reward.weapon or nil })

	-- smooth flow: auto-start the next mission in the chain if there is one
	local nextId = firstAvailable(player, def.chain)
	if nextId and nextId ~= active.id and not data.missions.completed[nextId] then
		MissionService.Accept(player, nextId, true)
		Remotes.Get("Notify"):FireClient(player, {
			text = "NEXT: " .. MissionConfig.Missions[nextId].title,
			color = Config.Palette.Accent,
			kind = "objective",
			duration = 3,
		})
	else
		sync(player)
	end
	services.DataService.MarkDirty(player)
end

local function advance(player)
	local data = services.DataService.Get(player)
	local active = data.missions.active
	local step, def = currentStep(active)
	if not step then
		return
	end
	local altDone = step.alt and active.alt >= step.alt.count
	if active.progress >= step.count or altDone then
		if active.step >= #def.steps then
			complete(player)
			return
		end
		active.step += 1
		active.progress = 0
		active.alt = 0
		active.seen = {}
		Remotes.Get("Notify"):FireClient(player, {
			text = "Next: " .. def.steps[active.step].label,
			color = Config.Palette.Accent,
			kind = "objective",
			duration = 2.5,
		})
	end
	services.DataService.MarkDirty(player)
	sync(player)
end

local function matches(stepPart, typ, target)
	return stepPart and stepPart.type == typ and stepPart.target == target
end

-- Called by InteractionService when a player successfully uses an interactable.
function MissionService.ReportInteract(player, group, uid)
	local data = services.DataService.Get(player)
	local active = data and data.missions.active
	local step = currentStep(active)
	if not step then
		return false
	end
	local hit = false
	if matches(step, "interact", group) and not active.seen[uid] then
		active.seen[uid] = true
		active.progress = math.min(step.count, active.progress + 1)
		hit = true
	elseif matches(step.alt, "interact", group) and not active.seen["alt_" .. uid] then
		active.seen["alt_" .. uid] = true
		active.alt = math.min(step.alt.count, active.alt + 1)
		hit = true
	end
	if hit then
		advance(player)
	end
	return hit
end

-- Does the player's current step want this interactable group? (used to gate mission-only prompts)
function MissionService.WantsGroup(player, group)
	local data = services.DataService.Get(player)
	local step = currentStep(data and data.missions.active)
	if not step then
		return false
	end
	return matches(step, "interact", group) or matches(step.alt, "interact", group)
end

function MissionService.ReportEvent(player, eventName, n)
	local data = services.DataService.Get(player)
	local active = data and data.missions.active
	local step = currentStep(active)
	if not step then
		return
	end
	local hit = false
	if matches(step, "event", eventName) then
		active.progress = math.min(step.count, active.progress + (n or 1))
		hit = true
	end
	if matches(step.alt, "event", eventName) then
		active.alt = math.min(step.alt.count, active.alt + (n or 1))
		hit = true
	end
	if hit then
		advance(player)
	end
end

function MissionService.OnTeamChanged(player, _oldKey, newKey)
	local data = services.DataService.Get(player)
	if not data then
		return
	end
	local active = data.missions.active
	if active then
		local def = MissionConfig.Missions[active.id]
		if not def or not teamOk(def, newKey) then
			data.missions.active = nil
		end
	end
	if not data.missions.active then
		local id = firstAvailable(player, nil, true)
		if id then
			MissionService.Accept(player, id, true)
		end
	end
	sync(player)
end

function MissionService.Init(registry)
	services = registry
end

function MissionService.Start()
	Remotes.Get("MissionAction").OnServerInvoke = function(player, req)
		if typeof(req) ~= "table" then
			return false, "Bad request"
		end
		if req.action == "accept" and typeof(req.id) == "string" then
			return MissionService.Accept(player, req.id)
		elseif req.action == "abandon" then
			return MissionService.Abandon(player)
		end
		return false, "Unknown action"
	end

	-- timed missions
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in ipairs(Players:GetPlayers()) do
				local data = services.DataService.Get(player)
				local active = data and data.missions.active
				local def = active and MissionConfig.Missions[active.id]
				if def and def.timeLimit then
					local elapsed = workspace:GetServerTimeNow() - (active.startedAt or 0)
					if elapsed > def.timeLimit then
						data.missions.active = nil
						sync(player)
						Remotes.Get("Notify"):FireClient(player, {
							text = ("Mission failed: %s ran out of time. Try again from the board."):format(def.title),
							color = Config.Palette.Bad,
							kind = "alert",
						})
						if services.InteractionService then
							services.InteractionService.OnMissionFailed(player, active.id)
						end
					end
				end
			end
		end
	end)
end

return MissionService
