--!nonstrict
-- Lab build mode: grid-snapped ghost preview, rotate, place, delete. Works with mouse
-- (click to place) and touch (tap to position, PLACE button to confirm).
-- The server re-validates everything (LabService + LabGrid).

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LabConfig = require(Shared.LabConfig)
local LabGrid = require(Shared.LabGrid)
local PropLibrary = require(Shared.PropLibrary)
local Remotes = require(Shared.Remotes)

local BuildController = {}
local UIKit, State, registry
local player = Players.LocalPlayer
local mouse = player:GetMouse()

local active = false
local mode = "place" -- or "delete"
local itemId
local rot = 0
local ghost
local current -- {plotIndex, cx, cz, valid}
local panel, statusLabel
local buttons = {} -- UIKit button APIs (never store custom keys on Instances)
local selection
local hoverItem
local conns = {}
local permitted = {} -- plotIndex -> true

local function plotsFolder()
	local map = workspace:FindFirstChild("Map")
	local d = map and map:FindFirstChild("LabDistrict")
	return d and d:FindFirstChild("Plots"), d
end

local function surfaceCF(part)
	return part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
end

local function myLab()
	return State.Get("lab")
end

local function refreshPermitted()
	local ok, _, payload = Remotes.Get("LabAction"):InvokeServer({ action = "list" })
	permitted = {}
	if ok and payload then
		for _, p in ipairs(payload.plots) do
			if p.canBuild then
				permitted[p.plot] = true
			end
		end
	end
end

local function setGhostColor(valid)
	if not ghost then
		return
	end
	for _, p in ipairs(ghost:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "Base" then
			p.Transparency = math.max(p.Transparency, 0.45)
		end
	end
	if selection then
		selection.Color3 = valid and Color3.fromRGB(90, 255, 120) or Color3.fromRGB(255, 70, 80)
		selection.SurfaceColor3 = selection.Color3
	end
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	if selection then
		selection.Adornee = nil
	end
end

local function makeGhost()
	clearGhost()
	ghost = PropLibrary.Build(itemId)
	for _, p in ipairs(ghost:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Anchored = true
			p.CastShadow = false
			if p.Name ~= "Base" then
				p.Transparency = math.max(p.Transparency, 0.45)
			end
		elseif p:IsA("PointLight") then
			p.Enabled = false
		end
	end
	ghost.Parent = workspace.CurrentCamera
	selection.Adornee = ghost
end

local function rayToWorld(screenPos)
	local cam = workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, cam }
	return workspace:Raycast(ray.Origin, ray.Direction * 600, params)
end

local function plotAt(position)
	local plots = plotsFolder()
	if not plots then
		return nil
	end
	for _, part in ipairs(plots:GetChildren()) do
		if part:IsA("BasePart") then
			local rel = part.CFrame:PointToObjectSpace(position)
			if math.abs(rel.X) <= part.Size.X / 2 + 0.5 and math.abs(rel.Z) <= part.Size.Z / 2 + 0.5 and rel.Y > -2 and rel.Y < 20 then
				return part
			end
		end
	end
	return nil
end

local function canBuildPlot(part)
	if not part then
		return false
	end
	local owner = part:GetAttribute("OwnerId")
	return owner == player.UserId or permitted[part:GetAttribute("Index")] == true
end

local function updatePreview(screenPos)
	if mode ~= "place" or not ghost then
		return
	end
	local hit = rayToWorld(screenPos)
	if not hit then
		return
	end
	local plot = plotAt(hit.Position)
	if not plot then
		statusLabel.Text = "Point at a lab plot"
		ghost:PivotTo(CFrame.new(hit.Position) * CFrame.Angles(0, math.rad(90 * rot), 0))
		setGhostColor(false)
		current = nil
		return
	end
	local scf = surfaceCF(plot)
	local rel = scf:PointToObjectSpace(hit.Position)
	local cx, cz = LabGrid.CellFromLocal(itemId, rel.X, rel.Z, rot)
	local lab = myLab()
	local isMine = plot:GetAttribute("OwnerId") == player.UserId
	local level = isMine and lab and lab.level or LabConfig.MaxLevel
	local valid = canBuildPlot(plot) and LabGrid.InBounds(itemId, cx, cz, rot, level)
	if valid and isMine and lab then
		local slot = lab.slots[lab.activeSlot]
		local ok = LabGrid.Validate({
			level = lab.level,
			items = slot and slot.items or {},
			credits = State.Get("credits") or 0,
			unlockedPass = function(pass)
				return registry.ShopUI.Owns(pass)
			end,
		}, itemId, cx, cz, rot)
		valid = ok
	end
	ghost:PivotTo(PropLibrary.WorldCFrame(scf, itemId, cx, cz, rot))
	setGhostColor(valid)
	current = { plot = plot:GetAttribute("Index"), cx = cx, cz = cz, valid = valid }
	local def = LabConfig.Items[itemId]
	if not canBuildPlot(plot) then
		statusLabel.Text = "Not your lab (ask the owner for build access)"
	elseif valid then
		statusLabel.Text = ("%s • 💰 %d"):format(def.name, def.cost)
	else
		statusLabel.Text = "Can't place here (bounds / overlap / level / credits)"
	end
end

local function itemUnder(screenPos)
	local hit = rayToWorld(screenPos)
	if not hit then
		return nil
	end
	local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
	while model and not model:GetAttribute("Uid") do
		model = model.Parent and model.Parent:FindFirstAncestorWhichIsA("Model")
	end
	return model
end

local function updateDelete(screenPos)
	if mode ~= "delete" then
		return
	end
	hoverItem = itemUnder(screenPos)
	selection.Adornee = hoverItem
	selection.Color3 = Color3.fromRGB(255, 70, 80)
	selection.SurfaceColor3 = selection.Color3
	statusLabel.Text = hoverItem and ("Remove %s (50%% refund if it's your lab)"):format(LabConfig.Items[hoverItem:GetAttribute("ItemId")].name) or "Point at an item to remove it"
end

local function confirm()
	if mode == "place" then
		if not current or not current.valid then
			UIKit.Play("UIDeny")
			return
		end
		local ok, msg = Remotes.Get("LabAction"):InvokeServer({ action = "place", item = itemId, x = current.cx, z = current.cz, r = rot, plot = current.plot })
		if ok then
			UIKit.Play("UIClick")
		elseif msg then
			registry.Notifications.Show({ text = msg, color = UIKit.Colors.Warn })
		end
	else
		if not hoverItem then
			return
		end
		local ok, msg = Remotes.Get("LabAction"):InvokeServer({ action = "remove", uid = hoverItem:GetAttribute("Uid"), plot = hoverItem:GetAttribute("PlotIndex") })
		if not ok and msg then
			registry.Notifications.Show({ text = msg, color = UIKit.Colors.Warn })
		end
		hoverItem = nil
		selection.Adornee = nil
	end
end

function BuildController.Stop()
	if not active then
		return
	end
	active = false
	clearGhost()
	panel.Visible = false
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	conns = {}
end

function BuildController.Begin(newItem, newMode)
	if active then
		BuildController.Stop()
	end
	active = true
	mode = newMode or "place"
	itemId = newItem
	rot = 0
	panel.Visible = true
	task.spawn(refreshPermitted)
	if mode == "place" then
		makeGhost()
	else
		clearGhost()
	end
	buttons.Mode.SetText(mode == "place" and "DELETE MODE" or "PLACE MODE")
	buttons.Place.SetText(mode == "place" and "PLACE" or "REMOVE")

	local lastPos = UserInputService:GetMouseLocation()
	table.insert(conns, RunService.RenderStepped:Connect(function()
		if not UIKit.IsTouch() then
			lastPos = UserInputService:GetMouseLocation()
		end
		if mode == "place" then
			updatePreview(lastPos)
		else
			updateDelete(lastPos)
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.R then
			rot = (rot + 1) % 4
		elseif input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.Escape then
			BuildController.Stop()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			confirm()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local vp = workspace.CurrentCamera.ViewportSize
			local pos = Vector2.new(input.Position.X, input.Position.Y) + game:GetService("GuiService"):GetGuiInset()
			-- ignore the thumbstick zone (bottom-left) and the jump zone (bottom-right)
			local inStick = pos.X < vp.X * 0.35 and pos.Y > vp.Y * 0.55
			local inJump = pos.X > vp.X * 0.78 and pos.Y > vp.Y * 0.6
			if not inStick and not inJump then
				lastPos = pos
			end
		end
	end))
end

function BuildController.IsActive()
	return active
end

function BuildController.Start(reg)
	registry = reg
	UIKit = reg.UIKit
	State = reg.State
	selection = Instance.new("SelectionBox")
	selection.LineThickness = 0.08
	selection.SurfaceTransparency = 0.85
	selection.Color3 = Color3.fromRGB(90, 255, 120)
	selection.Parent = workspace.CurrentCamera

	local gui = UIKit.Screen("AlienLabBuild", 15)
	panel = UIKit.Panel({
		Name = "BuildBar",
		Size = UDim2.fromOffset(640, 118),
		Position = UDim2.new(0.5, 0, 1, -92),
		AnchorPoint = Vector2.new(0.5, 1),
		Visible = false,
		Parent = gui,
	})
	statusLabel = UIKit.Label({
		Text = "",
		Font = UIKit.Fonts.Body,
		Scaled = true,
		MaxSize = 17,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -20, 0, 26),
		Position = UDim2.fromOffset(10, 6),
		Parent = panel,
	})
	local row = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -20, 0, 60), Position = UDim2.fromOffset(10, 44), Parent = panel })
	UIKit.List(row, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center)
	buttons.Rotate = UIKit.Button({ Text = "ROTATE (R)", Theme = "Cyan", Size = UDim2.fromOffset(140, 56), Order = 1, Parent = row, OnClick = function()
		rot = (rot + 1) % 4
	end })
	buttons.Place = UIKit.Button({ Text = "PLACE", Theme = "Green", Size = UDim2.fromOffset(140, 56), Order = 2, Parent = row, OnClick = confirm })
	buttons.Mode = UIKit.Button({ Text = "DELETE MODE", Theme = "Red", Size = UDim2.fromOffset(160, 56), Order = 3, Parent = row, OnClick = function()
		BuildController.Begin(itemId or "FloorTile", mode == "place" and "delete" or "place")
	end })
	UIKit.Button({ Text = "DONE (X)", Theme = "Dark", Size = UDim2.fromOffset(140, 56), Order = 4, Parent = row, OnClick = BuildController.Stop })
	if not UIKit.IsTouch() then
		statusLabel.Text = "Click to place • R rotate • X exit"
	end
	player.CharacterRemoving:Connect(BuildController.Stop)
end

return BuildController
