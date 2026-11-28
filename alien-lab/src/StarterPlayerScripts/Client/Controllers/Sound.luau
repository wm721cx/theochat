--!nonstrict
-- Plays UI and world sounds from SoundConfig. Respects the player's SFX setting.

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.SoundConfig)

local Sound = {}
local State
local cache = {}
local enabled = true

local function getSound(name)
	local def = SoundConfig[name]
	if not def or def.Id == "" then
		return nil
	end
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = name
		s.SoundId = def.Id
		s.Volume = def.Volume or 0.5
		s.PlaybackSpeed = def.Speed or 1
		s.Parent = SoundService
		cache[name] = s
	end
	return s
end

function Sound.Play(name)
	if not enabled then
		return
	end
	local s = getSound(name)
	if s then
		s.TimePosition = 0
		s:Play()
	end
end

-- 3D sound at a world position
function Sound.PlayAt(name, position, volumeMult)
	if not enabled then
		return
	end
	local def = SoundConfig[name]
	if not def or def.Id == "" then
		return
	end
	local att = Instance.new("Attachment")
	att.WorldPosition = position
	att.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = (def.Volume or 0.5) * (volumeMult or 1)
	s.PlaybackSpeed = def.Speed or 1
	s.RollOffMaxDistance = 120
	s.RollOffMinDistance = 8
	s.Parent = att
	s:Play()
	task.delay(4, function()
		att:Destroy()
	end)
end

function Sound.Start(registry)
	State = registry.State
	registry.UIKit.SetSound(Sound.Play)
	local function refresh()
		local settings = State.Get("settings")
		enabled = not settings or settings.sfx ~= false
	end
	State.Changed:Connect(refresh)
	refresh()
end

return Sound
