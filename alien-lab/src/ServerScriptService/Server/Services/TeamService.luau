--!nonstrict
-- Teams: creation, server-validated selection with caps/cooldown, tier progress.

local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local TeamService = {}
TeamService.Name = "TeamService"

local services
local teamObjects = {} -- key -> Team
local lastSwitch = {} -- [Player] = os.clock()

function TeamService.GetKey(player): string?
	local k = player:GetAttribute("TeamKey")
	if k == nil or k == "" then
		return nil
	end
	return k
end

function TeamService.GetTeam(key)
	return teamObjects[key]
end

function TeamService.PlayersOn(key)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("TeamKey") == key then
			table.insert(list, p)
		end
	end
	return list
end

function TeamService.IsHostile(attacker, victim): boolean
	local a = TeamService.GetKey(attacker)
	local v = TeamService.GetKey(victim)
	if not a or not v then
		return false
	end
	local row = Config.Hostile[a]
	return row ~= nil and row[v] == true
end

local function capFor(key)
	local def = Config.Teams[key]
	local total = #Players:GetPlayers()
	if total < Config.MinPlayersForCaps then
		return math.huge
	end
	return math.max(1, math.floor(total * def.MaxShare + 0.5))
end

function TeamService.RefreshTier(player)
	local key = TeamService.GetKey(player)
	local data = services.DataService.Get(player)
	if not key or not data then
		player:SetAttribute("Tier", 0)
		player:SetAttribute("TierStat", 0)
		player:SetAttribute("TierNext", 0)
		return
	end
	local statName = Config.Teams[key].TierStat
	local value = data.stats[statName] or 0
	local tier, nextNeed = Config.TierFor(value)
	player:SetAttribute("Tier", tier)
	player:SetAttribute("TierStat", value)
	player:SetAttribute("TierStatName", statName)
	player:SetAttribute("TierNext", nextNeed or 0)
	if services.CharacterService then
		services.CharacterService.RefreshNameplate(player)
	end
end

-- Server-side assignment used by selection and by gameplay (e.g. join Gang after escaping)
function TeamService.Assign(player, key, opts)
	opts = opts or {}
	local team = teamObjects[key]
	if not team then
		return false, "Unknown team"
	end
	local previous = TeamService.GetKey(player)
	player.Team = team
	player.Neutral = false
	player:SetAttribute("TeamKey", key)
	lastSwitch[player] = os.clock()

	local data = services.DataService.Get(player)
	if data then
		data.lastTeam = key
		services.DataService.MarkDirty(player)
	end

	-- team-specific state resets
	if key == "LabRat" then
		player:SetAttribute("RatState", opts.ratState or "Contained")
		if services.EscapeService then
			services.EscapeService.ResetFlags(player)
		end
	else
		player:SetAttribute("RatState", nil)
	end
	player:SetAttribute("HasKeycard", nil)
	player:SetAttribute("Salvage", nil)
	player:SetAttribute("Carrying", nil)

	TeamService.RefreshTier(player)
	if services.MissionService then
		services.MissionService.OnTeamChanged(player, previous, key)
	end

	if not opts.noRespawn then
		player:LoadCharacter()
	end

	local def = Config.Teams[key]
	Remotes.Get("Notify"):FireClient(player, {
		text = ("You joined %s %s"):format(def.Name:upper(), def.Icon),
		color = def.Color,
		kind = "team",
		duration = 3,
	})
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			Remotes.Get("Notify"):FireClient(other, {
				text = ("%s joined %s"):format(player.DisplayName, def.Name),
				color = def.Color,
				kind = "feed",
				duration = 2.5,
			})
		end
	end
	return true
end

-- back to "no team" (lobby). Used by the Studio self-test to restore the tester.
function TeamService.Unassign(player)
	player.Team = nil
	player.Neutral = true
	player:SetAttribute("TeamKey", "")
	player:SetAttribute("RatState", nil)
	TeamService.RefreshTier(player)
	player:LoadCharacter()
end

local function onChooseTeam(player, key)
	if typeof(key) ~= "string" or not Config.Teams[key] then
		return false, "Unknown team"
	end
	if not services.DataService.IsReady(player) then
		return false, "Still loading your data..."
	end
	local current = TeamService.GetKey(player)
	if current == key then
		return false, "You're already on that team"
	end
	local last = lastSwitch[player]
	if last and os.clock() - last < Config.TeamSwitchCooldown then
		return false, ("Wait %ds before switching again"):format(math.ceil(Config.TeamSwitchCooldown - (os.clock() - last)))
	end
	if player:GetAttribute("Downed") then
		return false, "Can't switch while downed"
	end
	local onTeam = #TeamService.PlayersOn(key)
	if onTeam >= capFor(key) then
		return false, Config.Teams[key].Name .. " is full right now — try another team"
	end
	return TeamService.Assign(player, key)
end

function TeamService.Init(registry)
	services = registry
	for _, key in ipairs(Config.TeamOrder) do
		local def = Config.Teams[key]
		local team = Teams:FindFirstChild(def.Name)
		if not team then
			team = Instance.new("Team")
			team.Name = def.Name
			team.Parent = Teams
		end
		team.TeamColor = BrickColor.new(def.BrickColor)
		team.AutoAssignable = false
		team:SetAttribute("TeamKey", key)
		teamObjects[key] = team
	end
end

function TeamService.Start()
	Remotes.Get("ChooseTeam").OnServerInvoke = function(player, key)
		local ok, msg = onChooseTeam(player, key)
		return ok, msg
	end
	Players.PlayerAdded:Connect(function(player)
		player.Neutral = true
		player:SetAttribute("TeamKey", "")
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("TeamKey") == nil then
			p.Neutral = true
			p:SetAttribute("TeamKey", "")
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastSwitch[player] = nil
	end)
end

return TeamService
