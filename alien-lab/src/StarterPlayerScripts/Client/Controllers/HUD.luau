--!nonstrict
-- Main HUD. Mobile-first layout:
--   top-left  : session timer, team badge + tier bar, credits/level, mission tracker, status chips
--   left      : menu column (Missions, Teams, Shop, Lab, Index)
--   top-right : Menu / settings
--   right     : alien abilities + transform (Lab Rats only), above the mobile jump button
--   bottom    : equipment hotbar with energy bars (keys 1-4)
-- The centre of the screen stays clear.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local AlienConfig = require(Shared.AlienConfig)
local MissionConfig = require(Shared.MissionConfig)
local WeaponConfig = require(Shared.WeaponConfig)
local Util = require(Shared.Util)

local HUD = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local gui
local refs = {}
local joinedAt = os.clock()

local STAT_LABEL = {
	arrests = "arrests",
	escapes = "escapes",
	captures = "captures",
	experiments = "experiments",
	deliveries = "deliveries",
}

-- ---------------------------------------------------------------- builders

local function pill(parent, name, size, order)
	local p = UIKit.Panel({ Name = name, Size = size, Order = order, Radius = 10, Parent = parent })
	return p
end

local function buildTopLeft()
	local col = UIKit.New("Frame", {
		Name = "TopLeft",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(300, 400),
		Position = UDim2.fromOffset(14, 10),
		Parent = gui,
	})
	UIKit.List(col, 6)

	-- timer
	local timer = pill(col, "Timer", UDim2.fromOffset(170, 40), 1)
	refs.timer = UIKit.Label({
		Text = "0:00",
		Font = UIKit.Fonts.Number,
		Scaled = true,
		MaxSize = 26,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -16, 0.7, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = timer,
	})

	-- team badge
	local badge = pill(col, "TeamBadge", UDim2.fromOffset(250, 58), 2)
	refs.teamText = UIKit.Label({
		Text = "CHOOSE A TEAM",
		Font = UIKit.Fonts.Button,
		Scaled = true,
		MaxSize = 20,
		Size = UDim2.new(1, -20, 0, 22),
		Position = UDim2.fromOffset(10, 5),
		Parent = badge,
	})
	refs.tierBar = UIKit.ProgressBar({ Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 32), Parent = badge })
	refs.tierText = UIKit.Label({
		Text = "",
		Font = UIKit.Fonts.Body,
		TextSize = 12,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Parent = refs.tierBar.Instance,
	})

	-- credits & level
	local econ = pill(col, "Economy", UDim2.fromOffset(250, 46), 3)
	refs.credits = UIKit.Label({
		Text = "💰 0",
		Font = UIKit.Fonts.Number,
		Scaled = true,
		MaxSize = 20,
		Color = UIKit.Colors.Gold,
		Size = UDim2.new(0.55, 0, 0, 22),
		Position = UDim2.fromOffset(10, 4),
		Parent = econ,
	})
	refs.level = UIKit.Label({
		Text = "Lv 1",
		Font = UIKit.Fonts.Number,
		Scaled = true,
		MaxSize = 18,
		XAlign = Enum.TextXAlignment.Right,
		Size = UDim2.new(0.4, -10, 0, 22),
		Position = UDim2.new(0.6, 0, 0, 4),
		Parent = econ,
	})
	refs.xpBar = UIKit.ProgressBar({ Size = UDim2.new(1, -20, 0, 9), Position = UDim2.fromOffset(10, 30), Color = UIKit.Colors.Good, Parent = econ })

	-- mission tracker
	local tracker = pill(col, "Tracker", UDim2.fromOffset(280, 74), 4)
	refs.tracker = tracker
	refs.trackTitle = UIKit.Label({
		Text = "No mission",
		Font = UIKit.Fonts.Button,
		Scaled = true,
		MaxSize = 18,
		Color = UIKit.Colors.Accent,
		Size = UDim2.new(1, -20, 0, 20),
		Position = UDim2.fromOffset(10, 6),
		Parent = tracker,
	})
	refs.trackStep = UIKit.Label({
		Text = "Open the MISSIONS board",
		Font = UIKit.Fonts.Body,
		Scaled = true,
		MaxSize = 15,
		Wrapped = true,
		Size = UDim2.new(1, -20, 0, 34),
		Position = UDim2.fromOffset(10, 28),
		YAlign = Enum.TextYAlignment.Top,
		Parent = tracker,
	})
	local trackBtn = UIKit.New("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = tracker,
	})
	trackBtn.MouseButton1Click:Connect(function()
		State.OpenUI:Fire("Missions")
	end)

	-- status chips
	local chips = UIKit.New("Frame", {
		Name = "Chips",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(300, 30),
		LayoutOrder = 5,
		Parent = col,
	})
	UIKit.List(chips, 6, Enum.FillDirection.Horizontal)
	refs.chips = chips
end

local function chip(text, color)
	local c = UIKit.Panel({ Size = UDim2.fromOffset(0, 28), Radius = 8, Color = color, Transparency = 0.1, Parent = refs.chips })
	c.AutomaticSize = Enum.AutomaticSize.X
	UIKit.New("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = c })
	local l = UIKit.Label({ Text = text, Font = UIKit.Fonts.Button, TextSize = 15, Size = UDim2.fromScale(0, 1), Parent = c })
	l.AutomaticSize = Enum.AutomaticSize.X
	return c
end

local function buildLeftMenu()
	local col = UIKit.New("Frame", {
		Name = "Menu",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(80, 420),
		Position = UDim2.new(0, 14, 0.5, 30),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = gui,
	})
	UIKit.List(col, 6)
	local items = {
		{ "Missions", "📋", "Missions" },
		{ "Teams", "⇄", "Teams" },
		{ "Shop", "🛒", "Shop" },
		{ "Lab", "🧪", "Lab" },
		{ "Index", "📖", "Index" },
	}
	refs.menuButtons = {}
	for i, it in ipairs(items) do
		local b = UIKit.HudButton({
			Name = it[1],
			Text = it[1],
			Icon = it[2],
			Size = UDim2.fromOffset(76, 72),
			Order = i,
			Parent = col,
			OnClick = function()
				State.OpenUI:Fire(it[3])
			end,
		})
		refs.menuButtons[it[1]] = b
	end
	refs.menuCol = col
end

local function buildTopRight()
	local menuBtn = UIKit.Button({
		Name = "SettingsButton",
		Text = "Menu",
		Icon = "⚙",
		Theme = "Dark",
		Size = UDim2.fromOffset(124, 48),
		Position = UDim2.new(1, -14, 0, 10),
		AnchorPoint = Vector2.new(1, 0),
		Parent = gui,
		OnClick = function()
			State.OpenUI:Fire("Settings")
		end,
	})
	refs.settingsButton = menuBtn

	-- world status (alarm / red response)
	local status = UIKit.Panel({
		Name = "WorldStatus",
		Size = UDim2.fromOffset(250, 38),
		Position = UDim2.new(1, -146, 0, 15),
		AnchorPoint = Vector2.new(1, 0),
		Radius = 9,
		Visible = false,
		Parent = gui,
	})
	refs.worldStatus = status
	refs.worldStatusText = UIKit.Label({
		Text = "",
		Font = UIKit.Fonts.Button,
		Scaled = true,
		MaxSize = 17,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -14, 0.7, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = status,
	})
end

-- circular ability button with cooldown sweep
local function abilityButton(name, label, key, size, pos, theme, onPress)
	local btn = UIKit.New("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(size, size),
		Position = pos,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = refs.abilities,
	})
	UIKit.Corner(btn, size)
	local stroke = UIKit.StrokeOf(btn, 4, Color3.fromRGB(255, 255, 255))
	local grad = UIKit.New("UIGradient", { Rotation = 90, Parent = btn })
	local scale = UIKit.New("UIScale", { Parent = btn })
	local function setColor(c)
		local t = UIKit.ThemeFrom(c)
		grad.Color = ColorSequence.new(t[1], t[2])
		stroke.Color = Color3.fromRGB(255, 255, 255)
	end
	setColor(theme)
	local text = UIKit.Label({
		Text = label,
		Font = UIKit.Fonts.Button,
		Scaled = true,
		MaxSize = 20,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(0.86, 0, 0.36, 0),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		Parent = btn,
	})
	local keyLabel = UIKit.Label({
		Text = UIKit.IsTouch() and "" or key,
		Font = UIKit.Fonts.Number,
		TextSize = 13,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.new(0.5, 0, 0.78, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		Parent = btn,
	})
	local shade = UIKit.New("Frame", {
		Name = "Cooldown",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 0),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		ZIndex = 4,
		Parent = btn,
	})
	UIKit.Corner(shade, size)
	local cdText = UIKit.Label({
		Text = "",
		Font = UIKit.Fonts.Number,
		Scaled = true,
		MaxSize = 26,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(0.6, 0.4),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 5,
		Parent = btn,
	})
	btn.MouseButton1Down:Connect(function()
		UIKit.Tween(scale, 0.05, nil, nil, { Scale = 0.9 })
	end)
	btn.MouseButton1Up:Connect(function()
		UIKit.Tween(scale, 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
	end)
	btn.MouseLeave:Connect(function()
		UIKit.Tween(scale, 0.1, nil, nil, { Scale = 1 })
	end)
	btn.Activated:Connect(onPress)
	return {
		Button = btn,
		Text = text,
		Key = keyLabel,
		Shade = shade,
		CdText = cdText,
		SetColor = setColor,
	}
end

local function buildAbilities()
	refs.abilities = UIKit.New("Frame", {
		Name = "Abilities",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(250, 260),
		Position = UDim2.new(1, -16, 1, -150),
		AnchorPoint = Vector2.new(1, 1),
		Visible = false,
		Parent = gui,
	})
	refs.abilityMain = abilityButton("Ability", "ABILITY", "Q", 96, UDim2.new(1, -60, 1, -60), Color3.fromRGB(110, 205, 60), function()
		registry.AbilityController.UseMain()
	end)
	refs.abilitySwipe = abilityButton("Swipe", "SWIPE", "F", 74, UDim2.new(1, -170, 1, -40), Color3.fromRGB(255, 120, 60), function()
		registry.AbilityController.Use("Swipe")
	end)
	refs.abilityTransform = abilityButton("Transform", "FORM", "T", 70, UDim2.new(1, -150, 1, -150), Color3.fromRGB(0, 190, 255), function()
		HUD.ToggleFormPicker()
	end)

	-- form picker
	local picker = UIKit.Panel({
		Name = "FormPicker",
		Size = UDim2.fromOffset(240, 0),
		Position = UDim2.new(1, -16, 1, -420),
		AnchorPoint = Vector2.new(1, 1),
		Visible = false,
		Parent = gui,
	})
	picker.AutomaticSize = Enum.AutomaticSize.Y
	UIKit.Padding(picker, 10)
	UIKit.List(picker, 6)
	refs.formPicker = picker
end

function HUD.ToggleFormPicker()
	local picker = refs.formPicker
	if picker.Visible then
		picker.Visible = false
		return
	end
	for _, c in ipairs(picker:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	UIKit.Label({ Text = "TRANSFORM", Font = UIKit.Fonts.Title, TextSize = 22, Size = UDim2.new(1, 0, 0, 26), Order = 0, Parent = picker })
	local forms = State.Get("forms") or { Basic = true }
	for i, key in ipairs(AlienConfig.Order) do
		local def = AlienConfig.Forms[key]
		local unlocked = forms[key] == true
		local b = UIKit.Button({
			Text = def.DisplayName,
			Theme = unlocked and UIKit.ThemeFrom(def.Glow) or "Gray",
			Size = UDim2.new(1, 0, 0, 42),
			TextSize = 19,
			Order = i,
			Parent = picker,
			OnClick = function()
				if not unlocked then
					State.OpenUI:Fire("Shop", "Mutations")
					picker.Visible = false
					return
				end
				picker.Visible = false
				task.spawn(function()
					local ok, msg = ReplicatedStorage.Remotes.Transform:InvokeServer(key)
					if not ok and msg then
						registry.Notifications.Show({ text = msg, color = UIKit.Colors.Warn })
					end
				end)
			end,
		})
		if not unlocked then
			b.SetText("🔒 " .. def.DisplayName)
		end
	end
	picker.Visible = true
end

-- ---------------------------------------------------------------- hotbar

local function buildHotbar()
	refs.hotbar = UIKit.New("Frame", {
		Name = "Hotbar",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(500, 70),
		Position = UDim2.new(0.5, 0, 1, -10),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = gui,
	})
	UIKit.List(refs.hotbar, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center)
	refs.hotbar.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
end

local function getTools()
	local list = {}
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	if char then
		for _, t in ipairs(char:GetChildren()) do
			if t:IsA("Tool") then
				table.insert(list, t)
			end
		end
	end
	if backpack then
		for _, t in ipairs(backpack:GetChildren()) do
			if t:IsA("Tool") then
				table.insert(list, t)
			end
		end
	end
	table.sort(list, function(a, b)
		local ia = table.find(WeaponConfig.Order, a:GetAttribute("WeaponId") or "") or 99
		local ib = table.find(WeaponConfig.Order, b:GetAttribute("WeaponId") or "") or 99
		return ia < ib
	end)
	return list
end
HUD.GetTools = getTools

function HUD.EquipSlot(i)
	local tools = getTools()
	local tool = tools[i]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not tool or not hum then
		return
	end
	if tool.Parent == char then
		hum:UnequipTools()
	else
		hum:EquipTool(tool)
	end
end

local function refreshHotbar()
	local bar = refs.hotbar
	for _, c in ipairs(bar:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local char = player.Character
	for i, tool in ipairs(getTools()) do
		local id = tool:GetAttribute("WeaponId")
		local def = id and WeaponConfig.Weapons[id]
		local equipped = tool.Parent == char
		local slot = UIKit.New("TextButton", {
			Name = "Slot" .. i,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = equipped and Color3.fromRGB(40, 70, 90) or UIKit.Colors.Panel,
			BackgroundTransparency = 0.08,
			Size = UDim2.fromOffset(96, equipped and 70 or 62),
			LayoutOrder = i,
			Parent = bar,
		})
		UIKit.Corner(slot, 10)
		UIKit.StrokeOf(slot, 3, equipped and UIKit.Colors.Accent or UIKit.Colors.Outline)
		if def then
			local rar = WeaponConfig.RarityColors[def.Rarity]
			local stripe = UIKit.New("Frame", { BackgroundColor3 = rar, Size = UDim2.new(1, -16, 0, 4), Position = UDim2.fromOffset(8, 6), Parent = slot })
			UIKit.Corner(stripe, 2)
		end
		UIKit.Label({
			Text = (def and def.DisplayName or tool.Name):upper(),
			Font = UIKit.Fonts.Button,
			Scaled = true,
			MaxSize = 16,
			Wrapped = true,
			XAlign = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, -10, 0, 30),
			Position = UDim2.new(0.5, 0, 0, 14),
			AnchorPoint = Vector2.new(0.5, 0),
			Parent = slot,
		})
		if not UIKit.IsTouch() then
			UIKit.Label({ Text = tostring(i), Font = UIKit.Fonts.Number, TextSize = 12, Color = UIKit.Colors.TextDim, Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(6, 10), Parent = slot })
		end
		if tool:GetAttribute("MaxEnergy") then
			local bar2 = UIKit.ProgressBar({ Size = UDim2.new(1, -16, 0, 7), Position = UDim2.new(0, 8, 1, -13), Parent = slot })
			local function upd()
				local e = tool:GetAttribute("Energy") or 0
				local m = tool:GetAttribute("MaxEnergy") or 1
				bar2.Set(e / m, true)
				bar2.SetColor(tool:GetAttribute("Recharging") and UIKit.Colors.Warn or (def and def.Color or UIKit.Colors.Accent))
			end
			upd()
			tool:GetAttributeChangedSignal("Energy"):Connect(upd)
			tool:GetAttributeChangedSignal("Recharging"):Connect(upd)
		end
		slot.MouseButton1Click:Connect(function()
			UIKit.Play("UIClick")
			HUD.EquipSlot(i)
		end)
	end
end

-- ---------------------------------------------------------------- refresh

local function refreshTeam()
	local key = State.TeamKey()
	local def = key and Config.Teams[key]
	if not def then
		refs.teamText.Text = "CHOOSE A TEAM"
		refs.teamText.TextColor3 = Color3.new(1, 1, 1)
		refs.tierBar.Set(0, true)
		refs.tierText.Text = ""
		return
	end
	local tier = player:GetAttribute("Tier") or 0
	local stat = player:GetAttribute("TierStat") or 0
	local nextNeed = player:GetAttribute("TierNext") or 0
	refs.teamText.Text = ("%s - TIER %d"):format(def.Name:upper(), tier)
	refs.teamText.TextColor3 = def.Color
	refs.tierBar.SetColor(def.Color)
	local statName = STAT_LABEL[def.TierStat] or def.TierStat
	if nextNeed > 0 then
		local prev = tier > 0 and Config.TierThresholds[tier] or 0
		refs.tierBar.Set((stat - prev) / math.max(1, nextNeed - prev))
		refs.tierText.Text = ("%d / %d %s"):format(stat, nextNeed, statName)
	else
		refs.tierBar.Set(1)
		refs.tierText.Text = ("%d %s • MAX TIER"):format(stat, statName)
	end
end

local function refreshEconomy()
	local credits = State.Get("credits") or player:GetAttribute("Credits") or 0
	local level = State.Get("level") or 1
	local xp = State.Get("xp") or 0
	refs.credits.Text = "💰 " .. Util.FormatNumber(credits)
	refs.level.Text = "Lv " .. level
	refs.xpBar.Set(xp / Config.XpForLevel(level))
end

local function refreshTracker()
	local missions = State.Get("missions")
	local active = missions and missions.active
	local def = active and MissionConfig.Missions[active.id]
	if not def then
		refs.trackTitle.Text = "No active mission"
		refs.trackStep.Text = State.TeamKey() and "Tap here or use the MISSIONS board in the lobby" or "Pick a team to get missions"
		return
	end
	local step = def.steps[active.step]
	refs.trackTitle.Text = "📋 " .. def.title
	local txt = ("%s  (%d/%d)"):format(step.label, active.progress or 0, step.count)
	if step.alt then
		txt ..= ("\n%s (%d/%d)"):format(step.alt.label, active.alt or 0, step.alt.count)
	end
	refs.trackStep.Text = txt
end

local function refreshChips()
	for _, c in ipairs(refs.chips:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local key = State.TeamKey()
	if key == "LabRat" then
		local s = player:GetAttribute("RatState") or "Contained"
		local colors = {
			Contained = Color3.fromRGB(120, 125, 140),
			Loose = Color3.fromRGB(255, 150, 40),
			Escaped = Color3.fromRGB(60, 200, 90),
			Safe = Color3.fromRGB(235, 70, 175),
		}
		chip(s:upper(), colors[s] or UIKit.Colors.Panel2)
		if player:GetAttribute("HasKeycard") then
			chip("🪪 KEYCARD", Color3.fromRGB(0, 140, 200))
		end
		local trial = player:GetAttribute("TrialForm")
		if trial then
			chip("🧬 " .. trial:upper(), Color3.fromRGB(120, 50, 200))
		end
	end
	local carrying = player:GetAttribute("Carrying")
	if carrying then
		chip("📦 " .. carrying:upper(), Color3.fromRGB(60, 120, 90))
	end
	local salvage = player:GetAttribute("Salvage")
	if salvage and salvage > 0 then
		chip(("🔩 %d/6"):format(salvage), Color3.fromRGB(150, 50, 110))
	end
end

local function refreshAbilities()
	local isRat = State.TeamKey() == "LabRat"
	refs.abilities.Visible = isRat
	if not isRat then
		refs.formPicker.Visible = false
		return
	end
	local formKey = player:GetAttribute("Form") or "Basic"
	local form = AlienConfig.Forms[formKey] or AlienConfig.Forms.Basic
	local ab = AlienConfig.Abilities[form.Ability]
	refs.abilityMain.Text.Text = ab.DisplayName:upper()
	refs.abilityMain.SetColor(form.Glow)
end

local function refreshWorldStatus()
	local red = workspace:GetAttribute("RedActive")
	local alarm = workspace:GetAttribute("AlarmLevel") or 0
	if red then
		refs.worldStatus.Visible = true
		refs.worldStatus.BackgroundColor3 = Color3.fromRGB(120, 15, 20)
		local untilT = workspace:GetAttribute("RedUntil") or 0
		local left = math.max(0, untilT - workspace:GetServerTimeNow())
		refs.worldStatusText.Text = ("🚨 RED RESPONSE • %s"):format(Util.FormatTime(left))
	elseif alarm >= 1 then
		refs.worldStatus.Visible = true
		refs.worldStatus.BackgroundColor3 = Color3.fromRGB(130, 80, 0)
		refs.worldStatusText.Text = "⚠ CONTAINMENT BREACH"
	elseif workspace:GetAttribute("PerimeterPowerDown") then
		refs.worldStatus.Visible = true
		refs.worldStatus.BackgroundColor3 = Color3.fromRGB(110, 20, 80)
		refs.worldStatusText.Text = "⚡ PERIMETER POWER DOWN"
	else
		refs.worldStatus.Visible = false
	end
end

local function updateCooldowns()
	if not refs.abilities.Visible then
		return
	end
	local now = workspace:GetServerTimeNow()
	local formKey = player:GetAttribute("Form") or "Basic"
	local form = AlienConfig.Forms[formKey] or AlienConfig.Forms.Basic
	local function apply(btn, readyAt, total)
		local left = (readyAt or 0) - now
		if left > 0 then
			btn.Shade.Size = UDim2.fromScale(1, math.clamp(left / total, 0, 1))
			btn.CdText.Text = tostring(math.ceil(left))
		else
			btn.Shade.Size = UDim2.fromScale(1, 0)
			btn.CdText.Text = ""
		end
	end
	local main = AlienConfig.Abilities[form.Ability]
	apply(refs.abilityMain, player:GetAttribute("CD_" .. form.Ability), main.Cooldown)
	apply(refs.abilitySwipe, player:GetAttribute("CD_Swipe"), AlienConfig.Abilities.Swipe.Cooldown)
	apply(refs.abilityTransform, player:GetAttribute("TransformReadyAt"), AlienConfig.Transform.Cooldown)
end

-- ---------------------------------------------------------------- start

function HUD.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	gui = UIKit.Screen("AlienLabHUD", 5)
	HUD.Gui = gui
	buildTopLeft()
	buildLeftMenu()
	buildTopRight()
	buildAbilities()
	buildHotbar()

	refreshTeam()
	refreshEconomy()
	refreshTracker()
	refreshChips()
	refreshAbilities()
	refreshWorldStatus()

	State.Changed:Connect(function()
		refreshEconomy()
		refreshTracker()
		refreshTeam()
	end)
	for _, attr in ipairs({ "TeamKey", "Tier", "TierStat", "TierNext" }) do
		player:GetAttributeChangedSignal(attr):Connect(function()
			refreshTeam()
			refreshAbilities()
			refreshChips()
			refreshTracker()
		end)
	end
	for _, attr in ipairs({ "RatState", "HasKeycard", "Carrying", "Salvage", "TrialForm" }) do
		player:GetAttributeChangedSignal(attr):Connect(refreshChips)
	end
	player:GetAttributeChangedSignal("Form"):Connect(refreshAbilities)
	player:GetAttributeChangedSignal("Credits"):Connect(refreshEconomy)
	for _, attr in ipairs({ "RedActive", "AlarmLevel", "PerimeterPowerDown" }) do
		workspace:GetAttributeChangedSignal(attr):Connect(refreshWorldStatus)
	end

	-- hotbar tracking
	local function hookBackpack()
		local backpack = player:WaitForChild("Backpack")
		backpack.ChildAdded:Connect(function()
			task.defer(refreshHotbar)
		end)
		backpack.ChildRemoved:Connect(function()
			task.defer(refreshHotbar)
		end)
		refreshHotbar()
	end
	player.CharacterAdded:Connect(function(char)
		task.wait(0.2)
		hookBackpack()
		char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then
				task.defer(refreshHotbar)
			end
		end)
		char.ChildRemoved:Connect(function(c)
			if c:IsA("Tool") then
				task.defer(refreshHotbar)
			end
		end)
	end)
	if player.Character then
		task.spawn(hookBackpack)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local map = {
			[Enum.KeyCode.One] = 1,
			[Enum.KeyCode.Two] = 2,
			[Enum.KeyCode.Three] = 3,
			[Enum.KeyCode.Four] = 4,
		}
		local slot = map[input.KeyCode]
		if slot then
			HUD.EquipSlot(slot)
		elseif input.KeyCode == Enum.KeyCode.T and State.TeamKey() == "LabRat" then
			HUD.ToggleFormPicker()
		elseif input.KeyCode == Enum.KeyCode.M then
			State.OpenUI:Fire("Missions")
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		updateCooldowns()
		if acc >= 0.5 then
			acc = 0
			refs.timer.Text = "⏱ " .. Util.FormatTime(os.clock() - joinedAt)
			if workspace:GetAttribute("RedActive") then
				refreshWorldStatus()
			end
		end
	end)
end

return HUD
