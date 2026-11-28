--!nonstrict
-- Lightweight, color-coded VFX. Everything here is client-side and short-lived: thin neon
-- beams, rings, a few particles, brief flashes. Camera shake is reserved for big impacts.
-- "Low graphics" in settings cuts particles further.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AlienConfig = require(Shared.AlienConfig)
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config)

local FxController = {}
local UIKit, State, Sound, registry
local player = Players.LocalPlayer
local fxFolder
local overlayGui, fadeFrame, fadeText, hitmarker, notePanel, vignette
local shakeAmount = 0

local function lowGfx()
	local s = State.Get("settings")
	return s and s.lowGfx == true
end

local function fxPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = props.Material or Enum.Material.Neon
	p.Color = props.Color or Color3.new(1, 1, 1)
	p.Size = props.Size or Vector3.new(1, 1, 1)
	p.Shape = props.Shape or Enum.PartType.Block
	p.CFrame = props.CFrame or CFrame.new()
	p.Transparency = props.Transparency or 0
	p.Parent = fxFolder
	return p
end

local function fadeOut(p, t, goal)
	goal = goal or {}
	goal.Transparency = 1
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(p, t + 0.05)
end

local function ring(position, color, startSize, endSize, t, thickness)
	local r = fxPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness or 0.25, startSize, startSize),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Transparency = 0.15,
	})
	fadeOut(r, t, { Size = Vector3.new(thickness or 0.25, endSize, endSize) })
	return r
end

local function sphere(position, color, startSize, endSize, t, material)
	local s = fxPart({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(startSize, startSize, startSize),
		CFrame = CFrame.new(position),
		Color = color,
		Material = material or Enum.Material.Neon,
		Transparency = 0.25,
	})
	fadeOut(s, t, { Size = Vector3.new(endSize, endSize, endSize) })
	return s
end

local function beam(a, b, color, width, t)
	local dist = (b - a).Magnitude
	if dist < 0.1 then
		return
	end
	local p = fxPart({
		Size = Vector3.new(width or 0.18, width or 0.18, dist),
		CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -dist / 2),
		Color = color,
	})
	fadeOut(p, t or 0.12, { Size = Vector3.new(0.02, 0.02, dist) })
end

local function burstParticles(position, color, count, speed)
	if lowGfx() then
		count = math.ceil(count / 3)
	end
	local att = Instance.new("Attachment")
	att.WorldPosition = position
	att.Parent = workspace.Terrain
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0.8
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new(0.1, 1)
	pe.Lifetime = NumberRange.new(0.3, 0.6)
	pe.Speed = NumberRange.new(speed * 0.5, speed)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = att
	pe:Emit(count)
	Debris:AddItem(att, 1)
end

local function characterOf(p)
	return p and p.Character
end

local function rootOf(p)
	local c = characterOf(p)
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function formColor(p, form)
	local f = AlienConfig.Forms[form or (p and p:GetAttribute("Form")) or "Basic"] or AlienConfig.Forms.Basic
	return f.Glow
end

function FxController.Shake(amount)
	shakeAmount = math.max(shakeAmount, amount)
end

function FxController.Recoil(amount)
	local cam = workspace.CurrentCamera
	cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(amount), 0, 0)
end

function FxController.ChargeEffect(tool, color, t)
	local handle = tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	if not muzzle then
		return
	end
	local s = sphere(muzzle.WorldPosition, color, 0.3, 2.2, t)
	s.Transparency = 0.4
end

local function attachTrail(character, color, duration)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or lowGfx() then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 1, 0.3)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -1, 0.3)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 0.8
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = 0.35
	trail.Parent = root
	task.delay(duration, function()
		trail.Enabled = false
		task.wait(0.4)
		trail:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
end

local function damagePopup(position, amount)
	if amount <= 0 then
		return
	end
	local att = Instance.new("Attachment")
	att.WorldPosition = position + Vector3.new(math.random() - 0.5, 2.5, math.random() - 0.5)
	att.Parent = workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(80, 36)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = att
	bb.Parent = att
	local l = UIKit.Label({ Text = tostring(math.floor(amount + 0.5)), Font = UIKit.Fonts.Number, Scaled = true, XAlign = Enum.TextXAlignment.Center, Color = Color3.fromRGB(255, 230, 90), Size = UDim2.fromScale(1, 1), Parent = bb })
	TweenService:Create(bb, TweenInfo.new(0.7), { StudsOffset = Vector3.new(0, 2, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.7), { TextTransparency = 1 }):Play()
	Debris:AddItem(att, 0.75)
end

local function flashCharacter(character, color)
	if not character then
		return
	end
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.FillTransparency = 0.4
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = character
	TweenService:Create(h, TweenInfo.new(0.25), { FillTransparency = 1 }):Play()
	Debris:AddItem(h, 0.3)
end

function FxController.Note(text, isSecret)
	notePanel.Visible = true
	notePanel.Body.Text = text
	notePanel.Title.Text = isSecret and "✨ SECRET FOUND" or "📜 NOTE"
	notePanel.Title.TextColor3 = isSecret and UIKit.Colors.Gold or Color3.fromRGB(70, 50, 30)
	local s = notePanel.UIScale
	s.Scale = 0.8
	UIKit.Tween(s, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
	Sound.Play("UIOpen")
end

local function fade(text)
	fadeFrame.Visible = true
	fadeText.Text = text or ""
	fadeFrame.BackgroundTransparency = 1
	fadeText.TextTransparency = 1
	UIKit.Tween(fadeFrame, 0.3, nil, nil, { BackgroundTransparency = 0 })
	UIKit.Tween(fadeText, 0.3, nil, nil, { TextTransparency = 0 })
	task.delay(0.75, function()
		UIKit.Tween(fadeFrame, 0.35, nil, nil, { BackgroundTransparency = 1 })
		UIKit.Tween(fadeText, 0.35, nil, nil, { TextTransparency = 1 })
		task.wait(0.36)
		fadeFrame.Visible = false
	end)
end

local function confetti(position)
	local colors = { Color3.fromRGB(255, 70, 170), Color3.fromRGB(0, 200, 255), Color3.fromRGB(255, 220, 60), Color3.fromRGB(120, 255, 90) }
	local n = lowGfx() and 10 or 28
	for i = 1, n do
		local p = fxPart({ Size = Vector3.new(0.4, 0.08, 0.6), Color = colors[(i % #colors) + 1], CFrame = CFrame.new(position) })
		local target = position + Vector3.new(math.random(-8, 8), math.random(4, 12), math.random(-8, 8))
		TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(target) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
		}):Play()
		task.delay(0.9, function()
			fadeOut(p, 0.6, { CFrame = p.CFrame - Vector3.new(0, 4, 0) })
		end)
	end
end

-- ---------------------------------------------------------------- transform

local function transformStart(p, form, duration)
	local root = rootOf(p)
	if not root then
		return
	end
	local color = formColor(p, form)
	Sound.PlayAt("TransformCharge", root.Position)
	local t0 = os.clock()
	local rings = {}
	for i = 1, (lowGfx() and 1 or 2) do
		local r = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 5, 5), Color = color, Transparency = 0.3 })
		rings[i] = r
	end
	local att = Instance.new("Attachment")
	att.Parent = root
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.35, 0)
	pe.Lifetime = NumberRange.new(0.4, 0.7)
	pe.Speed = NumberRange.new(-6, -3) -- pull inward
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = lowGfx() and 10 or 30
	pe.Parent = att
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - t0) / duration
		if t >= 1 or not root.Parent then
			conn:Disconnect()
			for _, r in ipairs(rings) do
				r:Destroy()
			end
			pe.Enabled = false
			Debris:AddItem(att, 0.8)
			return
		end
		for i, r in ipairs(rings) do
			local y = (i == 1 and -2.5 or 2.5) * (1 - t) + (i == 1 and 0.5 or -0.5) * t
			local size = 6 - 3 * t
			r.Size = Vector3.new(0.2, size, size)
			r.CFrame = root.CFrame * CFrame.new(0, y, 0) * CFrame.Angles(0, os.clock() * 6, math.rad(90))
			r.Transparency = 0.6 - 0.4 * t
		end
	end)
end

local function transformEnd(p, form)
	local root = rootOf(p)
	if not root then
		return
	end
	local color = formColor(p, form)
	Sound.PlayAt("TransformDone", root.Position)
	sphere(root.Position, color, 2, 9, 0.35)
	ring(root.Position - Vector3.new(0, 2.6, 0), color, 3, 16, 0.5)
	burstParticles(root.Position, color, 24, 18)
	-- per-variant accent
	if form == "Fast" then
		for i = 1, 4 do
			beam(root.Position + Vector3.new(0, i - 2, 0), root.Position + Vector3.new(0, i - 2, 0) - root.CFrame.LookVector * 10, color, 0.15, 0.3)
		end
	elseif form == "Strong" then
		ring(root.Position - Vector3.new(0, 2.8, 0), Color3.fromRGB(255, 120, 40), 4, 22, 0.6, 0.5)
		if p == player then
			FxController.Shake(0.35)
		end
	elseif form == "Flying" then
		for i = 1, 3 do
			ring(root.Position + Vector3.new(0, i * 1.2, 0), color, 2, 8, 0.5 + i * 0.1)
		end
	elseif form == "Teleport" then
		local s = sphere(root.Position, color, 9, 2, 0.4, Enum.Material.ForceField)
		s.Transparency = 0.2
	end
end

-- ---------------------------------------------------------------- dispatcher

local handlers = {}

handlers.shot = function(fx)
	for _, e in ipairs(fx.ends or {}) do
		beam(fx.origin, e, fx.color or Color3.new(1, 1, 1), fx.heavy and 0.32 or 0.18, fx.heavy and 0.18 or 0.12)
		if not lowGfx() then
			sphere(e, fx.color or Color3.new(1, 1, 1), 0.4, 1.6, 0.15)
		end
	end
	if fx.shooter ~= player then
		Sound.PlayAt(fx.heavy and "ShootHeavy" or "Shoot", fx.origin, 0.7)
	end
end

handlers.projectile = function(fx)
	local ball = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), Color = fx.color, CFrame = CFrame.new(fx.origin) })
	local t0 = os.clock()
	local maxT = fx.range / fx.speed
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > maxT or not ball.Parent then
			conn:Disconnect()
			ball:Destroy()
			return
		end
		ball.CFrame = CFrame.new(fx.origin + fx.direction * fx.speed * t)
	end)
	task.delay(maxT + 0.1, function()
		if ball.Parent then
			ball:Destroy()
		end
	end)
	FxController._lastProjectile = { ball = ball, conn = conn }
end

handlers.burst = function(fx)
	local last = FxController._lastProjectile
	if last and last.ball.Parent and (last.ball.Position - fx.position).Magnitude < 20 then
		last.conn:Disconnect()
		last.ball:Destroy()
	end
	sphere(fx.position, fx.color, 1, (fx.radius or 4) * 2, 0.4)
	burstParticles(fx.position, fx.color, 14, 14)
	Sound.PlayAt("Hit", fx.position)
end

handlers.melee = function(fx)
	local root = rootOf(fx.shooter)
	if root then
		local cf = root.CFrame * CFrame.new(0, 0.5, -3)
		local arc = fxPart({ Size = Vector3.new(4, 0.15, 1.2), Color = fx.color, CFrame = cf * CFrame.Angles(0, 0, math.rad(-30)), Transparency = 0.2 })
		fadeOut(arc, 0.2, { CFrame = cf * CFrame.Angles(0, 0, math.rad(30)) })
		registry.AnimController.Play(fx.shooter.Character, "Swipe", 0.35)
	end
end

handlers.swipe = function(fx)
	local root = rootOf(fx.player)
	if not root then
		return
	end
	Sound.PlayAt("Swipe", root.Position)
	local base = root.CFrame * CFrame.new(0, 0.6, -3.2)
	for i = -1, 1 do
		local claw = fxPart({ Size = Vector3.new(0.18, 3.6, 0.18), Color = fx.color, CFrame = base * CFrame.new(i * 0.7, 0, 0) * CFrame.Angles(0, 0, math.rad(35)), Transparency = 0.1 })
		fadeOut(claw, 0.22, { CFrame = base * CFrame.new(i * 0.7 - 0.6, -0.6, 0) * CFrame.Angles(0, 0, math.rad(55)) })
	end
	registry.AnimController.Play(fx.player.Character, "Swipe", 0.35)
end

handlers.ability = function(fx)
	local p = fx.player
	local char = characterOf(p)
	local root = rootOf(p)
	if not root then
		return
	end
	local color = fx.color or formColor(p)
	local a = fx.ability
	if a == "Pounce" then
		Sound.PlayAt("Ability", root.Position)
		ring(root.Position - Vector3.new(0, 2.6, 0), color, 2, 10, 0.35)
		attachTrail(char, color, 0.6)
		registry.AnimController.Play(char, "Pounce", 0.6)
	elseif a == "HyperDash" then
		Sound.PlayAt("Ability", root.Position)
		ring(root.Position, color, 3, 8, 0.25)
		attachTrail(char, color, fx.duration or 4)
	elseif a == "GroundSlam" then
		Sound.PlayAt("Slam", root.Position)
		registry.AnimController.Play(char, "Slam", 0.55)
		task.delay(0.15, function()
			local pos = fx.position or (root.Position - Vector3.new(0, 2.8, 0))
			ring(pos, color, 3, (fx.radius or 11) * 2, 0.45, 0.6)
			ring(pos, Color3.fromRGB(255, 200, 120), 2, (fx.radius or 11) * 1.4, 0.35, 0.3)
			burstParticles(pos + Vector3.new(0, 1, 0), Color3.fromRGB(220, 200, 180), 20, 20)
			local me = rootOf(player)
			if me and (me.Position - pos).Magnitude < 30 then
				FxController.Shake(0.6)
			end
		end)
	elseif a == "Hover" then
		Sound.PlayAt("Ability", root.Position)
		for i = 1, 3 do
			ring(root.Position - Vector3.new(0, 2.5 - i * 0.4, 0), color, 2 + i, 9, 0.4 + i * 0.1)
		end
		attachTrail(char, color, fx.duration or 4)
	elseif a == "Blink" then
		Sound.PlayAt("Blink", fx.from or root.Position)
		if fx.from and fx.to then
			sphere(fx.from, color, 4, 0.5, 0.3, Enum.Material.ForceField)
			sphere(fx.to, color, 0.5, 5, 0.35)
			beam(fx.from, fx.to, color, 0.4, 0.25)
			burstParticles(fx.to, color, 16, 12)
		end
	end
end

handlers.transform_start = function(fx)
	transformStart(fx.player, fx.form, fx.duration or 1.2)
end

handlers.transform_end = function(fx)
	transformEnd(fx.player, fx.form)
end

handlers.door = function(fx)
	Sound.PlayAt("Door", fx.position, 0.8)
end

handlers.door_break = function(fx)
	burstParticles(fx.position, Color3.fromRGB(255, 200, 80), 26, 26)
	sphere(fx.position, Color3.fromRGB(255, 160, 60), 2, 10, 0.3)
	Sound.PlayAt("Slam", fx.position)
end

handlers.hit = function(fx)
	local root = rootOf(fx.player)
	if root then
		flashCharacter(fx.player.Character, Color3.fromRGB(255, 60, 60))
		damagePopup(root.Position, fx.amount or 0)
		Sound.PlayAt("Hit", root.Position, 0.6)
	end
	if fx.player == player then
		vignette.Color = Color3.fromRGB(255, 40, 40)
		vignette.Transparency = 0.35
		UIKit.Tween(vignette, 0.4, nil, nil, { Transparency = 1 })
	end
end

handlers.hitmarker = function(fx)
	hitmarker.Visible = true
	hitmarker.TextColor3 = fx.downed and Color3.fromRGB(255, 80, 80) or Color3.new(1, 1, 1)
	hitmarker.TextTransparency = 0
	UIKit.Tween(hitmarker, 0.25, nil, nil, { TextTransparency = 1 })
	Sound.Play("Hit")
end

handlers.stun = function(fx)
	local char = characterOf(fx.player)
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(70, 30)
	bb.StudsOffset = Vector3.new(0, 3.5, 0)
	bb.AlwaysOnTop = true
	bb.Adornee = head
	bb.Parent = head
	UIKit.Label({ Text = "✦ ✦ ✦", Font = UIKit.Fonts.Number, Scaled = true, XAlign = Enum.TextXAlignment.Center, Color = Color3.fromRGB(120, 220, 255), Size = UDim2.fromScale(1, 1), Parent = bb })
	Debris:AddItem(bb, fx.duration or 2)
end

handlers.downed = function(fx)
	local root = rootOf(fx.player)
	if root then
		ring(root.Position - Vector3.new(0, 2.6, 0), Color3.fromRGB(255, 80, 80), 2, 7, 0.4)
	end
end

handlers.recovered = function(fx)
	local root = rootOf(fx.player)
	if root then
		ring(root.Position - Vector3.new(0, 2.6, 0), Color3.fromRGB(120, 255, 120), 2, 7, 0.4)
	end
end

handlers.arrest = function(fx)
	local root = rootOf(fx.player)
	if root then
		ring(root.Position, Config.Teams.Security.Color, 5, 1, 0.35, 0.4)
		burstParticles(root.Position, Config.Teams.Security.Color, 12, 10)
		Sound.PlayAt("Cuff", root.Position)
	end
end

handlers.red_activate = function(fx)
	local red = Config.Teams.Red.Color
	vignette.Color = red
	vignette.Transparency = 0.25
	UIKit.Tween(vignette, 1.2, nil, nil, { Transparency = 1 })
	local key = State.TeamKey()
	if key == "Red" then
		registry.Notifications.Banner("RESPONSE ACTIVATED", ("Capture %s — follow the tracker pulses"):format(fx.escapee and fx.escapee.DisplayName or "the escapee"), red, 4)
	end
end

handlers.escape_confirm = function()
	local root = rootOf(player)
	if root then
		confetti(root.Position + Vector3.new(0, 3, 0))
	end
end

handlers.mission_complete = function(fx)
	local root = rootOf(player)
	if root then
		confetti(root.Position + Vector3.new(0, 3, 0))
	end
end

handlers.confetti = function(fx)
	confetti(fx.position)
	Sound.PlayAt("Reward", fx.position)
end

handlers.note = function(fx)
	FxController.Note(fx.text or "", false)
end

handlers.secret = function(fx)
	FxController.Note(fx.text or "You found something hidden!", true)
	local root = rootOf(player)
	if root then
		burstParticles(root.Position, UIKit.Colors.Gold, 20, 10)
	end
end

handlers.fade = function(fx)
	fade(fx.text)
end

handlers.shake = function(fx)
	FxController.Shake(fx.strength or 0.3)
end

handlers.open_ui = function(fx)
	State.OpenUI:Fire(fx.ui, fx.tab)
end

handlers.place = function(fx)
	sphere(fx.position + Vector3.new(0, 1, 0), UIKit.Colors.Accent, 1, 6, 0.3)
end

handlers.impulse = function(fx)
	registry.AbilityController.OnFx(fx)
end
handlers.hover = handlers.impulse

-- ---------------------------------------------------------------- setup

local function buildOverlay()
	overlayGui = UIKit.Screen("AlienLabOverlay", 60, true)
	-- screen-edge flash: a thick stroke around an inset invisible frame
	local holder = UIKit.New("Frame", {
		Name = "Vignette",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -40, 1, -40),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = overlayGui,
	})
	vignette = UIKit.New("UIStroke", { Thickness = 20, Color = Color3.fromRGB(255, 40, 40), Transparency = 1, Parent = holder })

	fadeFrame = UIKit.New("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 50, Parent = overlayGui })
	fadeText = UIKit.Label({ Text = "", Font = UIKit.Fonts.Title, TextSize = 34, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 51, Parent = fadeFrame })

	hitmarker = UIKit.Label({ Text = "✕", Font = UIKit.Fonts.Number, TextSize = 34, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = overlayGui })
	hitmarker.Visible = false

	local noteGui = UIKit.Screen("AlienLabNote", 55)
	notePanel = UIKit.New("Frame", {
		Name = "Note",
		BackgroundColor3 = Color3.fromRGB(250, 238, 205),
		Size = UDim2.fromOffset(520, 300),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		Parent = noteGui,
	})
	UIKit.Corner(notePanel, 10)
	UIKit.StrokeOf(notePanel, 4, Color3.fromRGB(90, 65, 35))
	UIKit.New("UIScale", { Parent = notePanel })
	UIKit.Label({ Name = "Title", Text = "NOTE", Font = UIKit.Fonts.Title, TextSize = 30, Stroke = false, Color = Color3.fromRGB(70, 50, 30), Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 14), Parent = notePanel })
	UIKit.Label({ Name = "Body", Text = "", Font = Enum.Font.Gotham, TextSize = 20, Stroke = false, Wrapped = true, Color = Color3.fromRGB(60, 45, 30), YAlign = Enum.TextYAlignment.Top, Size = UDim2.new(1, -40, 1, -130), Position = UDim2.fromOffset(20, 60), Parent = notePanel })
	UIKit.Button({ Text = "CLOSE", Theme = "Orange", Size = UDim2.fromOffset(160, 50), Position = UDim2.new(0.5, 0, 1, -14), AnchorPoint = Vector2.new(0.5, 1), Parent = notePanel, OnClick = function()
		notePanel.Visible = false
	end })
end

function FxController.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	Sound = reg.Sound
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientFx"
	fxFolder.Parent = workspace
	buildOverlay()

	Remotes.Get("Fx").OnClientEvent:Connect(function(fx)
		if type(fx) ~= "table" then
			return
		end
		local h = handlers[fx.kind]
		if h then
			local ok, err = pcall(h, fx)
			if not ok then
				warn("[Fx] " .. tostring(fx.kind) .. ": " .. tostring(err))
			end
		end
	end)

	-- camera shake (small, decays fast)
	RunService:BindToRenderStep("AlienLabShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if shakeAmount > 0.01 then
			local cam = workspace.CurrentCamera
			local a = shakeAmount
			cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
			shakeAmount = math.max(0, shakeAmount - dt * 2.5)
		end
	end)
end

return FxController
