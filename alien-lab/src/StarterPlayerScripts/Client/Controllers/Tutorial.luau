--!nonstrict
-- First-time onboarding per role: a short coach card sequence the first time a player
-- joins each team (stored server-side). Replayable from the Menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Tutorial = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local card, title, body, stepLabel, nextBtn
local running = false

local STEPS = {
	LabRat = {
		"You're a contained Lab Rat. Break out of your cell: hold E on the loose VENT, find a KEYCARD, or transform and SMASH (Strong) / BLINK (Teleport) out.",
		"Your alien powers are on the right: Q = ability, F = swipe, T = change form. Unlock more forms in the Shop with credits.",
		"Leaving the cell block alerts Security. Get past the PERIMETER FENCE (main gate, or the sewer) to escape — that activates RED RESPONSE.",
		"After escaping, reach the GANG HIDEOUT (pink, south-east) to be safe and earn the big reward. Follow the waypoint!",
	},
	Scientist = {
		"Scientists run the research. Grab a SAMPLE from Lab B, spin it in the CENTRIFUGE, then log it at an ANALYSIS TERMINAL for credits and lab XP.",
		"Use the MUTATION CHAMBER console while a Lab Rat stands in the pod to give them a temporary new form.",
		"Your mission chain ends with the Cryo Launcher. Open MISSIONS (board in the lobby or the 📋 button).",
	},
	Security = {
		"Security keeps the subjects contained. Doors open automatically for you; rats need keycards or brute force.",
		"Stun a loose rat with the STUN BATON or shoot it down, then use HANDCUFFS to send it back to its cell.",
		"Reset the containment ALARM PANEL after a breakout. Missions earn the Ion Rifle — quiet shift? Run drills at the firing range.",
	},
	Red = {
		"Red Response waits at HQ (north-east, outside the fence). When a subject escapes, you're ACTIVATED.",
		"While active you move faster and the escapee pulses on your screen. Stun or down them, then cuff them.",
		"Between alerts: ping the guard tower beacons and run the HQ range drills for missions.",
	},
	Gang = {
		"The Gang runs the outskirts. Loot SALVAGE crates outside and in the sewer, then drop them at the Hideout STASH.",
		"Sabotage the PERIMETER POWER BOX to jam the main gate open — great for helping rats escape.",
		"Be at the Hideout when an escapee arrives to shelter them for a bonus.",
	},
}

local function show(teamKey, steps, force)
	if running then
		return
	end
	running = true
	local def = Config.Teams[teamKey]
	card.Visible = true
	title.Text = def.Icon .. " " .. def.Name:upper() .. " — HOW TO PLAY"
	title.TextColor3 = def.Color
	for i, text in ipairs(steps) do
		body.Text = text
		stepLabel.Text = ("%d / %d"):format(i, #steps)
		nextBtn.SetText(i == #steps and "GOT IT" or "NEXT")
		local s = card.UIScale
		s.Scale = 0.9
		UIKit.Tween(s, 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
		local clicked = false
		local conn = nextBtn.Instance.MouseButton1Click:Connect(function()
			clicked = true
		end)
		local t0 = os.clock()
		while not clicked and os.clock() - t0 < 45 and State.TeamKey() == teamKey do
			task.wait(0.1)
		end
		conn:Disconnect()
		if State.TeamKey() ~= teamKey then
			break
		end
	end
	card.Visible = false
	running = false
	if not force then
		Remotes.Get("TutorialDone"):FireServer(teamKey)
		local t = State.Get("tutorial") or {}
		t[teamKey] = true
		State.data.tutorial = t
	end
end

function Tutorial.Run(force)
	local key = State.TeamKey()
	if not key or not STEPS[key] then
		return
	end
	local done = State.Get("tutorial") or {}
	if player:GetAttribute("SelfTesting") and not force then
		return
	end
	if done[key] and not force then
		return
	end
	task.spawn(show, key, STEPS[key], force)
end

function Tutorial.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	local gui = UIKit.Screen("AlienLabTutorial", 40)
	card = UIKit.Panel({
		Name = "Coach",
		Size = UDim2.fromOffset(520, 170),
		Position = UDim2.new(0.5, 0, 1, -100),
		AnchorPoint = Vector2.new(0.5, 1),
		Color = Color3.fromRGB(18, 34, 46),
		Visible = false,
		Parent = gui,
	})
	UIKit.New("UIScale", { Parent = card })
	title = UIKit.Label({ Text = "", Font = UIKit.Fonts.Title, TextSize = 22, Size = UDim2.new(1, -30, 0, 28), Position = UDim2.fromOffset(16, 10), Parent = card })
	body = UIKit.Label({ Text = "", Font = UIKit.Fonts.Body, TextSize = 16, Wrapped = true, YAlign = Enum.TextYAlignment.Top, Size = UDim2.new(1, -32, 0, 76), Position = UDim2.fromOffset(16, 42), Parent = card })
	stepLabel = UIKit.Label({ Text = "", Font = UIKit.Fonts.Number, TextSize = 14, Color = UIKit.Colors.TextDim, Size = UDim2.fromOffset(80, 20), Position = UDim2.new(0, 16, 1, -34), Parent = card })
	nextBtn = UIKit.Button({ Text = "NEXT", Theme = "Cyan", Size = UDim2.fromOffset(150, 46), Position = UDim2.new(1, -12, 1, -10), AnchorPoint = Vector2.new(1, 1), Parent = card })

	player:GetAttributeChangedSignal("TeamKey"):Connect(function()
		task.wait(1.5)
		Tutorial.Run(false)
	end)
end

return Tutorial
