--!nonstrict
-- Fictional ALIEN LAB equipment. Starter gear is granted by team; high-tier gear is
-- earned through mission chains (see MissionConfig rewards). The server validates
-- ownership, team permission, fire rate, energy, range and damage.

local WeaponConfig = {}

WeaponConfig.Order = {
	"PulsePistol",
	"StunBaton",
	"Handcuffs",
	"Wrench",
	"IonRifle",
	"CryoLauncher",
	"ScrapBlaster",
	"PlasmaLance",
}

WeaponConfig.Weapons = {
	PulsePistol = {
		DisplayName = "Pulse Pistol",
		Kind = "Hitscan",
		Rarity = "Standard",
		Damage = 11,
		FireInterval = 0.38,
		Range = 160,
		Spread = 0.6, -- degrees
		Energy = 12,
		Recharge = 1.6, -- seconds to refill energy
		Color = Color3.fromRGB(80, 200, 255),
		Teams = { Security = true, Red = true },
		Starter = { Security = true, Red = true },
		Description = "Reliable sidearm. Light damage, quick shots.",
	},
	StunBaton = {
		DisplayName = "Stun Baton",
		Kind = "Melee",
		Rarity = "Standard",
		Damage = 8,
		FireInterval = 0.9,
		Range = 8,
		Stun = 2.0,
		Color = Color3.fromRGB(120, 220, 255),
		Teams = { Security = true, Red = true },
		Starter = { Security = true },
		Description = "Stuns a target for 2s so it can be cuffed.",
	},
	Handcuffs = {
		DisplayName = "Handcuffs",
		Kind = "Arrest",
		Rarity = "Standard",
		FireInterval = 0.6,
		Range = 8,
		Color = Color3.fromRGB(200, 200, 210),
		Teams = { Security = true, Red = true },
		Starter = { Security = true, Red = true },
		Description = "Arrest a stunned or downed Lab Rat and send it back to its cell.",
	},
	Wrench = {
		DisplayName = "Big Wrench",
		Kind = "Melee",
		Rarity = "Standard",
		Damage = 9,
		FireInterval = 0.85,
		Range = 7.5,
		Color = Color3.fromRGB(255, 160, 60),
		Teams = { Gang = true },
		Starter = { Gang = true },
		Description = "The Gang's favourite multi-tool.",
	},
	IonRifle = {
		DisplayName = "Ion Rifle",
		Kind = "Hitscan",
		Rarity = "Epic",
		Damage = 14,
		FireInterval = 0.2,
		Range = 220,
		Spread = 1.1,
		Energy = 22,
		Recharge = 2.4,
		Color = Color3.fromRGB(0, 230, 255),
		Teams = { Security = true, Red = true },
		Description = "Rapid ion bolts. Earned: Security chain 'Containment Protocol'.",
	},
	CryoLauncher = {
		DisplayName = "Cryo Launcher",
		Kind = "Projectile",
		Rarity = "Epic",
		Damage = 8,
		FireInterval = 1.4,
		Range = 140,
		Speed = 110,
		Radius = 9,
		Slow = 0.45, -- multiplier applied to walk speed
		SlowDuration = 3,
		Energy = 4,
		Recharge = 3,
		Color = Color3.fromRGB(150, 235, 255),
		Teams = { Scientist = true, Security = true, Red = true },
		Description = "Freezing canister that slows everything in a small radius. Earned: Scientist chain 'Cold Storage'.",
	},
	ScrapBlaster = {
		DisplayName = "Scrap Blaster",
		Kind = "Hitscan",
		Rarity = "Epic",
		Pellets = 5,
		Damage = 4,
		FireInterval = 0.95,
		Range = 60,
		Spread = 5,
		Energy = 6,
		Recharge = 2.2,
		Color = Color3.fromRGB(255, 120, 200),
		Teams = { Gang = true },
		Description = "Short-range junk scatter gun. Earned: Gang chain 'Back-Alley Engineering'.",
	},
	PlasmaLance = {
		DisplayName = "Plasma Lance",
		Kind = "Hitscan",
		Rarity = "Mythic",
		Damage = 42,
		FireInterval = 1.6,
		ChargeTime = 0.6, -- visual wind-up on the client; server enforces FireInterval
		Range = 240,
		Spread = 0,
		Energy = 4,
		Recharge = 6,
		Color = Color3.fromRGB(190, 255, 80),
		Teams = { Security = true, Red = true, Gang = true, Scientist = true },
		Description = "Prototype recovered from the hidden lab. Slow, heavy, precise. Earned: secret chain 'The Lab Below'.",
	},
}

WeaponConfig.MaxCarried = 4

WeaponConfig.RarityColors = {
	Standard = Color3.fromRGB(170, 180, 195),
	Epic = Color3.fromRGB(190, 110, 255),
	Mythic = Color3.fromRGB(255, 200, 40),
}

return WeaponConfig
