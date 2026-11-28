--!nonstrict
-- Client-side world logic: per-player prompt visibility (team / mission / keycard), mission
-- waypoint, Red Response tracker highlights, alarm lights, status screens, spinning pickups.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MissionConfig = require(Shared.MissionConfig)
local Config = require(Shared.Config)
local Util = require(Shared.Util)

local WorldClient = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local prompts = {}
local waypoint, waypointLabel, waypointTarget
local trackedHighlights = {}

-- ---------------------------------------------------------------- prompts

local function currentStep()
	local m = State.Get("missions")
	local active = m and m.active
	local def = active and MissionConfig.Missions[active.id]
	return def and def.steps[active.step], active
end

local function stepWants(group)
	local step = currentStep()
	if not step then
		return false
	end
	return (step.type == "interact" and step.target == group) or (step.alt and step.alt.type == "interact" and step.alt.target == group)
end

local function updatePrompt(prompt)
	if not prompt.Parent then
		prompts[prompt] = nil
		return
	end
	local visible = true
	local teams = prompt:GetAttribute("Teams")
	if teams and teams ~= "" then
		visible = Util.SplitCsv(teams)[State.TeamKey() or ""] == true
	end
	if visible and prompt:GetAttribute("MissionOnly") then
		visible = stepWants(prompt:GetAttribute("Group"))
	end
	if prompt:GetAttribute("NeedsKeycard") then
		visible = player:GetAttribute("HasKeycard") == true
	end
	prompt.Enabled = visible
end

local function updateAllPrompts()
	for prompt in pairs(prompts) do
		updatePrompt(prompt)
	end
end

local function trackPrompt(inst)
	if inst:IsA("ProximityPrompt") then
		prompts[inst] = true
		task.defer(updatePrompt, inst)
		inst:GetAttributeChangedSignal("Teams"):Connect(function()
			updatePrompt(inst)
		end)
	end
end

-- ---------------------------------------------------------------- waypoint

local function nearestInteractable(group, seen)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local best, bestD = nil, math.huge
	for _, part in ipairs(CollectionService:GetTagged("Interactable")) do
		if part:GetAttribute("Group") == group and part:IsDescendantOf(workspace) then
			local uid = part:GetAttribute("Uid")
			if not (seen and uid and seen[uid]) then
				local d = root and (part.Position - root.Position).Magnitude or 0
				if d < bestD then
					best, bestD = part, d
				end
			end
		end
	end
	return best
end

local function marker(name)
	local map = workspace:FindFirstChild("Map")
	local m = map and map:FindFirstChild("Markers")
	return m and m:FindFirstChild(name)
end

local function chooseWaypoint()
	local step, active = currentStep()
	if not step then
		return nil
	end
	if step.type == "interact" then
		return nearestInteractable(step.target, active.seen)
	end
	if step.marker then
		return marker(step.marker)
	end
	if step.alt and step.alt.type == "interact" then
		return nearestInteractable(step.alt.target, active.seen)
	end
	return nil
end

-- ---------------------------------------------------------------- red tracker

local function refreshTracked()
	local isRed = State.TeamKey() == "Red"
	for _, other in ipairs(Players:GetPlayers()) do
		local c = other.Character
		local tracked = c and c:GetAttribute("Tracked") == true and isRed
		local h = trackedHighlights[other]
		if tracked and not h then
			h = Instance.new("Highlight")
			h.FillColor = Config.Teams.Red.Color
			h.OutlineColor = Color3.new(1, 1, 1)
			h.FillTransparency = 0.5
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.Adornee = c
			h.Parent = player.PlayerGui
			trackedHighlights[other] = h
		elseif not tracked and h then
			h:Destroy()
			trackedHighlights[other] = nil
		end
	end
end

local function hookCharacter(other, c)
	c:GetAttributeChangedSignal("Tracked"):Connect(refreshTracked)
end

-- ---------------------------------------------------------------- alarms / screens

local function alarmState()
	local red = workspace:GetAttribute("RedActive")
	local level = workspace:GetAttribute("AlarmLevel") or 0
	return red and 2 or level
end

local screens = {}
local function renderScreen(part)
	local gui = screens[part]
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId[part:GetAttribute("ScreenFace") or "Front"] or Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(math.floor(part.Size.X * 30), math.floor(part.Size.Y * 30))
		gui.LightInfluence = 0
		gui.MaxDistance = 120
		gui.Adornee = part
		gui.Parent = player.PlayerGui
		local bg = UIKit.New("Frame", { Name = "Bg", BackgroundColor3 = Color3.fromRGB(10, 30, 45), Size = UDim2.fromScale(1, 1), Parent = gui })
		UIKit.Label({ Name = "Title", Text = "", Font = UIKit.Fonts.Title, Scaled = true, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(0.9, 0, 0.45, 0), Position = UDim2.fromScale(0.05, 0.08), Parent = bg })
		UIKit.Label({ Name = "Sub", Text = "", Font = UIKit.Fonts.Body, Scaled = true, XAlign = Enum.TextXAlignment.Center, Color = UIKit.Colors.Accent, Size = UDim2.new(0.9, 0, 0.3, 0), Position = UDim2.fromScale(0.05, 0.6), Parent = bg })
		screens[part] = gui
	end
	local s = alarmState()
	local bg = gui.Bg
	local title = part:GetAttribute("ScreenTitle") or "FACILITY STATUS"
	if s == 2 then
		bg.BackgroundColor3 = Color3.fromRGB(70, 10, 15)
		bg.Title.Text = "ESCAPE ALERT"
		bg.Sub.Text = "RED RESPONSE ACTIVE"
		bg.Sub.TextColor3 = Color3.fromRGB(255, 120, 120)
	elseif s == 1 then
		bg.BackgroundColor3 = Color3.fromRGB(70, 45, 0)
		bg.Title.Text = "BREACH"
		bg.Sub.Text = "SUBJECT LOOSE IN FACILITY"
		bg.Sub.TextColor3 = UIKit.Colors.Warn
	else
		bg.BackgroundColor3 = Color3.fromRGB(10, 30, 45)
		bg.Title.Text = title
		bg.Sub.Text = workspace:GetAttribute("SectorCPower") and "SECTOR C: POWER ON" or "ALL SYSTEMS NOMINAL"
		bg.Sub.TextColor3 = UIKit.Colors.Accent
	end
end

local function renderScreens()
	for _, part in ipairs(CollectionService:GetTagged("StatusScreen")) do
		renderScreen(part)
	end
end

local alarmLights = {}
local function collectAlarmLights()
	alarmLights = {}
	for _, p in ipairs(CollectionService:GetTagged("AlarmLight")) do
		table.insert(alarmLights, { part = p, base = p.Color })
	end
end

-- ---------------------------------------------------------------- start

function WorldClient.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State

	-- prompts
	for _, d in ipairs(workspace:GetDescendants()) do
		trackPrompt(d)
	end
	workspace.DescendantAdded:Connect(trackPrompt)
	State.Changed:Connect(updateAllPrompts)
	for _, attr in ipairs({ "TeamKey", "HasKeycard" }) do
		player:GetAttributeChangedSignal(attr):Connect(updateAllPrompts)
	end

	-- waypoint billboard
	local att = Instance.new("Attachment")
	att.Name = "WaypointAtt"
	att.Parent = workspace.Terrain
	waypoint = Instance.new("BillboardGui")
	waypoint.Name = "MissionWaypoint"
	waypoint.Size = UDim2.fromOffset(120, 64)
	waypoint.AlwaysOnTop = true
	waypoint.LightInfluence = 0
	waypoint.Adornee = att
	waypoint.Enabled = false
	waypoint.Parent = player.PlayerGui
	local diamond = UIKit.New("Frame", {
		BackgroundColor3 = Config.Palette.Accent,
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(0.5, 0, 0, 4),
		AnchorPoint = Vector2.new(0.5, 0),
		Rotation = 45,
		Parent = waypoint,
	})
	UIKit.StrokeOf(diamond, 3)
	waypointLabel = UIKit.Label({ Text = "", Font = UIKit.Fonts.Number, TextSize = 18, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 34), Parent = waypoint })

	-- tracker
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character then
			hookCharacter(other, other.Character)
		end
		other.CharacterAdded:Connect(function(c)
			hookCharacter(other, c)
		end)
	end
	Players.PlayerAdded:Connect(function(other)
		other.CharacterAdded:Connect(function(c)
			hookCharacter(other, c)
		end)
	end)
	Players.PlayerRemoving:Connect(function(other)
		if trackedHighlights[other] then
			trackedHighlights[other]:Destroy()
			trackedHighlights[other] = nil
		end
	end)
	player:GetAttributeChangedSignal("TeamKey"):Connect(refreshTracked)

	-- alarms & screens
	collectAlarmLights()
	CollectionService:GetInstanceAddedSignal("AlarmLight"):Connect(collectAlarmLights)
	for _, attr in ipairs({ "AlarmLevel", "RedActive", "SectorCPower" }) do
		workspace:GetAttributeChangedSignal(attr):Connect(renderScreens)
	end
	task.defer(renderScreens)

	local spinners = {}
	local function addSpinner(p)
		if p:IsA("BasePart") and p:GetAttribute("Spin") then
			spinners[p] = p.CFrame
		end
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		addSpinner(d)
	end
	workspace.DescendantAdded:Connect(addSpinner)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		-- alarm light pulse
		local s = alarmState()
		for _, l in ipairs(alarmLights) do
			if s > 0 then
				local w = 0.5 + 0.5 * math.sin(now * (s == 2 and 9 or 5))
				l.part.Color = (s == 2 and Color3.fromRGB(255, 30, 40) or Color3.fromRGB(255, 170, 20)):Lerp(Color3.fromRGB(60, 10, 10), w)
			elseif l.part.Color ~= l.base then
				l.part.Color = l.base
			end
		end
		-- spinners (keycards, holograms)
		for p, base in pairs(spinners) do
			if p.Parent then
				p.CFrame = CFrame.new(base.Position + Vector3.new(0, math.sin(now * 2) * 0.25, 0)) * CFrame.Angles(0, now * 1.5, 0) * (base - base.Position)
			else
				spinners[p] = nil
			end
		end
		-- waypoint (refresh target 4x/s)
		acc += dt
		if acc > 0.25 then
			acc = 0
			waypointTarget = chooseWaypoint()
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if waypointTarget and waypointTarget.Parent and root then
			att.WorldPosition = waypointTarget.Position + Vector3.new(0, 4, 0)
			local d = (waypointTarget.Position - root.Position).Magnitude
			waypointLabel.Text = ("%dm"):format(math.floor(d / 3.5))
			waypoint.Enabled = d > 6
		else
			waypoint.Enabled = false
		end
	end)
end

return WorldClient
