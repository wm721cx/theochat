--!nonstrict
-- Toasts (top-center stack), a right-side activity feed, and big center banners for
-- escape / mission-complete / red-response moments.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config)

local Notifications = {}
local UIKit, Sound
local gui, stack, feed, banner

local MAX_TOASTS = 4

local function toast(text, color, duration)
	local card = UIKit.Panel({
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 46),
		Transparency = 0.06,
		Radius = 10,
		Parent = stack,
	})
	card.LayoutOrder = -os.clock() * 1000
	local bar = UIKit.New("Frame", {
		BackgroundColor3 = color or Config.Palette.Accent,
		Size = UDim2.new(0, 6, 1, -14),
		Position = UDim2.new(0, 8, 0, 7),
		Parent = card,
	})
	UIKit.Corner(bar, 3)
	UIKit.Label({
		Text = text,
		Font = UIKit.Fonts.Body,
		Scaled = true,
		MaxSize = 20,
		Size = UDim2.new(1, -34, 0.62, 0),
		Position = UDim2.new(0, 24, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = card,
	})
	local scale = UIKit.New("UIScale", { Scale = 0.7, Parent = card })
	UIKit.Tween(scale, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
	-- trim stack
	local children = {}
	for _, c in ipairs(stack:GetChildren()) do
		if c:IsA("Frame") then
			table.insert(children, c)
		end
	end
	table.sort(children, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = MAX_TOASTS + 1, #children do
		children[i]:Destroy()
	end
	task.delay(duration or 3, function()
		if card.Parent then
			UIKit.Tween(scale, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Scale = 0.6 })
			task.wait(0.18)
			card:Destroy()
		end
	end)
end

local function feedItem(text, color)
	local item = UIKit.Label({
		Text = text,
		Font = UIKit.Fonts.Body,
		TextSize = 16,
		Color = color or Config.Palette.Text,
		XAlign = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 20),
		Parent = feed,
	})
	item.LayoutOrder = -os.clock() * 1000
	-- newest first (most negative LayoutOrder); keep 6
	local children = {}
	for _, c in ipairs(feed:GetChildren()) do
		if c:IsA("TextLabel") then
			table.insert(children, c)
		end
	end
	table.sort(children, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 7, #children do
		children[i]:Destroy()
	end
	task.delay(6, function()
		if item.Parent then
			UIKit.Tween(item, 0.4, nil, nil, { TextTransparency = 1 })
			task.wait(0.4)
			item:Destroy()
		end
	end)
end

function Notifications.Banner(text, sub, color, duration)
	banner.Visible = true
	banner.Title.Text = text
	banner.Title.TextColor3 = color or Color3.new(1, 1, 1)
	banner.Sub.Text = sub or ""
	local scale = banner.UIScale
	scale.Scale = 0.5
	banner.Title.TextTransparency = 0
	banner.Sub.TextTransparency = 0
	UIKit.Tween(scale, 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
	local token = os.clock()
	banner:SetAttribute("Token", token)
	task.delay(duration or 3, function()
		if banner:GetAttribute("Token") ~= token then
			return
		end
		UIKit.Tween(banner.Title, 0.3, nil, nil, { TextTransparency = 1 })
		UIKit.Tween(banner.Sub, 0.3, nil, nil, { TextTransparency = 1 })
		task.wait(0.3)
		if banner:GetAttribute("Token") == token then
			banner.Visible = false
		end
	end)
end

function Notifications.Show(payload)
	local kind = payload.kind or "info"
	local color = payload.color
	if kind == "feed" then
		feedItem(payload.text, color)
		return
	end
	if kind == "escape" or kind == "mission" then
		Notifications.Banner(kind == "escape" and "ESCAPED!" or "MISSION COMPLETE", payload.text, color, payload.duration or 4)
		Sound.Play(kind == "escape" and "Escape" or "Reward")
		return
	end
	if kind == "alert" then
		Sound.Play("Alarm")
	elseif kind == "reward" then
		Sound.Play("Reward")
	elseif kind == "team" then
		Sound.Play("TeamJoin")
	else
		Sound.Play("Notify")
	end
	toast(payload.text, color, payload.duration)
end

function Notifications.Start(registry)
	UIKit = registry.UIKit
	Sound = registry.Sound
	gui = UIKit.Screen("AlienLabNotifications", 50)

	stack = UIKit.New("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(440, 230),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = gui,
	})
	UIKit.List(stack, 6, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center)

	feed = UIKit.New("Frame", {
		Name = "Feed",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(340, 160),
		Position = UDim2.new(1, -16, 0, 70),
		AnchorPoint = Vector2.new(1, 0),
		Parent = gui,
	})
	UIKit.List(feed, 2, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right)

	banner = UIKit.New("Frame", {
		Name = "Banner",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(760, 140),
		Position = UDim2.new(0.5, 0, 0.26, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		Parent = gui,
	})
	UIKit.New("UIScale", { Parent = banner })
	UIKit.Label({
		Name = "Title",
		Text = "",
		Font = UIKit.Fonts.Title,
		Scaled = true,
		MaxSize = 72,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0.62, 0),
		StrokeThickness = 4,
		Parent = banner,
	})
	UIKit.Label({
		Name = "Sub",
		Text = "",
		Font = UIKit.Fonts.Body,
		Scaled = true,
		MaxSize = 24,
		Wrapped = true,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0.36, 0),
		Position = UDim2.new(0, 0, 0.64, 0),
		Parent = banner,
	})

	Remotes.Get("Notify").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.text then
			Notifications.Show(payload)
		end
	end)
end

return Notifications
