--!nonstrict
-- ALIEN LAB client bootstrap.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
ReplicatedStorage:WaitForChild("Shared")
ReplicatedStorage:WaitForChild("Remotes")

local controllers = script:WaitForChild("Controllers")

local ORDER = {
	"State",
	"UIKit",
	"Sound",
	"Notifications",
	"HUD",
	"TeamSelect",
	"MissionsUI",
	"ShopUI",
	"LabUI",
	"BuildController",
	"IndexUI",
	"AbilityController",
	"WeaponController",
	"FxController",
	"AnimController",
	"WorldClient",
	"Tutorial",
	"SelfTestUI",
}

local registry = {}
for _, name in ipairs(ORDER) do
	local ok, mod = pcall(require, controllers:WaitForChild(name))
	if ok then
		registry[name] = mod
	else
		warn("[ALIEN LAB] client failed to load " .. name .. ": " .. tostring(mod))
	end
end

for _, name in ipairs(ORDER) do
	local mod = registry[name]
	if mod and mod.Start then
		local ok, err = pcall(mod.Start, registry)
		if not ok then
			warn("[ALIEN LAB] client Start failed for " .. name .. ": " .. tostring(err))
		end
	end
end
