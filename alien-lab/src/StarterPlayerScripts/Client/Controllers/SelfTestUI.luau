--!nonstrict
-- Studio-only results panel for the automated self-test (Menu > RUN SELF-TEST).

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local SelfTestUI = {}
local UIKit
local window, list, header
local order = 0

local function addLine(text, color)
	order += 1
	UIKit.Label({
		Text = text,
		Font = UIKit.Fonts.Body,
		TextSize = 15,
		Wrapped = true,
		Color = color or UIKit.Colors.Text,
		Size = UDim2.new(1, -12, 0, 22),
		Order = order,
		Parent = list,
	}).AutomaticSize = Enum.AutomaticSize.Y
	list.CanvasPosition = Vector2.new(0, 1e6)
end

function SelfTestUI.Run()
	if not RunService:IsStudio() then
		return
	end
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	order = 0
	header.Text = "Running… your character will move around for about a minute."
	header.TextColor3 = UIKit.Colors.Warn
	window.Open()
	Remotes.Get("SelfTest"):FireServer()
end

function SelfTestUI.Start(registry)
	UIKit = registry.UIKit
	if not RunService:IsStudio() then
		return
	end
	local gui = UIKit.Screen("AlienLabSelfTest", 70)
	window = UIKit.Window({ Name = "SelfTest", Title = "SELF-TEST", Icon = "🧪", Theme = "Green", Size = UDim2.fromOffset(760, 520), Parent = gui })
	header = UIKit.Label({
		Text = "",
		Font = UIKit.Fonts.Button,
		TextSize = 20,
		Wrapped = true,
		Size = UDim2.new(1, 0, 0, 48),
		Parent = window.Content,
	})
	list = UIKit.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -56),
		Position = UDim2.fromOffset(0, 54),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		BorderSizePixel = 0,
		Parent = window.Content,
	})
	UIKit.List(list, 4)

	Remotes.Get("SelfTest").OnClientEvent:Connect(function(msg)
		if type(msg) ~= "table" then
			return
		end
		if msg.line then
			addLine(msg.line, msg.ok and UIKit.Colors.Good or UIKit.Colors.Bad)
			header.Text = ("Running… %d passed, %d failed so far"):format(msg.pass or 0, msg.fail or 0)
		end
		if msg.done then
			header.Text = msg.summary .. " — take a screenshot of this window (or copy the [SELF-TEST] lines from Output)."
			header.TextColor3 = (msg.fail or 0) == 0 and UIKit.Colors.Good or UIKit.Colors.Bad
			window.Open()
		end
	end)
end

return SelfTestUI
