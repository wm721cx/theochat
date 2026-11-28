--!nonstrict
-- Alien family: one shared base look (Basic) and four variants that differ by
-- proportions, markings, color accents and ability. Values are server-authoritative.

local AlienConfig = {}

AlienConfig.Order = { "Basic", "Fast", "Strong", "Flying", "Teleport" }

AlienConfig.Forms = {
	Basic = {
		DisplayName = "Basic Alien",
		Tagline = "Balanced • Standard form",
		Skin = Color3.fromRGB(110, 205, 60),
		SkinDark = Color3.fromRGB(62, 140, 40),
		Glow = Color3.fromRGB(150, 255, 90),
		Scale = { Height = 1.0, Width = 1.0, Depth = 1.0, Head = 1.0 },
		WalkSpeed = 16,
		JumpPower = 50,
		MaxHealth = 100,
		Ability = "Pounce",
		Unlock = { level = 1, credits = 0 },
		Lore = "The first subject recovered from the crash site. Curious, clever, and very good at finding loose vent covers.",
	},
	Fast = {
		DisplayName = "Fast Alien",
		Tagline = "Faster • More agile",
		Skin = Color3.fromRGB(30, 95, 235),
		SkinDark = Color3.fromRGB(14, 40, 120),
		Glow = Color3.fromRGB(60, 210, 255),
		Scale = { Height = 1.02, Width = 0.86, Depth = 0.86, Head = 0.98 },
		WalkSpeed = 19,
		JumpPower = 55,
		MaxHealth = 85,
		Ability = "HyperDash",
		Unlock = { level = 3, credits = 500 },
		Lore = "A streamlined strain that metabolises energy in bursts. Leaves faint cyan streaks when it sprints.",
	},
	Strong = {
		DisplayName = "Strong Alien",
		Tagline = "High health • Powerful attacks",
		Skin = Color3.fromRGB(215, 35, 45),
		SkinDark = Color3.fromRGB(45, 22, 30),
		Glow = Color3.fromRGB(255, 90, 50),
		Scale = { Height = 1.12, Width = 1.3, Depth = 1.2, Head = 1.05 },
		WalkSpeed = 14,
		JumpPower = 46,
		MaxHealth = 150,
		Ability = "GroundSlam",
		Unlock = { level = 5, credits = 1200 },
		Lore = "Dense muscle fibres and a hardened shell. Containment doors rated 'breakable' were rated by someone who never met one.",
	},
	Flying = {
		DisplayName = "Flying Alien",
		Tagline = "Fly • Glide • Hover",
		Skin = Color3.fromRGB(120, 50, 200),
		SkinDark = Color3.fromRGB(50, 22, 90),
		Glow = Color3.fromRGB(205, 120, 255),
		Scale = { Height = 1.0, Width = 0.95, Depth = 0.95, Head = 1.0 },
		WalkSpeed = 16,
		JumpPower = 52,
		MaxHealth = 90,
		Ability = "Hover",
		Unlock = { level = 8, credits = 2500 },
		Lore = "Membrane fins along the shoulders store static charge, letting it hover for a few seconds at a time.",
	},
	Teleport = {
		DisplayName = "Teleport Alien",
		Tagline = "Blink • Phase • Shimmer",
		Skin = Color3.fromRGB(240, 185, 30),
		SkinDark = Color3.fromRGB(120, 80, 10),
		Glow = Color3.fromRGB(255, 235, 120),
		Scale = { Height = 0.98, Width = 0.92, Depth = 0.92, Head = 1.02 },
		WalkSpeed = 16,
		JumpPower = 50,
		MaxHealth = 90,
		Ability = "Blink",
		Unlock = { level = 12, credits = 4000 },
		Lore = "Gold energy markings flare just before it folds space. Bars don't stop it; walls still do.",
	},
}

-- Abilities: cooldowns are enforced by the server (AbilityService).
AlienConfig.Abilities = {
	Swipe = {
		DisplayName = "Swipe",
		Cooldown = 0.8,
		Damage = 10,
		Range = 7,
		Key = "F",
		Description = "Claw attack in front of you.",
	},
	Pounce = {
		DisplayName = "Pounce",
		Cooldown = 6,
		Forward = 55,
		Up = 32,
		Key = "Q",
		Description = "Leap forward a short distance.",
	},
	HyperDash = {
		DisplayName = "Hyper Dash",
		Cooldown = 12,
		Duration = 4,
		SpeedBonus = 16,
		Key = "Q",
		Description = "Burst of speed for 4 seconds.",
	},
	GroundSlam = {
		DisplayName = "Ground Slam",
		Cooldown = 14,
		Radius = 11,
		Damage = 22,
		Knockback = 55,
		ArmorDuration = 3,
		ArmorReduction = 0.35,
		Key = "Q",
		Description = "Smash the floor: knock back, damage, break weak doors.",
	},
	Hover = {
		DisplayName = "Hover",
		Cooldown = 15,
		Duration = 4.5,
		Lift = 20,
		Key = "Q",
		Description = "Lift off and glide for a few seconds.",
	},
	Blink = {
		DisplayName = "Blink",
		Cooldown = 10,
		Distance = 26,
		Key = "Q",
		Description = "Teleport a short distance forward. Passes through bars, not walls.",
	},
}

AlienConfig.Transform = {
	Duration = 1.2, -- seconds of buildup before the swap
	Cooldown = 20,
	SlowSpeed = 6, -- walk speed during the buildup (player keeps control)
	MutationTrialDuration = 180, -- temporary form granted by a scientist's mutation
}

return AlienConfig
