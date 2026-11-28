--!nonstrict
-- Client-side mirror of the player's profile (read-only; the server is authoritative)
-- plus a tiny signal implementation used by the UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local State = {}
State.data = {}
State.player = Players.LocalPlayer

local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ handlers = {} }, Signal)
end
function Signal:Connect(fn)
	local h = { fn = fn, connected = true }
	table.insert(self.handlers, h)
	return {
		Disconnect = function()
			h.connected = false
			local i = table.find(self.handlers, h)
			if i then
				table.remove(self.handlers, i)
			end
		end,
	}
end
function Signal:Fire(...)
	for _, h in ipairs(table.clone(self.handlers)) do
		if h.connected then
			task.spawn(h.fn, ...)
		end
	end
end
State.Signal = Signal

State.Changed = Signal.new() -- (keysTable)
State.OpenUI = Signal.new() -- (name, tab)
State.CloseAll = Signal.new()

function State.Get(key)
	return State.data[key]
end

function State.TeamKey()
	local k = State.player:GetAttribute("TeamKey")
	if k == "" then
		return nil
	end
	return k
end

function State.Start()
	Remotes.Get("DataSync").OnClientEvent:Connect(function(payload)
		local keys = {}
		for k, v in pairs(payload) do
			State.data[k] = v
			table.insert(keys, k)
		end
		State.Changed:Fire(keys)
	end)
	task.spawn(function()
		local ok, snapshot = pcall(function()
			return Remotes.Get("GetState"):InvokeServer()
		end)
		if ok and type(snapshot) == "table" then
			for k, v in pairs(snapshot) do
				State.data[k] = v
			end
			State.Changed:Fire({ "*" })
		end
	end)
end

return State
