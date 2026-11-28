--!nonstrict
-- Fallback Red Response: when a Lab Rat escapes and nobody is on Red Response, NPC drones
-- launch from Red HQ (never on top of the escapee). They are slower than a sprinting alien,
-- tag (short stun + slow) instead of killing, and can be destroyed for a reward.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local DroneService = {}
DroneService.Name = "DroneService"

local services
local drones = {} -- array of {model, body, target, hp, spawnAt, lastTag, retreat}
local folder

local function buildDrone(cf)
	local model = Instance.new("Model")
	model.Name = "ResponseDrone"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(3, 3, 3)
	body.Color = Color3.fromRGB(240, 242, 246)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CFrame = cf
	body:SetAttribute("Drone", true)
	body.Parent = model
	local function deco(name, size, offset, color, material, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		if shape then
			p.Shape = shape
		end
		p.CFrame = cf * offset
		p:SetAttribute("Drone", true)
		p:SetAttribute("Offset", offset)
		p.Parent = model
		return p
	end
	deco("Eye", Vector3.new(1.3, 1.3, 0.4), CFrame.new(0, 0, -1.3), Color3.fromRGB(255, 50, 50), Enum.Material.Neon, Enum.PartType.Ball)
	deco("Ring", Vector3.new(0.4, 5, 5), CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 30, 35), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	deco("Stripe", Vector3.new(3.1, 0.35, 3.1), CFrame.new(0, -0.4, 0), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 60, 60)
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = body
	model.PrimaryPart = body
	model.Parent = folder
	return model, body
end

local function moveDrone(d, cf)
	d.body.CFrame = cf
	for _, p in ipairs(d.model:GetChildren()) do
		if p ~= d.body and p:IsA("BasePart") then
			local off = p:GetAttribute("Offset")
			if off then
				p.CFrame = cf * off
			end
		end
	end
end

local function destroyDrone(d, killer)
	local idx = table.find(drones, d)
	if idx then
		table.remove(drones, idx)
	end
	if d.model.Parent then
		Remotes.Get("Fx"):FireAllClients({ kind = "burst", position = d.body.Position, radius = 6, color = Color3.fromRGB(255, 80, 60) })
		d.model:Destroy()
	end
	if killer then
		services.DataService.Grant(killer, Config.Rewards.DroneDestroyed, "drone")
		Remotes.Get("Notify"):FireClient(killer, { text = ("Drone destroyed! +%d credits"):format(Config.Rewards.DroneDestroyed.credits), color = Config.Palette.Good, kind = "reward" })
	end
end

function DroneService.Deploy(target, count)
	local markers = workspace.Map:FindFirstChild("Markers")
	local bay = markers and markers:FindFirstChild("DroneBay")
	local base = bay and bay.CFrame or CFrame.new(220, 20, -90)
	for i = 1, count do
		local cf = base * CFrame.new((i - (count + 1) / 2) * 6, 6, 0)
		local model, body = buildDrone(cf)
		table.insert(drones, {
			model = model,
			body = body,
			target = target,
			hp = 3,
			spawnAt = os.clock(),
			lastTag = 0,
			bob = math.random() * 10,
		})
	end
end

function DroneService.ReleaseTarget(player)
	for _, d in ipairs(drones) do
		if d.target == player then
			d.retreat = true
		end
	end
end

function DroneService.RecallAll()
	for _, d in ipairs(drones) do
		d.retreat = true
	end
end

function DroneService.IsDronePart(part)
	return part:GetAttribute("Drone") == true
end

local function damageDrone(d, attacker, amount)
	-- only hostile-to-Red teams (Lab Rats, Gang) get credit for drone kills
	local key = attacker and attacker:GetAttribute("TeamKey")
	if key ~= "LabRat" and key ~= "Gang" then
		return false
	end
	d.hp -= amount
	Remotes.Get("Fx"):FireAllClients({ kind = "burst", position = d.body.Position, radius = 2, color = Color3.fromRGB(255, 200, 80) })
	if d.hp <= 0 then
		destroyDrone(d, attacker)
	end
	return true
end

function DroneService.HitPart(attacker, part, amount)
	for _, d in ipairs(drones) do
		if part:IsDescendantOf(d.model) then
			return damageDrone(d, attacker, amount)
		end
	end
	return false
end

function DroneService.HitInRadius(attacker, position, radius, amount)
	local n = 0
	for i = #drones, 1, -1 do
		local d = drones[i]
		if d and (d.body.Position - position).Magnitude <= radius + 2 then
			if damageDrone(d, attacker, amount) then
				n += 1
			end
		end
	end
	return n
end

function DroneService.Init(registry)
	services = registry
	folder = Instance.new("Folder")
	folder.Name = "Drones"
	folder.Parent = workspace
end

function DroneService.Start()
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for i = #drones, 1, -1 do
			local d = drones[i]
			if not d.model.Parent then
				table.remove(drones, i)
				continue
			end
			local pos = d.body.Position
			local targetRoot = d.target and d.target.Parent and services.CharacterService.GetRoot(d.target)
			if now - d.spawnAt > Config.Escape.DroneLifetime then
				d.retreat = true
			end
			local goal
			if d.retreat or not targetRoot then
				goal = pos + Vector3.new(0, 30, 0)
				if pos.Y > 90 or now - d.spawnAt > Config.Escape.DroneLifetime + 8 then
					destroyDrone(d, nil)
					continue
				end
			else
				goal = targetRoot.Position + Vector3.new(0, 5 + math.sin(now * 2 + d.bob) * 0.8, 0)
			end
			local delta = goal - pos
			local speed = d.retreat and 25 or Config.Escape.DroneSpeed
			local stepVec = delta.Magnitude > 0.1 and delta.Unit * math.min(delta.Magnitude, speed * dt) or Vector3.zero
			local newPos = pos + stepVec
			local look = targetRoot and Vector3.new(targetRoot.Position.X, newPos.Y, targetRoot.Position.Z) or (newPos + Vector3.new(0, 0, -1))
			if (look - newPos).Magnitude < 0.1 then
				look = newPos + Vector3.new(0, 0, -1)
			end
			moveDrone(d, CFrame.lookAt(newPos, look))

			-- tag when close
			if not d.retreat and targetRoot and (targetRoot.Position - newPos).Magnitude < 7.5 and now - d.lastTag > Config.Escape.DroneTagCooldown then
				d.lastTag = now
				local victim = d.target
				if not services.CharacterService.IsSafeFromDamage(victim) and not victim:GetAttribute("Downed") then
					services.CharacterService.Stun(victim, 1.2)
					services.CharacterService.SetSpeedMod(victim, "droneTag", { mult = 0.7 }, 3)
					local hum = services.CharacterService.GetHumanoid(victim)
					if hum then
						services.CharacterService.Damage(nil, victim, 6, { kind = "drone" })
					end
					Remotes.Get("Fx"):FireAllClients({ kind = "shot", origin = newPos, ends = { targetRoot.Position }, color = Color3.fromRGB(255, 60, 60) })
					Remotes.Get("Notify"):FireClient(victim, { text = "Tagged by a response drone! Swipe it (3 hits) or break line of sight.", color = Config.Palette.Warn, kind = "alert", duration = 2.5 })
				end
			end
		end
	end)
end

return DroneService
