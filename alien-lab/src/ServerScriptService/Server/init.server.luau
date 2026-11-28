--!nonstrict
-- ALIEN LAB server bootstrap. Loads every service, calls Init (wiring) then Start (behaviour).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
Remotes.Init()

local ORDER = {
	"DataService",
	"TeamService",
	"CharacterService",
	"ShopService",
	"MissionService",
	"InteractionService",
	"EscapeService",
	"DroneService",
	"AbilityService",
	"WeaponService",
	"LabService",
	"WorldService",
	"SelfTestService", -- Studio-only automated test (Menu > RUN SELF-TEST)
}

local services = {}
local folder = script:WaitForChild("Services")

for _, name in ipairs(ORDER) do
	local module = folder:FindFirstChild(name)
	if module then
		local ok, result = pcall(require, module)
		if ok then
			services[name] = result
		else
			warn("[ALIEN LAB] failed to load " .. name .. ": " .. tostring(result))
		end
	else
		warn("[ALIEN LAB] missing service " .. name)
	end
end

for _, name in ipairs(ORDER) do
	local s = services[name]
	if s and s.Init then
		local ok, err = pcall(s.Init, services)
		if not ok then
			warn("[ALIEN LAB] Init failed for " .. name .. ": " .. tostring(err))
		end
	end
end

for _, name in ipairs(ORDER) do
	local s = services[name]
	if s and s.Start then
		local ok, err = pcall(s.Start)
		if not ok then
			warn("[ALIEN LAB] Start failed for " .. name .. ": " .. tostring(err))
		end
	end
end

-- full snapshot for late UI requests
Remotes.Get("GetState").OnServerInvoke = function(player)
	local data = services.DataService.WaitForData(player, 30)
	return data
end

workspace:SetAttribute("ServerReady", true)
print("[ALIEN LAB] server ready")
