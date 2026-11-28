--!nonstrict
-- Player-owned adjacent lab plots: assignment, server-validated building, visiting,
-- build permissions, layout slots (more with a pass), passive research XP, persistence.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LabConfig = require(Shared.LabConfig)
local LabGrid = require(Shared.LabGrid)
local PropLibrary = require(Shared.PropLibrary)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local LabService = {}
LabService.Name = "LabService"

local services
local plots = {} -- index -> {part=, owner=Player?, folder=, boundary=}
local plotOf = {} -- [Player] = index
local limiter = Util.NewRateLimiter(14, 2)
local district

-- ---------------------------------------------------------------- helpers

local function labData(player)
	local data = services.DataService.Get(player)
	return data and data.lab, data
end

local function slotItems(lab)
	local slot = lab.slots[lab.activeSlot]
	if not slot then
		lab.slots[lab.activeSlot] = { items = {} }
		slot = lab.slots[lab.activeSlot]
	end
	return slot.items
end

local function maxSlots(player)
	if services.ShopService and services.ShopService.HasPass(player, "ExtraLabSlots") then
		return LabConfig.PassSlots
	end
	return LabConfig.BaseSlots
end

local function plotSurfaceCF(plot)
	local p = plot.part
	return p.CFrame * CFrame.new(0, p.Size.Y / 2, 0)
end

local function updateSign(plot)
	local sign = plot.sign
	if not sign then
		return
	end
	local gui = sign:FindFirstChild("SignGui")
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name = "SignGui"
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(400, 140)
		gui.LightInfluence = 0
		gui.Parent = sign
		local bg = Instance.new("Frame")
		bg.Name = "Bg"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Config.Palette.Panel
		bg.Parent = gui
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, -20, 0.6, 0)
		title.Position = UDim2.fromOffset(10, 6)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = Color3.new(1, 1, 1)
		title.Parent = bg
		local sub = Instance.new("TextLabel")
		sub.Name = "Sub"
		sub.BackgroundTransparency = 1
		sub.Size = UDim2.new(1, -20, 0.32, 0)
		sub.Position = UDim2.new(0, 10, 0.64, 0)
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextColor3 = Config.Palette.Accent
		sub.Parent = bg
	end
	local bg = gui.Bg
	if plot.owner then
		local lab = labData(plot.owner)
		bg.Title.Text = plot.owner.DisplayName .. "'s Lab"
		bg.Sub.Text = ("LAB LEVEL %d  •  PLOT %d"):format(lab and lab.level or 1, plot.index)
	else
		bg.Title.Text = "Vacant Lab Plot"
		bg.Sub.Text = ("PLOT %d  •  join the server to claim"):format(plot.index)
	end
end

local function rebuildBoundary(plot)
	if plot.boundary then
		plot.boundary:Destroy()
		plot.boundary = nil
	end
	if not plot.owner then
		return
	end
	local lab = labData(plot.owner)
	local level = lab and lab.level or 1
	local lo, hi = LabGrid.BuildBounds(level)
	local size = (hi - lo + 1) * LabConfig.Cell
	local cf = plotSurfaceCF(plot)
	local centerOffset = ((lo + hi + 1) / 2 - LabConfig.Cells / 2) * LabConfig.Cell
	local model = Instance.new("Model")
	model.Name = "Boundary"
	local function edge(px, pz, sx, sz)
		local e = Instance.new("Part")
		e.Anchored = true
		e.CanCollide = false
		e.CanQuery = false
		e.CanTouch = false
		e.CastShadow = false
		e.Material = Enum.Material.Neon
		e.Color = Config.Palette.Accent
		e.Size = Vector3.new(sx, 0.12, sz)
		e.CFrame = cf * CFrame.new(centerOffset + px, 0.07, centerOffset + pz)
		e.Parent = model
	end
	local h = size / 2
	edge(0, -h, size, 0.35)
	edge(0, h, size, 0.35)
	edge(-h, 0, 0.35, size)
	edge(h, 0, 0.35, size)
	model.Parent = plot.folder
	plot.boundary = model
end

local function addItemPrompts(model, itemId)
	local base = model.PrimaryPart
	if not base then
		return
	end
	if itemId == "Teleporter" then
		base:SetAttribute("Group", "Warp")
		base:SetAttribute("Link", "LobbyWarpArrive")
		base:SetAttribute("Action", "Warp to Facility")
		base:SetAttribute("Object", "Teleporter Pad")
		base:SetAttribute("Uid", "labtp_" .. model.Name)
		base:SetAttribute("Hold", 0.5)
		CollectionService:AddTag(base, "Interactable")
	elseif itemId == "Terminal" then
		base:SetAttribute("Group", "MissionBoard")
		base:SetAttribute("Action", "Open Missions")
		base:SetAttribute("Object", "Research Terminal")
		base:SetAttribute("Uid", "labterm_" .. model.Name)
		base:SetAttribute("Hold", 0)
		CollectionService:AddTag(base, "Interactable")
	end
end

local function spawnItem(plot, item)
	local model = PropLibrary.Build(item.id)
	model.Name = "Item_" .. tostring(item.uid)
	model:SetAttribute("ItemId", item.id)
	model:SetAttribute("Uid", item.uid)
	model:SetAttribute("PlotIndex", plot.index)
	model:PivotTo(PropLibrary.WorldCFrame(plotSurfaceCF(plot), item.id, item.x, item.z, item.r or 0))
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	addItemPrompts(model, item.id)
	model.Parent = plot.items
	return model
end

local function clearPlotItems(plot)
	if plot.items then
		plot.items:ClearAllChildren()
	end
end

local function loadPlot(plot)
	clearPlotItems(plot)
	local lab = labData(plot.owner)
	if not lab then
		return
	end
	local items = slotItems(lab)
	-- drop anything invalid (e.g. catalog changed) while loading
	local valid = {}
	for _, it in ipairs(items) do
		if LabConfig.Items[it.id] and LabGrid.InBounds(it.id, it.x, it.z, it.r or 0, LabConfig.MaxLevel) then
			table.insert(valid, it)
			spawnItem(plot, it)
		end
	end
	lab.slots[lab.activeSlot].items = valid
end

local function canBuildOn(player, plot)
	if not plot.owner then
		return false
	end
	if plot.owner == player then
		return true
	end
	local lab = labData(plot.owner)
	return lab ~= nil and lab.permissions[tostring(player.UserId)] == true
end

local function syncLab(owner)
	services.DataService.Sync(owner, { "lab" })
end

local function canTeleport(player)
	if player:GetAttribute("TeamKey") == "LabRat" and player:GetAttribute("RatState") ~= "Safe" then
		return false, "Lab Rats can only travel to labs after reaching the Hideout"
	end
	if player:GetAttribute("Downed") then
		return false, "Not while downed"
	end
	return true
end

local function teleportToPlot(player, plot)
	local ok, msg = canTeleport(player)
	if not ok then
		return false, msg
	end
	local cf = plotSurfaceCF(plot) * CFrame.new(0, 3.5, LabConfig.PlotSize / 2 + 4) * CFrame.Angles(0, 0, 0)
	Remotes.Get("Fx"):FireClient(player, { kind = "fade", text = "Travelling to " .. (plot.owner and plot.owner.DisplayName .. "'s lab" or "the lab district") })
	task.delay(0.35, function()
		services.CharacterService.TeleportTo(player, CFrame.lookAt(cf.Position, plotSurfaceCF(plot).Position + Vector3.new(0, 3.5, 0)))
	end)
	return true
end

-- ---------------------------------------------------------------- actions

local actions = {}

actions.place = function(player, req)
	local plot = plots[req.plot or plotOf[player]]
	if not plot or not canBuildOn(player, plot) then
		return false, "You can't build here"
	end
	local owner = plot.owner
	local lab, ownerData = labData(owner)
	local builderData = services.DataService.Get(player)
	local itemId, x, z, r = req.item, req.x, req.z, req.r or 0
	if typeof(itemId) ~= "string" or typeof(x) ~= "number" or typeof(z) ~= "number" or typeof(r) ~= "number" then
		return false, "Bad request"
	end
	local items = slotItems(lab)
	local ok, msg = LabGrid.Validate({
		level = lab.level,
		items = items,
		credits = builderData.credits,
		unlockedPass = function(pass)
			return services.ShopService.HasPass(player, pass)
		end,
	}, itemId, x, z, r)
	if not ok then
		return false, msg
	end
	local cost = LabConfig.Items[itemId].cost
	if cost > 0 and not services.DataService.SpendCredits(player, cost) then
		return false, "Not enough credits"
	end
	local uid = lab.nextUid
	lab.nextUid += 1
	local item = { id = itemId, x = x, z = z, r = r, uid = uid }
	table.insert(items, item)
	spawnItem(plot, item)
	services.DataService.MarkDirty(owner)
	syncLab(owner)
	Remotes.Get("Fx"):FireAllClients({ kind = "place", position = PropLibrary.WorldCFrame(plotSurfaceCF(plot), itemId, x, z, r).Position })
	return true
end

actions.remove = function(player, req)
	local plot = plots[req.plot or plotOf[player]]
	if not plot or not canBuildOn(player, plot) then
		return false, "You can't edit this lab"
	end
	local lab = labData(plot.owner)
	local items = slotItems(lab)
	for i, it in ipairs(items) do
		if it.uid == req.uid then
			table.remove(items, i)
			local m = plot.items:FindFirstChild("Item_" .. tostring(it.uid))
			if m then
				m:Destroy()
			end
			local refund = math.floor(LabConfig.Items[it.id].cost * 0.5)
			if refund > 0 and plot.owner == player then
				services.DataService.AddCredits(player, refund, "refund")
			end
			services.DataService.MarkDirty(plot.owner)
			syncLab(plot.owner)
			return true
		end
	end
	return false, "Item not found"
end

actions.visit = function(player, req)
	local plot = plots[req.plot]
	if not plot then
		return false, "No such plot"
	end
	return teleportToPlot(player, plot)
end

actions.home = function(player)
	local plot = plots[plotOf[player]]
	if not plot then
		return false, "You don't have a plot (the district is full)"
	end
	return teleportToPlot(player, plot)
end

actions.setPermission = function(player, req)
	local lab = labData(player)
	if not lab or typeof(req.userId) ~= "number" then
		return false, "Bad request"
	end
	if req.userId == player.UserId then
		return false, "That's you"
	end
	lab.permissions[tostring(req.userId)] = req.allow == true or nil
	services.DataService.MarkDirty(player)
	syncLab(player)
	local target = Players:GetPlayerByUserId(req.userId)
	if target then
		Remotes.Get("Notify"):FireClient(target, {
			text = req.allow and (player.DisplayName .. " lets you build in their lab!") or (player.DisplayName .. " removed your build access."),
			color = Config.Palette.Accent,
			kind = "info",
		})
	end
	return true
end

actions.switchSlot = function(player, req)
	local lab = labData(player)
	local slot = req.slot
	if typeof(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > maxSlots(player) then
		return false, "That slot is locked (Extra Lab Slots pass)"
	end
	if slot == lab.activeSlot then
		return false, "Already using that layout"
	end
	for i = 1, slot do
		lab.slots[i] = lab.slots[i] or { items = {} }
	end
	lab.activeSlot = slot
	local plot = plots[plotOf[player]]
	if plot then
		loadPlot(plot)
	end
	services.DataService.MarkDirty(player)
	syncLab(player)
	return true
end

actions.clearLayout = function(player)
	local lab = labData(player)
	local items = slotItems(lab)
	local refund = 0
	for _, it in ipairs(items) do
		refund += math.floor(LabConfig.Items[it.id].cost * 0.5)
	end
	lab.slots[lab.activeSlot].items = {}
	local plot = plots[plotOf[player]]
	if plot then
		clearPlotItems(plot)
	end
	if refund > 0 then
		services.DataService.AddCredits(player, refund, "refund")
	end
	services.DataService.MarkDirty(player)
	syncLab(player)
	return true
end

actions.list = function(player)
	local out = {}
	for index, plot in pairs(plots) do
		local entry = { plot = index, owner = nil }
		if plot.owner then
			local lab = labData(plot.owner)
			entry.owner = plot.owner.DisplayName
			entry.ownerId = plot.owner.UserId
			entry.level = lab and lab.level or 1
			entry.items = lab and #slotItems(lab) or 0
			entry.canBuild = canBuildOn(player, plot)
			entry.mine = plot.owner == player
		end
		table.insert(out, entry)
	end
	table.sort(out, function(a, b)
		return a.plot < b.plot
	end)
	return true, nil, { plots = out, myPlot = plotOf[player], maxSlots = maxSlots(player) }
end

-- ---------------------------------------------------------------- lifecycle

local function assign(player)
	services.DataService.WaitForData(player, 60)
	if not player.Parent or plotOf[player] then
		return
	end
	local indices = {}
	for i in pairs(plots) do
		table.insert(indices, i)
	end
	table.sort(indices)
	for _, i in ipairs(indices) do
		local plot = plots[i]
		if not plot.owner then
			plot.owner = player
			plotOf[player] = i
			plot.part:SetAttribute("OwnerId", player.UserId)
			plot.part:SetAttribute("OwnerName", player.DisplayName)
			player:SetAttribute("PlotIndex", i)
			loadPlot(plot)
			rebuildBoundary(plot)
			updateSign(plot)
			return
		end
	end
	Remotes.Get("Notify"):FireClient(player, { text = "The lab district is full right now — you can still visit other labs.", color = Config.Palette.Warn, kind = "info" })
end

local function release(player)
	local i = plotOf[player]
	if not i then
		return
	end
	plotOf[player] = nil
	local plot = plots[i]
	plot.owner = nil
	plot.part:SetAttribute("OwnerId", nil)
	plot.part:SetAttribute("OwnerName", nil)
	clearPlotItems(plot)
	if plot.boundary then
		plot.boundary:Destroy()
		plot.boundary = nil
	end
	updateSign(plot)
end

function LabService.Action(player, req)
	if typeof(req) ~= "table" or typeof(req.action) ~= "string" then
		return false, "Bad request"
	end
	if not services.DataService.IsReady(player) then
		return false, "Loading..."
	end
	local fn = actions[req.action]
	if not fn then
		return false, "Unknown action"
	end
	return fn(player, req)
end

function LabService.OnLabLevelChanged(player)
	local plot = plots[plotOf[player]]
	if plot then
		rebuildBoundary(plot)
		updateSign(plot)
	end
end

function LabService.OnSlotsChanged(player)
	local lab = labData(player)
	if lab then
		syncLab(player)
	end
end

function LabService.Init(registry)
	services = registry
	local map = workspace:WaitForChild("Map", 30)
	district = map and map:FindFirstChild("LabDistrict")
	local pf = district and district:FindFirstChild("Plots")
	if not pf then
		warn("[LabService] Map.LabDistrict.Plots missing")
		return
	end
	for _, part in ipairs(pf:GetChildren()) do
		if part:IsA("BasePart") then
			local index = part:GetAttribute("Index")
			if index then
				local folder = Instance.new("Folder")
				folder.Name = "Plot_" .. index
				folder.Parent = district
				local items = Instance.new("Folder")
				items.Name = "Items"
				items.Parent = folder
				local signs = district:FindFirstChild("Signs")
				plots[index] = {
					index = index,
					part = part,
					folder = folder,
					items = items,
					sign = signs and signs:FindFirstChild("Sign_" .. index),
				}
				updateSign(plots[index])
			end
		end
	end
end

function LabService.Start()
	Players.PlayerAdded:Connect(function(p)
		task.spawn(assign, p)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(assign, p)
	end
	Players.PlayerRemoving:Connect(release)

	Remotes.Get("LabAction").OnServerInvoke = function(player, req)
		if not limiter(player) then
			return false, "Slow down"
		end
		return LabService.Action(player, req)
	end

	-- passive research from lab equipment
	task.spawn(function()
		while true do
			task.wait(LabConfig.ResearchTickSeconds)
			for player, index in pairs(plotOf) do
				local lab = labData(player)
				if lab then
					local total = 0
					for _, it in ipairs(slotItems(lab)) do
						total += LabConfig.Items[it.id].research or 0
					end
					total = math.min(total, LabConfig.ResearchCapPerTick)
					if total > 0 then
						services.DataService.AddLabXp(player, total)
					end
				end
			end
		end
	end)
end

return LabService
