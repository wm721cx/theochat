--!nonstrict
-- Alien abilities with server-enforced cooldowns. Movement abilities are approved by the
-- server and then applied by the owning client (Roblox gives clients physics ownership of
-- their own character); damage, armor, door-breaking and teleports are done server-side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AlienConfig = require(Shared.AlienConfig)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local AbilityService = {}
AbilityService.Name = "AbilityService"

local services
local cooldowns = {} -- [Player] = {ability = os.clock() ready}
local limiter = Util.NewRateLimiter(12, 1)

local function ready(player, ability)
	local t = cooldowns[player] and cooldowns[player][ability]
	return not t or os.clock() >= t
end

local function startCooldown(player, ability)
	local def = AlienConfig.Abilities[ability]
	cooldowns[player] = cooldowns[player] or {}
	cooldowns[player][ability] = os.clock() + def.Cooldown
	player:SetAttribute("CD_" .. ability, workspace:GetServerTimeNow() + def.Cooldown)
end

local function formColor(player)
	local form = AlienConfig.Forms[player:GetAttribute("Form") or "Basic"] or AlienConfig.Forms.Basic
	return form.Glow
end

local function flatLook(root, aim)
	local dir = typeof(aim) == "Vector3" and aim or root.CFrame.LookVector
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.05 or dir.Magnitude ~= dir.Magnitude then
		dir = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	return dir.Unit
end

-- targets in a cone/radius around a point
local function playersNear(attacker, origin, radius, forward, minDot)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= attacker then
			local r = services.CharacterService.GetRoot(p)
			if r then
				local delta = r.Position - origin
				local dist = delta.Magnitude
				if dist <= radius then
					local ok = true
					if forward and dist > 1.5 then
						local flat = Vector3.new(delta.X, 0, delta.Z)
						ok = flat.Magnitude < 0.1 or flat.Unit:Dot(forward) >= (minDot or 0.2)
					end
					if ok then
						table.insert(list, { player = p, root = r, dist = dist })
					end
				end
			end
		end
	end
	return list
end

local handlers = {}

handlers.Swipe = function(player, root, aim)
	local def = AlienConfig.Abilities.Swipe
	local fwd = flatLook(root, aim)
	local hit = false
	for _, t in ipairs(playersNear(player, root.Position, def.Range, fwd, 0.25)) do
		if services.CharacterService.Damage(player, t.player, def.Damage, { kind = "swipe", knockback = fwd * 18 + Vector3.new(0, 8, 0) }) then
			hit = true
		end
	end
	if services.DroneService then
		if services.DroneService.HitInRadius(player, root.Position + fwd * 3, def.Range, 1) > 0 then
			hit = true
		end
	end
	Remotes.Get("Fx"):FireAllClients({ kind = "swipe", player = player, color = formColor(player), hit = hit })
	return true
end

handlers.Pounce = function(player, root, aim)
	local def = AlienConfig.Abilities.Pounce
	local fwd = flatLook(root, aim)
	Remotes.Get("Fx"):FireClient(player, { kind = "impulse", velocity = fwd * def.Forward + Vector3.new(0, def.Up, 0) })
	Remotes.Get("Fx"):FireAllClients({ kind = "ability", ability = "Pounce", player = player, color = formColor(player) })
	return true
end

handlers.HyperDash = function(player, root)
	local def = AlienConfig.Abilities.HyperDash
	services.CharacterService.SetSpeedMod(player, "hyperdash", { add = def.SpeedBonus }, def.Duration)
	player:SetAttribute("Dashing", true)
	task.delay(def.Duration, function()
		player:SetAttribute("Dashing", nil)
	end)
	Remotes.Get("Fx"):FireAllClients({ kind = "ability", ability = "HyperDash", player = player, color = formColor(player), duration = def.Duration })
	return true
end

handlers.GroundSlam = function(player, root)
	local def = AlienConfig.Abilities.GroundSlam
	local center = root.Position
	for _, t in ipairs(playersNear(player, center, def.Radius)) do
		local away = Vector3.new(t.root.Position.X - center.X, 0, t.root.Position.Z - center.Z)
		away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, 1)
		local falloff = 1 - math.clamp(t.dist / def.Radius, 0, 0.6)
		if services.CharacterService.Damage(player, t.player, def.Damage * falloff, { kind = "slam" }) then
			Remotes.Get("Fx"):FireClient(t.player, { kind = "impulse", velocity = away * def.Knockback + Vector3.new(0, 26, 0) })
		end
	end
	if services.DroneService then
		services.DroneService.HitInRadius(player, center, def.Radius, 2)
	end
	if services.InteractionService then
		services.InteractionService.SlamAt(player, center, def.Radius)
	end
	player:SetAttribute("Armor", def.ArmorReduction)
	task.delay(def.ArmorDuration, function()
		if player:GetAttribute("Armor") == def.ArmorReduction then
			player:SetAttribute("Armor", nil)
		end
	end)
	Remotes.Get("Fx"):FireAllClients({ kind = "ability", ability = "GroundSlam", player = player, color = formColor(player), position = center - Vector3.new(0, 2.8, 0), radius = def.Radius })
	return true
end

handlers.Hover = function(player, root)
	local def = AlienConfig.Abilities.Hover
	player:SetAttribute("Hovering", true)
	task.delay(def.Duration, function()
		player:SetAttribute("Hovering", nil)
	end)
	Remotes.Get("Fx"):FireClient(player, { kind = "hover", duration = def.Duration, lift = def.Lift })
	Remotes.Get("Fx"):FireAllClients({ kind = "ability", ability = "Hover", player = player, color = formColor(player), duration = def.Duration })
	return true
end

handlers.Blink = function(player, root, aim)
	local def = AlienConfig.Abilities.Blink
	local fwd = flatLook(root, aim)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { player.Character }
	-- bars and glass marked BlinkThrough don't stop a blink
	for _, p in ipairs(game:GetService("CollectionService"):GetTagged("BlinkThrough")) do
		table.insert(ignore, p)
	end
	params.FilterDescendantsInstances = ignore
	local origin = root.Position
	local result = workspace:Raycast(origin, fwd * def.Distance, params)
	local dist = def.Distance
	if result then
		dist = math.max(0, (result.Position - origin).Magnitude - 2.5)
	end
	if dist < 3 then
		return false, "Blocked"
	end
	local target = origin + fwd * dist
	-- find floor at destination
	local down = workspace:Raycast(target + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params)
	if down then
		target = Vector3.new(target.X, down.Position.Y + 3.1, target.Z)
	end
	Remotes.Get("Fx"):FireAllClients({ kind = "ability", ability = "Blink", player = player, color = formColor(player), from = origin, to = target })
	services.CharacterService.TeleportTo(player, CFrame.lookAt(target, target + fwd))
	return true
end

local function onUse(player, ability, aim)
	if not limiter(player) then
		return
	end
	if typeof(ability) ~= "string" or not AlienConfig.Abilities[ability] then
		return
	end
	if aim ~= nil and typeof(aim) ~= "Vector3" then
		return
	end
	if player:GetAttribute("TeamKey") ~= "LabRat" then
		return
	end
	local form = AlienConfig.Forms[player:GetAttribute("Form") or "Basic"]
	if not form then
		return
	end
	if ability ~= "Swipe" and form.Ability ~= ability then
		return
	end
	if player:GetAttribute("Downed") or player:GetAttribute("Stunned") or player:GetAttribute("Transforming") then
		return
	end
	local hum, character = services.CharacterService.GetHumanoid(player)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root then
		return
	end
	if not ready(player, ability) then
		return
	end
	local ok = handlers[ability](player, root, aim)
	if ok then
		startCooldown(player, ability)
	end
end

-- same path as the UseAbility remote (used by the Studio self-test)
AbilityService.Use = onUse

function AbilityService.Init(registry)
	services = registry
end

function AbilityService.Start()
	Remotes.Get("UseAbility").OnServerEvent:Connect(onUse)
	Players.PlayerRemoving:Connect(function(p)
		cooldowns[p] = nil
	end)
end

return AbilityService
