--!nonstrict
-- Equipment input: aims from the character's head toward the mouse/tap point, respects
-- fire interval locally (the server enforces it for real), supports hold-to-fire for
-- fast weapons and a short wind-up for the Plasma Lance.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared.WeaponConfig)
local Remotes = require(Shared.Remotes)

local WeaponController = {}
local registry
local player = Players.LocalPlayer
local mouse = player:GetMouse()
local nextFire = {}
local holding = {}

local function aim()
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return nil
	end
	local origin = head.Position
	local target = mouse.Hit and mouse.Hit.Position or (origin + workspace.CurrentCamera.CFrame.LookVector * 100)
	local dir = target - origin
	if dir.Magnitude < 0.5 then
		dir = workspace.CurrentCamera.CFrame.LookVector
	end
	return origin, dir.Unit
end

local function fire(tool)
	local id = tool:GetAttribute("WeaponId")
	local def = id and WeaponConfig.Weapons[id]
	if not def or tool.Parent ~= player.Character then
		return
	end
	if tool:GetAttribute("Recharging") then
		registry.Sound.Play("UIDeny")
		return
	end
	local now = os.clock()
	if nextFire[id] and now < nextFire[id] then
		return
	end
	nextFire[id] = now + def.FireInterval
	if def.ChargeTime then
		registry.FxController.ChargeEffect(tool, def.Color, def.ChargeTime)
		task.wait(def.ChargeTime)
		if tool.Parent ~= player.Character then
			return
		end
	end
	local origin, dir = aim()
	if not origin then
		return
	end
	Remotes.Get("WeaponFire"):FireServer(id, origin, dir)
	if def.Kind == "Hitscan" or def.Kind == "Projectile" then
		registry.Sound.Play(def.Rarity == "Standard" and "Shoot" or "ShootHeavy")
		registry.FxController.Recoil(def.Rarity == "Standard" and 0.6 or 1.1)
	elseif def.Kind == "Melee" then
		registry.Sound.Play("Swipe")
	elseif def.Kind == "Arrest" then
		registry.Sound.Play("Cuff")
	end
end

local function hookTool(tool)
	if not tool:IsA("Tool") or not tool:GetAttribute("WeaponId") or tool:GetAttribute("Hooked") then
		return
	end
	tool:SetAttribute("Hooked", true)
	local id = tool:GetAttribute("WeaponId")
	local def = WeaponConfig.Weapons[id]
	local auto = def and def.FireInterval <= 0.25
	tool.Activated:Connect(function()
		if registry.BuildController and registry.BuildController.IsActive() then
			return
		end
		holding[tool] = true
		fire(tool)
		if auto then
			task.spawn(function()
				while holding[tool] and tool.Parent == player.Character do
					task.wait(def.FireInterval)
					if holding[tool] then
						fire(tool)
					end
				end
			end)
		end
	end)
	tool.Deactivated:Connect(function()
		holding[tool] = nil
	end)
	tool.Unequipped:Connect(function()
		holding[tool] = nil
	end)
end

function WeaponController.Start(reg)
	registry = reg
	local function hookContainer(c)
		for _, t in ipairs(c:GetChildren()) do
			hookTool(t)
		end
		c.ChildAdded:Connect(hookTool)
	end
	player.CharacterAdded:Connect(function(char)
		hookContainer(char)
		hookContainer(player:WaitForChild("Backpack"))
	end)
	if player.Character then
		hookContainer(player.Character)
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		hookContainer(bp)
	end
end

return WeaponController
