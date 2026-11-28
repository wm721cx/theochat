--!nonstrict
-- Characters: role spawns, alien looks & team uniforms, nameplates, speed modifiers,
-- server-authoritative damage (downed instead of death), stun, arrest, transformation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local AlienConfig = require(Shared.AlienConfig)
local AlienAppearance = require(Shared.AlienAppearance)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local CharacterService = {}
CharacterService.Name = "CharacterService"

local services
local speedMods = {} -- [Player] = {id = {add=, mult=, expires=}}
local transformCooldown = {} -- [Player] = os.clock() when usable again
local applying = {} -- [Player] = true while ApplyDescription runs
local stunnedUntil = {} -- [Player] = os.clock()
local downedToken = {} -- [Player] = number
local lastArrestReward = {} -- [rat Player] = os.clock() (anti-farming)

local mapFolder

local function getSpawnParts(name)
	local spawns = mapFolder and mapFolder:FindFirstChild("Spawns")
	local list = {}
	if spawns then
		for _, p in ipairs(spawns:GetChildren()) do
			if p:IsA("BasePart") and p.Name == name then
				table.insert(list, p)
			end
		end
	end
	return list
end

function CharacterService.GetSpawnCFrame(name)
	local list = getSpawnParts(name)
	if #list == 0 then
		list = getSpawnParts("Lobby")
	end
	if #list == 0 then
		return CFrame.new(0, 10, 0)
	end
	-- prefer an unoccupied spawn
	local best, bestScore = nil, -math.huge
	for _, p in ipairs(list) do
		local nearest = math.huge
		for _, other in ipairs(Players:GetPlayers()) do
			local c = other.Character
			local root = c and c:FindFirstChild("HumanoidRootPart")
			if root then
				nearest = math.min(nearest, (root.Position - p.Position).Magnitude)
			end
		end
		local score = nearest + math.random() * 3
		if score > bestScore then
			best, bestScore = p, score
		end
	end
	return best.CFrame * CFrame.new(0, best.Size.Y / 2 + 3.2, 0)
end

local function spawnKeyFor(player)
	local key = player:GetAttribute("TeamKey")
	if key == nil or key == "" then
		return "Lobby"
	end
	if key == "LabRat" then
		local state = player:GetAttribute("RatState")
		if state == "Safe" then
			return "RatSafe"
		end
		-- dying/respawning while loose sends you back to the cells (and re-arms escape rewards)
		player:SetAttribute("RatState", "Contained")
		if services.EscapeService then
			services.EscapeService.ResetFlags(player)
		end
		return "LabRat"
	end
	return Config.Teams[key] and Config.Teams[key].Spawn or "Lobby"
end

function CharacterService.GetHumanoid(player)
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid"), c
end

function CharacterService.GetRoot(player)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

function CharacterService.TeleportTo(player, cf)
	local c = player.Character
	if c and c.PrimaryPart then
		c:PivotTo(cf)
		local root = c:FindFirstChild("HumanoidRootPart")
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

-- ---------------------------------------------------------------- speed

local function baseStats(player)
	local key = player:GetAttribute("TeamKey")
	if key == "LabRat" then
		local form = AlienConfig.Forms[player:GetAttribute("Form") or "Basic"] or AlienConfig.Forms.Basic
		return form.WalkSpeed, form.JumpPower
	end
	return 16, 50
end

function CharacterService.RecomputeSpeed(player)
	local hum = CharacterService.GetHumanoid(player)
	if not hum then
		return
	end
	hum.UseJumpPower = true
	local ws, jp = baseStats(player)
	if player:GetAttribute("Downed") then
		hum.WalkSpeed = 3
		hum.JumpPower = 0
		return
	end
	if player:GetAttribute("Stunned") then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		return
	end
	local add, mult = 0, 1
	local cap = math.huge
	for _, m in pairs(speedMods[player] or {}) do
		add += m.add or 0
		mult *= m.mult or 1
		if m.cap then
			cap = math.min(cap, m.cap)
		end
	end
	hum.WalkSpeed = math.min((ws + add) * mult, cap)
	hum.JumpPower = jp
end

function CharacterService.SetSpeedMod(player, id, mod, duration)
	speedMods[player] = speedMods[player] or {}
	mod.expires = duration and (os.clock() + duration) or nil
	speedMods[player][id] = mod
	CharacterService.RecomputeSpeed(player)
end

function CharacterService.ClearSpeedMod(player, id)
	if speedMods[player] and speedMods[player][id] then
		speedMods[player][id] = nil
		CharacterService.RecomputeSpeed(player)
	end
end

-- ---------------------------------------------------------------- looks

local function weldPart(folder, target, name, size, offset, color, material, shape)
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
	p.CFrame = target.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = target
	w.Part1 = p
	w.Parent = p
	p.Parent = folder
	return p
end

local function applyUniform(character, key)
	local old = character:FindFirstChild("Uniform")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Uniform"
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local head = character:FindFirstChild("Head")
	if not torso or not head then
		folder.Parent = character
		return
	end
	local ts = torso.Size
	local hs = head.Size
	local color = Config.Teams[key].Color
	if key == "Scientist" then
		weldPart(folder, torso, "LabCoat", ts * Vector3.new(1.08, 1.04, 1.12), CFrame.new(0, -0.02, 0), Color3.fromRGB(245, 248, 252))
		weldPart(folder, torso, "CoatStripe", Vector3.new(0.12, ts.Y * 1.02, 0.05), CFrame.new(0, 0, -ts.Z * 0.57), color, Enum.Material.SmoothPlastic)
		local lower = character:FindFirstChild("LowerTorso")
		if lower then
			weldPart(folder, lower, "CoatTail", lower.Size * Vector3.new(1.1, 1.6, 1.14), CFrame.new(0, -lower.Size.Y * 0.35, 0), Color3.fromRGB(245, 248, 252))
		end
		weldPart(folder, head, "Goggles", Vector3.new(hs.X * 1.05, hs.Y * 0.22, hs.Z * 0.3), CFrame.new(0, hs.Y * 0.12, -hs.Z * 0.45), Color3.fromRGB(0, 200, 255), Enum.Material.Neon)
	elseif key == "Security" then
		weldPart(folder, torso, "Vest", ts * Vector3.new(1.08, 0.92, 1.14), CFrame.new(0, -ts.Y * 0.03, 0), Color3.fromRGB(30, 60, 120))
		weldPart(folder, torso, "Badge", Vector3.new(0.35, 0.35, 0.06), CFrame.new(ts.X * 0.22, ts.Y * 0.18, -ts.Z * 0.58), Color3.fromRGB(255, 210, 63), Enum.Material.Foil)
		weldPart(folder, head, "Cap", Vector3.new(hs.X * 1.1, hs.Y * 0.35, hs.Z * 1.1), CFrame.new(0, hs.Y * 0.48, 0), color)
		weldPart(folder, head, "Brim", Vector3.new(hs.X * 0.9, hs.Y * 0.08, hs.Z * 0.5), CFrame.new(0, hs.Y * 0.32, -hs.Z * 0.6), Color3.fromRGB(20, 40, 90))
	elseif key == "Red" then
		weldPart(folder, torso, "Armor", ts * Vector3.new(1.12, 0.96, 1.16), CFrame.new(0, 0, 0), Color3.fromRGB(150, 20, 25))
		weldPart(folder, torso, "ArmorStripe", Vector3.new(ts.X * 1.14, 0.18, ts.Z * 1.18), CFrame.new(0, ts.Y * 0.15, 0), Color3.fromRGB(255, 70, 60), Enum.Material.Neon)
		weldPart(folder, head, "Helmet", Vector3.new(hs.X * 1.2, hs.Y * 0.62, hs.Z * 1.2), CFrame.new(0, hs.Y * 0.38, 0), Color3.fromRGB(170, 25, 30))
		weldPart(folder, head, "Visor", Vector3.new(hs.X * 0.95, hs.Y * 0.2, hs.Z * 0.2), CFrame.new(0, hs.Y * 0.12, -hs.Z * 0.52), Color3.fromRGB(255, 90, 70), Enum.Material.Neon)
	elseif key == "Gang" then
		weldPart(folder, torso, "Jacket", ts * Vector3.new(1.08, 1.02, 1.12), CFrame.new(0, 0, 0), Color3.fromRGB(40, 30, 50))
		weldPart(folder, torso, "JacketStar", Vector3.new(ts.X * 0.4, ts.X * 0.4, 0.05), CFrame.new(0, ts.Y * 0.05, ts.Z * 0.57), color, Enum.Material.Neon)
		weldPart(folder, head, "Bandana", Vector3.new(hs.X * 1.1, hs.Y * 0.28, hs.Z * 1.1), CFrame.new(0, hs.Y * 0.38, 0), color)
	end
	folder.Parent = character
end

local function makeNameplate(player, character)
	local head = character:FindFirstChild("Head")
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not head or not hum then
		return
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local old = head:FindFirstChild("Nameplate")
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "Nameplate"
	bb.Size = UDim2.fromOffset(220, 54)
	bb.StudsOffset = Vector3.new(0, player:GetAttribute("TeamKey") == "LabRat" and 4.4 or 2.8, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Adornee = head

	local tag = Instance.new("TextLabel")
	tag.Name = "Tag"
	tag.BackgroundTransparency = 1
	tag.Size = UDim2.new(1, 0, 0.42, 0)
	tag.Font = Enum.Font.GothamBlack
	tag.TextScaled = true
	tag.TextColor3 = Color3.new(1, 1, 1)
	tag.TextStrokeTransparency = 0.2
	tag.Parent = bb

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "PlayerName"
	nameLabel.BackgroundTransparency = 1
	nameLabel.Position = UDim2.new(0, 0, 0.42, 0)
	nameLabel.Size = UDim2.new(1, 0, 0.58, 0)
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0
	nameLabel.Text = player.DisplayName
	nameLabel.Parent = bb

	bb.Parent = head
	CharacterService.RefreshNameplate(player)
end

function CharacterService.RefreshNameplate(player)
	local c = player.Character
	local head = c and c:FindFirstChild("Head")
	local bb = head and head:FindFirstChild("Nameplate")
	if not bb then
		return
	end
	local key = player:GetAttribute("TeamKey")
	local def = key and Config.Teams[key]
	local tier = player:GetAttribute("Tier") or 0
	local vip = services.ShopService and services.ShopService.HasPass(player, "VIP")
	local tagText = ("[Tier %d] Lv.%d"):format(tier, player:GetAttribute("Level") or 1)
	if vip then
		tagText = "👑 VIP · " .. tagText
	end
	bb.Tag.Text = tagText
	bb.Tag.TextColor3 = vip and Config.Palette.Gold or Color3.fromRGB(150, 255, 150)
	bb.PlayerName.TextColor3 = def and def.Color or Color3.new(1, 1, 1)
end

local function applyHealth(hum, maxHealth)
	local ratio = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 1
	hum.MaxHealth = maxHealth
	hum.Health = math.clamp(maxHealth * ratio, 1, maxHealth)
end

-- Applies an alien form to the current character (yields while ApplyDescription runs)
function CharacterService.ApplyAlien(player, formKey)
	local hum, character = CharacterService.GetHumanoid(player)
	if not hum or not character or not character.Parent then
		return false
	end
	local form = AlienConfig.Forms[formKey] or AlienConfig.Forms.Basic
	local colors = AlienAppearance.Colors(formKey, CharacterService.GetSkin(player, formKey))
	applying[player] = true
	local ok, err = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.HeightScale = form.Scale.Height
		desc.WidthScale = form.Scale.Width
		desc.DepthScale = form.Scale.Depth
		desc.HeadScale = 1
		desc.BodyTypeScale = 0
		desc.ProportionScale = 0
		desc.HeadColor = colors.Head
		desc.TorsoColor = colors.Body
		desc.LeftArmColor = colors.Body
		desc.RightArmColor = colors.Body
		desc.LeftLegColor = colors.Body
		desc.RightLegColor = colors.Body
		hum:ApplyDescription(desc)
	end)
	applying[player] = nil
	if not ok then
		warn("[CharacterService] ApplyDescription failed (continuing with current body):", err)
	end
	if player.Character ~= character then
		return false
	end
	-- strip any leftover clothing/accessories
	for _, d in ipairs(character:GetChildren()) do
		if d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			d:Destroy()
		end
	end
	AlienAppearance.Decorate(character, formKey, CharacterService.GetSkin(player, formKey))
	player:SetAttribute("Form", formKey)
	applyHealth(hum, form.MaxHealth)
	CharacterService.RecomputeSpeed(player)
	makeNameplate(player, character)
	return true
end

function CharacterService.GetSkin(player, formKey)
	local data = services.DataService.Get(player)
	if not data or data.skin == "" then
		return nil
	end
	if services.ShopService and services.ShopService.HasPass(player, "AlienSkins") then
		return data.skin
	end
	return nil
end

-- ---------------------------------------------------------------- damage & states

function CharacterService.IsSafeFromDamage(player)
	if player:GetAttribute("Protected") then
		return true
	end
	if player:GetAttribute("TeamKey") == "LabRat" and player:GetAttribute("RatState") == "Safe" and player:GetAttribute("InHideout") then
		return true
	end
	return false
end

local function setDowned(player, hum)
	local token = (downedToken[player] or 0) + 1
	downedToken[player] = token
	player:SetAttribute("Downed", true)
	hum.Health = 1
	CharacterService.RecomputeSpeed(player)
	Remotes.Get("Fx"):FireAllClients({ kind = "downed", player = player })
	local isRat = player:GetAttribute("TeamKey") == "LabRat"
	local duration = isRat and Config.Combat.DownedDuration or Config.Combat.NonRatDownedRespawn
	task.delay(duration, function()
		if downedToken[player] ~= token or not player.Parent then
			return
		end
		if not player:GetAttribute("Downed") then
			return
		end
		if isRat then
			player:SetAttribute("Downed", nil)
			local h = CharacterService.GetHumanoid(player)
			if h then
				h.Health = math.max(h.Health, Config.Combat.DownedRecoverHealth)
			end
			CharacterService.RecomputeSpeed(player)
			Remotes.Get("Fx"):FireAllClients({ kind = "recovered", player = player })
		else
			player:SetAttribute("Downed", nil)
			player:LoadCharacter()
		end
	end)
end

function CharacterService.ClearDowned(player)
	downedToken[player] = (downedToken[player] or 0) + 1
	player:SetAttribute("Downed", nil)
	CharacterService.RecomputeSpeed(player)
end

function CharacterService.Stun(player, duration)
	local untilT = os.clock() + duration
	stunnedUntil[player] = math.max(stunnedUntil[player] or 0, untilT)
	player:SetAttribute("Stunned", true)
	CharacterService.RecomputeSpeed(player)
	Remotes.Get("Fx"):FireAllClients({ kind = "stun", player = player, duration = duration })
end

-- opts: {stun=, slow=, slowDuration=, knockback=Vector3, kind=, ignoreHostility=}
function CharacterService.Damage(attacker, victim, amount, opts)
	opts = opts or {}
	if attacker == victim then
		return false
	end
	local hum, character = CharacterService.GetHumanoid(victim)
	if not hum or hum.Health <= 0 then
		return false
	end
	if attacker and not opts.ignoreHostility and not services.TeamService.IsHostile(attacker, victim) then
		return false
	end
	if CharacterService.IsSafeFromDamage(victim) then
		return false
	end
	if victim:GetAttribute("Downed") then
		return false
	end
	-- Contained rats sitting in their cells can't be farmed for damage.
	if victim:GetAttribute("TeamKey") == "LabRat" and victim:GetAttribute("RatState") == "Contained" and attacker then
		return false
	end
	local armor = victim:GetAttribute("Armor") or 0
	amount = math.max(0, amount * (1 - armor))
	if amount > 0 then
		if hum.Health - amount <= 0 then
			setDowned(victim, hum)
		else
			hum.Health -= amount
		end
	end
	if opts.stun and opts.stun > 0 then
		CharacterService.Stun(victim, opts.stun)
	end
	if opts.slow then
		CharacterService.SetSpeedMod(victim, "slow_" .. (opts.kind or "x"), { mult = opts.slow }, opts.slowDuration or 2)
	end
	if opts.knockback then
		-- the victim's client owns its character physics, so it applies the impulse
		Remotes.Get("Fx"):FireClient(victim, { kind = "impulse", velocity = opts.knockback })
	end
	Remotes.Get("Fx"):FireAllClients({ kind = "hit", player = victim, amount = amount })
	if attacker then
		Remotes.Get("Fx"):FireClient(attacker, { kind = "hitmarker", downed = victim:GetAttribute("Downed") == true })
	end
	return true
end

-- Officer arrests a Lab Rat that is downed or stunned.
function CharacterService.TryArrest(officer, rat)
	local okey = officer:GetAttribute("TeamKey")
	if okey ~= "Security" and okey ~= "Red" then
		return false, "Only Security and Red Response can arrest"
	end
	if rat:GetAttribute("TeamKey") ~= "LabRat" then
		return false, "Not a Lab Rat"
	end
	local state = rat:GetAttribute("RatState")
	if state == "Contained" then
		return false, "Already contained"
	end
	if CharacterService.IsSafeFromDamage(rat) then
		return false, "They're safe inside the Hideout"
	end
	if not (rat:GetAttribute("Downed") or rat:GetAttribute("Stunned")) then
		return false, "Stun or down them first"
	end
	local a, b = CharacterService.GetRoot(officer), CharacterService.GetRoot(rat)
	if not a or not b or (a.Position - b.Position).Magnitude > Config.Combat.ArrestRange + 2 then
		return false, "Too far away"
	end
	local wasEscaped = state == "Escaped" or state == "Safe"
	CharacterService.ClearDowned(rat)
	stunnedUntil[rat] = 0
	rat:SetAttribute("Stunned", nil)
	rat:SetAttribute("HasKeycard", nil)
	if services.EscapeService then
		services.EscapeService.OnArrested(rat, officer, wasEscaped)
	end
	rat:SetAttribute("RatState", "Contained")
	local hum = CharacterService.GetHumanoid(rat)
	if hum then
		hum.Health = hum.MaxHealth
	end
	CharacterService.TeleportTo(rat, CharacterService.GetSpawnCFrame("LabRat"))
	CharacterService.RecomputeSpeed(rat)

	local DataService = services.DataService
	-- the same rat can only pay out an arrest reward once per 90 seconds (stops friends farming)
	local fresh = os.clock() - (lastArrestReward[rat] or -math.huge) > 90
	if fresh then
		lastArrestReward[rat] = os.clock()
	end
	if not fresh then
		Remotes.Get("Notify"):FireClient(officer, { text = "Arrested again — no reward for re-arresting the same subject so soon.", color = Config.Palette.TextDim, kind = "info" })
	elseif wasEscaped then
		DataService.Grant(officer, Config.Rewards.CaptureEscapee, "capture")
		DataService.IncStat(officer, okey == "Red" and "captures" or "arrests", 1)
		services.MissionService.ReportEvent(officer, "capture_escapee")
		if okey == "Security" then
			services.MissionService.ReportEvent(officer, "arrest")
		end
	else
		DataService.Grant(officer, Config.Rewards.Arrest, "arrest")
		DataService.IncStat(officer, okey == "Red" and "captures" or "arrests", 1)
		services.MissionService.ReportEvent(officer, "arrest")
	end
	Remotes.Get("Fx"):FireAllClients({ kind = "arrest", player = rat, officer = officer })
	Remotes.Get("Notify"):FireClient(rat, {
		text = ("ARRESTED by %s — back to your cell!"):format(officer.DisplayName),
		color = Config.Palette.Bad,
		kind = "alert",
		duration = 4,
	})
	if fresh then
		Remotes.Get("Notify"):FireClient(officer, {
			text = ("Arrested %s! +%d credits"):format(rat.DisplayName, (wasEscaped and Config.Rewards.CaptureEscapee or Config.Rewards.Arrest).credits),
			color = Config.Palette.Good,
			kind = "reward",
		})
	end
	return true
end

-- ---------------------------------------------------------------- transformation

function CharacterService.CanTransform(player, formKey, isTrial)
	if player:GetAttribute("TeamKey") ~= "LabRat" then
		return false, "Only Lab Rats can transform"
	end
	if not AlienConfig.Forms[formKey] then
		return false, "Unknown form"
	end
	if player:GetAttribute("Form") == formKey then
		return false, "Already in that form"
	end
	if player:GetAttribute("Transforming") or applying[player] then
		return false, "Already transforming"
	end
	if player:GetAttribute("Downed") or player:GetAttribute("Stunned") then
		return false, "Can't transform right now"
	end
	if not isTrial then
		local data = services.DataService.Get(player)
		if not data or not data.forms[formKey] then
			return false, "Unlock this form in the Shop first"
		end
		if player:GetAttribute("TrialForm") then
			return false, "Wait for the mutation trial to wear off"
		end
		local cd = transformCooldown[player]
		if cd and os.clock() < cd then
			return false, ("Transform ready in %ds"):format(math.ceil(cd - os.clock()))
		end
	end
	local hum = CharacterService.GetHumanoid(player)
	if not hum or hum.Health <= 0 then
		return false, "Not alive"
	end
	return true
end

function CharacterService.Transform(player, formKey, isTrial)
	local ok, msg = CharacterService.CanTransform(player, formKey, isTrial)
	if not ok then
		return false, msg
	end
	local character = player.Character
	player:SetAttribute("Transforming", formKey)
	CharacterService.SetSpeedMod(player, "transform", { cap = AlienConfig.Transform.SlowSpeed })
	Remotes.Get("Fx"):FireAllClients({
		kind = "transform_start",
		player = player,
		form = formKey,
		duration = AlienConfig.Transform.Duration,
	})
	task.wait(AlienConfig.Transform.Duration)
	if player.Character ~= character or not player.Parent then
		player:SetAttribute("Transforming", nil)
		return false, "Interrupted"
	end
	CharacterService.ApplyAlien(player, formKey)
	player:SetAttribute("Transforming", nil)
	CharacterService.ClearSpeedMod(player, "transform")
	Remotes.Get("Fx"):FireAllClients({ kind = "transform_end", player = player, form = formKey })
	if not isTrial then
		transformCooldown[player] = os.clock() + AlienConfig.Transform.Cooldown
		player:SetAttribute("TransformReadyAt", workspace:GetServerTimeNow() + AlienConfig.Transform.Cooldown)
		local data = services.DataService.Get(player)
		if data then
			data.currentForm = formKey
			services.DataService.MarkDirty(player)
			services.DataService.Sync(player, { "currentForm" })
		end
	end
	return true
end

-- Scientist mutation: temporary trial of a random non-current form
function CharacterService.GiveTrialForm(rat)
	local options = {}
	for _, key in ipairs(AlienConfig.Order) do
		if key ~= "Basic" and key ~= rat:GetAttribute("Form") then
			table.insert(options, key)
		end
	end
	local formKey = options[math.random(1, #options)]
	local untilT = workspace:GetServerTimeNow() + AlienConfig.Transform.MutationTrialDuration
	task.spawn(function()
		local ok = CharacterService.Transform(rat, formKey, true)
		if not ok then
			return
		end
		rat:SetAttribute("TrialForm", formKey)
		rat:SetAttribute("TrialUntil", untilT)
		local character = rat.Character
		task.delay(AlienConfig.Transform.MutationTrialDuration, function()
			if rat.Character ~= character or rat:GetAttribute("TrialForm") ~= formKey then
				return
			end
			rat:SetAttribute("TrialForm", nil)
			rat:SetAttribute("TrialUntil", nil)
			local data = services.DataService.Get(rat)
			local back = data and data.currentForm or "Basic"
			if rat:GetAttribute("TeamKey") == "LabRat" and back ~= formKey then
				CharacterService.Transform(rat, back, true)
			end
		end)
	end)
	return formKey
end

-- ---------------------------------------------------------------- lifecycle

local function onCharacterAdded(player, character)
	local hum = character:WaitForChild("Humanoid", 10)
	if not hum then
		return
	end
	services.DataService.WaitForData(player, 30)
	if player.Character ~= character then
		return
	end
	hum.BreakJointsOnDeath = false
	player:SetAttribute("Downed", nil)
	player:SetAttribute("Stunned", nil)
	player:SetAttribute("Transforming", nil)
	player:SetAttribute("Armor", nil)
	player:SetAttribute("TrialForm", nil)
	player:SetAttribute("TrialUntil", nil)
	player:SetAttribute("Carrying", nil)
	player:SetAttribute("Hovering", nil)
	player:SetAttribute("Dashing", nil)
	speedMods[player] = {}
	stunnedUntil[player] = 0

	-- position at the role spawn
	local spawnKey = spawnKeyFor(player)
	if not character.Parent then
		character.AncestryChanged:Wait()
	end
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait()
	CharacterService.TeleportTo(player, CharacterService.GetSpawnCFrame(spawnKey))

	-- short spawn protection
	player:SetAttribute("Protected", true)
	local ff = Instance.new("ForceField")
	ff.Visible = true
	ff.Parent = character
	task.delay(Config.Combat.SpawnProtection, function()
		if ff.Parent then
			ff:Destroy()
		end
		if player.Character == character then
			player:SetAttribute("Protected", nil)
		end
	end)

	local key = player:GetAttribute("TeamKey")
	if key == "LabRat" then
		local data = services.DataService.Get(player)
		local formKey = data and data.currentForm or "Basic"
		if not (data and data.forms[formKey]) then
			formKey = "Basic"
		end
		CharacterService.ApplyAlien(player, formKey)
	else
		player:SetAttribute("Form", nil)
		if key and key ~= "" then
			applyUniform(character, key)
		end
		hum.MaxHealth = 100
		hum.Health = 100
		makeNameplate(player, character)
		CharacterService.RecomputeSpeed(player)
	end

	if services.WeaponService then
		services.WeaponService.GiveLoadout(player)
	end
	if services.ShopService then
		services.ShopService.ApplyCosmetics(player)
	end

	hum.Died:Connect(function()
		player:SetAttribute("Downed", nil)
	end)
end

function CharacterService.Init(registry)
	services = registry
	mapFolder = workspace:WaitForChild("Map", 30)
	Players.RespawnTime = 3
end

function CharacterService.Start()
	local function hook(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
		if player.Character then
			task.spawn(onCharacterAdded, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		speedMods[p] = nil
		transformCooldown[p] = nil
		stunnedUntil[p] = nil
		downedToken[p] = nil
		applying[p] = nil
		lastArrestReward[p] = nil
	end)

	Remotes.Get("Transform").OnServerInvoke = function(player, formKey)
		if typeof(formKey) ~= "string" then
			return false, "Bad request"
		end
		return CharacterService.Transform(player, formKey, false)
	end

	-- expire speed mods / stuns
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, mods in pairs(speedMods) do
			local changed = false
			for id, m in pairs(mods) do
				if m.expires and now >= m.expires then
					mods[id] = nil
					changed = true
				end
			end
			local su = stunnedUntil[player]
			if player:GetAttribute("Stunned") and su and now >= su then
				player:SetAttribute("Stunned", nil)
				changed = true
			end
			if changed then
				CharacterService.RecomputeSpeed(player)
			end
		end
	end)
end

return CharacterService
