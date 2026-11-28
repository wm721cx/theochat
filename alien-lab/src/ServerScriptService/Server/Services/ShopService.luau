--!nonstrict
-- Shop: credit purchases (alien form unlocks), game passes (MarketplaceService, verified
-- on the server), cosmetics (VIP trail, alien skins) and emotes.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local AlienConfig = require(Shared.AlienConfig)
local GamepassConfig = require(Shared.GamepassConfig)
local AlienAppearance = require(Shared.AlienAppearance)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local ShopService = {}
ShopService.Name = "ShopService"

local services
local owned = {} -- [Player] = {passKey = true}
local limiter = Util.NewRateLimiter(10, 2)
local EMOTES = { Wave = true, Salute = true, Spin = true, Flex = true }

local function passKeyById(id)
	for key, def in pairs(GamepassConfig.Passes) do
		if def.Id ~= 0 and def.Id == id then
			return key
		end
	end
	return nil
end

local function publishOwnership(player)
	local list = {}
	for key in pairs(owned[player] or {}) do
		table.insert(list, key)
	end
	table.sort(list)
	player:SetAttribute("Passes", table.concat(list, ","))
end

function ShopService.HasPass(player, key)
	if Config.Debug.GrantAllPassesInStudio and RunService:IsStudio() then
		return true
	end
	return owned[player] ~= nil and owned[player][key] == true
end

local function refreshOwnership(player)
	owned[player] = owned[player] or {}
	for key, def in pairs(GamepassConfig.Passes) do
		if def.Id and def.Id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, def.Id)
			if ok and has then
				owned[player][key] = true
			end
		end
	end
	if Config.Debug.GrantAllPassesInStudio and RunService:IsStudio() then
		for key in pairs(GamepassConfig.Passes) do
			owned[player][key] = true
		end
	end
	publishOwnership(player)
end

function ShopService.ApplyCosmetics(player)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("VipTrail", true)
	if old then
		old:Destroy()
	end
	local data = services.DataService.Get(player)
	if ShopService.HasPass(player, "VIP") and data and data.settings.vipTrail ~= false then
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		if torso then
			local a0 = Instance.new("Attachment")
			a0.Name = "TrailA"
			a0.Position = Vector3.new(0, 0.6, 0.4)
			a0.Parent = torso
			local a1 = Instance.new("Attachment")
			a1.Name = "TrailB"
			a1.Position = Vector3.new(0, -0.6, 0.4)
			a1.Parent = torso
			local trail = Instance.new("Trail")
			trail.Name = "VipTrail"
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Color = ColorSequence.new(Color3.fromRGB(255, 220, 80), Color3.fromRGB(255, 160, 40))
			trail.Transparency = NumberSequence.new(0.3, 1)
			trail.Lifetime = 0.4
			trail.LightEmission = 0.6
			trail.Parent = torso
		end
	end
end

local function onPassGranted(player, key)
	owned[player] = owned[player] or {}
	owned[player][key] = true
	publishOwnership(player)
	local def = GamepassConfig.Passes[key]
	Remotes.Get("Notify"):FireClient(player, {
		text = ("Thank you! %s unlocked."):format(def.DisplayName),
		color = Config.Palette.Gold,
		kind = "reward",
		duration = 4,
	})
	if key == "VIP" then
		ShopService.ApplyCosmetics(player)
		services.CharacterService.RefreshNameplate(player)
	elseif key == "ExtraLabSlots" and services.LabService then
		services.LabService.OnSlotsChanged(player)
	end
end

local function buyForm(player, formKey)
	local def = AlienConfig.Forms[formKey]
	local data = services.DataService.Get(player)
	if not def or not data then
		return false, "Unknown form"
	end
	if data.forms[formKey] then
		return false, "Already unlocked"
	end
	if data.level < def.Unlock.level then
		return false, ("Reach level %d first"):format(def.Unlock.level)
	end
	if not services.DataService.SpendCredits(player, def.Unlock.credits) then
		return false, "Not enough credits"
	end
	data.forms[formKey] = true
	services.DataService.MarkDirty(player)
	services.DataService.Sync(player, { "forms" })
	Remotes.Get("Notify"):FireClient(player, {
		text = ("%s unlocked! Transform from your HUD as a Lab Rat."):format(def.DisplayName),
		color = def.Glow,
		kind = "reward",
		duration = 4,
	})
	return true
end

local function equipForm(player, formKey)
	local data = services.DataService.Get(player)
	if not data or not data.forms[formKey] then
		return false, "Locked"
	end
	if player:GetAttribute("TeamKey") == "LabRat" then
		task.spawn(services.CharacterService.Transform, player, formKey, false)
		return true
	end
	data.currentForm = formKey
	services.DataService.MarkDirty(player)
	services.DataService.Sync(player, { "currentForm" })
	return true, "Saved — you'll use this form next time you play as a Lab Rat"
end

local function setSkin(player, skin)
	if skin ~= "" and not table.find(AlienAppearance.SkinOrder, skin) then
		return false, "Unknown skin"
	end
	if skin ~= "" and not ShopService.HasPass(player, "AlienSkins") then
		return false, "Requires the Alien Skins pass"
	end
	local data = services.DataService.Get(player)
	data.skin = skin
	services.DataService.MarkDirty(player)
	services.DataService.Sync(player, { "skin" })
	if player:GetAttribute("TeamKey") == "LabRat" and player.Character then
		AlienAppearance.Decorate(player.Character, player:GetAttribute("Form") or "Basic", skin ~= "" and skin or nil)
	end
	return true
end

local function promptPass(player, key)
	local def = GamepassConfig.Passes[key]
	if not def then
		return false, "Unknown pass"
	end
	if not def.Id or def.Id == 0 then
		return false, "This pass isn't configured yet (set its Id in GamepassConfig)."
	end
	if ShopService.HasPass(player, key) then
		return false, "You already own this pass"
	end
	MarketplaceService:PromptGamePassPurchase(player, def.Id)
	return true
end

function ShopService.Action(player, req)
	if typeof(req) ~= "table" or typeof(req.action) ~= "string" then
		return false, "Bad request"
	end
	if not services.DataService.IsReady(player) then
		return false, "Loading..."
	end
	if req.action == "buyForm" and typeof(req.form) == "string" then
		return buyForm(player, req.form)
	elseif req.action == "equipForm" and typeof(req.form) == "string" then
		return equipForm(player, req.form)
	elseif req.action == "promptPass" and typeof(req.key) == "string" then
		return promptPass(player, req.key)
	elseif req.action == "setSkin" and typeof(req.skin) == "string" then
		return setSkin(player, req.skin)
	elseif req.action == "toggleTrail" then
		local data = services.DataService.Get(player)
		data.settings.vipTrail = not (data.settings.vipTrail ~= false)
		services.DataService.Sync(player, { "settings" })
		ShopService.ApplyCosmetics(player)
		return true
	end
	return false, "Unknown action"
end

function ShopService.Init(registry)
	services = registry
end

function ShopService.Start()
	Players.PlayerAdded:Connect(refreshOwnership)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(refreshOwnership, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		owned[p] = nil
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased then
			return
		end
		local key = passKeyById(passId)
		if key then
			onPassGranted(player, key)
		end
	end)

	Remotes.Get("ShopAction").OnServerInvoke = function(player, req)
		if not limiter(player) then
			return false, "Slow down"
		end
		return ShopService.Action(player, req)
	end

	Remotes.Get("Emote").OnServerEvent:Connect(function(player, name)
		if not limiter(player) or typeof(name) ~= "string" or not EMOTES[name] then
			return
		end
		if not ShopService.HasPass(player, "Emotes") then
			return
		end
		local c = player.Character
		if c and not player:GetAttribute("Downed") then
			c:SetAttribute("Emote", name)
			c:SetAttribute("EmoteAt", workspace:GetServerTimeNow())
			task.delay(2.6, function()
				if c.Parent and c:GetAttribute("Emote") == name then
					c:SetAttribute("Emote", nil)
				end
			end)
		end
	end)

	Remotes.Get("SetSetting").OnServerInvoke = function(player, key, value)
		local data = services.DataService.Get(player)
		if not data then
			return false
		end
		if (key == "music" or key == "sfx" or key == "lowGfx") and typeof(value) == "boolean" then
			data.settings[key] = value
			services.DataService.MarkDirty(player)
			return true
		end
		return false
	end

	Remotes.Get("TutorialDone").OnServerEvent:Connect(function(player, teamKey)
		local data = services.DataService.Get(player)
		if data and typeof(teamKey) == "string" and Config.Teams[teamKey] then
			data.tutorial[teamKey] = true
			services.DataService.MarkDirty(player)
		end
	end)
end

return ShopService
