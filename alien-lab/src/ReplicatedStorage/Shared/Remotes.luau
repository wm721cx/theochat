--!nonstrict
-- Single place that defines every remote. The server creates them on boot;
-- clients wait for them. Keep this list short on purpose.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	"Notify", -- S->C  {text, color, kind, duration}
	"DataSync", -- S->C  partial profile snapshot
	"UseAbility", -- C->S  abilityName, aimDirection
	"Fx", -- S->C  generic VFX broadcast {kind, ...}
	"WeaponFire", -- C->S  toolName, origin, direction
	"Emote", -- C->S  emoteName
	"TutorialDone", -- C->S  teamKey
	"WorldState", -- S->C  {alarm=, redActive=, escapees=...}
	"SelfTest", -- C->S start (Studio only); S->C progress lines
}

local FUNCTIONS = {
	"ChooseTeam", -- teamKey -> ok, msg
	"Transform", -- formName -> ok, msg
	"MissionAction", -- {action=, id=} -> ok, msg
	"ShopAction", -- {action=, ...} -> ok, msg
	"LabAction", -- {action=, ...} -> ok, msg, payload
	"GetState", -- -> full snapshot
	"SetSetting", -- key, value -> ok
}

local Remotes = {}

local folder

local function getFolder()
	if folder then
		return folder
	end
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			folder.Parent = ReplicatedStorage
		end
		for _, name in ipairs(EVENTS) do
			if not folder:FindFirstChild(name) then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = folder
			end
		end
		for _, name in ipairs(FUNCTIONS) do
			if not folder:FindFirstChild(name) then
				local r = Instance.new("RemoteFunction")
				r.Name = name
				r.Parent = folder
			end
		end
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder
end

function Remotes.Get(name: string)
	local f = getFolder()
	local r = f:FindFirstChild(name)
	if not r then
		r = f:WaitForChild(name, 10)
	end
	assert(r, "Unknown remote " .. tostring(name))
	return r
end

function Remotes.Init()
	getFolder()
end

return Remotes
