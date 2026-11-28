--!nonstrict
-- Team / role selection. Opens automatically on first join; reopen from the Teams button.
-- The server validates every switch (cooldown, caps, downed state).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local TeamSelect = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local window
local counts = {}
local joinButtons = {}

local function teamCount(key)
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("TeamKey") == key then
			n += 1
		end
	end
	return n
end

local function refreshCounts()
	for key, label in pairs(counts) do
		local n = teamCount(key)
		label.Text = ("%d player%s"):format(n, n == 1 and "" or "s")
	end
	local mine = State.TeamKey()
	for key, btn in pairs(joinButtons) do
		btn.SetText(key == mine and "CURRENT" or "JOIN")
		btn.SetDisabled(key == mine)
	end
	window.CloseButton.Instance.Visible = mine ~= nil
end

local function build()
	local gui = UIKit.Screen("AlienLabTeams", 30)
	window = UIKit.Window({
		Name = "TeamSelect",
		Title = "CHOOSE YOUR ROLE",
		Icon = "🛸",
		Theme = "Cyan",
		Size = UDim2.fromOffset(1060, 560),
		Parent = gui,
	})
	local content = window.Content

	local scroller = UIKit.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -64),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = UIKit.Colors.Accent,
		BorderSizePixel = 0,
		Parent = content,
	})
	local layout = UIKit.List(scroller, 12, Enum.FillDirection.Horizontal)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	UIKit.New("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 4), Parent = scroller })

	for i, key in ipairs(Config.TeamOrder) do
		local def = Config.Teams[key]
		local card = UIKit.Card({ Size = UDim2.fromOffset(190, 380), Order = i, Parent = scroller })
		-- header plate in team color
		local head = UIKit.New("Frame", {
			BackgroundColor3 = Color3.new(1, 1, 1),
			Size = UDim2.new(1, -16, 0, 70),
			Position = UDim2.fromOffset(8, 8),
			Parent = card,
		})
		UIKit.Corner(head, 8)
		local t = UIKit.ThemeFrom(def.Color)
		UIKit.StrokeOf(head, 3, t[4])
		UIKit.New("UIGradient", { Color = ColorSequence.new(t[1], t[2]), Rotation = 90, Parent = head })
		UIKit.Label({
			Text = def.Icon .. " " .. def.Name,
			Font = UIKit.Fonts.Title,
			Scaled = true,
			MaxSize = 28,
			XAlign = Enum.TextXAlignment.Center,
			StrokeColor = t[4],
			StrokeThickness = 3,
			Size = UDim2.new(1, -10, 0, 40),
			Position = UDim2.fromOffset(5, 6),
			Parent = head,
		})
		UIKit.Label({
			Text = def.Short,
			Font = UIKit.Fonts.Body,
			TextSize = 13,
			XAlign = Enum.TextXAlignment.Center,
			StrokeColor = t[4],
			Size = UDim2.new(1, -10, 0, 18),
			Position = UDim2.fromOffset(5, 46),
			Parent = head,
		})
		local bullets = UIKit.New("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -24, 0, 190),
			Position = UDim2.fromOffset(14, 90),
			Parent = card,
		})
		UIKit.List(bullets, 8)
		for j, b in ipairs(def.Bullets) do
			UIKit.Label({
				Text = "• " .. b,
				Font = UIKit.Fonts.Body,
				TextSize = 15,
				Wrapped = true,
				Size = UDim2.new(1, 0, 0, 40),
				YAlign = Enum.TextYAlignment.Top,
				Order = j,
				Parent = bullets,
			})
		end
		counts[key] = UIKit.Label({
			Text = "0 players",
			Font = UIKit.Fonts.Body,
			TextSize = 14,
			Color = UIKit.Colors.TextDim,
			XAlign = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.new(0, 0, 1, -82),
			Parent = card,
		})
		joinButtons[key] = UIKit.Button({
			Text = "JOIN",
			Theme = t,
			Size = UDim2.new(1, -24, 0, 50),
			Position = UDim2.new(0.5, 0, 1, -12),
			AnchorPoint = Vector2.new(0.5, 1),
			Parent = card,
			OnClick = function()
				local ok, msg = Remotes.Get("ChooseTeam"):InvokeServer(key)
				if ok then
					window.Close()
				elseif msg then
					registry.Notifications.Show({ text = msg, color = UIKit.Colors.Warn })
				end
			end,
		})
	end

	local footer = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 52),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		Color = Color3.fromRGB(30, 60, 80),
		Parent = content,
	})
	UIKit.Label({
		Text = "Lab Rats break out & escape  •  Escapes trigger RED RESPONSE  •  Reach the Gang Hideout to be safe  •  Earn gear from MISSIONS  •  Build your own lab",
		Font = UIKit.Fonts.Body,
		Scaled = true,
		MaxSize = 16,
		Wrapped = true,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -20, 0.8, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = footer,
	})

	window.OnOpen = refreshCounts
end

function TeamSelect.Open()
	window.Open()
end

function TeamSelect.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	build()
	State.OpenUI:Connect(function(name)
		if name == "Teams" then
			window.Open()
		end
	end)
	local function onPlayers()
		if window.IsOpen then
			refreshCounts()
		end
	end
	Players.PlayerAdded:Connect(function(p)
		p:GetAttributeChangedSignal("TeamKey"):Connect(onPlayers)
		onPlayers()
	end)
	Players.PlayerRemoving:Connect(onPlayers)
	for _, p in ipairs(Players:GetPlayers()) do
		p:GetAttributeChangedSignal("TeamKey"):Connect(onPlayers)
	end
	-- first join: open after data is ready
	task.spawn(function()
		while not player:GetAttribute("DataReady") do
			task.wait(0.2)
		end
		task.wait(0.6)
		if not State.TeamKey() then
			window.Open()
		end
	end)
end

return TeamSelect
