--!nonstrict
-- ALIEN LAB — core game configuration (teams, colors, combat rules, world rules).
-- Everything gameplay-tunable that is not specific to aliens/weapons/missions/labs lives here.

local Config = {}

Config.GameName = "ALIEN LAB"

-- Title shown on the physical wall board in the lobby. The design brief says the label
-- is either "MISSIONS" or "PART"; "MISSIONS" is used until the creator confirms.
Config.MissionBoardTitle = "MISSIONS"

-- Always daytime. LightingService re-applies this if anything changes it.
Config.Lighting = {
	ClockTime = 13.5,
	GeographicLatitude = 30,
}

-- UI / world palette (facility = white + cyan, UI = charcoal + cyan)
Config.Palette = {
	Accent = Color3.fromRGB(0, 190, 255),
	AccentDark = Color3.fromRGB(0, 96, 150),
	Panel = Color3.fromRGB(26, 28, 34),
	Panel2 = Color3.fromRGB(40, 44, 54),
	Outline = Color3.fromRGB(8, 10, 14),
	Text = Color3.fromRGB(255, 255, 255),
	TextDim = Color3.fromRGB(170, 178, 190),
	Gold = Color3.fromRGB(255, 210, 63),
	Good = Color3.fromRGB(96, 232, 122),
	Bad = Color3.fromRGB(255, 70, 80),
	Warn = Color3.fromRGB(255, 180, 40),
}

-- Team definitions. Key = internal id; Name = Roblox Team name.
Config.TeamOrder = { "LabRat", "Scientist", "Security", "Red", "Gang" }

Config.Teams = {
	LabRat = {
		Name = "Lab Rat",
		Color = Color3.fromRGB(255, 150, 40),
		BrickColor = "Deep orange",
		Icon = "🐀",
		Short = "Contained test subject",
		Bullets = { "Transform into alien forms", "Break out of your cell", "Escape & reach the Gang Hideout" },
		Spawn = "LabRat",
		MaxShare = 1.0, -- fraction of the server allowed on this team
		TierStat = "escapes",
	},
	Scientist = {
		Name = "Scientist",
		Color = Color3.fromRGB(90, 210, 90),
		BrickColor = "Lime green",
		Icon = "🧪",
		Short = "Research staff",
		Bullets = { "Run experiments & research", "Mutate subjects in the chamber", "Restore power, recover cargo" },
		Spawn = "Scientist",
		MaxShare = 0.5,
		TierStat = "experiments",
	},
	Security = {
		Name = "Security",
		Color = Color3.fromRGB(40, 130, 255),
		BrickColor = "Bright blue",
		Icon = "🛡",
		Short = "Facility protection",
		Bullets = { "Keep subjects contained", "Arrest loose Lab Rats", "Earn high-tier gear via missions" },
		Spawn = "Security",
		MaxShare = 0.45,
		TierStat = "arrests",
	},
	Red = {
		Name = "Red Response",
		Color = Color3.fromRGB(235, 50, 50),
		BrickColor = "Really red",
		Icon = "🚨",
		Short = "Escape response unit",
		Bullets = { "Activated when a subject escapes", "Track & capture escapees outside", "Patrol the perimeter between alerts" },
		Spawn = "Red",
		MaxShare = 0.3,
		TierStat = "captures",
	},
	Gang = {
		Name = "Gang",
		Color = Color3.fromRGB(235, 70, 175),
		BrickColor = "Hot pink",
		Icon = "★",
		Short = "Outskirts crew",
		Bullets = { "Run salvage jobs outside", "Sabotage the perimeter power", "Shelter escapees at the Hideout" },
		Spawn = "Gang",
		MaxShare = 0.4,
		TierStat = "deliveries",
	},
}

-- Tier thresholds for the per-team stat shown on the HUD ("SECURITY - TIER 1 · 7/15 arrests")
Config.TierThresholds = { 5, 15, 35, 70, 120 }

-- Who can damage whom (attacker -> victim)
Config.Hostile = {
	LabRat = { Security = true, Red = true, Scientist = true },
	Security = { LabRat = true, Gang = true },
	Red = { LabRat = true, Gang = true },
	Gang = { Security = true, Red = true },
	Scientist = { LabRat = true }, -- only with earned gear (Cryo Launcher etc.)
}

Config.TeamSwitchCooldown = 8 -- seconds between team changes (server-enforced)
Config.MinPlayersForCaps = 4 -- team caps only kick in with at least this many players

-- Health / downed rules
Config.Combat = {
	DownedDuration = 9, -- seconds a downed player stays down (can be cuffed if Lab Rat)
	DownedRecoverHealth = 35,
	NonRatDownedRespawn = 6, -- non-rats respawn after this long when downed
	StunDuration = 2.0,
	ArrestRange = 8,
	SpawnProtection = 4,
}

-- Escape / Red-response rules
Config.Escape = {
	ResponseDuration = 180, -- seconds an escape keeps Red Response activated
	TrackerPulseEvery = 9, -- red team sees the escapee highlighted this often
	TrackerPulseLength = 3,
	DronesWhenNoRed = 2, -- fallback NPC drones if nobody is on Red Response
	DroneSpeed = 15,
	DroneTagCooldown = 6,
	DroneLifetime = 100,
	PerimeterGateOpenTime = 10,
	PerimeterGateCooldown = 45,
	PowerSabotageOpenTime = 25,
	PowerSabotageCooldown = 150,
}

-- Rewards (credits / xp) for core loop events
Config.Rewards = {
	BreakOut = { credits = 40, xp = 25 },
	Escape = { credits = 200, xp = 140 },
	ReachHideout = { credits = 300, xp = 180, labXp = 60 },
	Arrest = { credits = 120, xp = 80 },
	CaptureEscapee = { credits = 220, xp = 140 },
	Experiment = { credits = 70, xp = 45, labXp = 35 },
	Mutation = { credits = 90, xp = 50, labXp = 30 },
	Delivery = { credits = 110, xp = 60 },
	ShelterEscapee = { credits = 150, xp = 90 },
	Secret = { credits = 75, xp = 40 },
	DroneDestroyed = { credits = 60, xp = 35 },
	PlaytimeEvery = 300, -- seconds
	Playtime = { credits = 50, xp = 20 },
}

Config.StartingCredits = 250

-- XP needed to go from level L to L+1
function Config.XpForLevel(level: number): number
	return math.floor(100 * (level ^ 1.35) + 0.5)
end

function Config.TierFor(statValue: number): (number, number)
	-- returns tier, next threshold (or nil when maxed)
	local tier = 0
	for i, need in ipairs(Config.TierThresholds) do
		if statValue >= need then
			tier = i
		else
			return tier, need
		end
	end
	return tier, nil
end

Config.Debug = {
	-- When true AND running in Studio, every gamepass counts as owned (for testing the perks).
	GrantAllPassesInStudio = false,
	-- Print verbose service logs
	Verbose = false,
}

return Config
