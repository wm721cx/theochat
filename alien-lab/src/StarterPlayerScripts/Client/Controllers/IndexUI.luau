--!nonstrict
-- Index (alien family encyclopedia + discoveries) and Settings windows.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AlienConfig = require(Shared.AlienConfig)
local AlienAppearance = require(Shared.AlienAppearance)
local Remotes = require(Shared.Remotes)

local IndexUI = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local indexWindow, settingsWindow, indexList, settingsList

local TOTAL_SECRETS = 8 -- secrets placed in the map (see build_place.luau "Secret" + valve + button)

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function renderIndex()
	clear(indexList)
	local forms = State.Get("forms") or { Basic = true }
	local secrets = State.Get("secrets") or {}
	local clues = State.Get("clues") or {}
	local nSecrets, nClues = 0, 0
	for _ in pairs(secrets) do
		nSecrets += 1
	end
	for _ in pairs(clues) do
		nClues += 1
	end
	local head = UIKit.Card({ Size = UDim2.new(1, -12, 0, 56), Accent = UIKit.Colors.Gold, Order = 0, Parent = indexList })
	UIKit.Label({
		Text = ("🔍 Secrets found: %d / %d     📜 Clue notes read: %d / 3"):format(math.min(nSecrets, TOTAL_SECRETS), TOTAL_SECRETS, nClues),
		Font = UIKit.Fonts.Button,
		TextSize = 20,
		Size = UDim2.new(1, -30, 1, 0),
		Position = UDim2.fromOffset(22, 0),
		Parent = head,
	})
	for i, key in ipairs(AlienConfig.Order) do
		local def = AlienConfig.Forms[key]
		local unlocked = forms[key] == true
		local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 150), Accent = def.Glow, Order = i, Parent = indexList })
		local vp = UIKit.New("ViewportFrame", {
			BackgroundColor3 = Color3.fromRGB(12, 14, 20),
			Size = UDim2.fromOffset(130, 130),
			Position = UDim2.fromOffset(16, 10),
			Ambient = Color3.fromRGB(180, 180, 190),
			LightDirection = Vector3.new(-1, -1, -1),
			Parent = card,
		})
		UIKit.Corner(vp, 8)
		local model = AlienAppearance.BuildDisplayModel(key)
		model.Parent = vp
		if not unlocked then
			vp.ImageColor3 = Color3.fromRGB(40, 40, 50)
		end
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.CFrame = CFrame.lookAt(Vector3.new(5, 6.5, -15), Vector3.new(0, 4.3, 0))
		cam.Parent = vp
		vp.CurrentCamera = cam
		UIKit.Label({ Text = (unlocked and "" or "🔒 ") .. def.DisplayName, Font = UIKit.Fonts.Title, TextSize = 26, Color = def.Glow, Size = UDim2.new(1, -180, 0, 30), Position = UDim2.fromOffset(160, 10), Parent = card })
		UIKit.Label({ Text = def.Tagline, Font = UIKit.Fonts.Body, TextSize = 14, Color = UIKit.Colors.TextDim, Size = UDim2.new(1, -180, 0, 18), Position = UDim2.fromOffset(160, 40), Parent = card })
		local ab = AlienConfig.Abilities[def.Ability]
		UIKit.Label({
			Text = def.Lore .. ("\nAbility: %s — %s"):format(ab.DisplayName, ab.Description),
			Font = UIKit.Fonts.Body,
			TextSize = 14,
			Wrapped = true,
			YAlign = Enum.TextYAlignment.Top,
			Size = UDim2.new(1, -180, 0, 80),
			Position = UDim2.fromOffset(160, 62),
			Parent = card,
		})
	end
end

local function toggleRow(order, label, key)
	local settings = State.Get("settings") or {}
	local on = settings[key] ~= false
	if key == "lowGfx" then
		on = settings.lowGfx == true
	end
	local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 64), Order = order, Parent = settingsList })
	UIKit.Label({ Text = label, Font = UIKit.Fonts.Button, TextSize = 22, Size = UDim2.new(1, -220, 1, 0), Position = UDim2.fromOffset(22, 0), Parent = card })
	UIKit.Button({
		Text = on and "ON" or "OFF",
		Theme = on and "Green" or "Dark",
		Size = UDim2.fromOffset(150, 48),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Parent = card,
		OnClick = function()
			local newValue = not on
			if Remotes.Get("SetSetting"):InvokeServer(key, newValue) then
				local s = State.Get("settings") or {}
				s[key] = newValue
				State.data.settings = s
				State.Changed:Fire({ "settings" })
				task.wait()
				IndexUI.RenderSettings()
			end
		end,
	})
end

function IndexUI.RenderSettings()
	clear(settingsList)
	toggleRow(1, "Sound effects", "sfx")
	toggleRow(2, "Low graphics (fewer effects)", "lowGfx")
	local help = UIKit.Card({ Size = UDim2.new(1, -12, 0, 170), Accent = UIKit.Colors.Accent, Order = 3, Parent = settingsList })
	UIKit.Label({
		Text = "HOW TO PLAY\n• Lab Rat: break out (vent / keycard / smash / blink), escape the perimeter, reach the Gang Hideout.\n• Security & Red Response: stun or down a loose rat, then cuff it.\n• Everyone: take MISSIONS from the lobby board, earn credits, unlock forms & gear, build your lab.\nPC: Q ability • F swipe • T transform • 1-4 gear • M missions • E interact",
		Font = UIKit.Fonts.Body,
		TextSize = 14,
		Wrapped = true,
		YAlign = Enum.TextYAlignment.Top,
		Size = UDim2.new(1, -30, 1, -12),
		Position = UDim2.fromOffset(22, 8),
		Parent = help,
	})
	UIKit.Button({ Text = "REPLAY TUTORIAL", Theme = "Cyan", Size = UDim2.fromOffset(240, 50), Order = 4, Parent = settingsList, OnClick = function()
		settingsWindow.Close()
		if registry.Tutorial then
			registry.Tutorial.Run(true)
		end
	end })
	if game:GetService("RunService"):IsStudio() and registry.SelfTestUI then
		UIKit.Button({ Text = "🧪 RUN SELF-TEST (Studio only)", Theme = "Green", Size = UDim2.fromOffset(360, 54), Order = 5, Parent = settingsList, OnClick = function()
			settingsWindow.Close()
			registry.SelfTestUI.Run()
		end })
	end
end

function IndexUI.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	local gui = UIKit.Screen("AlienLabIndex", 20)
	indexWindow = UIKit.Window({ Name = "Index", Title = "ALIEN INDEX", Icon = "📖", Theme = "Purple", Size = UDim2.fromOffset(820, 540), Parent = gui })
	indexList = UIKit.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		BorderSizePixel = 0,
		Parent = indexWindow.Content,
	})
	UIKit.List(indexList, 8)
	indexWindow.OnOpen = renderIndex

	settingsWindow = UIKit.Window({ Name = "Settings", Title = "MENU", Icon = "⚙", Theme = "Dark", Size = UDim2.fromOffset(640, 500), Parent = gui })
	settingsList = UIKit.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		BorderSizePixel = 0,
		Parent = settingsWindow.Content,
	})
	UIKit.List(settingsList, 8)
	settingsWindow.OnOpen = IndexUI.RenderSettings

	State.OpenUI:Connect(function(name)
		if name == "Index" then
			indexWindow.Open()
		elseif name == "Settings" then
			settingsWindow.Open()
		end
	end)
end

return IndexUI
