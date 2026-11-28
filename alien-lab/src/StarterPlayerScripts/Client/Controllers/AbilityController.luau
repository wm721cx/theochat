--!nonstrict
-- Alien ability input (Q / F / HUD buttons) and the client half of movement abilities:
-- the server approves + starts the cooldown, then sends an impulse/hover command that the
-- owning client applies to its own character physics.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AlienConfig = require(Shared.AlienConfig)
local Remotes = require(Shared.Remotes)

local AbilityController = {}
local State, registry
local player = Players.LocalPlayer
local lastSent = {}

local function aimDirection()
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	-- when the camera faces away (shift-lock off), use the character's facing instead
	if root then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.MoveDirection.Magnitude > 0.1 then
			return hum.MoveDirection
		end
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.1 then
			return flat.Unit
		end
		return root.CFrame.LookVector
	end
	return look
end

function AbilityController.Use(ability)
	if State.TeamKey() ~= "LabRat" then
		return
	end
	local now = os.clock()
	if lastSent[ability] and now - lastSent[ability] < 0.15 then
		return
	end
	lastSent[ability] = now
	Remotes.Get("UseAbility"):FireServer(ability, aimDirection())
end

function AbilityController.UseMain()
	local form = AlienConfig.Forms[player:GetAttribute("Form") or "Basic"] or AlienConfig.Forms.Basic
	AbilityController.Use(form.Ability)
end

local hoverToken = 0
local function startHover(duration, lift)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	hoverToken += 1
	local token = hoverToken
	local att = Instance.new("Attachment")
	att.Name = "HoverAtt"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "Hover"
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = Vector3.new(0, 1, 0)
	lv.LineVelocity = lift
	lv.MaxForce = root.AssemblyMass * workspace.Gravity * 4
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	task.delay(0.8, function()
		if hoverToken == token and lv.Parent then
			lv.LineVelocity = 0
		end
	end)
	task.delay(duration, function()
		if hoverToken == token and lv.Parent then
			lv.LineVelocity = -7 -- gentle glide down
		end
	end)
	task.delay(duration + 1.6, function()
		lv:Destroy()
		att:Destroy()
	end)
end

function AbilityController.OnFx(fx)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if fx.kind == "impulse" and root and typeof(fx.velocity) == "Vector3" then
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		root.AssemblyLinearVelocity = fx.velocity
	elseif fx.kind == "hover" then
		startHover(fx.duration or 4, fx.lift or 18)
	end
end

function AbilityController.Start(reg)
	registry = reg
	State = reg.State
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if registry.BuildController and registry.BuildController.IsActive() then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			AbilityController.UseMain()
		elseif input.KeyCode == Enum.KeyCode.F then
			AbilityController.Use("Swipe")
		end
	end)
	-- PC: left click swipes when you're an alien and not holding a tool
	local mouse = player:GetMouse()
	mouse.Button1Down:Connect(function()
		if State.TeamKey() ~= "LabRat" or UserInputService.TouchEnabled then
			return
		end
		if registry.BuildController and registry.BuildController.IsActive() then
			return
		end
		local char = player.Character
		if char and not char:FindFirstChildOfClass("Tool") and not registry.UIKit.AnyWindowOpen() then
			AbilityController.Use("Swipe")
		end
	end)
end

return AbilityController
