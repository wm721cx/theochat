--!nonstrict
-- Lab menu: my lab (level, slots, travel), build catalog, visit other labs, build access.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LabConfig = require(Shared.LabConfig)
local LabGrid = require(Shared.LabGrid)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local LabUI = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local window, tabs
local pages = {}

local function lab(req)
	local ok, msg, payload = Remotes.Get("LabAction"):InvokeServer(req)
	if not ok and msg then
		registry.Notifications.Show({ text = msg, color = UIKit.Colors.Warn })
	end
	return ok, payload
end

local function clear(page)
	for _, c in ipairs(page:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function renderMine()
	local page = pages.MyLab
	clear(page)
	local data = State.Get("lab")
	if not data then
		return
	end
	local _, payload = lab({ action = "list" })
	local maxSlots = payload and payload.maxSlots or LabConfig.BaseSlots
	local slot = data.slots[data.activeSlot]
	local count = slot and #slot.items or 0
	local b = LabConfig.BuildCells(data.level)

	local head = UIKit.Card({ Size = UDim2.new(1, -12, 0, 120), Accent = UIKit.Colors.Accent, Order = 1, Parent = page })
	UIKit.Label({ Text = ("LAB LEVEL %d"):format(data.level), Font = UIKit.Fonts.Title, TextSize = 30, Color = UIKit.Colors.Accent, Size = UDim2.new(0.6, 0, 0, 34), Position = UDim2.fromOffset(22, 8), Parent = head })
	local need = LabConfig.XpForLevel(data.level)
	local bar = UIKit.ProgressBar({ Size = UDim2.new(0.6, -30, 0, 14), Position = UDim2.fromOffset(22, 48), Parent = head })
	bar.Set(data.level >= LabConfig.MaxLevel and 1 or data.xp / need, true)
	UIKit.Label({
		Text = data.level >= LabConfig.MaxLevel and "MAX LEVEL" or ("%d / %d lab XP — earn it from missions, experiments and research equipment"):format(data.xp, need),
		Font = UIKit.Fonts.Body,
		TextSize = 13,
		Color = UIKit.Colors.TextDim,
		Size = UDim2.new(0.62, 0, 0, 18),
		Position = UDim2.fromOffset(22, 66),
		Parent = head,
	})
	UIKit.Label({
		Text = ("Items %d / %d   •   Build area %d×%d cells   •   Plot #%s"):format(count, LabConfig.MaxItems(data.level), b, b, tostring(player:GetAttribute("PlotIndex") or "—")),
		Font = UIKit.Fonts.Body,
		TextSize = 14,
		Size = UDim2.new(0.62, 0, 0, 18),
		Position = UDim2.fromOffset(22, 90),
		Parent = head,
	})
	UIKit.Button({ Text = "GO TO MY LAB", Theme = "Cyan", Size = UDim2.fromOffset(220, 50), Position = UDim2.new(1, -14, 0, 10), AnchorPoint = Vector2.new(1, 0), Parent = head, OnClick = function()
		if lab({ action = "home" }) then
			window.Close()
		end
	end })
	UIKit.Button({ Text = "BUILD", Theme = "Green", Size = UDim2.fromOffset(220, 50), Position = UDim2.new(1, -14, 0, 64), AnchorPoint = Vector2.new(1, 0), Parent = head, OnClick = function()
		tabs.Select("Build")
	end })

	UIKit.Label({ Text = "SAVED LAYOUTS", Font = UIKit.Fonts.Title, TextSize = 22, Size = UDim2.new(1, 0, 0, 28), Order = 2, Parent = page })
	local row = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -12, 0, 60), LayoutOrder = 3, Parent = page })
	UIKit.List(row, 10, Enum.FillDirection.Horizontal)
	for i = 1, LabConfig.PassSlots do
		local locked = i > maxSlots
		local isActive = data.activeSlot == i
		local btn = UIKit.Button({
			Text = locked and ("🔒 SLOT " .. i) or ((isActive and "✔ " or "") .. "SLOT " .. i),
			Theme = isActive and "Cyan" or "Dark",
			Size = UDim2.fromOffset(160, 52),
			Order = i,
			Parent = row,
			OnClick = function()
				if lab({ action = "switchSlot", slot = i }) then
					task.wait(0.2)
					renderMine()
				end
			end,
		})
		btn.SetDisabled(locked or isActive)
	end
	if maxSlots < LabConfig.PassSlots then
		UIKit.Label({ Text = "More layout slots come with the Extra Lab Slots pass (Shop → Passes).", Font = UIKit.Fonts.Body, TextSize = 13, Color = UIKit.Colors.TextDim, Size = UDim2.new(1, 0, 0, 18), Order = 4, Parent = page })
	end
	UIKit.Button({ Text = "CLEAR THIS LAYOUT (50% refund)", Theme = "Red", Size = UDim2.fromOffset(340, 50), Order = 5, Parent = page, OnClick = function()
		if lab({ action = "clearLayout" }) then
			task.wait(0.2)
			renderMine()
		end
	end })
end

local function renderBuild()
	local page = pages.Build
	clear(page)
	local data = State.Get("lab") or { level = 1 }
	local credits = State.Get("credits") or 0
	local grid = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = page })
	UIKit.New("UIGridLayout", {
		CellSize = UDim2.fromOffset(180, 128),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	for i, id in ipairs(LabConfig.ItemOrder) do
		local def = LabConfig.Items[id]
		local passOk = not def.pass or registry.ShopUI.Owns(def.pass)
		local levelOk = data.level >= def.level
		local card = UIKit.Card({ Size = UDim2.fromOffset(180, 128), Order = i, Parent = grid })
		UIKit.Label({ Text = def.name, Font = UIKit.Fonts.Button, Scaled = true, MaxSize = 18, Wrapped = true, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(1, -12, 0, 38), Position = UDim2.fromOffset(6, 4), Parent = card })
		local w, d = LabGrid.Footprint(id, 0)
		local info = ("%d×%d"):format(w, d)
		if def.research then
			info ..= ("  •  🧪 +%d/min"):format(def.research)
		end
		UIKit.Label({ Text = info, Font = UIKit.Fonts.Body, TextSize = 12, Color = UIKit.Colors.TextDim, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(1, -12, 0, 16), Position = UDim2.fromOffset(6, 42), Parent = card })
		local label
		if not passOk then
			label = "🔒 DECOR PASS"
		elseif not levelOk then
			label = "🔒 LAB LV " .. def.level
		else
			label = def.cost > 0 and ("💰 " .. Util.FormatNumber(def.cost)) or "FREE"
		end
		local btn = UIKit.Button({
			Text = label,
			Theme = (passOk and levelOk) and "Green" or "Gray",
			Size = UDim2.new(1, -16, 0, 48),
			Position = UDim2.new(0.5, 0, 1, -8),
			AnchorPoint = Vector2.new(0.5, 1),
			TextSize = 18,
			Parent = card,
			OnClick = function()
				window.Close()
				registry.BuildController.Begin(id, "place")
			end,
		})
		btn.SetDisabled(not (passOk and levelOk) or credits < def.cost)
	end
end

local function renderVisit()
	local page = pages.Visit
	clear(page)
	local ok, payload = lab({ action = "list" })
	if not ok or not payload then
		return
	end
	for i, p in ipairs(payload.plots) do
		local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 70), Accent = p.mine and UIKit.Colors.Accent or (p.owner and UIKit.Colors.Good or Color3.fromRGB(80, 85, 95)), Order = i, Parent = page })
		local title = p.owner and (p.owner .. "'s Lab" .. (p.mine and " (you)" or "")) or "Vacant plot"
		UIKit.Label({ Text = ("#%d  %s"):format(p.plot, title), Font = UIKit.Fonts.Button, TextSize = 21, Size = UDim2.new(1, -220, 0, 26), Position = UDim2.fromOffset(22, 8), Parent = card })
		if p.owner then
			UIKit.Label({
				Text = ("Lab level %d • %d items%s"):format(p.level, p.items, (p.canBuild and not p.mine) and " • you can build here" or ""),
				Font = UIKit.Fonts.Body,
				TextSize = 14,
				Color = UIKit.Colors.TextDim,
				Size = UDim2.new(1, -220, 0, 18),
				Position = UDim2.fromOffset(22, 38),
				Parent = card,
			})
		end
		UIKit.Button({
			Text = "VISIT",
			Theme = "Cyan",
			Size = UDim2.fromOffset(150, 50),
			Position = UDim2.new(1, -12, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = card,
			OnClick = function()
				if lab({ action = "visit", plot = p.plot }) then
					window.Close()
				end
			end,
		})
	end
end

local function renderAccess()
	local page = pages.Access
	clear(page)
	local data = State.Get("lab")
	local perms = data and data.permissions or {}
	UIKit.Label({ Text = "Players you allow can place and remove items in your lab. They spend their own credits.", Font = UIKit.Fonts.Body, TextSize = 14, Wrapped = true, Color = UIKit.Colors.TextDim, Size = UDim2.new(1, -12, 0, 22), Order = 0, Parent = page })
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			n += 1
			local allowed = perms[tostring(p.UserId)] == true
			local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 64), Order = n, Parent = page })
			UIKit.Label({ Text = p.DisplayName, Font = UIKit.Fonts.Button, TextSize = 21, Size = UDim2.new(1, -220, 0, 26), Position = UDim2.fromOffset(22, 18), Parent = card })
			UIKit.Button({
				Text = allowed and "CAN BUILD ✔" or "VISIT ONLY",
				Theme = allowed and "Green" or "Dark",
				Size = UDim2.fromOffset(180, 48),
				Position = UDim2.new(1, -12, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Parent = card,
				OnClick = function()
					if lab({ action = "setPermission", userId = p.UserId, allow = not allowed }) then
						task.wait(0.2)
						renderAccess()
					end
				end,
			})
		end
	end
	if n == 0 then
		UIKit.Label({ Text = "No other players in this server yet.", TextSize = 18, Size = UDim2.new(1, 0, 0, 30), Order = 1, Parent = page })
	end
end

local renderers = { MyLab = renderMine, Build = renderBuild, Visit = renderVisit, Access = renderAccess }

function LabUI.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	local gui = UIKit.Screen("AlienLabLab", 20)
	window = UIKit.Window({ Name = "Lab", Title = "MY LAB", Icon = "🧪", Theme = "Green", Size = UDim2.fromOffset(860, 560), Parent = gui })
	tabs = UIKit.Tabs(window.Content, "Green")
	for _, t in ipairs({ { "MyLab", "MY LAB" }, { "Build", "BUILD" }, { "Visit", "VISIT" }, { "Access", "ACCESS" } }) do
		local page = tabs.Add(t[1], t[2])
		UIKit.List(page, 8)
		UIKit.New("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), Parent = page })
		pages[t[1]] = page
	end
	tabs.OnSelect = function(name)
		task.spawn(renderers[name])
	end
	window.OnOpen = function()
		tabs.Select(tabs.current or "MyLab")
	end
	State.OpenUI:Connect(function(name, tab)
		if name == "Lab" then
			window.Open()
			if tab and pages[tab] then
				tabs.Select(tab)
			end
		end
	end)
end

return LabUI
