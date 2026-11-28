--!nonstrict
-- Mission chains. Each mission is an ordered list of steps; one step is active at a time.
--
-- Step types:
--   interact : use N distinct interactables whose "Group" attribute == target
--   event    : N occurrences of a server gameplay event (arrest, escape, safe, ...)
-- Any step may have an `alt` step. Progress on either completes the step, so missions that
-- normally need other players (arrests, captures, mutations) still work in small servers.
-- `marker` names a part in Workspace.Map.Markers used for the HUD waypoint on event steps.

local MissionConfig = {}

MissionConfig.Missions = {
	------------------------------------------------------------------ LAB RAT
	rat_breakout = {
		team = "LabRat",
		chain = "Jailbreak",
		order = 1,
		title = "Break Out",
		description = "Get out of the cell block. Pry the vent, find a keycard, smash the door, or blink through the bars.",
		steps = {
			{ type = "event", target = "breakout", count = 1, label = "Leave the cell block", marker = "CellBlockExit" },
		},
		reward = { credits = 120, xp = 60 },
		repeatable = true,
	},
	rat_keycard = {
		team = "LabRat",
		chain = "Jailbreak",
		order = 2,
		requires = "rat_breakout",
		title = "Lifted Keycard",
		description = "Keycards fall out of pockets all the time. Find one and use it on a locked door.",
		steps = {
			{ type = "interact", target = "Keycard", count = 1, label = "Find a keycard" },
			{ type = "event", target = "keycard_used", count = 1, label = "Use it on a locked door" },
		},
		reward = { credits = 160, xp = 90 },
		repeatable = true,
	},
	rat_sewer = {
		team = "LabRat",
		chain = "Jailbreak",
		order = 3,
		requires = "rat_breakout",
		title = "Down the Drain",
		description = "The utility room hatch leads into the old sewer. Someone left notes down there...",
		steps = {
			{ type = "interact", target = "Hatch", count = 1, label = "Climb into the sewer" },
			{ type = "interact", target = "ClueNote", count = 3, label = "Read the scribbled notes" },
		},
		reward = { credits = 220, xp = 130 },
	},
	rat_escape = {
		team = "LabRat",
		chain = "Jailbreak",
		order = 4,
		requires = "rat_breakout",
		title = "The Great Escape",
		description = "Get past the perimeter fence, then reach the Gang Hideout before Red Response catches you.",
		steps = {
			{ type = "event", target = "escape", count = 1, label = "Escape past the perimeter", marker = "MainGate" },
			{ type = "event", target = "safe", count = 1, label = "Reach the Gang Hideout", marker = "Hideout" },
		},
		reward = { credits = 400, xp = 250, labXp = 100 },
		repeatable = true,
	},

	------------------------------------------------------------------ SCIENTIST
	sci_calibrate = {
		team = "Scientist",
		chain = "Cold Storage",
		order = 1,
		title = "Calibrate the Scanners",
		description = "Three bio-scanners drifted overnight. Recalibrate them before the next test.",
		steps = {
			{ type = "interact", target = "Scanner", count = 3, label = "Calibrate bio-scanners" },
		},
		reward = { credits = 120, xp = 70, labXp = 40 },
		repeatable = true,
	},
	sci_samples = {
		team = "Scientist",
		chain = "Cold Storage",
		order = 2,
		requires = "sci_calibrate",
		title = "Specimen Run",
		description = "Take a specimen sample, spin it in the centrifuge, and log the result.",
		steps = {
			{ type = "interact", target = "SampleCrate", count = 1, label = "Collect a specimen sample" },
			{ type = "interact", target = "Centrifuge", count = 1, label = "Spin it in the centrifuge" },
			{ type = "interact", target = "AnalysisTerminal", count = 1, label = "Log results at a terminal" },
		},
		reward = { credits = 180, xp = 100, labXp = 70 },
		repeatable = true,
	},
	sci_power = {
		team = "Scientist",
		chain = "Cold Storage",
		order = 3,
		requires = "sci_samples",
		title = "Restore Sector C",
		description = "Sector C vault lost power with research cargo inside. Flip all three breakers, then move the cargo before it locks again.",
		timeLimit = 150,
		steps = {
			{ type = "interact", target = "Breaker", count = 3, label = "Switch on the breakers" },
			{ type = "interact", target = "CargoCrate", count = 1, label = "Grab the research cargo" },
			{ type = "interact", target = "CargoDrop", count = 1, label = "Deliver cargo to the research lab" },
		},
		reward = { credits = 260, xp = 150, labXp = 90 },
	},
	sci_fieldtest = {
		team = "Scientist",
		chain = "Cold Storage",
		order = 4,
		requires = "sci_power",
		title = "Field Test",
		description = "Mutate two subjects in the Mutation Chamber, or synthesise mutagen at the vats.",
		steps = {
			{
				type = "event",
				target = "mutation",
				count = 2,
				label = "Mutate subjects in the chamber",
				alt = { type = "interact", target = "MutagenVat", count = 2, label = "...or synthesise mutagen (2 vats)" },
			},
		},
		reward = { credits = 320, xp = 200, labXp = 120, weapon = "CryoLauncher" },
	},

	------------------------------------------------------------------ SECURITY
	sec_patrol = {
		team = "Security",
		chain = "Containment Protocol",
		order = 1,
		title = "Patrol Route",
		description = "Check in at the four patrol panels around the facility.",
		steps = {
			{ type = "interact", target = "PatrolPanel", count = 4, label = "Check in at patrol panels" },
		},
		reward = { credits = 120, xp = 70 },
		repeatable = true,
	},
	sec_arrest = {
		team = "Security",
		chain = "Containment Protocol",
		order = 2,
		requires = "sec_patrol",
		title = "Keep Them Contained",
		description = "Arrest loose Lab Rats. Quiet shift? Clear a drill on the firing range instead.",
		steps = {
			{
				type = "event",
				target = "arrest",
				count = 2,
				label = "Arrest Lab Rats",
				alt = { type = "event", target = "range_drill", count = 1, label = "...or clear a range drill" },
			},
		},
		reward = { credits = 200, xp = 120 },
		repeatable = true,
	},
	sec_drive = {
		team = "Security",
		chain = "Containment Protocol",
		order = 3,
		requires = "sec_arrest",
		title = "Recover the Lost Data Drive",
		description = "A courier dropped a data drive somewhere in the sewer. Bring it to the archive terminal.",
		steps = {
			{ type = "interact", target = "LostDataDrive", count = 1, label = "Find the data drive (sewer)" },
			{ type = "interact", target = "ArchiveTerminal", count = 1, label = "Upload it at the archive terminal" },
		},
		reward = { credits = 240, xp = 140 },
	},
	sec_protocol = {
		team = "Security",
		chain = "Containment Protocol",
		order = 4,
		requires = "sec_drive",
		title = "Containment Protocol",
		description = "Reset a breach alarm and make arrests. Earns the Ion Rifle.",
		steps = {
			{
				type = "event",
				target = "breach_secured",
				count = 1,
				label = "Reset the containment alarm after a breakout",
				alt = { type = "event", target = "range_drill", count = 2, label = "...or clear 2 range drills" },
			},
			{
				type = "event",
				target = "arrest",
				count = 3,
				label = "Arrest Lab Rats",
				alt = { type = "event", target = "range_drill", count = 2, label = "...or clear 2 range drills" },
			},
		},
		reward = { credits = 350, xp = 220, weapon = "IonRifle" },
	},

	------------------------------------------------------------------ RED RESPONSE
	red_sweep = {
		team = "Red",
		chain = "Rapid Response",
		order = 1,
		title = "Perimeter Sweep",
		description = "Ping the beacons on all four guard towers.",
		steps = {
			{ type = "interact", target = "TowerBeacon", count = 4, label = "Ping guard tower beacons" },
		},
		reward = { credits = 140, xp = 80 },
		repeatable = true,
	},
	red_capture = {
		team = "Red",
		chain = "Rapid Response",
		order = 2,
		requires = "red_sweep",
		title = "Capture",
		description = "When the alarm sounds, capture the escapee. Quiet day? Run the HQ range drill.",
		steps = {
			{
				type = "event",
				target = "capture_escapee",
				count = 1,
				label = "Capture an escapee",
				alt = { type = "event", target = "range_drill", count = 1, label = "...or clear a range drill" },
			},
		},
		reward = { credits = 260, xp = 150 },
		repeatable = true,
	},
	red_ready = {
		team = "Red",
		chain = "Rapid Response",
		order = 3,
		requires = "red_capture",
		title = "Response Ready",
		description = "Prove the unit can handle anything. Earns the Ion Rifle.",
		steps = {
			{
				type = "event",
				target = "capture_escapee",
				count = 2,
				label = "Capture escapees",
				alt = { type = "event", target = "range_drill", count = 3, label = "...or clear 3 range drills" },
			},
		},
		reward = { credits = 350, xp = 220, weapon = "IonRifle" },
	},

	------------------------------------------------------------------ GANG
	gang_salvage = {
		team = "Gang",
		chain = "Back-Alley Engineering",
		order = 1,
		title = "Salvage Run",
		description = "Grab salvage from the outskirts and drop it at the Hideout stash.",
		steps = {
			{ type = "interact", target = "SalvageCrate", count = 3, label = "Collect salvage crates" },
			{ type = "interact", target = "GangStash", count = 1, label = "Drop it at the stash" },
		},
		reward = { credits = 140, xp = 80 },
		repeatable = true,
	},
	gang_lightsout = {
		team = "Gang",
		chain = "Back-Alley Engineering",
		order = 2,
		requires = "gang_salvage",
		title = "Lights Out",
		description = "Sabotage the perimeter power box. The main gate will swing open for a while.",
		steps = {
			{ type = "interact", target = "PowerBox", count = 1, label = "Sabotage the perimeter power" },
		},
		reward = { credits = 220, xp = 120 },
		repeatable = true,
	},
	gang_workshop = {
		team = "Gang",
		chain = "Back-Alley Engineering",
		order = 3,
		requires = "gang_lightsout",
		title = "Back-Alley Engineering",
		description = "Gather enough parts (including some from the sewer) and build something loud.",
		steps = {
			{ type = "interact", target = "SalvageCrate", count = 5, label = "Collect salvage crates" },
			{ type = "interact", target = "Workbench", count = 1, label = "Assemble at the Hideout workbench" },
		},
		reward = { credits = 320, xp = 200, weapon = "ScrapBlaster" },
	},
	gang_shelter = {
		team = "Gang",
		chain = "Back-Alley Engineering",
		order = 4,
		requires = "gang_salvage",
		title = "Safe House",
		description = "Be at the Hideout when an escapee arrives, or keep watch from the lookout posts.",
		steps = {
			{
				type = "event",
				target = "shelter",
				count = 1,
				label = "Shelter an escapee",
				marker = "Hideout",
				alt = { type = "interact", target = "LookoutPost", count = 2, label = "...or keep watch (2 lookouts)" },
			},
		},
		reward = { credits = 200, xp = 120 },
		repeatable = true,
	},

	------------------------------------------------------------------ SECRET (any team)
	secret_labbelow = {
		team = "Any",
		chain = "The Lab Below",
		order = 1,
		hidden = true, -- only listed after the player has read at least one clue note
		title = "The Lab Below",
		description = "The notes talk about a valve that 'opens the wall'. Find what's behind it.",
		steps = {
			{ type = "interact", target = "ClueNote", count = 3, label = "Read all three clue notes" },
			{ type = "interact", target = "SecretValve", count = 1, label = "Turn the odd valve" },
			{ type = "interact", target = "SecretExperiment", count = 3, label = "Inspect the hidden experiments" },
			{ type = "interact", target = "LanceCase", count = 1, label = "Open the prototype case" },
		},
		reward = { credits = 600, xp = 350, labXp = 150, weapon = "PlasmaLance" },
	},
}

-- Repeat runs pay this fraction of the base reward (weapons are only granted once).
MissionConfig.RepeatRewardMultiplier = 0.5

return MissionConfig
