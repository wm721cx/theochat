--!nonstrict
-- Missions window + the physical wall-mounted MISSIONS board (rendered locally per player,
-- so each player sees their own team's missions on the same in-world board).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local MissionConfig = require(Shared.MissionConfig)
local WeaponConfig = require(Shared.WeaponConfig)
local Remotes = require(Shared.Remotes)

local MissionsUI = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local window, list

-- returns ordered list of {id, def, status} for the player's team
function MissionsUI.ListForPlayer()
	local key = State.TeamKey()
	local missions = State.Get("missions") or { completed = {} }
	local completed = missions.completed or {}
	local clues = State.Get("clues") or {}
	local out = {}
	for id, def in pairs(MissionConfig.Missions) do
		local teamOk = def.team == "Any" or def.team == key
		local visible = teamOk and not (def.hidden and next(clues) == nil)
		if visible then
			local status
			if missions.active and missions.active.id == id then
				status = "active"
			elseif def.requires and not completed[def.requires] then
				status = "locked"
			elseif completed[id] and not def.repeatable then
				status = "done"
			else
				status = completed[id] and "repeat" or "available"
			end
			table.insert(out, { id = id, def = def, status = status, count = completed[id] or 0 })
		end
	end
	table.sort(out, function(a, b)
		if a.def.chain ~= b.def.chain then
			return a.def.chain < b.def.chain
		end
		return (a.def.order or 0) < (b.def.order or 0)
	end)
	return out
end

local function rewardText(def)
	local r = def.reward or {}
	local parts = {}
	if r.credits then
		table.insert(parts, "💰 " .. r.credits)
	end
	if r.xp then
		table.insert(parts, "⭐ " .. r.xp .. " XP")
	end
	if r.labXp then
		table.insert(parts, "🧪 " .. r.labXp .. " lab XP")
	end
	if r.weapon then
		local w = WeaponConfig.Weapons[r.weapon]
		table.insert(parts, "🎁 " .. (w and w.DisplayName or r.weapon))
	end
	return table.concat(parts, "   ")
end

local function render()
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local key = State.TeamKey()
	if not key then
		UIKit.Label({ Text = "Choose a team first — every role has its own mission chain.", TextSize = 20, Size = UDim2.new(1, 0, 0, 40), Parent = list })
		return
	end
	local missions = State.Get("missions") or {}
	local lastChain
	for i, m in ipairs(MissionsUI.ListForPlayer()) do
		if m.def.chain ~= lastChain then
			lastChain = m.def.chain
			UIKit.Label({
				Text = "— " .. m.def.chain:upper() .. " —",
				Font = UIKit.Fonts.Title,
				TextSize = 22,
				Color = UIKit.Colors.Accent,
				Size = UDim2.new(1, 0, 0, 30),
				Order = i * 2 - 1,
				Parent = list,
			})
		end
		local accent = ({
			active = UIKit.Colors.Accent,
			available = UIKit.Colors.Good,
			["repeat"] = Color3.fromRGB(150, 160, 175),
			done = UIKit.Colors.Gold,
			locked = Color3.fromRGB(80, 85, 95),
		})[m.status]
		local card = UIKit.Card({ Size = UDim2.new(1, -12, 0, 112), Accent = accent, Order = i * 2, Parent = list })
		local title = m.def.title
		if m.status == "locked" then
			title = "🔒 " .. title
		elseif m.status == "done" then
			title = "✔ " .. title
		elseif m.def.timeLimit then
			title = title .. ("  ⏱ %ds"):format(m.def.timeLimit)
		end
		UIKit.Label({ Text = title, Font = UIKit.Fonts.Button, TextSize = 22, Size = UDim2.new(1, -200, 0, 26), Position = UDim2.fromOffset(22, 8), Parent = card })
		UIKit.Label({
			Text = m.def.description,
			Font = UIKit.Fonts.Body,
			TextSize = 14,
			Wrapped = true,
			Color = UIKit.Colors.TextDim,
			YAlign = Enum.TextYAlignment.Top,
			Size = UDim2.new(1, -200, 0, 40),
			Position = UDim2.fromOffset(22, 36),
			Parent = card,
		})
		local rt = rewardText(m.def)
		if m.status == "repeat" then
			rt ..= ("   (repeat ×%.1f)"):format(MissionConfig.RepeatRewardMultiplier)
		end
		UIKit.Label({ Text = rt, Font = UIKit.Fonts.Body, TextSize = 14, Color = UIKit.Colors.Gold, Size = UDim2.new(1, -200, 0, 20), Position = UDim2.fromOffset(22, 82), Parent = card })

		local btnText, theme, action
		if m.status == "active" then
			btnText, theme, action = "ABANDON", "Red", "abandon"
		elseif m.status == "available" or m.status == "repeat" then
			btnText, theme, action = (m.status == "repeat" and "REPLAY" or "START"), "Green", "accept"
		elseif m.status == "done" then
			btnText, theme = "DONE", "Gold"
		else
			btnText, theme = "LOCKED", "Gray"
		end
		local b = UIKit.Button({
			Text = btnText,
			Theme = theme,
			Size = UDim2.fromOffset(160, 52),
			Position = UDim2.new(1, -14, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = card,
			OnClick = function()
				if not action then
					return
				end
				local ok, msg = Remotes.Get("MissionAction"):InvokeServer({ action = action, id = m.id })
				if not ok and msg then
					registry.Notifications.Show({ text = msg, color = UIKit.Colors.Warn })
				end
			end,
		})
		if not action then
			b.SetDisabled(true)
		end
		if m.status == "active" and missions.active then
			local step = m.def.steps[missions.active.step]
			if step then
				UIKit.Label({
					Text = ("► Step %d/%d: %s (%d/%d)"):format(missions.active.step, #m.def.steps, step.label, missions.active.progress or 0, step.count),
					Font = UIKit.Fonts.Body,
					TextSize = 13,
					Color = UIKit.Colors.Accent,
					Size = UDim2.new(1, -200, 0, 16),
					Position = UDim2.fromOffset(22, 64),
					Parent = card,
				})
			end
		end
	end
end

-- ---------------------------------------------------------------- wall board

local boardGuis = {}

local function renderBoard(part)
	local gui = boardGuis[part]
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name = "BoardGui"
		gui.Face = Enum.NormalId[part:GetAttribute("BoardFace") or "Front"] or Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(math.floor(part.Size.X * 40), math.floor(part.Size.Y * 40))
		gui.LightInfluence = 0
		gui.MaxDistance = 160
		gui.Adornee = part
		gui.Parent = player:WaitForChild("PlayerGui")
		boardGuis[part] = gui
	end
	gui:ClearAllChildren()
	local canvas = gui.CanvasSize
	local bg = UIKit.New("Frame", { BackgroundColor3 = Color3.fromRGB(20, 24, 32), Size = UDim2.fromScale(1, 1), Parent = gui })
	UIKit.Label({
		Text = Config.MissionBoardTitle,
		Font = UIKit.Fonts.Title,
		Scaled = true,
		XAlign = Enum.TextXAlignment.Center,
		Color = UIKit.Colors.Accent,
		StrokeThickness = 4,
		Size = UDim2.new(1, -40, 0.2, 0),
		Position = UDim2.new(0.5, 0, 0.03, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = bg,
	})
	local key = State.TeamKey()
	local sub = key and (Config.Teams[key].Name:upper() .. " ASSIGNMENTS") or "PICK A TEAM TO SEE YOUR ASSIGNMENTS"
	UIKit.Label({
		Text = sub,
		Font = UIKit.Fonts.Body,
		Scaled = true,
		XAlign = Enum.TextXAlignment.Center,
		Color = key and Config.Teams[key].Color or UIKit.Colors.TextDim,
		Size = UDim2.new(1, -40, 0.07, 0),
		Position = UDim2.new(0.5, 0, 0.24, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = bg,
	})
	if key then
		local y = 0.34
		local shown = 0
		for _, m in ipairs(MissionsUI.ListForPlayer()) do
			if shown >= 6 then
				break
			end
			shown += 1
			local icon = ({ active = "►", available = "•", ["repeat"] = "↻", done = "✔", locked = "🔒" })[m.status]
			local color = ({ active = UIKit.Colors.Accent, available = Color3.new(1, 1, 1), ["repeat"] = UIKit.Colors.TextDim, done = UIKit.Colors.Gold, locked = Color3.fromRGB(110, 115, 125) })[m.status]
			UIKit.Label({
				Text = icon .. "  " .. m.def.title,
				Font = UIKit.Fonts.Button,
				Scaled = true,
				Color = color,
				Size = UDim2.new(0.9, 0, 0.08, 0),
				Position = UDim2.new(0.05, 0, y, 0),
				Parent = bg,
			})
			y += 0.1
		end
	end
	UIKit.Label({
		Text = "Press E / tap to open the full board",
		Font = UIKit.Fonts.Body,
		Scaled = true,
		XAlign = Enum.TextXAlignment.Center,
		Color = UIKit.Colors.TextDim,
		Size = UDim2.new(1, -40, 0.05, 0),
		Position = UDim2.new(0.5, 0, 0.93, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = bg,
	})
	local _ = canvas
end

local function renderBoards()
	for _, part in ipairs(CollectionService:GetTagged("MissionBoardScreen")) do
		renderBoard(part)
	end
end

function MissionsUI.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	local gui = UIKit.Screen("AlienLabMissions", 20)
	window = UIKit.Window({ Name = "Missions", Title = "MISSIONS", Icon = "📋", Theme = "Cyan", Size = UDim2.fromOffset(820, 540), Parent = gui })
	list = UIKit.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = UIKit.Colors.Accent,
		BorderSizePixel = 0,
		Parent = window.Content,
	})
	UIKit.List(list, 8)
	UIKit.New("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), Parent = list })
	window.OnOpen = render

	State.OpenUI:Connect(function(name)
		if name == "Missions" then
			window.Open()
		end
	end)
	State.Changed:Connect(function()
		if window.IsOpen then
			render()
		end
		renderBoards()
	end)
	player:GetAttributeChangedSignal("TeamKey"):Connect(function()
		if window.IsOpen then
			render()
		end
		renderBoards()
	end)
	CollectionService:GetInstanceAddedSignal("MissionBoardScreen"):Connect(renderBoard)
	task.defer(renderBoards)
end

return MissionsUI
