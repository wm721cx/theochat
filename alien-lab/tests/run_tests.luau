-- ALIEN LAB automated checks (run from alien-lab/:  lune run tests/run_tests.luau)
--  1. pure logic: LabGrid placement rules, XP / tier curves
--  2. integrity: missions <-> map interactables/markers, links, doors, remotes, handlers, props
--  3. mocked end-to-end MissionService flow (accept, progress, alt steps, rewards, chain advance)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local passed, failed = 0, 0
local function check(cond, msg)
	if cond then
		passed += 1
	else
		failed += 1
		print("  FAIL: " .. msg)
	end
end
local function section(name)
	print("== " .. name)
end

-- ------------------------------------------------------------------ module loader
-- Loads src modules with a fake `script` / `game` so `require(script.Parent.X)` works.
local SHARED = "src/ReplicatedStorage/Shared/"
local cache = {}
local overrides = {}

local baseEnv = {
	Color3 = roblox.Color3,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	CFrame = roblox.CFrame,
	Enum = roblox.Enum,
	UDim2 = roblox.UDim2,
	math = math,
	string = string,
	table = table,
	pairs = pairs,
	ipairs = ipairs,
	next = next,
	type = type,
	typeof = typeof,
	tostring = tostring,
	tonumber = tonumber,
	select = select,
	error = error,
	assert = assert,
	pcall = pcall,
	print = print,
	warn = print,
	setmetatable = setmetatable,
	getmetatable = getmetatable,
	os = os,
	coroutine = coroutine,
	rawget = rawget,
	rawset = rawset,
}

local function fakeScript(dir)
	return setmetatable({}, {
		__index = function(_, k)
			if k == "Parent" then
				return setmetatable({}, {
					__index = function(_, name)
						return { __path = dir .. name .. ".luau" }
					end,
				})
			end
			return nil
		end,
	})
end

local loadPath
local function fakeRequire(mod)
	if type(mod) == "table" and mod.__path then
		return loadPath(mod.__path)
	end
	error("unsupported require target")
end

function loadPath(path, extraEnv)
	if overrides[path] then
		return overrides[path]
	end
	if cache[path] then
		return cache[path]
	end
	local dir = path:match("^(.*/)")
	-- Lune copies the environment's own keys, so build a flat table
	local env = { script = fakeScript(dir), require = fakeRequire }
	for k, v in pairs(baseEnv) do
		env[k] = v
	end
	for k, v in pairs(extraEnv or {}) do
		env[k] = v
	end
	local fn = luau.load(fs.readFile(path), { debugName = path, environment = env })
	local result = fn()
	cache[path] = result
	return result
end

-- ------------------------------------------------------------------ 1. pure logic
section("LabGrid / LabConfig")
local LabConfig = loadPath(SHARED .. "LabConfig.luau")
local LabGrid = loadPath(SHARED .. "LabGrid.luau")
do
	local w, d = LabGrid.Footprint("Desk", 0)
	check(w == 2 and d == 1, "Desk footprint 2x1")
	w, d = LabGrid.Footprint("Desk", 1)
	check(w == 1 and d == 2, "Desk rotated footprint 1x2")
	local lo, hi = LabGrid.BuildBounds(1)
	check(lo == 2 and hi == 8, ("level 1 bounds 2..8 (got %d..%d)"):format(lo, hi))
	lo, hi = LabGrid.BuildBounds(7)
	check(lo == 0 and hi == 10, "level 7 bounds full plot")
	check(LabGrid.InBounds("Desk", 2, 2, 0, 1), "desk at corner of level-1 area fits")
	check(not LabGrid.InBounds("Desk", 8, 2, 0, 1), "desk overhanging level-1 area rejected")
	check(not LabGrid.InBounds("Desk", 1.5, 2, 0, 1), "fractional cell rejected")
	local items = { { id = "Desk", x = 3, z = 3, r = 0, uid = 1 } }
	check(LabGrid.Overlaps(items, "Plant", 4, 3, 0), "plant overlapping desk detected")
	check(not LabGrid.Overlaps(items, "Plant", 5, 3, 0), "plant beside desk ok")
	check(not LabGrid.Overlaps(items, "FloorTile", 3, 3, 0), "floor tile under desk ok (separate layer)")
	local ctx = { level = 1, items = items, credits = 1000, unlockedPass = function()
		return false
	end }
	local ok, msg = LabGrid.Validate(ctx, "Pod", 5, 5, 0)
	check(not ok and msg and msg:find("level"), "Pod requires lab level 3")
	ok, msg = LabGrid.Validate(ctx, "NeonSign", 5, 5, 0)
	check(not ok and msg and msg:find("pass"), "NeonSign requires pass")
	ok = LabGrid.Validate(ctx, "Plant", 6, 6, 0)
	check(ok, "valid plant placement")
	ok, msg = LabGrid.Validate({ level = 1, items = {}, credits = 5 }, "Terminal", 4, 4, 0)
	check(not ok and msg:find("credits"), "insufficient credits rejected")
	ok, msg = LabGrid.Validate(ctx, "Plant", 6, 6, 5)
	check(not ok, "bad rotation rejected")
	-- round trip: cell -> local offset -> cell
	for _, id in ipairs({ "Desk", "Pod", "Reactor", "Plant" }) do
		for r = 0, 3 do
			local lx, lz = LabGrid.LocalOffset(id, 3, 4, r)
			local cx, cz = LabGrid.CellFromLocal(id, lx, lz, r)
			check(cx == 3 and cz == 4, ("round trip %s rot %d"):format(id, r))
		end
	end
	for _, id in ipairs(LabConfig.ItemOrder) do
		check(LabConfig.Items[id] ~= nil, "ItemOrder entry exists: " .. id)
	end
	local prev = 0
	for lvl = 1, LabConfig.MaxLevel do
		local need = LabConfig.XpForLevel(lvl)
		check(need > prev, "lab xp curve increasing at " .. lvl)
		prev = need
	end
end

section("Config curves")
local Config = loadPath(SHARED .. "Config.luau")
do
	local prev = 0
	for lvl = 1, 40 do
		local n = Config.XpForLevel(lvl)
		check(n > prev, "player xp increasing at " .. lvl)
		prev = n
	end
	local t, nxt = Config.TierFor(0)
	check(t == 0 and nxt == 5, "tier 0 at 0")
	t, nxt = Config.TierFor(5)
	check(t == 1 and nxt == 15, "tier 1 at 5")
	t, nxt = Config.TierFor(500)
	check(t == #Config.TierThresholds and nxt == nil, "max tier")
	for a, row in pairs(Config.Hostile) do
		check(Config.Teams[a] ~= nil, "hostile attacker team exists " .. a)
		for v in pairs(row) do
			check(Config.Teams[v] ~= nil, "hostile victim team exists " .. v)
		end
	end
end

-- ------------------------------------------------------------------ 2. integrity vs. the built place
section("Map / config integrity")
local place = roblox.deserializePlace(fs.readFile("build/AlienLab.rbxlx"))
local map = place:GetService("Workspace"):FindFirstChild("Map")
check(map ~= nil, "Map exists in place")
local groups, markers, uids = {}, {}, {}
for _, d in ipairs(map:GetDescendants()) do
	if d:HasTag("Interactable") then
		local g = d:GetAttribute("Group")
		groups[g] = (groups[g] or 0) + 1
		local uid = d:GetAttribute("Uid")
		check(uid ~= nil, "interactable has Uid: " .. d:GetFullName())
		check(not uids[uid], "Uid unique: " .. tostring(uid))
		uids[uid] = true
	end
end
for _, m in ipairs(map.Markers:GetChildren()) do
	markers[m.Name] = true
end
-- keycards are spawned at runtime on KeycardSpawns (up to 2 at a time)
groups.Keycard = #map.KeycardSpawns:GetChildren() > 0 and 1 or 0

local MissionConfig = loadPath(SHARED .. "MissionConfig.luau")
local WeaponConfig = loadPath(SHARED .. "WeaponConfig.luau")
local AlienConfig = loadPath(SHARED .. "AlienConfig.luau")
local KNOWN_EVENTS = {
	breakout = true, keycard_used = true, escape = true, safe = true, experiment = true, mutation = true,
	arrest = true, range_drill = true, breach_secured = true, capture_escapee = true, shelter = true,
}
local function checkStep(id, st, label)
	if st.type == "interact" then
		local have = groups[st.target] or 0
		check(have >= st.count, ("%s %s: map has %d '%s' (needs %d)"):format(id, label, have, st.target, st.count))
	elseif st.type == "event" then
		check(KNOWN_EVENTS[st.target] == true, ("%s %s: event '%s' is reported somewhere"):format(id, label, st.target))
	else
		check(false, id .. " unknown step type " .. tostring(st.type))
	end
	if st.marker then
		check(markers[st.marker] == true, ("%s %s: marker '%s' exists"):format(id, label, st.marker))
	end
end
for id, def in pairs(MissionConfig.Missions) do
	check(def.team == "Any" or Config.Teams[def.team] ~= nil, id .. " team valid")
	if def.requires then
		check(MissionConfig.Missions[def.requires] ~= nil, id .. " requires existing mission")
	end
	if def.reward and def.reward.weapon then
		check(WeaponConfig.Weapons[def.reward.weapon] ~= nil, id .. " reward weapon exists")
	end
	for i, st in ipairs(def.steps) do
		checkStep(id, st, "step " .. i)
		if st.alt then
			checkStep(id, st.alt, "alt " .. i)
		end
	end
end

-- every event name in KNOWN_EVENTS is actually reported in server code
local serverSrc = ""
for _, f in ipairs(fs.readDir("src/ServerScriptService/Server/Services")) do
	serverSrc ..= fs.readFile("src/ServerScriptService/Server/Services/" .. f)
end
for ev in pairs(KNOWN_EVENTS) do
	check(serverSrc:find('ReportEvent%([^,]+, "' .. ev .. '"') ~= nil, "server reports event '" .. ev .. "'")
end

-- every interactable group has a server handler
local iSrc = fs.readFile("src/ServerScriptService/Server/Services/InteractionService.luau")
for g in pairs(groups) do
	check(iSrc:find("handlers%." .. g .. " = ") ~= nil, "InteractionService handles group '" .. g .. "'")
end

-- every Link points to a marker; every Teams/Access value is a real team key
local teamKeys = {}
for k in pairs(Config.Teams) do
	teamKeys[k] = true
end
for _, d in ipairs(map:GetDescendants()) do
	local link = d:GetAttribute("Link")
	if link then
		check(markers[link] == true, ("Link '%s' on %s has a marker"):format(link, d:GetFullName()))
	end
	for _, attr in ipairs({ "Teams", "Access" }) do
		local v = d:GetAttribute(attr)
		if v and v ~= "" and v ~= "All" then
			for t in string.gmatch(v, "[^,]+") do
				check(teamKeys[t] == true, ("%s '%s' on %s is a team key"):format(attr, t, d:GetFullName()))
			end
		end
	end
end
-- links created at runtime (lab Teleporter item)
check(markers["LobbyWarpArrive"] == true, "LobbyWarpArrive marker exists (lab teleporter item)")
check(markers["DroneBay"] == true, "DroneBay marker exists")

-- spawns for every team + lobby + safe
local spawnNames = {}
for _, s in ipairs(map.Spawns:GetChildren()) do
	spawnNames[s.Name] = (spawnNames[s.Name] or 0) + 1
end
for k, def in pairs(Config.Teams) do
	check((spawnNames[def.Spawn] or 0) > 0, "spawn exists for " .. k)
end
check((spawnNames.Lobby or 0) > 0 and (spawnNames.RatSafe or 0) > 0, "Lobby + RatSafe spawns exist")

-- zones / doors used by code
for _, z in ipairs({ "CellBlock", "Perimeter", "Hideout", "MutationPod" }) do
	check(map.Zones:FindFirstChild(z) ~= nil, "zone " .. z)
end
for _, dname in ipairs({ "MainGate", "VaultDoor", "SecretWall" }) do
	local door = map.Doors:FindFirstChild(dname)
	check(door ~= nil and door:FindFirstChild("Sensor") ~= nil, "door " .. dname .. " with Sensor")
end
for _, door in ipairs(map.Doors:GetChildren()) do
	local hasLeaf = false
	for _, c in ipairs(door:GetChildren()) do
		if c.Name:sub(1, 4) == "Leaf" then
			hasLeaf = true
		end
	end
	check(hasLeaf and door:FindFirstChild("Sensor") ~= nil, "door has leaf + sensor: " .. door.Name)
end
check(#map.KeycardSpawns:GetChildren() >= 3, "keycard spawns")
for _, rn in ipairs({ "FacilityRange", "HQRange" }) do
	local r = map.Ranges:FindFirstChild(rn)
	check(r ~= nil and #r:GetChildren() >= 5, "range " .. rn .. " has 5 spots")
end
-- 12 lab plots with matching signs
local plotN = 0
for _, p in ipairs(map.LabDistrict.Plots:GetChildren()) do
	plotN += 1
	check(map.LabDistrict.Signs:FindFirstChild("Sign_" .. tostring(p:GetAttribute("Index"))) ~= nil, "sign for plot " .. tostring(p:GetAttribute("Index")))
end
check(plotN == 12, "12 lab plots")
-- mission board
local boards = 0
for _, d in ipairs(map:GetDescendants()) do
	if d:HasTag("MissionBoardScreen") then
		boards += 1
	end
end
check(boards >= 1, "physical MISSIONS board exists")

-- remotes used in code exist
local remotesSrc = fs.readFile(SHARED .. "Remotes.luau")
local function scanRemotes(dir)
	for _, f in ipairs(fs.readDir(dir)) do
		local path = dir .. "/" .. f
		if fs.isDir(path) then
			scanRemotes(path)
		elseif f:match("%.luau$") then
			for name in fs.readFile(path):gmatch('Remotes%.Get%("([%w_]+)"%)') do
				check(remotesSrc:find('"' .. name .. '"') ~= nil, ("remote '%s' (used in %s) is defined"):format(name, f))
			end
		end
	end
end
scanRemotes("src")

-- alien/weapon config sanity
for key, form in pairs(AlienConfig.Forms) do
	check(AlienConfig.Abilities[form.Ability] ~= nil, "form " .. key .. " ability exists")
end
for _, key in ipairs(AlienConfig.Order) do
	check(AlienConfig.Forms[key] ~= nil, "alien order entry " .. key)
end
for id, w in pairs(WeaponConfig.Weapons) do
	for t in pairs(w.Teams) do
		check(Config.Teams[t] ~= nil, id .. " team " .. t)
	end
	check(table.find(WeaponConfig.Order, id) ~= nil, id .. " in weapon order")
	if w.Kind == "Hitscan" or w.Kind == "Projectile" then
		check(w.Energy ~= nil and w.Recharge ~= nil, id .. " has energy/recharge")
	end
end
local wsSrc = fs.readFile("src/ServerScriptService/Server/Services/WeaponService.luau")
for id in pairs(WeaponConfig.Weapons) do
	check(wsSrc:find("builders%." .. id .. " = ") ~= nil, "tool builder for " .. id)
end
local propSrc = fs.readFile(SHARED .. "PropLibrary.luau")
for id in pairs(LabConfig.Items) do
	check(propSrc:find("builders%." .. id .. " = ") ~= nil, "prop builder for " .. id)
end

-- ------------------------------------------------------------------ 3. mocked MissionService
section("MissionService (mocked)")
do
	local notifications, granted = {}, {}
	local fakeRemote = {
		FireClient = function(_, _p, payload)
			table.insert(notifications, payload)
		end,
		FireAllClients = function() end,
	}
	overrides[SHARED .. "Remotes.luau"] = {
		Get = function()
			return setmetatable({}, { __index = fakeRemote, __newindex = function() end })
		end,
	}
	local function newPlayer(team)
		local attrs = { TeamKey = team }
		return {
			UserId = 1,
			Name = "Tester",
			DisplayName = "Tester",
			GetAttribute = function(_, k)
				return attrs[k]
			end,
			SetAttribute = function(_, k, v)
				attrs[k] = v
			end,
		}
	end
	local data = {
		credits = 0,
		stats = {},
		missions = { completed = {}, active = nil },
		clues = {},
		weapons = {},
	}
	local unlocked = {}
	local services = {
		DataService = {
			Get = function()
				return data
			end,
			MarkDirty = function() end,
			Sync = function() end,
			Grant = function(_, reward)
				table.insert(granted, reward)
				data.credits += reward.credits or 0
				return reward.credits or 0
			end,
			IncStat = function(_, stat, n)
				data.stats[stat] = (data.stats[stat] or 0) + (n or 1)
			end,
		},
		WeaponService = {
			Unlock = function(_, w)
				unlocked[w] = true
			end,
		},
	}
	local fakeGame = {
		GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return {
					WaitForChild = function()
						return setmetatable({}, { __index = function(_, n)
							return { __path = SHARED .. n .. ".luau" }
						end })
					end,
				}
			end
			return { GetPlayers = function()
				return {}
			end }
		end,
	}
	local MissionService = loadPath("src/ServerScriptService/Server/Services/MissionService.luau", {
		game = fakeGame,
		workspace = { GetServerTimeNow = function()
			return os.clock()
		end },
		task = { spawn = function() end, wait = function() end },
	})
	MissionService.Init(services)

	local sci = newPlayer("Scientist")
	check(not MissionService.IsAvailable(sci, "sci_samples"), "sci_samples locked before sci_calibrate")
	check(MissionService.Accept(sci, "sci_calibrate"), "accept sci_calibrate")
	check(MissionService.WantsGroup(sci, "Scanner"), "wants Scanner")
	MissionService.ReportInteract(sci, "Scanner", "s1")
	MissionService.ReportInteract(sci, "Scanner", "s1") -- same scanner twice must not count
	check(data.missions.active.progress == 1, "duplicate interact ignored")
	MissionService.ReportInteract(sci, "Scanner", "s2")
	MissionService.ReportInteract(sci, "Scanner", "s3")
	check(data.missions.completed.sci_calibrate == 1, "sci_calibrate completed")
	check(data.credits == 120, "reward credits granted (got " .. data.credits .. ")")
	check(data.missions.active and data.missions.active.id == "sci_samples", "chain auto-advanced to sci_samples")
	-- multi-step mission
	MissionService.ReportInteract(sci, "Centrifuge", "c1")
	check(data.missions.active.step == 1 and data.missions.active.progress == 0, "out-of-order step ignored")
	MissionService.ReportInteract(sci, "SampleCrate", "x1")
	check(data.missions.active.step == 2, "advanced to step 2")
	MissionService.ReportInteract(sci, "Centrifuge", "c1")
	MissionService.ReportInteract(sci, "AnalysisTerminal", "a1")
	check(data.missions.completed.sci_samples == 1, "sci_samples completed")
	-- repeat reward multiplier
	MissionService.Abandon(sci)
	check(MissionService.Accept(sci, "sci_calibrate"), "repeatable mission re-accepted")
	local before = data.credits
	for i = 1, 3 do
		MissionService.ReportInteract(sci, "Scanner", "r" .. i)
	end
	check(data.credits - before == 60, "repeat pays half (got " .. (data.credits - before) .. ")")
	-- alt step path + weapon reward (Security)
	data.missions = { completed = { sec_patrol = 1, sec_arrest = 1, sec_drive = 1 }, active = nil }
	local sec = newPlayer("Security")
	check(MissionService.Accept(sec, "sec_protocol"), "accept sec_protocol")
	MissionService.ReportEvent(sec, "range_drill")
	MissionService.ReportEvent(sec, "range_drill")
	check(data.missions.active.step == 2, "alt path completed step 1")
	MissionService.ReportEvent(sec, "arrest")
	MissionService.ReportEvent(sec, "arrest")
	MissionService.ReportEvent(sec, "arrest")
	check(data.missions.completed.sec_protocol == 1, "sec_protocol completed")
	check(unlocked.IonRifle == true, "Ion Rifle unlocked by mission")
	-- wrong team / hidden missions
	local rat = newPlayer("LabRat")
	check(not MissionService.IsAvailable(rat, "sci_calibrate"), "rat cannot take scientist mission")
	data.missions = { completed = {}, active = nil }
	check(not MissionService.IsAvailable(rat, "secret_labbelow"), "secret mission hidden until a clue is read")
	data.clues = { clue_1 = true }
	check(MissionService.IsAvailable(rat, "secret_labbelow"), "secret mission visible after a clue")
	-- team change clears incompatible mission and auto-picks first one
	MissionService.Accept(rat, "rat_breakout")
	rat:SetAttribute("TeamKey", "Gang")
	MissionService.OnTeamChanged(rat, "LabRat", "Gang")
	check(data.missions.active and data.missions.active.id == "gang_salvage", "team change -> first gang mission")
	check(#notifications > 0, "notifications sent")
end

-- ------------------------------------------------------------------ 4. mocked EscapeService
section("EscapeService (mocked, real map zones)")
do
	local events, drones, recalled = {}, 0, 0
	local wsAttrs = {}
	local function newPlayer(name, team)
		local attrs = { TeamKey = team, RatState = team == "LabRat" and "Contained" or nil }
		return {
			Name = name,
			DisplayName = name,
			UserId = #name,
			GetAttribute = function(_, k)
				return attrs[k]
			end,
			SetAttribute = function(_, k, v)
				attrs[k] = v
			end,
		}
	end
	local rat = newPlayer("Rat", "LabRat")
	local guard = newPlayer("Guard", "Security")
	local players = { rat, guard }
	local positions = { [rat] = roblox.Vector3.new(75, 4, -60), [guard] = roblox.Vector3.new(0, 4, 0) }
	local noop = function() end
	local signal = { Connect = noop }
	local services = {
		TeamService = {
			PlayersOn = function(key)
				local out = {}
				for _, p in ipairs(players) do
					if p:GetAttribute("TeamKey") == key then
						table.insert(out, p)
					end
				end
				return out
			end,
		},
		CharacterService = {
			GetRoot = function(p)
				return { Position = positions[p] }
			end,
			SetSpeedMod = noop,
			ClearSpeedMod = noop,
		},
		DataService = { Grant = noop, IncStat = noop },
		MissionService = {
			ReportEvent = function(p, ev)
				events[ev] = (events[ev] or 0) + 1
			end,
		},
		DroneService = {
			Deploy = function(_, n)
				drones += n
			end,
			ReleaseTarget = noop,
			RecallAll = function()
				recalled += 1
			end,
		},
		InteractionService = { CloseCellDoors = noop },
	}
	overrides[SHARED .. "Remotes.luau"] = {
		Get = function()
			return { FireClient = noop, FireAllClients = noop }
		end,
	}
	local fakeGame = {
		GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return {
					WaitForChild = function()
						return setmetatable({}, { __index = function(_, n)
							return { __path = SHARED .. n .. ".luau" }
						end })
					end,
				}
			end
			return { GetPlayers = function()
				return players
			end, PlayerRemoving = signal }
		end,
	}
	local fakeWorkspace = {
		WaitForChild = function()
			return map
		end,
		GetAttribute = function(_, k)
			return wsAttrs[k]
		end,
		SetAttribute = function(_, k, v)
			wsAttrs[k] = v
		end,
		GetServerTimeNow = function()
			return os.clock()
		end,
	}
	local Escape = loadPath("src/ServerScriptService/Server/Services/EscapeService.luau", {
		game = fakeGame,
		workspace = fakeWorkspace,
		task = { spawn = noop, wait = noop, delay = noop },
	})
	Escape.Init(services)
	local V = roblox.Vector3.new

	Escape.Tick()
	check(rat:GetAttribute("RatState") == "Contained", "rat in cell stays Contained")
	check(wsAttrs.AlarmLevel == 0, "no alarm while contained")

	positions[rat] = V(75, 4, 0) -- main hall
	Escape.Tick()
	check(rat:GetAttribute("RatState") == "Loose", "leaving the cell block -> Loose")
	check(events.breakout == 1, "breakout event reported")
	Escape.Tick()
	check(wsAttrs.AlarmLevel == 1, "breach alarm level 1")

	positions[rat] = V(-80, -38, 40) -- sewer hub (outside nothing yet, underground)
	Escape.Tick()
	check(rat:GetAttribute("RatState") == "Loose", "being in the sewer is not an escape")

	positions[rat] = V(205, 4, 78) -- storm drain exit, outside the fence
	Escape.Tick()
	check(rat:GetAttribute("RatState") == "Escaped", "outside the fence -> Escaped")
	check(events.escape == 1, "escape event reported")
	check(wsAttrs.RedActive == true and wsAttrs.AlarmLevel == 2, "Red Response activated, alarm 2")
	check(drones == 2, "no Red players -> 2 drones deployed")

	positions[rat] = V(215, 4, 260) -- inside the Gang Hideout
	Escape.Tick()
	check(rat:GetAttribute("RatState") == "Safe", "hideout -> Safe")
	check(events.safe == 1, "safe event reported")
	check(rat:GetAttribute("InHideout") == true, "InHideout flag set")
	Escape.Tick()
	check(wsAttrs.RedActive == false and recalled >= 1, "response stands down when no escapees remain")
	check(wsAttrs.AlarmLevel == 0, "alarm cleared")

	-- dies / respawns in a cell (not arrested): the next escape must count again
	rat:SetAttribute("RatState", "Contained")
	Escape.ResetFlags(rat)
	positions[rat] = V(75, 4, 0)
	Escape.Tick()
	positions[rat] = V(0, 4, 150)
	Escape.Tick()
	check(events.escape == 2, "second escape after respawn is reported again")
	check(wsAttrs.RedActive == true, "Red Response re-activates on the second escape")
	-- security can silence a breach alarm
	local ok = Escape.TryResetAlarm(guard)
	check(ok == true, "security resets alarm while it is active")
end

print(("\n%d passed, %d failed"):format(passed, failed))
process.exit(failed == 0 and 0 or 1)
