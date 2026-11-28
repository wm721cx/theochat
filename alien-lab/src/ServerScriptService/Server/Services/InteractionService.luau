--!nonstrict
-- World interactivity: doors (auto / keycard / breakable / cell), proximity-prompt
-- interactables (terminals, breakers, vents, ladders, secrets, mission objects),
-- keycard spawns, perimeter gate & sabotage, secret wall, firing-range drills.
--
-- Map contract (built by tools/build_place.luau):
--   Map.Doors/<Model>          attrs: Access(csv|All) Auto Keycard Breakable Cell Slide(Vector3)
--                              children: Leaf* parts, Sensor part
--   Map.Interactables/...      parts tagged "Interactable" with attrs Group, Uid, Action, Hold, Teams,
--                              MissionOnly, Link, Text, SecretId
--   Map.Markers/<Part>         named destinations / waypoints
--   Map.KeycardSpawns/<Part>   keycard spawn points
--   Map.Ranges/<Range>/Spot    firing range target spots

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local InteractionService = {}
InteractionService.Name = "InteractionService"

local services
local map
local doors = {} -- array of door records
local doorByName = {}
local useCooldown = {} -- [Player] = os.clock()
local stationCooldown = {} -- key -> os.clock() when usable
local salvageLooted = {} -- [Player] = {uid = os.clock()}
local breakers = {} -- uid -> bool
local powerRestored = false
local activeDrills = {} -- [Player] = drill record

local DOOR_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- ---------------------------------------------------------------- helpers

local function notify(player, text, color, kind, duration)
	Remotes.Get("Notify"):FireClient(player, { text = text, color = color or Config.Palette.Accent, kind = kind or "info", duration = duration })
end

local function teamKey(player)
	return player:GetAttribute("TeamKey")
end

local function marker(name)
	local m = map:FindFirstChild("Markers")
	return m and m:FindFirstChild(name)
end

local function teleportToMarker(player, name, fadeLabel)
	local mk = marker(name)
	if not mk then
		warn("[Interaction] missing marker", name)
		return false
	end
	Remotes.Get("Fx"):FireClient(player, { kind = "fade", text = fadeLabel })
	task.wait(0.35)
	services.CharacterService.TeleportTo(player, mk.CFrame * CFrame.new(0, 3, 0))
	return true
end

-- ---------------------------------------------------------------- doors

local function setDoor(door, open)
	if door.open == open then
		return
	end
	door.open = open
	door.model:SetAttribute("Open", open)
	for _, leaf in ipairs(door.leaves) do
		local goal = open and leaf.openCF or leaf.closedCF
		TweenService:Create(leaf.part, DOOR_TWEEN, { CFrame = goal }):Play()
	end
	Remotes.Get("Fx"):FireAllClients({ kind = "door", position = door.sensor.Position, open = open })
end

function InteractionService.ForceDoor(name, seconds)
	local door = doorByName[name]
	if not door then
		return
	end
	door.forcedUntil = math.max(door.forcedUntil, os.clock() + seconds)
	setDoor(door, true)
end

function InteractionService.CloseCellDoors()
	for _, door in ipairs(doors) do
		if door.cell then
			door.forcedUntil = 0
			door.toggled = false
			setDoor(door, false)
		end
	end
end

local function canAutoOpen(door, player)
	if door.access.All then
		return true
	end
	return door.access[teamKey(player) or ""] == true
end

-- Strong alien ground slam: break nearby breakable doors
function InteractionService.SlamAt(player, position, radius)
	local broke = 0
	for _, door in ipairs(doors) do
		if door.breakable and (door.sensor.Position - position).Magnitude <= radius + 4 then
			door.forcedUntil = os.clock() + 12
			setDoor(door, true)
			broke += 1
			Remotes.Get("Fx"):FireAllClients({ kind = "door_break", position = door.sensor.Position })
		end
	end
	if broke > 0 then
		notify(player, "Door smashed open!", Config.Palette.Warn, "info", 2)
	end
	return broke
end

local function setupDoors()
	local folder = map:FindFirstChild("Doors")
	if not folder then
		return
	end
	for _, model in ipairs(folder:GetChildren()) do
		if model:IsA("Model") then
			local sensor = model:FindFirstChild("Sensor")
			if sensor then
				local slide = model:GetAttribute("Slide") or Vector3.new(0, 9, 0)
				local leaves = {}
				for _, p in ipairs(model:GetChildren()) do
					if p:IsA("BasePart") and p.Name:sub(1, 4) == "Leaf" then
						local offset = slide
						if p.Name == "LeafL" then
							offset = Vector3.new(-math.abs(slide.X), slide.Y, slide.Z)
						elseif p.Name == "LeafR" then
							offset = Vector3.new(math.abs(slide.X), slide.Y, slide.Z)
						end
						table.insert(leaves, {
							part = p,
							closedCF = p.CFrame,
							openCF = p.CFrame * CFrame.new(offset),
						})
					end
				end
				local door = {
					name = model.Name,
					model = model,
					sensor = sensor,
					leaves = leaves,
					access = Util.SplitCsv(model:GetAttribute("Access") or ""),
					auto = model:GetAttribute("Auto") == true,
					keycard = model:GetAttribute("Keycard") == true,
					breakable = model:GetAttribute("Breakable") == true,
					cell = model:GetAttribute("Cell") == true,
					radius = model:GetAttribute("Radius") or 9,
					open = false,
					forcedUntil = 0,
					toggled = false,
					lastNear = 0,
				}
				model:SetAttribute("Open", false)
				table.insert(doors, door)
				doorByName[model.Name] = door

				-- keycard prompt (client shows it only to Lab Rats holding a keycard)
				if door.keycard then
					local prompt = Instance.new("ProximityPrompt")
					prompt.Name = "KeycardPrompt"
					prompt.ActionText = "Use Keycard"
					prompt.ObjectText = "Locked Door"
					prompt.HoldDuration = 0.6
					prompt.MaxActivationDistance = 9
					prompt.RequiresLineOfSight = false
					prompt:SetAttribute("NeedsKeycard", true)
					prompt.Parent = sensor
					prompt.Triggered:Connect(function(player)
						if not player:GetAttribute("HasKeycard") then
							return
						end
						player:SetAttribute("HasKeycard", nil)
						door.forcedUntil = os.clock() + 6
						setDoor(door, true)
						services.MissionService.ReportEvent(player, "keycard_used")
						notify(player, "Keycard accepted — door unlocked for 6s!", Config.Palette.Good, "info", 2)
					end)
				end
				-- staff toggle for cell doors
				if door.cell then
					local prompt = Instance.new("ProximityPrompt")
					prompt.Name = "CellPrompt"
					prompt.ActionText = "Open / Close Cell"
					prompt.ObjectText = "Cell Door"
					prompt.HoldDuration = 0.4
					prompt.MaxActivationDistance = 9
					prompt.RequiresLineOfSight = false
					prompt:SetAttribute("Teams", model:GetAttribute("Access"))
					prompt.Parent = sensor
					prompt.Triggered:Connect(function(player)
						if not canAutoOpen(door, player) then
							return
						end
						door.toggled = not door.toggled
						door.forcedUntil = 0
						setDoor(door, door.toggled)
					end)
				end
			end
		end
	end
end

local function doorLoop()
	while true do
		task.wait(0.2)
		local now = os.clock()
		local roots = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local r = services.CharacterService.GetRoot(p)
			if r then
				table.insert(roots, { player = p, pos = r.Position })
			end
		end
		for _, door in ipairs(doors) do
			local want = false
			if now < door.forcedUntil then
				want = true
			elseif door.cell then
				want = door.toggled
			elseif door.auto then
				for _, r in ipairs(roots) do
					if (r.pos - door.sensor.Position).Magnitude <= door.radius and canAutoOpen(door, r.player) then
						want = true
						break
					end
				end
				if want then
					door.lastNear = now
				elseif door.open and now - door.lastNear < 1.2 then
					want = true
				end
			end
			if want ~= door.open then
				setDoor(door, want)
			end
		end
	end
end

-- ---------------------------------------------------------------- keycards

local keycardFolder
local function spawnKeycard()
	local spawns = map:FindFirstChild("KeycardSpawns")
	if not spawns then
		return
	end
	local active = #keycardFolder:GetChildren()
	if active >= 2 then
		return
	end
	local options = {}
	for _, sp in ipairs(spawns:GetChildren()) do
		if sp:IsA("BasePart") and not sp:GetAttribute("Occupied") then
			table.insert(options, sp)
		end
	end
	if #options == 0 then
		return
	end
	local sp = options[math.random(1, #options)]
	sp:SetAttribute("Occupied", true)
	local card = Instance.new("Part")
	card.Name = "Keycard"
	card.Size = Vector3.new(1.6, 0.15, 1.1)
	card.Color = Color3.fromRGB(0, 200, 255)
	card.Material = Enum.Material.Neon
	card.Anchored = true
	card.CanCollide = false
	card.CFrame = sp.CFrame * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, math.random() * math.pi, 0)
	card:SetAttribute("Group", "Keycard")
	card:SetAttribute("Uid", "keycard_" .. sp.Name .. "_" .. tostring(math.random(1, 1e6)))
	card:SetAttribute("Action", "Pick up")
	card:SetAttribute("Object", "Keycard")
	card:SetAttribute("Hold", 0.3)
	card:SetAttribute("SpawnName", sp:GetFullName())
	card:SetAttribute("Spin", true)
	local l = Instance.new("PointLight")
	l.Color = card.Color
	l.Range = 6
	l.Parent = card
	card.Destroying:Connect(function()
		sp:SetAttribute("Occupied", nil)
	end)
	card.Parent = keycardFolder
	CollectionService:AddTag(card, "Interactable")
end

-- ---------------------------------------------------------------- range drills

local function startDrill(player, rangeName)
	if activeDrills[player] then
		return false, "Drill already running"
	end
	local ranges = map:FindFirstChild("Ranges")
	local range = ranges and ranges:FindFirstChild(rangeName or "")
	if not range then
		return false, "Range not found"
	end
	local spots = {}
	for _, s in ipairs(range:GetChildren()) do
		if s:IsA("BasePart") and s.Name == "Spot" then
			table.insert(spots, s)
		end
	end
	local drill = { targets = {}, remaining = 0, started = os.clock() }
	activeDrills[player] = drill
	for i = 1, math.min(5, #spots) do
		local s = spots[i]
		local t = Instance.new("Part")
		t.Name = "RangeTarget"
		t.Shape = Enum.PartType.Cylinder
		t.Size = Vector3.new(0.4, 3.4, 3.4)
		t.Color = Color3.fromRGB(255, 80, 80)
		t.Material = Enum.Material.Neon
		t.Anchored = true
		t.CanCollide = false
		t.CFrame = s.CFrame -- spot X axis faces the shooters
		t:SetAttribute("Owner", player.UserId)
		CollectionService:AddTag(t, "RangeTarget")
		t.Parent = range
		drill.remaining += 1
		table.insert(drill.targets, t)
	end
	notify(player, "DRILL: hit all 5 targets in 30 seconds!", Config.Palette.Accent, "objective", 3)
	task.delay(30, function()
		if activeDrills[player] == drill then
			for _, t in ipairs(drill.targets) do
				if t.Parent then
					t:Destroy()
				end
			end
			activeDrills[player] = nil
			if player.Parent then
				notify(player, ("Drill failed: %d target(s) left."):format(drill.remaining), Config.Palette.Bad, "alert")
			end
		end
	end)
	return true
end

-- Called by WeaponService when a shot hits a range target
function InteractionService.OnRangeTargetHit(player, target)
	local drill = activeDrills[player]
	if not drill or target:GetAttribute("Owner") ~= player.UserId then
		return
	end
	target:Destroy()
	drill.remaining -= 1
	Remotes.Get("Fx"):FireClient(player, { kind = "hitmarker" })
	if drill.remaining <= 0 then
		activeDrills[player] = nil
		services.MissionService.ReportEvent(player, "range_drill")
		services.DataService.Grant(player, { credits = 40, xp = 30 }, "drill")
		notify(player, ("DRILL CLEARED in %.1fs! +40 credits"):format(os.clock() - drill.started), Config.Palette.Good, "reward")
	end
end

-- ---------------------------------------------------------------- group handlers
-- Each handler returns ok(bool), countsForMission(bool default = ok)

local handlers = {}

local function stationReady(key, cooldown)
	local t = stationCooldown[key]
	if t and os.clock() < t then
		return false, math.ceil(t - os.clock())
	end
	stationCooldown[key] = os.clock() + cooldown
	return true
end

handlers.Scanner = function(player, part)
	notify(player, "Scanner calibrated ✓", Config.Palette.Good, "info", 1.5)
	return true
end

handlers.SampleCrate = function(player)
	player:SetAttribute("Carrying", "Sample")
	notify(player, "Specimen sample collected. Spin it in a centrifuge.", Config.Palette.Good, "info", 2.5)
	return true
end

handlers.Centrifuge = function(player)
	if player:GetAttribute("Carrying") ~= "Sample" then
		notify(player, "You need a specimen sample (sample crates in Lab B).", Config.Palette.Warn, "info", 2.5)
		return false
	end
	player:SetAttribute("Carrying", "SpunSample")
	notify(player, "Sample separated! Log the results at an analysis terminal.", Config.Palette.Good, "info", 2.5)
	return true
end

handlers.AnalysisTerminal = function(player)
	if player:GetAttribute("Carrying") ~= "SpunSample" then
		notify(player, "Nothing to analyse. Sample crate → centrifuge → terminal.", Config.Palette.Warn, "info", 2.5)
		return false
	end
	player:SetAttribute("Carrying", nil)
	services.DataService.Grant(player, Config.Rewards.Experiment, "experiment")
	services.DataService.IncStat(player, "experiments", 1)
	services.MissionService.ReportEvent(player, "experiment")
	notify(player, ("Experiment logged! +%d credits, +lab XP"):format(Config.Rewards.Experiment.credits), Config.Palette.Good, "reward")
	return true
end

handlers.MutagenVat = function(player, part)
	local ok, wait = stationReady("vat_" .. player.UserId .. part:GetAttribute("Uid"), 20)
	if not ok then
		notify(player, ("Vat is still settling (%ds)"):format(wait), Config.Palette.Warn, "info", 1.5)
		return false
	end
	services.DataService.Grant(player, { credits = 25, xp = 15, labXp = 15 }, "mutagen")
	notify(player, "Mutagen synthesised. +25 credits", Config.Palette.Good, "info", 2)
	return true
end

handlers.MutationConsole = function(player)
	local zf = map:FindFirstChild("Zones")
	local pod = zf and zf:FindFirstChild("MutationPod")
	if not pod then
		return false
	end
	local subject
	for _, rat in ipairs(services.TeamService.PlayersOn("LabRat")) do
		local r = services.CharacterService.GetRoot(rat)
		if r and Util.PointInPart(r.Position, pod) and not rat:GetAttribute("Transforming") then
			subject = rat
			break
		end
	end
	if not subject then
		notify(player, "The mutation pod is empty. A Lab Rat must stand inside.", Config.Palette.Warn, "info", 2.5)
		return false
	end
	local ok, wait = stationReady("mutation", 20)
	if not ok then
		notify(player, ("Chamber recharging (%ds)"):format(wait), Config.Palette.Warn, "info", 1.5)
		return false
	end
	local form = services.CharacterService.GiveTrialForm(subject)
	services.DataService.Grant(player, Config.Rewards.Mutation, "mutation")
	services.DataService.IncStat(player, "experiments", 1)
	services.MissionService.ReportEvent(player, "mutation")
	services.DataService.Grant(subject, { credits = 40, xp = 30 }, "mutated")
	notify(player, ("Mutation injected: %s is becoming a %s alien!"):format(subject.DisplayName, form), Config.Palette.Good, "reward")
	notify(subject, ("You've been mutated into a %s alien for 3 minutes! +40 credits"):format(form), Config.Palette.Good, "reward", 4)
	return true
end

handlers.Breaker = function(player, part)
	local uid = part:GetAttribute("Uid")
	if breakers[uid] then
		notify(player, "This breaker is already on.", Config.Palette.TextDim, "info", 1.5)
		return false
	end
	breakers[uid] = true
	part:SetAttribute("On", true)
	local on, total = 0, 0
	for _, p in ipairs(CollectionService:GetTagged("Interactable")) do
		if p:GetAttribute("Group") == "Breaker" then
			total += 1
			if breakers[p:GetAttribute("Uid")] then
				on += 1
			end
		end
	end
	if on >= total and not powerRestored then
		powerRestored = true
		workspace:SetAttribute("SectorCPower", true)
		InteractionService.ForceDoor("VaultDoor", 120)
		Remotes.Get("Notify"):FireAllClients({ text = "SECTOR C POWER RESTORED — vault open for 2 minutes", color = Config.Palette.Accent, kind = "feed" })
		task.delay(120, function()
			powerRestored = false
			workspace:SetAttribute("SectorCPower", false)
			for _, p in ipairs(CollectionService:GetTagged("Interactable")) do
				if p:GetAttribute("Group") == "Breaker" then
					breakers[p:GetAttribute("Uid")] = nil
					p:SetAttribute("On", false)
				end
			end
		end)
	else
		notify(player, ("Breaker on (%d/%d)"):format(on, total), Config.Palette.Good, "info", 1.5)
	end
	return true
end

handlers.CargoCrate = function(player)
	player:SetAttribute("Carrying", "Cargo")
	notify(player, "Research cargo secured. Deliver it to the research lab drop point.", Config.Palette.Good, "info", 2.5)
	return true
end

handlers.CargoDrop = function(player)
	if player:GetAttribute("Carrying") ~= "Cargo" then
		notify(player, "You're not carrying any cargo.", Config.Palette.Warn, "info", 2)
		return false
	end
	player:SetAttribute("Carrying", nil)
	return true
end

handlers.PatrolPanel = function(player)
	notify(player, "Patrol check-in ✓", Config.Palette.Good, "info", 1.5)
	return true
end

handlers.TowerBeacon = function(player)
	notify(player, "Beacon pinged ✓", Config.Palette.Good, "info", 1.5)
	return true
end

handlers.LookoutPost = function(player)
	notify(player, "All quiet from up here ✓", Config.Palette.Good, "info", 1.5)
	return true
end

handlers.LostDataDrive = function(player)
	player:SetAttribute("Carrying", "DataDrive")
	notify(player, "Data drive recovered! Upload it at the archive terminal (Security wing).", Config.Palette.Good, "info", 3)
	return true
end

handlers.ArchiveTerminal = function(player)
	if player:GetAttribute("Carrying") ~= "DataDrive" then
		notify(player, "No drive to upload.", Config.Palette.Warn, "info", 2)
		return false
	end
	player:SetAttribute("Carrying", nil)
	return true
end

handlers.AlarmPanel = function(player)
	local ok, msg = services.EscapeService.TryResetAlarm(player)
	if not ok then
		notify(player, msg, Config.Palette.Warn, "info", 2)
	end
	return ok, false
end

handlers.RangeConsole = function(player, part)
	local ok, msg = startDrill(player, part:GetAttribute("RangeName"))
	if not ok then
		notify(player, msg, Config.Palette.Warn, "info", 2)
	end
	return ok, false
end

handlers.Keycard = function(player, part)
	if not part.Parent then
		return false
	end
	local key = teamKey(player)
	if key == "LabRat" then
		if player:GetAttribute("HasKeycard") then
			notify(player, "You already carry a keycard.", Config.Palette.TextDim, "info", 1.5)
			return false
		end
		player:SetAttribute("HasKeycard", true)
		notify(player, "Keycard! Use it on a locked door (cells, containment, loading bay).", Config.Palette.Good, "info", 3)
	else
		notify(player, "Keycard confiscated.", Config.Palette.Good, "info", 1.5)
		services.DataService.Grant(player, { credits = 10, xp = 5 }, "confiscate")
	end
	part:Destroy()
	return true
end

local function linkHandler(fade)
	return function(player, part)
		local link = part:GetAttribute("Link")
		if not link then
			return false
		end
		task.spawn(teleportToMarker, player, link, fade)
		return true
	end
end
handlers.Vent = linkHandler("Crawling through the vent...")
handlers.Hatch = linkHandler("Climbing...")
handlers.Ladder = linkHandler("Climbing...")

local warp = linkHandler("Warping...")
handlers.Warp = function(player, part)
	-- warps skip the perimeter, so contained / loose / escaping rats can't use them
	if teamKey(player) == "LabRat" and player:GetAttribute("RatState") ~= "Safe" then
		notify(player, "The warp pad rejects unregistered subjects. Escape first!", Config.Palette.Warn, "info", 2)
		return false
	end
	return warp(player, part)
end

handlers.GatePanel = function(player)
	local ok, wait = stationReady("gate", Config.Escape.PerimeterGateCooldown)
	if not ok then
		notify(player, ("Gate motor cooling down (%ds)"):format(wait), Config.Palette.Warn, "info", 1.5)
		return false
	end
	InteractionService.ForceDoor("MainGate", Config.Escape.PerimeterGateOpenTime)
	if teamKey(player) == "LabRat" then
		Remotes.Get("Notify"):FireAllClients({ text = "⚠ MAIN GATE OVERRIDE — unauthorised access!", color = Config.Palette.Warn, kind = "alert" })
	end
	return true
end

handlers.PowerBox = function(player)
	local ok, wait = stationReady("power", Config.Escape.PowerSabotageCooldown)
	if not ok then
		notify(player, ("Power box already fried. Back online in %ds"):format(wait), Config.Palette.Warn, "info", 2)
		return false
	end
	InteractionService.ForceDoor("MainGate", Config.Escape.PowerSabotageOpenTime)
	workspace:SetAttribute("PerimeterPowerDown", true)
	task.delay(Config.Escape.PowerSabotageOpenTime, function()
		workspace:SetAttribute("PerimeterPowerDown", false)
	end)
	Remotes.Get("Notify"):FireAllClients({ text = "⚡ PERIMETER POWER SABOTAGED — main gate stuck open!", color = Config.Teams.Gang.Color, kind = "alert" })
	services.DataService.Grant(player, { credits = 60, xp = 40 }, "sabotage")
	return true
end

handlers.SalvageCrate = function(player, part)
	local uid = part:GetAttribute("Uid")
	salvageLooted[player] = salvageLooted[player] or {}
	local t = salvageLooted[player][uid]
	if t and os.clock() < t then
		notify(player, ("Already picked clean. Check back in %ds"):format(math.ceil(t - os.clock())), Config.Palette.TextDim, "info", 1.5)
		return false
	end
	local count = player:GetAttribute("Salvage") or 0
	if count >= 6 then
		notify(player, "Your bag is full — drop salvage at the Hideout stash.", Config.Palette.Warn, "info", 2)
		return false
	end
	salvageLooted[player][uid] = os.clock() + 120
	player:SetAttribute("Salvage", count + 1)
	notify(player, ("Salvage +1 (%d/6)"):format(count + 1), Config.Palette.Good, "info", 1.5)
	return true
end

handlers.GangStash = function(player)
	local count = player:GetAttribute("Salvage") or 0
	if count <= 0 then
		notify(player, "No salvage to drop. Loot crates around the outskirts & sewer.", Config.Palette.Warn, "info", 2)
		return false
	end
	player:SetAttribute("Salvage", 0)
	services.DataService.Grant(player, { credits = 30 * count, xp = 15 * count }, "salvage")
	services.DataService.IncStat(player, "deliveries", count)
	notify(player, ("Stashed %d salvage! +%d credits"):format(count, 30 * count), Config.Palette.Good, "reward")
	return true
end

handlers.Workbench = function(player)
	notify(player, "Something loud is taking shape...", Config.Teams.Gang.Color, "info", 2)
	return true
end

local function grantSecret(player, id, text)
	local data = services.DataService.Get(player)
	if not data or data.secrets[id] then
		if text then
			Remotes.Get("Fx"):FireClient(player, { kind = "note", text = text })
		end
		return false
	end
	data.secrets[id] = true
	services.DataService.IncStat(player, "secrets", 1)
	services.DataService.Grant(player, Config.Rewards.Secret, "secret")
	services.DataService.Sync(player, { "secrets" })
	Remotes.Get("Fx"):FireClient(player, { kind = "secret", text = text })
	notify(player, ("SECRET FOUND! +%d credits"):format(Config.Rewards.Secret.credits), Config.Palette.Gold, "reward")
	return true
end
InteractionService.GrantSecret = grantSecret

handlers.ClueNote = function(player, part)
	local data = services.DataService.Get(player)
	local uid = part:GetAttribute("Uid")
	local first = data and not data.clues[uid]
	if data then
		data.clues[uid] = true
		services.DataService.Sync(player, { "clues" })
	end
	Remotes.Get("Fx"):FireClient(player, { kind = "note", text = part:GetAttribute("Text") or "..." })
	if first then
		services.DataService.Grant(player, { credits = 25, xp = 20 }, "clue")
	end
	return true
end

handlers.SecretValve = function(player)
	InteractionService.ForceDoor("SecretWall", 25)
	Remotes.Get("Fx"):FireClient(player, { kind = "shake", strength = 0.4 })
	grantSecret(player, "secret_wall", "With a groan, part of the tunnel wall slides away...")
	return true
end

handlers.SecretExperiment = function(player, part)
	Remotes.Get("Fx"):FireClient(player, { kind = "note", text = part:GetAttribute("Text") or "An experiment hums quietly." })
	return true
end

handlers.LanceCase = function(player)
	notify(player, "The case hisses open...", Config.Palette.Gold, "info", 2)
	return true
end

handlers.Secret = function(player, part)
	grantSecret(player, part:GetAttribute("SecretId") or part:GetAttribute("Uid"), part:GetAttribute("Text"))
	return true, false
end

handlers.DoNotPress = function(player, part)
	local ok = stationReady("button", 4)
	if not ok then
		return false
	end
	Remotes.Get("Fx"):FireAllClients({ kind = "confetti", position = part.Position })
	Remotes.Get("Notify"):FireAllClients({ text = ("%s pressed the button. Of course they did."):format(player.DisplayName), color = Config.Palette.Gold, kind = "feed" })
	grantSecret(player, "do_not_press", "It said DO NOT PRESS. You pressed it. Science thanks you.")
	return true, false
end

local function uiHandler(ui, tab)
	return function(player)
		Remotes.Get("Fx"):FireClient(player, { kind = "open_ui", ui = ui, tab = tab })
		return true, false
	end
end
handlers.MissionBoard = uiHandler("Missions")
handlers.LabTerminal = uiHandler("Lab")
handlers.ShopKiosk = uiHandler("Shop")
handlers.TeamKiosk = uiHandler("Teams")
handlers.ArmoryRack = uiHandler("Shop", "Gear")
handlers.IndexTerminal = uiHandler("Index")

-- ---------------------------------------------------------------- prompt wiring

local wired = {}

local function onTriggered(player, part)
	local now = os.clock()
	if useCooldown[player] and now - useCooldown[player] < 0.35 then
		return
	end
	useCooldown[player] = now
	if not part.Parent then
		return
	end
	local group = part:GetAttribute("Group")
	local teams = part:GetAttribute("Teams")
	if teams and teams ~= "" then
		local allowed = Util.SplitCsv(teams)
		if not allowed[teamKey(player) or ""] then
			return
		end
	end
	if part:GetAttribute("MissionOnly") and not services.MissionService.WantsGroup(player, group) then
		notify(player, "Nothing to do here right now — check the MISSIONS board.", Config.Palette.TextDim, "info", 2)
		return
	end
	local h = handlers[group]
	if not h then
		return
	end
	local ok, counts = h(player, part)
	if counts == nil then
		counts = ok
	end
	if ok and counts then
		services.MissionService.ReportInteract(player, group, part:GetAttribute("Uid") or part:GetFullName())
	end
end

local function wire(part)
	if wired[part] or not part:IsA("BasePart") then
		return
	end
	local group = part:GetAttribute("Group")
	if not group then
		return
	end
	wired[part] = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Interact"
	prompt.ActionText = part:GetAttribute("Action") or "Use"
	prompt.ObjectText = part:GetAttribute("Object") or group
	prompt.HoldDuration = part:GetAttribute("Hold") or 0.5
	prompt.MaxActivationDistance = part:GetAttribute("Reach") or 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt:SetAttribute("Group", group)
	prompt:SetAttribute("Teams", part:GetAttribute("Teams"))
	prompt:SetAttribute("MissionOnly", part:GetAttribute("MissionOnly"))
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		onTriggered(player, part)
	end)
	part.Destroying:Connect(function()
		wired[part] = nil
	end)
end

-- same path as a ProximityPrompt trigger (used by the Studio self-test)
InteractionService.Trigger = onTriggered

function InteractionService.OnMissionFailed(player, missionId)
	if player:GetAttribute("Carrying") == "Cargo" then
		player:SetAttribute("Carrying", nil)
	end
end

function InteractionService.Init(registry)
	services = registry
	map = workspace:WaitForChild("Map", 30)
	keycardFolder = Instance.new("Folder")
	keycardFolder.Name = "Keycards"
	keycardFolder.Parent = map
	workspace:SetAttribute("SectorCPower", false)
end

function InteractionService.Start()
	setupDoors()
	for _, p in ipairs(CollectionService:GetTagged("Interactable")) do
		wire(p)
	end
	CollectionService:GetInstanceAddedSignal("Interactable"):Connect(wire)
	task.spawn(doorLoop)

	-- keycard spawner
	task.spawn(function()
		task.wait(5)
		spawnKeycard()
		while true do
			task.wait(40)
			spawnKeycard()
		end
	end)

	Players.PlayerRemoving:Connect(function(p)
		useCooldown[p] = nil
		salvageLooted[p] = nil
		local d = activeDrills[p]
		if d then
			for _, t in ipairs(d.targets) do
				if t.Parent then
					t:Destroy()
				end
			end
			activeDrills[p] = nil
		end
	end)
end

return InteractionService
