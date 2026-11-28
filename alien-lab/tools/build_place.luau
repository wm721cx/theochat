-- Builds build/AlienLab.rbxlx: the whole map, lighting, services and all game scripts.
-- Usage (from alien-lab/):  lune run tools/build_place.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local lib = require("./map/lib")
local Instance = roblox.Instance
local Color3 = roblox.Color3
local Enum = roblox.Enum

local game = Instance.new("DataModel")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterGui = game:GetService("StarterGui")
local Teams = game:GetService("Teams")
local SoundService = game:GetService("SoundService")
local _ = Teams
local _2 = StarterGui

-- ---------------------------------------------------------------- map
local map = Instance.new("Folder")
map.Name = "Map"
local ctx = {
	map = map,
	doors = lib.folder(map, "Doors"),
	spawns = lib.folder(map, "Spawns"),
	zones = lib.folder(map, "Zones"),
	markers = lib.folder(map, "Markers"),
	keycards = lib.folder(map, "KeycardSpawns"),
	ranges = lib.folder(map, "Ranges"),
	interact = lib.interact,
}
require("./map/facility")(ctx)
require("./map/exterior")(ctx)
local lamps = require("./map/sewer")(ctx)
require("./map/district")(ctx)
map.Parent = Workspace

-- ---------------------------------------------------------------- workspace / lighting
Workspace.StreamingEnabled = false
Workspace.Gravity = 196.2

Lighting.Technology = Enum.Technology.ShadowMap
Lighting.ClockTime = 13.5
Lighting.GeographicLatitude = 30
Lighting.Brightness = 3
Lighting.Ambient = Color3.fromRGB(128, 132, 142)
Lighting.OutdoorAmbient = Color3.fromRGB(160, 162, 172)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.4
Lighting.ExposureCompensation = 0.1
Lighting.ShadowSoftness = 0.35
Lighting.GlobalShadows = true

local atmo = Instance.new("Atmosphere")
atmo.Density = 0.22
atmo.Offset = 0.15
atmo.Color = Color3.fromRGB(200, 222, 240)
atmo.Decay = Color3.fromRGB(110, 150, 185)
atmo.Glare = 0.15
atmo.Haze = 0.8
atmo.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.5
bloom.Size = 24
bloom.Threshold = 1.7
bloom.Parent = Lighting
local cc = Instance.new("ColorCorrectionEffect")
cc.Saturation = 0.12
cc.Contrast = 0.06
cc.Brightness = 0.02
cc.Parent = Lighting
local rays = Instance.new("SunRaysEffect")
rays.Intensity = 0.04
rays.Spread = 0.6
rays.Parent = Lighting

SoundService.RespectFilteringEnabled = true

StarterPlayer.CameraMaxZoomDistance = 60
StarterPlayer.CharacterWalkSpeed = 16
StarterPlayer.EnableMouseLockOption = true

-- ---------------------------------------------------------------- scripts from src/
local counts = { Script = 0, LocalScript = 0, ModuleScript = 0 }

local function classFor(fileName)
	if fileName:match("%.server%.luau$") then
		return "Script", fileName:gsub("%.server%.luau$", "")
	elseif fileName:match("%.client%.luau$") then
		return "LocalScript", fileName:gsub("%.client%.luau$", "")
	elseif fileName:match("%.luau$") then
		return "ModuleScript", fileName:gsub("%.luau$", "")
	end
	return nil
end

local function loadDir(dirPath, name)
	local entries = fs.readDir(dirPath)
	table.sort(entries)
	-- a directory with init.*.luau becomes that script; otherwise a Folder
	local inst
	for _, e in ipairs(entries) do
		local cls = classFor(e)
		if cls and (e == "init.server.luau" or e == "init.client.luau" or e == "init.luau") then
			inst = Instance.new(cls)
			inst.Source = fs.readFile(dirPath .. "/" .. e)
			counts[cls] += 1
		end
	end
	inst = inst or Instance.new("Folder")
	inst.Name = name
	for _, e in ipairs(entries) do
		local path = dirPath .. "/" .. e
		if fs.isDir(path) then
			loadDir(path, e).Parent = inst
		elseif not e:match("^init%.") then
			local cls, base = classFor(e)
			if cls then
				local s = Instance.new(cls)
				s.Name = base
				s.Source = fs.readFile(path)
				s.Parent = inst
				counts[cls] += 1
			end
		end
	end
	return inst
end

loadDir("src/ReplicatedStorage/Shared", "Shared").Parent = ReplicatedStorage
loadDir("src/ServerScriptService/Server", "Server").Parent = ServerScriptService
local sps = StarterPlayer:FindFirstChildOfClass("StarterPlayerScripts")
if not sps then
	sps = Instance.new("StarterPlayerScripts")
	sps.Parent = StarterPlayer
end
loadDir("src/StarterPlayerScripts/Client", "Client").Parent = sps
if not StarterPlayer:FindFirstChildOfClass("StarterCharacterScripts") then
	Instance.new("StarterCharacterScripts").Parent = StarterPlayer
end

-- ---------------------------------------------------------------- write
fs.writeDir("build")
local xml = roblox.serializePlace(game, true)
fs.writeFile("build/AlienLab.rbxlx", xml)
-- binary .rbxl (Roblox Studio's native save format) with identical content
fs.writeFile("build/AlienLab.rbxl", roblox.serializePlace(game))

-- quick self-check: re-read the file and verify key objects exist
local check = roblox.deserializePlace(fs.readFile("build/AlienLab.rbxlx"))
local ws = check:GetService("Workspace")
local m = ws:FindFirstChild("Map")
assert(m, "Map missing after round-trip")
for _, need in ipairs({ "Doors", "Spawns", "Zones", "Markers", "KeycardSpawns", "Ranges", "Facility", "Exterior", "Sewer", "LabDistrict" }) do
	assert(m:FindFirstChild(need), "Map." .. need .. " missing")
end
local interactables, signs, tagged = 0, 0, {}
for _, d in ipairs(m:GetDescendants()) do
	if d:HasTag("Interactable") then
		interactables += 1
		local g = d:GetAttribute("Group")
		tagged[g] = (tagged[g] or 0) + 1
	end
	if d:HasTag("Sign") then
		signs += 1
	end
end
local groups = {}
for g, n in pairs(tagged) do
	table.insert(groups, g .. "=" .. n)
end
table.sort(groups)
print(("parts=%d  doors=%d  interactables=%d  signs=%d  sewerLamps=%d"):format(lib.partCount, #m.Doors:GetChildren(), interactables, signs, lamps))
print("groups: " .. table.concat(groups, " "))
print(("scripts: %d Script, %d LocalScript, %d ModuleScript"):format(counts.Script, counts.LocalScript, counts.ModuleScript))
print(("wrote build/AlienLab.rbxlx (%d KB) and build/AlienLab.rbxl"):format(math.floor(#xml / 1024)))
-- verify the binary file too
local bin = roblox.deserializePlace(fs.readFile("build/AlienLab.rbxl"))
local bmap = bin:GetService("Workspace"):FindFirstChild("Map")
assert(bmap and #bmap:GetDescendants() == #m:GetDescendants(), "binary place mismatch")
local bsrv = bin:GetService("ServerScriptService"):FindFirstChild("Server")
local bcli = bin:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts"):FindFirstChild("Client")
assert(bsrv and bsrv:IsA("Script") and #bsrv.Source > 100, "server script missing in binary")
assert(bcli and bcli:IsA("LocalScript"), "client script missing in binary")
print(("binary check ok: %d map objects, server + client scripts present"):format(#bmap:GetDescendants()))
process.exit(0)
