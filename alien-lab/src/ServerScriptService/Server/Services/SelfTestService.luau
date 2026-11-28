--!nonstrict
-- STUDIO-ONLY automated self-test. Press "RUN SELF-TEST" in the Menu while playing in
-- Roblox Studio. It drives the tester's real character through the game's systems in the
-- real engine, reports ✔/✘ for each check (on screen + Output), then restores the
-- tester's data, team and position. It never runs in a published game.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)
local Config = require(Shared.Config)

local SelfTestService = {}
SelfTestService.Name = "SelfTestService"

local services
local running = false

local function waitFor(fn, timeout)
	local t0 = os.clock()
	while os.clock() - t0 < (timeout or 5) do
		local ok, v = pcall(fn)
		if ok and v then
			return true
		end
		task.wait(0.1)
	end
	return false
end

local function tagged(group, filter)
	local out = {}
	for _, p in ipairs(CollectionService:GetTagged("Interactable")) do
		if p:GetAttribute("Group") == group and p:IsDescendantOf(workspace) and (not filter or filter(p)) then
			table.insert(out, p)
		end
	end
	return out
end

local function root(p)
	return services.CharacterService.GetRoot(p)
end

local function tp(p, pos)
	services.CharacterService.TeleportTo(p, CFrame.new(pos))
end

local function door(name)
	local map = workspace:FindFirstChild("Map")
	return map and map.Doors:FindFirstChild(name)
end

local function run(tester)
	local results = { pass = 0, fail = 0 }
	local function report(name, ok, detail)
		if ok then
			results.pass += 1
		else
			results.fail += 1
		end
		local line = (ok and "✔ " or "✘ ") .. name .. ((detail and detail ~= "") and ("  — " .. tostring(detail)) or "")
		print("[SELF-TEST] " .. line)
		Remotes.Get("SelfTest"):FireClient(tester, { line = line, ok = ok, pass = results.pass, fail = results.fail })
	end
	local function test(name, fn)
		local ok, res, detail = pcall(fn)
		if not ok then
			report(name, false, "error: " .. tostring(res))
		else
			report(name, res == true, detail)
		end
	end
	local function trigger(p, part)
		services.InteractionService.Trigger(p, part)
		task.wait(0.45) -- interaction cooldown is 0.35 s
	end

	local DataService = services.DataService
	local data = DataService.Get(tester)
	if not data then
		report("Player data loaded", false, "no data yet — wait a few seconds and run again")
		return results
	end
	local snapshot = Util.DeepCopy(data)
	local originalTeam = tester:GetAttribute("TeamKey")
	tester:SetAttribute("SelfTesting", true)

	-- ------------------------------------------------------------ world
	test("Server booted (ServerReady)", function()
		return workspace:GetAttribute("ServerReady") == true
	end)
	test("Map present (facility, exterior, sewer, district)", function()
		local m = workspace:FindFirstChild("Map")
		return m ~= nil and m:FindFirstChild("Facility") ~= nil and m:FindFirstChild("Exterior") ~= nil and m:FindFirstChild("Sewer") ~= nil and m:FindFirstChild("LabDistrict") ~= nil
	end)
	test("Every interactable has a prompt", function()
		local missing = 0
		local total = 0
		for _, p in ipairs(CollectionService:GetTagged("Interactable")) do
			if p:IsDescendantOf(workspace) then
				total += 1
				if not p:FindFirstChild("Interact") then
					missing += 1
				end
			end
		end
		return missing == 0, ("%d interactables, %d without prompt"):format(total, missing)
	end)
	test("Signs have text (SurfaceGui)", function()
		local missing = 0
		for _, p in ipairs(CollectionService:GetTagged("Sign")) do
			if not p:FindFirstChild("SignGui") then
				missing += 1
			end
		end
		return missing == 0, missing .. " signs without text"
	end)
	test("Always daytime (clock is locked)", function()
		Lighting.ClockTime = 21
		task.wait(0.2)
		return math.abs(Lighting.ClockTime - Config.Lighting.ClockTime) < 0.05, "ClockTime=" .. Lighting.ClockTime
	end)
	test("Lab plot assigned to tester", function()
		return tester:GetAttribute("PlotIndex") ~= nil, "plot " .. tostring(tester:GetAttribute("PlotIndex"))
	end)

	-- ------------------------------------------------------------ Lab Rat flow
	test("Join Lab Rat -> spawns in a cell as an alien", function()
		services.TeamService.Assign(tester, "LabRat")
		local ok = waitFor(function()
			local c = tester.Character
			return c and c:FindFirstChild("AlienParts") and tester:GetAttribute("Form") ~= nil
		end, 12)
		task.wait(1)
		local r = root(tester)
		local inCell = r and services.EscapeService.InZone("CellBlock", r.Position)
		return ok and inCell and tester:GetAttribute("RatState") == "Contained", r and ("pos " .. tostring(r.Position)) or "no character"
	end)
	test("Spawn protection then breakout -> Loose + breach alarm", function()
		waitFor(function()
			return not tester:GetAttribute("Protected")
		end, 8)
		tp(tester, Vector3.new(75, 5, 0))
		local ok = waitFor(function()
			return tester:GetAttribute("RatState") == "Loose"
		end, 3)
		local alarm = waitFor(function()
			return (workspace:GetAttribute("AlarmLevel") or 0) >= 1
		end, 2)
		return ok and alarm, "state " .. tostring(tester:GetAttribute("RatState")) .. ", alarm " .. tostring(workspace:GetAttribute("AlarmLevel"))
	end)
	test("Ability: Pounce starts a server cooldown", function()
		services.AbilityService.Use(tester, "Pounce", Vector3.new(0, 0, -1))
		local cd = tester:GetAttribute("CD_Pounce")
		return cd ~= nil and cd > workspace:GetServerTimeNow(), "cooldown until " .. tostring(cd)
	end)
	test("Ability: Swipe has its own cooldown", function()
		services.AbilityService.Use(tester, "Swipe", Vector3.new(0, 0, -1))
		return (tester:GetAttribute("CD_Swipe") or 0) > workspace:GetServerTimeNow()
	end)
	test("Transform into Fast alien (VFX + rebuild + stats)", function()
		data.forms.Fast = true
		local ok, msg = services.CharacterService.Transform(tester, "Fast", false)
		local c = tester.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local good = ok and tester:GetAttribute("Form") == "Fast" and c:FindFirstChild("AlienParts") ~= nil and hum and hum.MaxHealth == 85
		return good, ok and ("WalkSpeed " .. (hum and hum.WalkSpeed or -1)) or tostring(msg)
	end)
	test("Ability: Hyper Dash boosts speed", function()
		services.AbilityService.Use(tester, "HyperDash", Vector3.new(0, 0, -1))
		local hum = tester.Character:FindFirstChildOfClass("Humanoid")
		return hum.WalkSpeed >= 30, "WalkSpeed " .. hum.WalkSpeed
	end)
	test("Escape past the fence -> Escaped + RED RESPONSE + drones", function()
		tp(tester, Vector3.new(0, 5, 150))
		local ok = waitFor(function()
			return tester:GetAttribute("RatState") == "Escaped"
		end, 3)
		local red = waitFor(function()
			return workspace:GetAttribute("RedActive") == true
		end, 2)
		local drones = workspace:FindFirstChild("Drones")
		local n = drones and #drones:GetChildren() or 0
		local reds = #services.TeamService.PlayersOn("Red")
		return ok and red and (reds > 0 or n >= 1), ("state %s, red %s, drones %d"):format(tostring(tester:GetAttribute("RatState")), tostring(workspace:GetAttribute("RedActive")), n)
	end)
	test("Reach the Gang Hideout -> Safe (no damage inside)", function()
		tp(tester, Vector3.new(215, 5, 262))
		local ok = waitFor(function()
			return tester:GetAttribute("RatState") == "Safe" and tester:GetAttribute("InHideout") == true
		end, 3)
		local safe = services.CharacterService.IsSafeFromDamage(tester)
		local stood = waitFor(function()
			return workspace:GetAttribute("RedActive") == false
		end, 3)
		return ok and safe and stood, "red stood down: " .. tostring(stood)
	end)

	-- ------------------------------------------------------------ Security flow
	test("Join Security -> uniform + gear in backpack", function()
		services.TeamService.Assign(tester, "Security")
		local ok = waitFor(function()
			local bp = tester:FindFirstChildOfClass("Backpack")
			local c = tester.Character
			return bp and c and c:FindFirstChild("Uniform") and bp:FindFirstChild("Pulse Pistol") and bp:FindFirstChild("Handcuffs") and bp:FindFirstChild("Stun Baton")
		end, 12)
		return ok
	end)
	test("Security door opens for staff, then closes", function()
		waitFor(function()
			return not tester:GetAttribute("Protected")
		end, 6)
		tp(tester, Vector3.new(-75, 5, -1))
		local opened = waitFor(function()
			return door("SecurityDoor"):GetAttribute("Open") == true
		end, 3)
		tp(tester, Vector3.new(-30, 5, 40))
		local closed = waitFor(function()
			return door("SecurityDoor"):GetAttribute("Open") == false
		end, 4)
		return opened and closed, ("opened %s, closed %s"):format(tostring(opened), tostring(closed))
	end)
	test("Pulse Pistol fires (server energy drops)", function()
		local tool = tester.Backpack:FindFirstChild("Pulse Pistol") or tester.Character:FindFirstChild("Pulse Pistol")
		tester.Character:FindFirstChildOfClass("Humanoid"):EquipTool(tool)
		task.wait(0.3)
		local before = tool:GetAttribute("Energy")
		local head = tester.Character:FindFirstChild("Head")
		services.WeaponService.Fire(tester, "PulsePistol", head.Position, Vector3.new(0, 0, 1))
		return tool:GetAttribute("Energy") == before - 1, ("energy %s -> %s"):format(tostring(before), tostring(tool:GetAttribute("Energy")))
	end)
	test("Mission: Patrol Route (4 panels) completes + pays", function()
		local before = data.missions.completed.sec_patrol or 0
		local credits = data.credits
		local ok, msg = services.MissionService.Accept(tester, "sec_patrol", true)
		if not ok then
			return false, msg
		end
		for _, panel in ipairs(tagged("PatrolPanel")) do
			trigger(tester, panel)
		end
		return (data.missions.completed.sec_patrol or 0) == before + 1 and data.credits > credits, ("credits %d -> %d"):format(credits, data.credits)
	end)
	test("Firing-range drill: 5 targets spawn and clear", function()
		local console = tagged("RangeConsole", function(p)
			return p:GetAttribute("RangeName") == "FacilityRange"
		end)[1]
		trigger(tester, console)
		local targets = {}
		for _, t in ipairs(CollectionService:GetTagged("RangeTarget")) do
			if t:GetAttribute("Owner") == tester.UserId and t.Parent then
				table.insert(targets, t)
			end
		end
		local spawned = #targets
		for _, t in ipairs(targets) do
			services.InteractionService.OnRangeTargetHit(tester, t)
		end
		local left = 0
		for _, t in ipairs(CollectionService:GetTagged("RangeTarget")) do
			if t:GetAttribute("Owner") == tester.UserId and t.Parent then
				left += 1
			end
		end
		return spawned == 5 and left == 0, ("spawned %d, left %d"):format(spawned, left)
	end)
	test("Gate override opens the main gate", function()
		trigger(tester, tagged("GatePanel")[1])
		local ok = waitFor(function()
			return door("MainGate"):GetAttribute("Open") == true
		end, 2)
		return ok, ok and "" or "gate may be cooling down (45 s) if you ran the test twice"
	end)
	test("Secret valve opens the hidden wall", function()
		trigger(tester, tagged("SecretValve")[1])
		return waitFor(function()
			return door("SecretWall"):GetAttribute("Open") == true
		end, 2)
	end)
	test("Shop rejects buying an owned form", function()
		local ok, msg = services.ShopService.Action(tester, { action = "buyForm", form = "Basic" })
		return ok == false, tostring(msg)
	end)
	test("Lab: place and remove an item on your plot", function()
		local placed = false
		local uid
		local lab = data.lab
		for cz = 2, 8 do
			for cx = 2, 8 do
				if not placed then
					local before = #lab.slots[lab.activeSlot].items
					local ok = services.LabService.Action(tester, { action = "place", item = "Plant", x = cx, z = cz, r = 0 })
					if ok then
						placed = true
						local items = lab.slots[lab.activeSlot].items
						uid = items[#items].uid
						placed = #items == before + 1
					end
				end
			end
		end
		if not placed then
			return false, "could not place (credits / space?)"
		end
		local removed = services.LabService.Action(tester, { action = "remove", uid = uid })
		return removed == true, "uid " .. tostring(uid)
	end)

	-- ------------------------------------------------------------ Scientist flow
	test("Scientist experiment: sample -> centrifuge -> terminal", function()
		services.TeamService.Assign(tester, "Scientist")
		waitFor(function()
			return tester.Character and tester.Character:FindFirstChild("Uniform")
		end, 10)
		local before = data.stats.experiments or 0
		trigger(tester, tagged("SampleCrate")[1])
		local a = tester:GetAttribute("Carrying") == "Sample"
		trigger(tester, tagged("Centrifuge")[1])
		local b = tester:GetAttribute("Carrying") == "SpunSample"
		trigger(tester, tagged("AnalysisTerminal")[1])
		local c = (data.stats.experiments or 0) == before + 1
		return a and b and c, ("sample %s, spun %s, logged %s"):format(tostring(a), tostring(b), tostring(c))
	end)

	-- ------------------------------------------------------------ two-player arrest (Test ▸ Start with 2+ players)
	local other
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= tester and DataService.Get(p) then
			other = p
			break
		end
	end
	local otherSnap, otherTeam
	if other then
		otherSnap = Util.DeepCopy(DataService.Get(other))
		otherTeam = other:GetAttribute("TeamKey")
		test("2 players: Security downs + cuffs a loose rat", function()
			services.TeamService.Assign(tester, "Security")
			services.TeamService.Assign(other, "LabRat")
			waitFor(function()
				return other.Character and other.Character:FindFirstChild("AlienParts")
			end, 12)
			waitFor(function()
				return not other:GetAttribute("Protected") and not tester:GetAttribute("Protected")
			end, 8)
			tp(other, Vector3.new(60, 5, 0))
			waitFor(function()
				return other:GetAttribute("RatState") == "Loose"
			end, 3)
			tp(tester, Vector3.new(56, 5, 0))
			task.wait(0.3)
			services.CharacterService.Damage(tester, other, 500, { kind = "test" })
			local downed = other:GetAttribute("Downed") == true
			local ok, msg = services.CharacterService.TryArrest(tester, other)
			return downed and ok and other:GetAttribute("RatState") == "Contained", tostring(msg or "")
		end)
	else
		report("2-player arrest test skipped (use Test ▸ Start with 2 players to include it)", true)
	end

	-- ------------------------------------------------------------ restore
	local function restore(p, snap, team)
		local d = DataService.Get(p)
		if not d then
			return
		end
		for k in pairs(d) do
			d[k] = nil
		end
		for k, v in pairs(snap) do
			d[k] = v
		end
		p:SetAttribute("Credits", d.credits)
		p:SetAttribute("Level", d.level)
		DataService.MarkDirty(p)
		DataService.Sync(p)
		if team and team ~= "" then
			services.TeamService.Assign(p, team)
		else
			services.TeamService.Unassign(p)
		end
	end
	restore(tester, snapshot, originalTeam)
	if other then
		restore(other, otherSnap, otherTeam)
	end
	tester:SetAttribute("SelfTesting", nil)
	return results
end

function SelfTestService.Init(registry)
	services = registry
end

function SelfTestService.Start()
	Remotes.Get("SelfTest").OnServerEvent:Connect(function(player)
		if not RunService:IsStudio() then
			return -- never in a live game
		end
		if running then
			Remotes.Get("SelfTest"):FireClient(player, { line = "A self-test is already running.", ok = false })
			return
		end
		running = true
		print("[SELF-TEST] starting for " .. player.Name)
		local ok, res = pcall(run, player)
		running = false
		if ok then
			local summary = ("DONE: %d passed, %d failed"):format(res.pass, res.fail)
			print("[SELF-TEST] " .. summary)
			Remotes.Get("SelfTest"):FireClient(player, { done = true, summary = summary, pass = res.pass, fail = res.fail })
		else
			warn("[SELF-TEST] crashed: " .. tostring(res))
			player:SetAttribute("SelfTesting", nil)
			Remotes.Get("SelfTest"):FireClient(player, { done = true, summary = "Self-test crashed: " .. tostring(res), fail = 1 })
		end
	end)
end

return SelfTestService
