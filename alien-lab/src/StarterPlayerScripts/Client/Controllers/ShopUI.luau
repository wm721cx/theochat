--!nonstrict
-- Shop: Mutations (alien forms, bought with earned credits), Gear (earned via missions —
-- not for sale), Passes (real MarketplaceService prompts), Cosmetics (skins, trail, emotes).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local AlienConfig = require(Shared.AlienConfig)
local WeaponConfig = require(Shared.WeaponConfig)
local GamepassConfig = require(Shared.GamepassConfig)
local MissionConfig = require(Shared.MissionConfig)
local AlienAppearance = require(Shared.AlienAppearance)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local ShopUI = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local window, tabs
local pages = {}

local function owns(passKey)
	local list = Util.SplitCsv(player:GetAttribute("Passes") or "")
	return list[passKey] == true
end
ShopUI.Owns = owns

local function shop(req)
	local ok, msg = Remotes.Get("ShopAction"):InvokeServer(req)
	if not ok and msg then
		registry.Notifications.Show({ text = msg, color = UIKit.Colors.Warn })
	elseif ok and msg then
		registry.Notifications.Show({ text = msg, color = UIKit.Colors.Good })
	end
	return ok
end

local function clear(page)
	for _, c in ipairs(page:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function viewport(parent, formKey, skin)
	local vp = UIKit.New("ViewportFrame", {
		BackgroundColor3 = Color3.fromRGB(12, 14, 20),
		Size = UDim2.fromOffset(110, 110),
		Position = UDim2.fromOffset(14, 10),
		Ambient = Color3.fromRGB(180, 180, 190),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -1, -1),
		Parent = parent,
	})
	UIKit.Corner(vp, 8)
	UIKit.StrokeOf(vp, 2)
	local model = AlienAppearance.BuildDisplayModel(formKey, skin)
	model.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(6, 6.5, -15), Vector3.new(0, 4.3, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

local function renderMutations()
	local page = pages.Mutations
	clear(page)
	local forms = State.Get("forms") or { Basic = true }
	local level = State.Get("level") or 1
	local credits = State.Get("credits") or 0
	local current = player:GetAttribute("Form") or State.Get("currentForm") or "Basic"
	for i, key in ipairs(AlienConfig.Order) do
		local def = AlienConfig.Forms[key]
		local ab = AlienConfig.Abilities[def.Ability]
		local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 130), Accent = def.Glow, Order = i, Parent = page })
		viewport(card, key)
		UIKit.Label({ Text = def.DisplayName, Font = UIKit.Fonts.Title, TextSize = 26, Color = def.Glow, Size = UDim2.new(1, -330, 0, 30), Position = UDim2.fromOffset(136, 8), Parent = card })
		UIKit.Label({ Text = def.Tagline, Font = UIKit.Fonts.Body, TextSize = 14, Color = UIKit.Colors.TextDim, Size = UDim2.new(1, -330, 0, 18), Position = UDim2.fromOffset(136, 38), Parent = card })
		UIKit.Label({
			Text = ("Ability: %s — %s (%ds cooldown)\nHP %d • Speed %d"):format(ab.DisplayName, ab.Description, ab.Cooldown, def.MaxHealth, def.WalkSpeed),
			Font = UIKit.Fonts.Body,
			TextSize = 14,
			Wrapped = true,
			YAlign = Enum.TextYAlignment.Top,
			Size = UDim2.new(1, -330, 0, 60),
			Position = UDim2.fromOffset(136, 60),
			Parent = card,
		})
		local unlocked = forms[key] == true
		local btn
		if unlocked then
			local isCurrent = current == key
			btn = UIKit.Button({
				Text = isCurrent and "EQUIPPED" or "TRANSFORM",
				Theme = isCurrent and "Gray" or UIKit.ThemeFrom(def.Glow),
				Size = UDim2.fromOffset(170, 54),
				Position = UDim2.new(1, -14, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = card,
				OnClick = function()
					if shop({ action = "equipForm", form = key }) then
						window.Close()
					end
				end,
			})
			btn.SetDisabled(isCurrent)
		else
			local canLevel = level >= def.Unlock.level
			btn = UIKit.Button({
				Text = canLevel and ("💰 " .. Util.FormatNumber(def.Unlock.credits)) or ("🔒 LEVEL " .. def.Unlock.level),
				Theme = canLevel and "Gold" or "Gray",
				Size = UDim2.fromOffset(170, 54),
				Position = UDim2.new(1, -14, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = card,
				OnClick = function()
					if shop({ action = "buyForm", form = key }) then
						task.wait(0.2)
						renderMutations()
					end
				end,
			})
			btn.SetDisabled(not canLevel or credits < def.Unlock.credits)
		end
	end
end

local function earnedBy(weaponId)
	for _, def in pairs(MissionConfig.Missions) do
		if def.reward and def.reward.weapon == weaponId then
			return def
		end
	end
	return nil
end

local function renderGear()
	local page = pages.Gear
	clear(page)
	local owned = State.Get("weapons") or {}
	local key = player:GetAttribute("TeamKey")
	UIKit.Label({
		Text = "High-tier gear can't be bought — it's earned through mission chains and exploration.",
		Font = UIKit.Fonts.Body,
		TextSize = 15,
		Color = UIKit.Colors.TextDim,
		Wrapped = true,
		Size = UDim2.new(1, -12, 0, 22),
		Order = 0,
		Parent = page,
	})
	for i, id in ipairs(WeaponConfig.Order) do
		local def = WeaponConfig.Weapons[id]
		local rar = WeaponConfig.RarityColors[def.Rarity]
		local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 92), Accent = rar, Order = i, Parent = page })
		local teams = {}
		for k in pairs(def.Teams) do
			table.insert(teams, Config.Teams[k].Name)
		end
		table.sort(teams)
		UIKit.Label({ Text = def.DisplayName .. "  •  " .. def.Rarity:upper(), Font = UIKit.Fonts.Button, TextSize = 21, Color = rar, Size = UDim2.new(1, -220, 0, 24), Position = UDim2.fromOffset(22, 8), Parent = card })
		local stats = def.Damage and ("DMG %d%s • every %.2fs"):format(def.Damage, def.Pellets and (" ×" .. def.Pellets) or "", def.FireInterval) or "Utility"
		UIKit.Label({ Text = def.Description, Font = UIKit.Fonts.Body, TextSize = 13, Wrapped = true, Color = UIKit.Colors.TextDim, YAlign = Enum.TextYAlignment.Top, Size = UDim2.new(1, -220, 0, 34), Position = UDim2.fromOffset(22, 34), Parent = card })
		UIKit.Label({ Text = stats .. " • " .. table.concat(teams, ", "), Font = UIKit.Fonts.Body, TextSize = 12, Size = UDim2.new(1, -220, 0, 16), Position = UDim2.fromOffset(22, 70), Parent = card })
		local status
		if def.Starter and key and def.Starter[key] then
			status = "STARTER"
		elseif owned[id] then
			status = def.Teams[key or ""] and "IN LOADOUT" or "OWNED"
		else
			local m = earnedBy(id)
			status = m and ("🔒 " .. m.title) or "🔒 TEAM GEAR"
		end
		UIKit.Label({
			Text = status,
			Font = UIKit.Fonts.Button,
			Scaled = true,
			MaxSize = 18,
			Wrapped = true,
			XAlign = Enum.TextXAlignment.Center,
			Color = owned[id] and UIKit.Colors.Good or UIKit.Colors.TextDim,
			Size = UDim2.fromOffset(190, 50),
			Position = UDim2.new(1, -12, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = card,
		})
	end
end

local function renderPasses()
	local page = pages.Passes
	clear(page)
	for i, key in ipairs(GamepassConfig.Order) do
		local def = GamepassConfig.Passes[key]
		local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 96), Accent = UIKit.Colors.Gold, Order = i, Parent = page })
		UIKit.Label({ Text = def.Icon .. "  " .. def.DisplayName, Font = UIKit.Fonts.Title, TextSize = 24, Size = UDim2.new(1, -230, 0, 28), Position = UDim2.fromOffset(22, 8), Parent = card })
		UIKit.Label({ Text = def.Description, Font = UIKit.Fonts.Body, TextSize = 14, Wrapped = true, Color = UIKit.Colors.TextDim, YAlign = Enum.TextYAlignment.Top, Size = UDim2.new(1, -230, 0, 50), Position = UDim2.fromOffset(22, 40), Parent = card })
		local configured = def.Id and def.Id ~= 0
		local has = owns(key)
		local btn = UIKit.Button({
			Text = has and "OWNED ✔" or (configured and "BUY" or "NOT SET UP"),
			Theme = has and "Green" or (configured and "Gold" or "Gray"),
			Size = UDim2.fromOffset(180, 54),
			Position = UDim2.new(1, -14, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = card,
			OnClick = function()
				shop({ action = "promptPass", key = key })
			end,
		})
		btn.SetDisabled(has or not configured)
	end
	UIKit.Label({
		Text = "Passes are cosmetic / convenience only. Purchases are confirmed by Roblox before anything is granted.",
		Font = UIKit.Fonts.Body,
		TextSize = 13,
		Wrapped = true,
		Color = UIKit.Colors.TextDim,
		Size = UDim2.new(1, -12, 0, 36),
		Order = 99,
		Parent = page,
	})
end

local function renderCosmetics()
	local page = pages.Cosmetics
	clear(page)
	local skinsOwned = owns("AlienSkins")
	local current = State.Get("skin") or ""
	UIKit.Label({ Text = "ALIEN SKINS" .. (skinsOwned and "" or "  (Alien Skins pass)"), Font = UIKit.Fonts.Title, TextSize = 22, Size = UDim2.new(1, 0, 0, 28), Order = 1, Parent = page })
	local row = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -12, 0, 60), LayoutOrder = 2, Parent = page })
	UIKit.List(row, 10, Enum.FillDirection.Horizontal)
	local options = { { "", "Default" } }
	for _, s in ipairs(AlienAppearance.SkinOrder) do
		table.insert(options, { s, s })
	end
	for i, opt in ipairs(options) do
		local selected = current == opt[1]
		local b = UIKit.Button({
			Text = (selected and "✔ " or "") .. opt[2],
			Theme = selected and "Cyan" or "Dark",
			Size = UDim2.fromOffset(170, 52),
			Order = i,
			Parent = row,
			OnClick = function()
				if shop({ action = "setSkin", skin = opt[1] }) then
					task.wait(0.15)
					renderCosmetics()
				end
			end,
		})
		b.SetDisabled(opt[1] ~= "" and not skinsOwned)
	end

	UIKit.Label({ Text = "VIP TRAIL" .. (owns("VIP") and "" or "  (VIP pass)"), Font = UIKit.Fonts.Title, TextSize = 22, Size = UDim2.new(1, 0, 0, 28), Order = 3, Parent = page })
	local settings = State.Get("settings") or {}
	local trailBtn = UIKit.Button({
		Text = settings.vipTrail == false and "TRAIL: OFF" or "TRAIL: ON",
		Theme = "Gold",
		Size = UDim2.fromOffset(200, 52),
		Order = 4,
		Parent = page,
		OnClick = function()
			if shop({ action = "toggleTrail" }) then
				task.wait(0.15)
				renderCosmetics()
			end
		end,
	})
	trailBtn.SetDisabled(not owns("VIP"))

	UIKit.Label({ Text = "EMOTES" .. (owns("Emotes") and "" or "  (Emote Pack pass)"), Font = UIKit.Fonts.Title, TextSize = 22, Size = UDim2.new(1, 0, 0, 28), Order = 5, Parent = page })
	local erow = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -12, 0, 60), LayoutOrder = 6, Parent = page })
	UIKit.List(erow, 10, Enum.FillDirection.Horizontal)
	for i, e in ipairs({ "Wave", "Salute", "Spin", "Flex" }) do
		local b = UIKit.Button({
			Text = e,
			Theme = "Purple",
			Size = UDim2.fromOffset(130, 52),
			Order = i,
			Parent = erow,
			OnClick = function()
				Remotes.Get("Emote"):FireServer(e)
				window.Close()
			end,
		})
		b.SetDisabled(not owns("Emotes"))
	end
end

local function renderAll()
	renderMutations()
	renderGear()
	renderPasses()
	renderCosmetics()
end

function ShopUI.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	local gui = UIKit.Screen("AlienLabShop", 20)
	window = UIKit.Window({ Name = "Shop", Title = "SHOP", Icon = "🛒", Theme = "Gold", Size = UDim2.fromOffset(860, 560), Parent = gui })
	tabs = UIKit.Tabs(window.Content, "Gold")
	for _, t in ipairs({ { "Mutations", "MUTATIONS" }, { "Gear", "GEAR" }, { "Passes", "PASSES" }, { "Cosmetics", "COSMETICS" } }) do
		local page = tabs.Add(t[1], t[2])
		UIKit.List(page, 8)
		UIKit.New("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), Parent = page })
		pages[t[1]] = page
	end
	tabs.Select("Mutations")
	window.OnOpen = renderAll
	State.OpenUI:Connect(function(name, tab)
		if name == "Shop" then
			window.Open()
			if tab and pages[tab] then
				tabs.Select(tab)
			end
		end
	end)
	State.Changed:Connect(function()
		if window.IsOpen then
			renderAll()
		end
	end)
	player:GetAttributeChangedSignal("Passes"):Connect(function()
		if window.IsOpen then
			renderAll()
		end
	end)
end

return ShopUI
