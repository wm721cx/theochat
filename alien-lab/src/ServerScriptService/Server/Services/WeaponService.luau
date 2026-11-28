--!nonstrict
-- Fictional equipment: loadouts per team, earned unlocks, and server-validated firing
-- (ownership, equip state, fire interval, energy, origin, range, spread, hostility).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared.WeaponConfig)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local WeaponService = {}
WeaponService.Name = "WeaponService"

local services
local state = {} -- [Player] = {[weaponId] = {nextFire=, energy=, rechargeAt=}}
local limiter = Util.NewRateLimiter(20, 1)

-- ---------------------------------------------------------------- tool visuals

local function piece(tool, handle, name, size, offset, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.CFrame = handle.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = p
	p.Parent = tool
	return p
end

local DARK = Color3.fromRGB(45, 48, 58)
local WHITE = Color3.fromRGB(230, 235, 242)
local NEON = Enum.Material.Neon
local CYL = Enum.PartType.Cylinder
local Z90 = CFrame.Angles(0, math.rad(90), 0) -- cylinder along Z

local builders = {}

builders.PulsePistol = function(tool, h, c)
	piece(tool, h, "Body", Vector3.new(0.6, 0.75, 2.0), CFrame.new(0, 0.55, -0.75), WHITE)
	piece(tool, h, "Barrel", Vector3.new(1.0, 0.42, 0.42), CFrame.new(0, 0.6, -2.1) * Z90, DARK, nil, CYL)
	piece(tool, h, "Strip", Vector3.new(0.62, 0.12, 1.6), CFrame.new(0, 0.95, -0.75), c, NEON)
	return Vector3.new(0, 0.6, -2.65)
end

builders.IonRifle = function(tool, h, c)
	piece(tool, h, "Body", Vector3.new(0.7, 0.9, 3.6), CFrame.new(0, 0.6, -1.4), WHITE)
	piece(tool, h, "Stock", Vector3.new(0.6, 0.8, 1.2), CFrame.new(0, 0.4, 0.9), DARK)
	piece(tool, h, "Barrel", Vector3.new(1.8, 0.45, 0.45), CFrame.new(0, 0.65, -3.9) * Z90, DARK, nil, CYL)
	piece(tool, h, "Coil1", Vector3.new(0.25, 0.7, 0.7), CFrame.new(0, 0.65, -3.4) * Z90, c, NEON, CYL)
	piece(tool, h, "Coil2", Vector3.new(0.25, 0.7, 0.7), CFrame.new(0, 0.65, -4.1) * Z90, c, NEON, CYL)
	piece(tool, h, "Scope", Vector3.new(1.2, 0.35, 0.35), CFrame.new(0, 1.25, -1.2) * Z90, DARK, nil, CYL)
	return Vector3.new(0, 0.65, -4.85)
end

builders.CryoLauncher = function(tool, h, c)
	piece(tool, h, "Tube", Vector3.new(3.4, 1.1, 1.1), CFrame.new(0, 0.8, -1.2) * Z90, WHITE, nil, CYL)
	piece(tool, h, "Ring", Vector3.new(0.3, 1.3, 1.3), CFrame.new(0, 0.8, -2.8) * Z90, c, NEON, CYL)
	piece(tool, h, "Canister", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 1.5, -0.6), c, Enum.Material.Glass, Enum.PartType.Ball)
	return Vector3.new(0, 0.8, -3.0)
end

builders.ScrapBlaster = function(tool, h, c)
	piece(tool, h, "Body", Vector3.new(0.9, 0.9, 2.4), CFrame.new(0, 0.6, -1.0), Color3.fromRGB(120, 90, 60), Enum.Material.CorrodedMetal)
	piece(tool, h, "PipeL", Vector3.new(1.6, 0.35, 0.35), CFrame.new(-0.22, 0.7, -2.6) * Z90, DARK, Enum.Material.Metal, CYL)
	piece(tool, h, "PipeR", Vector3.new(1.6, 0.35, 0.35), CFrame.new(0.22, 0.7, -2.6) * Z90, DARK, Enum.Material.Metal, CYL)
	piece(tool, h, "Tape", Vector3.new(0.95, 0.2, 0.5), CFrame.new(0, 0.6, -1.6), c, NEON)
	return Vector3.new(0, 0.7, -3.4)
end

builders.PlasmaLance = function(tool, h, c)
	piece(tool, h, "Shaft", Vector3.new(5.2, 0.45, 0.45), CFrame.new(0, 0.6, -2.0) * Z90, DARK, Enum.Material.Metal, CYL)
	piece(tool, h, "Guard", Vector3.new(0.4, 1.4, 0.4), CFrame.new(0, 0.6, -0.2), Color3.fromRGB(255, 200, 40), Enum.Material.Foil)
	piece(tool, h, "Core", Vector3.new(1.0, 1.0, 1.0), CFrame.new(0, 0.6, -4.8), c, NEON, Enum.PartType.Ball)
	piece(tool, h, "Fin1", Vector3.new(0.1, 1.2, 1.4), CFrame.new(0, 0.6, -4.2), Color3.fromRGB(255, 200, 40), Enum.Material.Foil)
	return Vector3.new(0, 0.6, -5.3)
end

builders.StunBaton = function(tool, h, c)
	piece(tool, h, "Rod", Vector3.new(3.2, 0.4, 0.4), CFrame.new(0, 0.5, -1.4) * Z90, DARK, nil, CYL)
	piece(tool, h, "Tip", Vector3.new(0.9, 0.5, 0.5), CFrame.new(0, 0.5, -3.0) * Z90, c, NEON, CYL)
	return Vector3.new(0, 0.5, -3.3)
end

builders.Wrench = function(tool, h, c)
	piece(tool, h, "Shaft", Vector3.new(3, 0.45, 0.45), CFrame.new(0, 0.5, -1.3) * Z90, Color3.fromRGB(180, 185, 195), Enum.Material.Metal, CYL)
	piece(tool, h, "Jaw", Vector3.new(1.4, 0.5, 0.8), CFrame.new(0, 0.5, -2.9), c, Enum.Material.SmoothPlastic)
	return Vector3.new(0, 0.5, -3.2)
end

builders.Handcuffs = function(tool, h, c)
	piece(tool, h, "RingA", Vector3.new(0.25, 1.1, 1.1), CFrame.new(-0.4, 0.4, -0.7), Color3.fromRGB(200, 205, 215), Enum.Material.Metal, CYL)
	piece(tool, h, "RingB", Vector3.new(0.25, 1.1, 1.1), CFrame.new(0.4, 0.4, -0.7), Color3.fromRGB(200, 205, 215), Enum.Material.Metal, CYL)
	piece(tool, h, "Chain", Vector3.new(0.6, 0.15, 0.15), CFrame.new(0, 0.4, -0.7), DARK, Enum.Material.Metal)
	return Vector3.new(0, 0.4, -1)
end

local function buildTool(weaponId)
	local def = WeaponConfig.Weapons[weaponId]
	local tool = Instance.new("Tool")
	tool.Name = def.DisplayName
	tool.ToolTip = def.DisplayName
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("WeaponId", weaponId)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 1.1, 0.6)
	handle.Color = DARK
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CFrame = CFrame.new()
	handle.Parent = tool
	local muzzle = builders[weaponId](tool, handle, def.Color)
	local att = Instance.new("Attachment")
	att.Name = "Muzzle"
	att.Position = muzzle
	att.Parent = handle
	tool.Grip = CFrame.new(0, -0.1, 0)
	if def.Energy then
		tool:SetAttribute("Energy", def.Energy)
		tool:SetAttribute("MaxEnergy", def.Energy)
	end
	return tool
end

-- ---------------------------------------------------------------- loadouts

function WeaponService.AllowedFor(player, weaponId)
	local def = WeaponConfig.Weapons[weaponId]
	local key = player:GetAttribute("TeamKey")
	if not def or not key or not def.Teams[key] then
		return false
	end
	if def.Starter and def.Starter[key] then
		return true
	end
	local data = services.DataService.Get(player)
	return data ~= nil and data.weapons[weaponId] == true
end

function WeaponService.GiveLoadout(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local character = player.Character
	if not backpack then
		return
	end
	for _, t in ipairs(backpack:GetChildren()) do
		if t:IsA("Tool") and t:GetAttribute("WeaponId") then
			t:Destroy()
		end
	end
	if character then
		for _, t in ipairs(character:GetChildren()) do
			if t:IsA("Tool") and t:GetAttribute("WeaponId") then
				t:Destroy()
			end
		end
	end
	state[player] = {}
	local given = 0
	-- earned high-tier gear first (so it's always in the hotbar), then starters
	local order = {}
	for i = #WeaponConfig.Order, 1, -1 do
		table.insert(order, WeaponConfig.Order[i])
	end
	local picked = {}
	for _, id in ipairs(order) do
		if WeaponService.AllowedFor(player, id) then
			table.insert(picked, id)
		end
	end
	-- keep Handcuffs in the set when allowed (arrests are core to Security/Red)
	table.sort(picked, function(a, b)
		return table.find(WeaponConfig.Order, a) < table.find(WeaponConfig.Order, b)
	end)
	local final = {}
	if table.find(picked, "Handcuffs") then
		table.insert(final, "Handcuffs")
	end
	for i = #picked, 1, -1 do
		local id = picked[i]
		if id ~= "Handcuffs" and #final < WeaponConfig.MaxCarried then
			table.insert(final, id)
		end
	end
	table.sort(final, function(a, b)
		return table.find(WeaponConfig.Order, a) < table.find(WeaponConfig.Order, b)
	end)
	for _, id in ipairs(final) do
		local tool = buildTool(id)
		tool.Parent = backpack
		given += 1
	end
	return given
end

function WeaponService.Unlock(player, weaponId)
	local data = services.DataService.Get(player)
	if not data or not WeaponConfig.Weapons[weaponId] then
		return
	end
	if data.weapons[weaponId] then
		return
	end
	data.weapons[weaponId] = true
	services.DataService.MarkDirty(player)
	services.DataService.Sync(player, { "weapons" })
	if WeaponService.AllowedFor(player, weaponId) then
		WeaponService.GiveLoadout(player)
	else
		Remotes.Get("Notify"):FireClient(player, {
			text = ("%s saved to your armory — usable on: %s"):format(WeaponConfig.Weapons[weaponId].DisplayName, (function()
				local names = {}
				for k in pairs(WeaponConfig.Weapons[weaponId].Teams) do
					table.insert(names, Config.Teams[k].Name)
				end
				table.sort(names)
				return table.concat(names, ", ")
			end)()),
			color = Config.Palette.Gold,
			kind = "info",
			duration = 5,
		})
	end
end

-- ---------------------------------------------------------------- firing

local function wstate(player, id)
	state[player] = state[player] or {}
	local s = state[player][id]
	if not s then
		local def = WeaponConfig.Weapons[id]
		s = { nextFire = 0, energy = def.Energy or math.huge, rechargeAt = nil }
		state[player][id] = s
	end
	return s
end

local function playerFromPart(part)
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			return Players:GetPlayerFromCharacter(model)
		end
		model = model.Parent and model.Parent:FindFirstAncestorOfClass("Model")
	end
	return nil
end

local function rayParams(shooter)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { shooter.Character }
	local kc = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Zones")
	if kc then
		table.insert(ignore, kc)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	return params
end

local function applySpread(dir, degrees)
	if not degrees or degrees <= 0 then
		return dir
	end
	local r = math.rad(degrees)
	local cf = CFrame.lookAt(Vector3.zero, dir)
	local rot = CFrame.Angles((math.random() - 0.5) * 2 * r, (math.random() - 0.5) * 2 * r, 0)
	return (cf * rot).LookVector
end

local function handleHitPart(shooter, part, damage, def)
	if not part then
		return false
	end
	if CollectionService:HasTag(part, "RangeTarget") then
		services.InteractionService.OnRangeTargetHit(shooter, part)
		return true
	end
	if services.DroneService and services.DroneService.IsDronePart(part) then
		services.DroneService.HitPart(shooter, part, 1)
		return true
	end
	local victim = playerFromPart(part)
	if victim then
		return services.CharacterService.Damage(shooter, victim, damage, { kind = "shot", stun = def.Stun })
	end
	return false
end

local function fireHitscan(player, def, origin, dir)
	local pellets = def.Pellets or 1
	local params = rayParams(player)
	local ends = {}
	for _ = 1, pellets do
		local d = applySpread(dir, def.Spread)
		local result = workspace:Raycast(origin, d * def.Range, params)
		local hitPos = result and result.Position or (origin + d * def.Range)
		if result then
			handleHitPart(player, result.Instance, def.Damage, def)
		end
		table.insert(ends, hitPos)
	end
	return ends
end

local function nearestInFront(player, root, range, filter)
	local best, bestDist = nil, math.huge
	local fwd = root.CFrame.LookVector
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and filter(p) then
			local r = services.CharacterService.GetRoot(p)
			if r then
				local delta = r.Position - root.Position
				local dist = delta.Magnitude
				local flat = Vector3.new(delta.X, 0, delta.Z)
				if dist <= range and (flat.Magnitude < 1 or flat.Unit:Dot(fwd) > 0.1) and dist < bestDist then
					best, bestDist = p, dist
				end
			end
		end
	end
	return best
end

local function fireProjectile(player, def, origin, dir)
	local params = rayParams(player)
	local pos = origin
	local traveled = 0
	Remotes.Get("Fx"):FireAllClients({ kind = "projectile", origin = origin, direction = dir, speed = def.Speed, range = def.Range, color = def.Color })
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		local step = def.Speed * dt
		local result = workspace:Raycast(pos, dir * step, params)
		local nextPos = pos + dir * step
		traveled += step
		if result or traveled >= def.Range then
			conn:Disconnect()
			local at = result and result.Position or nextPos
			Remotes.Get("Fx"):FireAllClients({ kind = "burst", position = at, radius = def.Radius, color = def.Color })
			for _, p in ipairs(Players:GetPlayers()) do
				local r = services.CharacterService.GetRoot(p)
				if r and p ~= player and (r.Position - at).Magnitude <= def.Radius then
					services.CharacterService.Damage(player, p, def.Damage, { kind = "cryo", slow = def.Slow, slowDuration = def.SlowDuration })
				end
			end
			if services.DroneService then
				services.DroneService.HitInRadius(player, at, def.Radius, 1)
			end
			return
		end
		pos = nextPos
	end)
end

local function onFire(player, weaponId, origin, direction)
	if not limiter(player) then
		return
	end
	if typeof(weaponId) ~= "string" then
		return
	end
	local def = WeaponConfig.Weapons[weaponId]
	if not def then
		return
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	if not hum or hum.Health <= 0 or not root or not head then
		return
	end
	if player:GetAttribute("Downed") or player:GetAttribute("Stunned") then
		return
	end
	-- must be holding this exact tool
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("WeaponId") ~= weaponId then
		return
	end
	if not WeaponService.AllowedFor(player, weaponId) then
		return
	end
	local s = wstate(player, weaponId)
	local now = os.clock()
	if now < s.nextFire - 0.05 then
		return
	end
	if s.rechargeAt then
		if now < s.rechargeAt then
			return
		end
		s.rechargeAt = nil
		s.energy = def.Energy
		tool:SetAttribute("Energy", s.energy)
		tool:SetAttribute("Recharging", nil)
	end
	s.nextFire = now + def.FireInterval

	if def.Kind == "Hitscan" or def.Kind == "Projectile" then
		if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
			return
		end
		if direction.Magnitude < 0.5 or direction.Magnitude ~= direction.Magnitude then
			return
		end
		direction = direction.Unit
		if (origin - head.Position).Magnitude > 8 then
			origin = head.Position
		end
		if s.energy ~= math.huge then
			s.energy -= 1
			tool:SetAttribute("Energy", s.energy)
			if s.energy <= 0 then
				s.rechargeAt = now + def.Recharge
				tool:SetAttribute("Recharging", true)
				task.delay(def.Recharge, function()
					if s.rechargeAt and os.clock() >= s.rechargeAt - 0.01 then
						s.rechargeAt = nil
						s.energy = def.Energy
						if tool.Parent then
							tool:SetAttribute("Energy", s.energy)
							tool:SetAttribute("Recharging", nil)
						end
					end
				end)
			end
		end
		local muzzle = tool:FindFirstChild("Handle") and tool.Handle:FindFirstChild("Muzzle")
		local fxOrigin = muzzle and muzzle.WorldPosition or origin
		if def.Kind == "Hitscan" then
			local ends = fireHitscan(player, def, origin, direction)
			Remotes.Get("Fx"):FireAllClients({ kind = "shot", shooter = player, origin = fxOrigin, ends = ends, color = def.Color, heavy = def.Rarity ~= "Standard" })
		else
			fireProjectile(player, def, fxOrigin, direction)
		end
	elseif def.Kind == "Melee" then
		local target = nearestInFront(player, root, def.Range, function(p)
			return services.TeamService.IsHostile(player, p)
		end)
		Remotes.Get("Fx"):FireAllClients({ kind = "melee", shooter = player, color = def.Color })
		if target then
			services.CharacterService.Damage(player, target, def.Damage, { kind = "melee", stun = def.Stun, knockback = root.CFrame.LookVector * 14 })
		end
		if services.DroneService then
			services.DroneService.HitInRadius(player, root.Position + root.CFrame.LookVector * 3, def.Range, 1)
		end
	elseif def.Kind == "Arrest" then
		local target = nearestInFront(player, root, Config.Combat.ArrestRange, function(p)
			return p:GetAttribute("TeamKey") == "LabRat"
		end)
		if not target then
			Remotes.Get("Notify"):FireClient(player, { text = "No Lab Rat in reach.", color = Config.Palette.TextDim, kind = "info", duration = 1.2 })
			return
		end
		local ok, msg = services.CharacterService.TryArrest(player, target)
		if not ok then
			Remotes.Get("Notify"):FireClient(player, { text = msg, color = Config.Palette.Warn, kind = "info", duration = 1.5 })
		end
	end
end

-- same path as the WeaponFire remote (used by the Studio self-test)
WeaponService.Fire = onFire

function WeaponService.Init(registry)
	services = registry
end

function WeaponService.Start()
	Remotes.Get("WeaponFire").OnServerEvent:Connect(onFire)
	Players.PlayerRemoving:Connect(function(p)
		state[p] = nil
	end)
end

return WeaponService
