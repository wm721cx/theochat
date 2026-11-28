--!nonstrict
-- The escape loop: Contained -> Loose (breakout) -> Escaped (past perimeter) -> Safe (Hideout).
-- Escapes activate RED RESPONSE (tracker pulses, notifications, speed bonus) and fall back
-- to NPC response drones when nobody is on Red. Also drives the facility alarm level.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local EscapeService = {}
EscapeService.Name = "EscapeService"

local services
local zones = {} -- name -> {parts}
local redActive = false
local redUntil = 0
local alarmSilencedUntil = 0
local rewardFlags = {} -- [Player] = {breakout=bool, escape=bool, safe=bool}
local lastBreakoutReward = {} -- [Player] = os.clock()

local function inZone(name, pos)
	for _, part in ipairs(zones[name] or {}) do
		if Util.PointInPart(pos, part) then
			return true
		end
	end
	return false
end
EscapeService.InZone = inZone

local function notifyAll(payload)
	Remotes.Get("Notify"):FireAllClients(payload)
end

local function notifyTeam(key, payload)
	for _, p in ipairs(services.TeamService.PlayersOn(key)) do
		Remotes.Get("Notify"):FireClient(p, payload)
	end
end

local function flags(player)
	rewardFlags[player] = rewardFlags[player] or {}
	return rewardFlags[player]
end

local function escapedRats()
	local list = {}
	for _, p in ipairs(services.TeamService.PlayersOn("LabRat")) do
		if p:GetAttribute("RatState") == "Escaped" then
			table.insert(list, p)
		end
	end
	return list
end

local function setRedActive(active)
	if redActive == active then
		return
	end
	redActive = active
	workspace:SetAttribute("RedActive", active)
	for _, p in ipairs(services.TeamService.PlayersOn("Red")) do
		if active then
			services.CharacterService.SetSpeedMod(p, "redResponse", { add = 3 })
		else
			services.CharacterService.ClearSpeedMod(p, "redResponse")
		end
	end
	if not active then
		workspace:SetAttribute("RedUntil", 0)
		if services.DroneService then
			services.DroneService.RecallAll()
		end
		notifyTeam("Red", { text = "Response stood down. Back to patrol.", color = Config.Teams.Red.Color, kind = "team" })
	end
end

local function activateRed(escapee)
	redUntil = os.clock() + Config.Escape.ResponseDuration
	workspace:SetAttribute("RedUntil", workspace:GetServerTimeNow() + Config.Escape.ResponseDuration)
	setRedActive(true)
	notifyAll({
		text = ("⚠ ESCAPE! %s got past the perimeter — RED RESPONSE ACTIVATED"):format(escapee.DisplayName),
		color = Config.Teams.Red.Color,
		kind = "alert",
		duration = 5,
	})
	Remotes.Get("Fx"):FireAllClients({ kind = "red_activate", escapee = escapee })
	local reds = services.TeamService.PlayersOn("Red")
	for _, p in ipairs(reds) do
		Remotes.Get("Notify"):FireClient(p, {
			text = ("RESPONSE: capture %s. Their position pulses on your HUD every %ds."):format(escapee.DisplayName, Config.Escape.TrackerPulseEvery),
			color = Config.Teams.Red.Color,
			kind = "objective",
			duration = 6,
		})
	end
	notifyTeam("Security", {
		text = ("%s escaped. Help Red Response or lock the facility down."):format(escapee.DisplayName),
		color = Config.Teams.Security.Color,
		kind = "team",
	})
	if #reds == 0 and services.DroneService then
		services.DroneService.Deploy(escapee, Config.Escape.DronesWhenNoRed)
		Remotes.Get("Notify"):FireClient(escapee, {
			text = "No Red Response on duty — response DRONES launched from HQ! Swipe them or outrun them.",
			color = Config.Palette.Warn,
			kind = "alert",
			duration = 5,
		})
	end
end

local function onBreakout(player)
	local f = flags(player)
	player:SetAttribute("RatState", "Loose")
	-- reward at most once per escape attempt and never more often than every 2 minutes
	if not f.breakout and os.clock() - (lastBreakoutReward[player] or -math.huge) > 120 then
		f.breakout = true
		lastBreakoutReward[player] = os.clock()
		services.DataService.Grant(player, Config.Rewards.BreakOut, "breakout")
		services.DataService.IncStat(player, "breakouts", 1)
	end
	services.MissionService.ReportEvent(player, "breakout")
	Remotes.Get("Notify"):FireClient(player, {
		text = "You're out of the cell block! Head for the perimeter — or the sewers.",
		color = Config.Teams.LabRat.Color,
		kind = "objective",
		duration = 4,
	})
	notifyTeam("Security", {
		text = ("BREACH: %s left the cell block!"):format(player.DisplayName),
		color = Config.Palette.Warn,
		kind = "alert",
	})
	notifyTeam("Scientist", {
		text = ("Subject %s is loose in the facility."):format(player.DisplayName),
		color = Config.Palette.Warn,
		kind = "feed",
	})
end

local function onEscaped(player)
	local f = flags(player)
	player:SetAttribute("RatState", "Escaped")
	if not f.escape then
		f.escape = true
		services.DataService.Grant(player, Config.Rewards.Escape, "escape")
		services.DataService.IncStat(player, "escapes", 1)
		services.MissionService.ReportEvent(player, "escape")
		Remotes.Get("Notify"):FireClient(player, {
			text = "YOU ESCAPED! Now reach the Gang Hideout before Red Response catches you!",
			color = Config.Palette.Good,
			kind = "escape",
			duration = 5,
		})
		Remotes.Get("Fx"):FireClient(player, { kind = "escape_confirm" })
		activateRed(player)
	end
end

local function onSafe(player)
	local f = flags(player)
	player:SetAttribute("RatState", "Safe")
	if not f.safe then
		f.safe = true
		services.DataService.Grant(player, Config.Rewards.ReachHideout, "safe")
		services.DataService.IncStat(player, "safe", 1)
		services.MissionService.ReportEvent(player, "safe")
		Remotes.Get("Notify"):FireClient(player, {
			text = "SAFE AT THE HIDEOUT! Big reward earned. Explore, help the Gang, or switch teams any time.",
			color = Config.Palette.Good,
			kind = "escape",
			duration = 6,
		})
		notifyAll({
			text = ("%s made it to the Gang Hideout!"):format(player.DisplayName),
			color = Config.Teams.Gang.Color,
			kind = "feed",
		})
		-- Gang members nearby get the shelter bonus
		local root = services.CharacterService.GetRoot(player)
		for _, g in ipairs(services.TeamService.PlayersOn("Gang")) do
			local gr = services.CharacterService.GetRoot(g)
			if root and gr and (gr.Position - root.Position).Magnitude <= 45 then
				services.DataService.Grant(g, Config.Rewards.ShelterEscapee, "shelter")
				services.DataService.IncStat(g, "deliveries", 1)
				services.MissionService.ReportEvent(g, "shelter")
				Remotes.Get("Notify"):FireClient(g, {
					text = ("You sheltered %s! +%d credits"):format(player.DisplayName, Config.Rewards.ShelterEscapee.credits),
					color = Config.Teams.Gang.Color,
					kind = "reward",
				})
			end
		end
	end
	if services.DroneService then
		services.DroneService.ReleaseTarget(player)
	end
end

-- Called whenever a rat goes back to Contained without an arrest (respawn, team change)
function EscapeService.ResetFlags(player)
	rewardFlags[player] = {}
	player:SetAttribute("InHideout", nil)
	if services.DroneService then
		services.DroneService.ReleaseTarget(player)
	end
end

function EscapeService.OnArrested(rat, _officer, _wasEscaped)
	rewardFlags[rat] = {}
	rat:SetAttribute("InHideout", nil)
	if services.DroneService then
		services.DroneService.ReleaseTarget(rat)
	end
	if rat.Character then
		rat.Character:SetAttribute("Tracked", nil)
	end
end

-- Security resets the containment alarm (AlarmPanel interactable)
function EscapeService.TryResetAlarm(player)
	if player:GetAttribute("TeamKey") ~= "Security" then
		return false, "Security only"
	end
	if (workspace:GetAttribute("AlarmLevel") or 0) < 1 then
		return false, "No active breach alarm"
	end
	alarmSilencedUntil = os.clock() + 60
	if services.InteractionService then
		services.InteractionService.CloseCellDoors()
	end
	services.MissionService.ReportEvent(player, "breach_secured")
	services.DataService.Grant(player, { credits = 80, xp = 50 }, "breach")
	notifyAll({ text = ("%s reset the containment alarm. Cell doors sealed."):format(player.DisplayName), color = Config.Teams.Security.Color, kind = "feed" })
	return true
end

function EscapeService.IsRedActive()
	return redActive
end

function EscapeService.Init(registry)
	services = registry
	local map = workspace:WaitForChild("Map", 30)
	local zf = map and map:FindFirstChild("Zones")
	if zf then
		for _, p in ipairs(zf:GetChildren()) do
			if p:IsA("BasePart") then
				zones[p.Name] = zones[p.Name] or {}
				table.insert(zones[p.Name], p)
			end
		end
	else
		warn("[EscapeService] Map.Zones missing — escape detection disabled")
	end
	workspace:SetAttribute("AlarmLevel", 0)
	workspace:SetAttribute("RedActive", false)
end

-- One pass of the escape state machine (runs 4x per second; exposed for tests)
function EscapeService.Tick()
	local anyLoose = false
	for _, p in ipairs(Players:GetPlayers()) do
		local key = p:GetAttribute("TeamKey")
		local root = services.CharacterService.GetRoot(p)
		if key == "LabRat" and root and not p:GetAttribute("Downed") then
			local pos = root.Position
			local inHideout = inZone("Hideout", pos)
			p:SetAttribute("InHideout", inHideout or nil)
			local state = p:GetAttribute("RatState")
			if state == "Contained" then
				if not inZone("CellBlock", pos) and not p:GetAttribute("Protected") then
					onBreakout(p)
				end
			elseif state == "Loose" then
				anyLoose = true
				if not inZone("Perimeter", pos) and pos.Y > -12 then
					onEscaped(p)
				end
			elseif state == "Escaped" then
				if inHideout then
					onSafe(p)
				end
			end
		elseif key == "LabRat" and p:GetAttribute("RatState") == "Loose" then
			anyLoose = true
		end
		if key ~= "LabRat" and p:GetAttribute("InHideout") then
			p:SetAttribute("InHideout", nil)
		end
	end

	-- red response lifetime
	if redActive then
		local still = #escapedRats() > 0
		if not still or os.clock() >= redUntil then
			setRedActive(false)
		end
	end

	-- alarm level
	local level = 0
	if redActive then
		level = 2
	elseif anyLoose and os.clock() >= alarmSilencedUntil then
		level = 1
	end
	if workspace:GetAttribute("AlarmLevel") ~= level then
		workspace:SetAttribute("AlarmLevel", level)
	end
end

function EscapeService.Start()
	Players.PlayerRemoving:Connect(function(p)
		rewardFlags[p] = nil
		lastBreakoutReward[p] = nil
	end)

	-- zone/state loop
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(EscapeService.Tick)
			if not ok then
				warn("[EscapeService] tick error: " .. tostring(err))
			end
		end
	end)

	-- tracker pulses for Red Response
	task.spawn(function()
		while true do
			task.wait(Config.Escape.TrackerPulseEvery)
			if redActive then
				for _, rat in ipairs(escapedRats()) do
					local c = rat.Character
					if c then
						c:SetAttribute("Tracked", true)
						Remotes.Get("Notify"):FireClient(rat, { text = "You've been pinged by the tracker!", color = Config.Palette.Warn, kind = "feed", duration = 1.5 })
						task.delay(Config.Escape.TrackerPulseLength, function()
							if c.Parent then
								c:SetAttribute("Tracked", nil)
							end
						end)
					end
				end
			end
		end
	end)
end

return EscapeService
