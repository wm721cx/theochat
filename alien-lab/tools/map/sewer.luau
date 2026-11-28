-- Cartoon sewer network (teal / blue-green, warm yellow lights, rounded pipes, oversized
-- valves) connecting the facility utility room, the storm drain outside the fence, a
-- scrapyard manhole and the Gang Hideout basement — plus a hidden underground alien lab
-- behind a secret sliding wall. Floor level y = -40.
local lib = require("./lib")
local V3, CF, C, M, rgb = lib.Vector3, lib.CFrame, lib.C, lib.M, lib.rgb
local block, part = lib.block, lib.part

local Y = -40 -- walkway top
local CEIL = -22
local HGT = CEIL - Y
local WALL = C.SewerWall
local WARM = rgb(255, 214, 140)

return function(ctx)
	local map = ctx.map
	local root = lib.folder(map, "Sewer")
	local shell = lib.folder(root, "Shell")
	local props = lib.folder(root, "Props")
	local I = ctx.interact
	local doors, markers = ctx.doors, ctx.markers

	local lampCount = 0
	local function lamp(x, z)
		lampCount += 1
		local box = block(props, "SewerLamp", x - 1.2, CEIL - 1.4, z - 0.8, x + 1.2, CEIL - 0.2, z + 0.8, C.Char, M.Metal)
		local glow = lib.neon(props, "SewerLampGlow", V3.new(2, 0.4, 1.2), CF.new(x, CEIL - 1.6, z), WARM)
		lib.light(glow, WARM, 26, 1.1)
		local _ = box
	end

	-- floor for rooms, ceiling everywhere (no shadows -> readable, never pitch black)
	local function room(name, x1, z1, x2, z2, gapsN, gapsS, gapsW, gapsE, floorColor)
		block(shell, name .. "Floor", x1, Y - 2, z1, x2, Y, z2, floorColor or C.SewerFloor, M.Concrete, { shadow = false })
		block(shell, name .. "Ceiling", x1 - 1, CEIL, z1 - 1, x2 + 1, CEIL + 1, z2 + 1, rgb(80, 120, 118), M.Concrete, { shadow = false })
		lib.wallX(shell, name .. "WallN", x1 - 1, x2 + 1, z1, Y, HGT, 2, WALL, gapsN or {}, C.Teal)
		lib.wallX(shell, name .. "WallS", x1 - 1, x2 + 1, z2, Y, HGT, 2, WALL, gapsS or {}, C.Teal)
		lib.wallZ(shell, name .. "WallW", z1, z2, x1, Y, HGT, 2, WALL, gapsW or {}, C.Teal)
		lib.wallZ(shell, name .. "WallE", z1, z2, x2, Y, HGT, 2, WALL, gapsE or {}, C.Teal)
	end

	-- corridor with a central water channel
	local function tunnelX(name, x1, x2, zc, w, gapsN, gapsS)
		local z1, z2 = zc - w / 2, zc + w / 2
		block(shell, name .. "Base", x1, Y - 3, z1, x2, Y - 1.5, z2, rgb(70, 110, 105), M.Concrete, { shadow = false })
		block(shell, name .. "WalkN", x1, Y - 1.5, z1, x2, Y, z1 + 6, C.SewerFloor, M.Concrete, { shadow = false })
		block(shell, name .. "WalkS", x1, Y - 1.5, z2 - 6, x2, Y, z2, C.SewerFloor, M.Concrete, { shadow = false })
		block(shell, name .. "Water", x1, Y - 1.5, z1 + 6, x2, Y - 0.7, z2 - 6, C.Water, M.SmoothPlastic, { transparency = 0.2, collide = false, shadow = false })
		lib.neon(shell, name .. "EdgeN", V3.new(x2 - x1, 0.15, 0.4), CF.new((x1 + x2) / 2, Y + 0.05, z1 + 5.9), C.Yellow)
		lib.neon(shell, name .. "EdgeS", V3.new(x2 - x1, 0.15, 0.4), CF.new((x1 + x2) / 2, Y + 0.05, z2 - 5.9), C.Yellow)
		block(shell, name .. "Ceiling", x1, CEIL, z1 - 1, x2, CEIL + 1, z2 + 1, rgb(80, 120, 118), M.Concrete, { shadow = false })
		lib.wallX(shell, name .. "WallN", x1, x2, z1, Y - 3, HGT + 3, 2, WALL, gapsN or {}, nil)
		lib.wallX(shell, name .. "WallS", x1, x2, z2, Y - 3, HGT + 3, 2, WALL, gapsS or {}, nil)
		-- rounded pipes along the upper walls
		lib.pipe(props, name .. "Pipe", V3.new(x1, CEIL - 2.5, z1 + 1.8), V3.new(x2, CEIL - 2.5, z1 + 1.8), 2.2, rgb(120, 200, 190))
		lib.pipe(props, name .. "Pipe", V3.new(x1, CEIL - 4.5, z2 - 1.6), V3.new(x2, CEIL - 4.5, z2 - 1.6), 1.4, C.Yellow)
		for x = x1 + 10, x2 - 5, 24 do
			lamp(x, zc)
			block(shell, name .. "Bridge", x - 2, Y - 0.6, z1 + 6, x + 2, Y, z2 - 6, rgb(150, 110, 70), M.WoodPlanks)
		end
	end

	local function tunnelZ(name, z1, z2, xc, w, gapsW, gapsE)
		local x1, x2 = xc - w / 2, xc + w / 2
		block(shell, name .. "Base", x1, Y - 3, z1, x2, Y - 1.5, z2, rgb(70, 110, 105), M.Concrete, { shadow = false })
		block(shell, name .. "WalkW", x1, Y - 1.5, z1, x1 + 6, Y, z2, C.SewerFloor, M.Concrete, { shadow = false })
		block(shell, name .. "WalkE", x2 - 6, Y - 1.5, z1, x2, Y, z2, C.SewerFloor, M.Concrete, { shadow = false })
		block(shell, name .. "Water", x1 + 6, Y - 1.5, z1, x2 - 6, Y - 0.7, z2, C.Water, M.SmoothPlastic, { transparency = 0.2, collide = false, shadow = false })
		lib.neon(shell, name .. "EdgeW", V3.new(0.4, 0.15, z2 - z1), CF.new(x1 + 5.9, Y + 0.05, (z1 + z2) / 2), C.Yellow)
		lib.neon(shell, name .. "EdgeE", V3.new(0.4, 0.15, z2 - z1), CF.new(x2 - 5.9, Y + 0.05, (z1 + z2) / 2), C.Yellow)
		block(shell, name .. "Ceiling", x1 - 1, CEIL, z1, x2 + 1, CEIL + 1, z2, rgb(80, 120, 118), M.Concrete, { shadow = false })
		lib.wallZ(shell, name .. "WallW", z1, z2, x1, Y - 3, HGT + 3, 2, WALL, gapsW or {}, nil)
		lib.wallZ(shell, name .. "WallE", z1, z2, x2, Y - 3, HGT + 3, 2, WALL, gapsE or {}, nil)
		lib.pipe(props, name .. "Pipe", V3.new(x1 + 1.8, CEIL - 2.5, z1), V3.new(x1 + 1.8, CEIL - 2.5, z2), 2.2, rgb(120, 200, 190))
		for z = z1 + 10, z2 - 5, 24 do
			lamp(xc, z)
			block(shell, name .. "Bridge", x1 + 6, Y - 0.6, z - 2, x2 - 6, Y, z + 2, rgb(150, 110, 70), M.WoodPlanks)
		end
	end

	local function valve(parent, x, y, z, color, size)
		size = size or 1
		local wheel = lib.cylY(parent, "ValveWheel", x, y, z, 0.6 * size, 5 * size, color or C.Yellow, M.SmoothPlastic)
		local _ = wheel
		for k = 0, 2 do
			local a = k * math.pi / 3
			part(parent, "ValveSpoke", V3.new(4.6 * size, 0.4, 0.4), CF.new(x, y, z) * CF.Angles(0, a, 0), C.Char, M.Metal)
		end
		lib.cylY(parent, "ValveStem", x, y - 2 * size, z, 4 * size, 0.8 * size, C.Char, M.Metal)
	end

	local function warning(text, pos, facing, w)
		lib.sign(props, text, pos, facing, w or 10, 1.8, { bg = C.Yellow, color = C.Dark })
	end

	local function slime(x, z, s)
		lib.cylY(props, "Slime", x, Y + 0.1, z, 0.25, (s or 3) * 1.4, C.Slime, M.Neon, { shadow = false, collide = false })
	end

	-- ---------------------------------------------------------------- Hub A (under utility)
	room("HubA", -100, 20, -60, 60, {}, {}, {}, { { 40, 20, HGT } })
	lamp(-80, 30)
	lamp(-80, 50)
	block(props, "HubAPool", -92, Y - 0.6, 32, -68, Y + 0.1, 48, C.Water, M.SmoothPlastic, { transparency = 0.25, collide = false, shadow = false })
	block(props, "HubAPoolRim", -93, Y, 31, -67, Y + 0.6, 32, C.Concrete, M.Concrete)
	block(props, "HubAPoolRim", -93, Y, 48, -67, Y + 0.6, 49, C.Concrete, M.Concrete)
	lib.marker(markers, "SewerHubArrive", -76, Y + 1, 54)
	part(props, "HubALadder", V3.new(2, 18, 2), CF.new(-80, Y + 9, 22), C.Char, M.Metal, { class = "TrussPart" })
	I(props, "Hatch", V3.new(4, 0.4, 4), CF.new(-80, Y + 0.3, 25), rgb(90, 95, 105), M.DiamondPlate, { Action = "Climb up", Object = "Utility Hatch", Hold = 0.8, Link = "UtilityHatchArrive" })
	lib.sign(props, "↑ FACILITY UTILITY", V3.new(-80, Y + 8, 21.2), V3.new(0, 0, 1), 12, 1.8, { bg = C.Teal })
	lib.sign(props, "PUMP STATION →", V3.new(-61.2, Y + 12, 40), V3.new(-1, 0, 0), 12, 1.8, { bg = C.Teal })
	I(props, "ClueNote", V3.new(2, 2.6, 0.2), CF.new(-99, Y + 5, 44) * CF.Angles(0, math.rad(90), 0), rgb(250, 238, 205), M.SmoothPlastic, {
		Action = "Read",
		Object = "Scribbled Note",
		Hold = 0.3,
		Text = "Day 12. Every valve in the pump station is painted yellow. Every one except ONE. — J.",
	})
	lib.crate(props, -96, Y, 56, 4, C.Wood)
	lib.barrel(props, -64, Y, 24, C.Teal)
	slime(-70, 56, 3)
	lib.marker(ctx.keycards, "KC_SewerHub", -96, Y + 4.4, 56)

	-- ---------------------------------------------------------------- T1 (Hub A -> Pump Station)
	tunnelX("T1", -60, 60, 40, 20, { { -10, 12, HGT } }, { { 27, 6, HGT } })
	warning("CAUTION • SLIPPERY", V3.new(-30, Y + 9, 30.9), V3.new(0, 0, 1), 12)
	slime(-40, 47, 2.5)
	slime(10, 33, 2)
	-- maintenance alcove (north)
	room("Alcove", -20, 16, 0, 30, {}, { { -10, 12, HGT } }, {}, {})
	lamp(-10, 22)
	block(props, "AlcoveBench", -19, Y, 17, -12, Y + 3, 20, rgb(150, 110, 70), M.WoodPlanks)
	I(props, "LostDataDrive", V3.new(1.4, 0.5, 1), CF.new(-16, Y + 3.3, 18.5), C.Cyan, M.Neon, { Action = "Pick up", Object = "Data Drive", Hold = 0.5, Teams = "Security", MissionOnly = true }, { shadow = false })
	I(props, "SalvageCrate", V3.new(3.4, 2.6, 3.4), CF.new(-4, Y + 1.3, 19), C.Pink, M.WoodPlanks, { Action = "Loot salvage", Object = "Salvage Crate", Hold = 1.6, Teams = "Gang" })
	I(props, "ClueNote", V3.new(2, 2.6, 0.2), CF.new(-10, Y + 5, 16.9), rgb(250, 238, 205), M.SmoothPlastic, {
		Action = "Read",
		Object = "Scribbled Note",
		Hold = 0.3,
		Text = "The odd valve is in the little side room past the big pumps. Turn it and the wall at the end of the NORTH tunnel moves.",
	})
	lib.marker(ctx.keycards, "KC_Alcove", -18, Y + 3.4, 18.5)
	-- duck shrine (south) — easter egg
	room("Shrine", 20, 50, 34, 64, { { 27, 6, HGT } }, {}, {}, {})
	lamp(27, 57)
	block(props, "ShrinePedestal", 25, Y, 59, 29, Y + 3, 63, C.White, M.Marble)
	I(props, "Secret", V3.new(1.4, 1.4, 1.4), CF.new(27, Y + 3.8, 61), C.Yellow, M.SmoothPlastic, {
		Action = "Squeak",
		Object = "Rubber Duck",
		Hold = 0.3,
		SecretId = "rubber_duck",
		Text = "SQUEAK. A tiny shrine to a rubber duck. Candles, flowers... and a note: 'For Quackers, lost in the Great Flush of '09.'",
	}, { shape = lib.Enum.PartType.Ball })
	for k = -1, 1, 2 do
		lib.cylY(props, "Candle", 27 + k * 3, Y + 0.8, 61, 1.6, 0.5, C.White, M.SmoothPlastic)
		lib.neon(props, "Flame", V3.new(0.3, 0.5, 0.3), CF.new(27 + k * 3, Y + 1.9, 61), rgb(255, 190, 60))
	end

	-- ---------------------------------------------------------------- Pump Station (Hub B)
	room("Pump", 60, 15, 110, 65, { { 85, 20, HGT }, { 105, 6, HGT } }, {}, { { 40, 20, HGT } }, { { 40, 20, HGT } })
	lamp(72, 26)
	lamp(98, 26)
	lamp(72, 54)
	lamp(98, 54)
	lib.sign(props, "PUMP STATION", V3.new(85, Y + 14, 64), V3.new(0, 0, -1), 16, 2.4, { bg = C.Teal })
	-- giant pumps & yellow valves (landmark)
	for i, x in ipairs({ 70, 85, 100 }) do
		lib.cylY(props, "Pump", x, Y + 5, 56, 10, 7, i == 2 and C.Teal or rgb(80, 170, 160), M.SmoothPlastic)
		lib.cylY(props, "PumpCap", x, Y + 10.5, 56, 1, 7.6, C.Char, M.Metal)
		lib.pipe(props, "PumpPipe", V3.new(x, Y + 10, 56), V3.new(x, CEIL, 56), 2, rgb(120, 200, 190))
		valve(props, x, Y + 6, 51.8, C.Yellow, 0.8)
	end
	lib.pipe(props, "BigPipe", V3.new(61, Y + 4, 20), V3.new(109, Y + 4, 20), 4, rgb(120, 200, 190))
	I(props, "ClueNote", V3.new(2, 2.6, 0.2), CF.new(64, Y + 5, 63.9), rgb(250, 238, 205), M.SmoothPlastic, {
		Action = "Read",
		Object = "Scribbled Note",
		Hold = 0.3,
		Text = "If you're reading this: they moved the REAL lab underground. Specimens, prototypes... even the lance. Don't tell Security.",
	})
	I(props, "SalvageCrate", V3.new(3.4, 2.6, 3.4), CF.new(106, Y + 1.3, 60), C.Pink, M.WoodPlanks, { Action = "Loot salvage", Object = "Salvage Crate", Hold = 1.6, Teams = "Gang" })
	-- secret valve side room (north-east): the one RED valve
	room("ValveRoom", 100, 3, 110, 15, {}, { { 105, 6, HGT } }, {}, {})
	lamp(105, 9)
	I(props, "SecretValve", V3.new(4.4, 0.6, 4.4), CF.new(105, Y + 5, 4.6) * CF.Angles(math.rad(90), 0, 0), C.Red, M.SmoothPlastic, {
		Action = "Turn the odd valve",
		Object = "Red Valve",
		Hold = 2.5,
	}, { shape = lib.Enum.PartType.Cylinder })
	-- (Cylinder axis along X rotated to face south; spokes for looks)
	part(props, "RedValveSpoke", V3.new(0.4, 4, 0.4), CF.new(105, Y + 5, 4.2), C.Char, M.Metal)
	part(props, "RedValveSpoke", V3.new(4, 0.4, 0.4), CF.new(105, Y + 5, 4.2), C.Char, M.Metal)

	-- ---------------------------------------------------------------- T2 (Pump -> Outlet)
	tunnelX("T2", 110, 160, 40, 20, {}, {})
	warning("STORM DRAIN →", V3.new(135, Y + 9, 49.1), V3.new(0, 0, -1), 12)

	-- ---------------------------------------------------------------- Outlet room
	room("Outlet", 160, 20, 200, 60, {}, { { 180, 20, HGT } }, { { 40, 20, HGT } }, {})
	lamp(180, 30)
	lamp(180, 50)
	lib.marker(markers, "SewerOutletArrive", 176, Y + 1, 34)
	part(props, "OutletLadder", V3.new(2, 18, 2), CF.new(196, Y + 9, 40), C.Char, M.Metal, { class = "TrussPart" })
	I(props, "Ladder", V3.new(4, 0.4, 4), CF.new(192, Y + 0.3, 40), rgb(90, 95, 105), M.DiamondPlate, { Action = "Climb out", Object = "Storm Drain Exit", Hold = 0.8, Link = "OutletSurfaceArrive" })
	lib.sign(props, "↑ EXIT • OUTSIDE THE FENCE", V3.new(199, Y + 12, 40), V3.new(-1, 0, 0), 14, 1.8, { bg = C.Green, color = C.Dark })
	lib.sign(props, "↓ HIDEOUT", V3.new(180, Y + 15, 59.1), V3.new(0, 0, -1), 10, 1.8, { bg = C.Pink })

	-- ---------------------------------------------------------------- T3 (Outlet -> Hideout)
	tunnelZ("T3", 60, 236, 180, 20, {}, {})
	lib.marker(markers, "SewerManholeArrive", 175, Y + 1, 205)
	part(props, "ManholeLadder", V3.new(2, 18, 2), CF.new(172, Y + 9, 212), C.Char, M.Metal, { class = "TrussPart" })
	I(props, "Ladder", V3.new(4, 0.4, 4), CF.new(175, Y + 0.3, 212), rgb(90, 95, 105), M.DiamondPlate, { Action = "Climb up", Object = "Manhole", Hold = 0.8, Link = "ManholeArrive" })
	lib.sign(props, "↑ SCRAPYARD", V3.new(171, Y + 12, 212), V3.new(1, 0, 0), 9, 1.6, { bg = C.Orange, color = C.Dark })
	I(props, "SalvageCrate", V3.new(3.4, 2.6, 3.4), CF.new(186, Y + 1.3, 140), C.Pink, M.WoodPlanks, { Action = "Loot salvage", Object = "Salvage Crate", Hold = 1.6, Teams = "Gang" })
	slime(185, 100, 3)
	slime(175, 170, 2.5)

	-- ---------------------------------------------------------------- Hideout basement
	room("Basement", 165, 236, 225, 275, { { 180, 20, HGT } }, {}, {}, {}, rgb(110, 90, 120))
	lamp(195, 255)
	lamp(212, 255)
	lib.marker(markers, "SewerHideoutArrive", 192, Y + 1, 250)
	part(props, "BasementLadder", V3.new(2, 18, 2), CF.new(210, Y + 9, 273), C.Char, M.Metal, { class = "TrussPart" })
	I(props, "Ladder", V3.new(4, 0.4, 4), CF.new(210, Y + 0.3, 269), rgb(90, 95, 105), M.DiamondPlate, { Action = "Climb up", Object = "Hideout Hatch", Hold = 0.8, Link = "HideoutBasementArrive" })
	lib.sign(props, "↑ THE HIDEOUT", V3.new(210, Y + 12, 274), V3.new(0, 0, -1), 12, 1.8, { bg = C.Pink })
	block(props, "BasementCouch", 168, Y, 262, 180, Y + 3, 268, rgb(140, 60, 160), M.Fabric)
	lib.crate(props, 220, Y, 240, 4, C.Pink)

	-- ---------------------------------------------------------------- T4 (Pump -> secret wall)
	tunnelZ("T4", -48, 15, 85, 20, {}, {})
	lib.sign(props, "NORTH OVERFLOW • DEAD END", V3.new(85, Y + 15, 14), V3.new(0, 0, 1), 18, 1.8, { bg = C.Yellow, color = C.Dark })
	lib.sign(props, "KEEP OUT", V3.new(85, Y + 12, -46.6), V3.new(0, 0, 1), 8, 1.6, { bg = C.Red })
	slime(80, -30, 3)

	-- secret sliding wall (sinks into the floor when the red valve is turned)
	lib.door(doors, "SecretWall", V3.new(85, Y, -48), true, 20, HGT, { Access = "", Auto = false, StripeColor = C.Teal }, "sink", WALL)

	-- ---------------------------------------------------------------- SECRET ALIEN LAB
	local lab = lib.folder(root, "SecretLab")
	local LY, LCEIL = Y, -14
	local LX1, LX2, LZ1, LZ2 = 35, 135, -118, -48
	block(lab, "LabFloor", LX1, LY - 2, LZ1, LX2, LY, LZ2, rgb(28, 34, 48), M.SmoothPlastic, { shadow = false })
	block(lab, "LabCeiling", LX1 - 1, LCEIL, LZ1 - 1, LX2 + 1, LCEIL + 1, LZ2 + 1, rgb(40, 46, 60), M.SmoothPlastic, { shadow = false })
	local LH = LCEIL - LY
	lib.wallX(lab, "LabWallN", LX1 - 1, LX2 + 1, LZ1, LY, LH, 2, rgb(60, 70, 90), {}, C.Purple)
	lib.wallX(lab, "LabWallS", LX1 - 1, LX2 + 1, LZ2, LY, LH, 2, rgb(60, 70, 90), { { 85, 20, HGT } }, C.Purple)
	lib.wallZ(lab, "LabWallW", LZ1, LZ2, LX1, LY, LH, 2, rgb(60, 70, 90), {}, C.Purple)
	lib.wallZ(lab, "LabWallE", LZ1, LZ2, LX2, LY, LH, 2, rgb(60, 70, 90), {}, C.Purple)
	lib.sign(lab, "SUBLEVEL Ø • XENOBIOLOGY", V3.new(85, LY + 21, -116.9), V3.new(0, 0, 1), 30, 3, { bg = rgb(30, 20, 50), color = C.Purple })
	-- glowing grid floor lines
	for x = LX1 + 10, LX2 - 10, 10 do
		lib.neon(lab, "GridLine", V3.new(0.2, 0.05, LZ2 - LZ1 - 4), CF.new(x, LY + 0.03, (LZ1 + LZ2) / 2), rgb(90, 60, 160))
	end
	-- power conduits
	for _, z in ipairs({ -112, -54 }) do
		lib.pipe(lab, "Conduit", V3.new(LX1 + 1, LCEIL - 2, z), V3.new(LX2 - 1, LCEIL - 2, z), 1.6, C.Cyan, M.Neon, { shadow = false })
	end
	-- central beacon core (landmark)
	lib.cylY(lab, "CoreBase", 85, LY + 1, -84, 2, 16, C.Char, M.Metal)
	local core = lib.ball(lab, "BeaconCore", 85, LY + 10, -84, 8, C.Green, M.Neon, { shadow = false })
	lib.light(core, C.Green, 40, 1.4)
	for k = 1, 3 do
		lib.cylY(lab, "CoreRing", 85, LY + 4 + k * 4, -84, 0.4, 12 + k * 2, C.Purple, M.Neon, { shadow = false, transparency = 0.3 })
	end
	-- containment pods with alien family statues (one per variant colour)
	local podColors = {
		{ rgb(110, 205, 60), "BASIC" },
		{ rgb(30, 95, 235), "FAST" },
		{ rgb(215, 35, 45), "STRONG" },
		{ rgb(120, 50, 200), "FLYING" },
		{ rgb(240, 185, 30), "TELEPORT" },
	}
	for i, pc in ipairs(podColors) do
		local x = LX1 + 10 + (i - 1) * 20
		local z = -110
		lib.cylY(lab, "PodBase", x, LY + 0.75, z, 1.5, 9, C.Char, M.Metal)
		lib.cylY(lab, "PodGlass", x, LY + 7.5, z, 12, 7.5, C.Glass, M.Glass, { transparency = 0.6 })
		lib.cylY(lab, "PodFluid", x, LY + 6.5, z, 10, 7, pc[1], M.Neon, { transparency = 0.75, shadow = false })
		lib.cylY(lab, "PodCap", x, LY + 14, z, 1.2, 9, C.Char, M.Metal)
		-- mini alien statue
		block(lab, "AlienBody", x - 0.9, LY + 2, z - 0.6, x + 0.9, LY + 6, z + 0.6, pc[1], M.SmoothPlastic)
		lib.ball(lab, "AlienHead", x, LY + 7.6, z, 3.4, pc[1], M.SmoothPlastic)
		block(lab, "AlienEye", x - 1.3, LY + 7.4, z + 1.2, x - 0.2, LY + 8.1, z + 1.6, C.Dark, M.SmoothPlastic)
		block(lab, "AlienEye", x + 0.2, LY + 7.4, z + 1.2, x + 1.3, LY + 8.1, z + 1.6, C.Dark, M.SmoothPlastic)
		lib.sign(lab, pc[2], V3.new(x, LY + 16, z + 4.6), V3.new(0, 0, 1), 7, 1.4, { bg = rgb(20, 20, 30), color = pc[1] })
	end
	-- experiments (secret mission objectives)
	local experiments = {
		{ 50, -70, "EXPERIMENT 07 — 'GRAVITY PUDDING'. Status: escaped. (It was a pudding. It is still somewhere in the vents.)" },
		{ 120, -70, "EXPERIMENT 13 — hybrid alien cell culture. Note from Dr. K: 'It hums the facility jingle. Constantly.'" },
		{ 85, -60, "EXPERIMENT 21 — mothership beacon core. Do NOT plug it into the lobby hologram again. We all saw what happened." },
	}
	for _, e in ipairs(experiments) do
		block(lab, "ExperimentTable", e[1] - 4, LY, e[2] - 2.5, e[1] + 4, LY + 3.4, e[2] + 2.5, C.White, M.SmoothPlastic)
		I(lab, "SecretExperiment", V3.new(2.4, 2.4, 2.4), CF.new(e[1], LY + 4.8, e[2]), C.Cyan, M.ForceField, { Action = "Inspect", Object = "Experiment", Hold = 1, Text = e[3] }, { shape = lib.Enum.PartType.Ball, shadow = false })
	end
	-- terminals and specimen displays along the walls
	for x = LX1 + 8, LX2 - 8, 16 do
		block(lab, "LabConsole", x - 3, LY, -51, x + 3, LY + 4, -49.5, C.Char, M.SmoothPlastic)
		lib.neon(lab, "LabConsoleScreen", V3.new(5, 2.4, 0.1), CF.new(x, LY + 5.6, -50.2) * CF.Angles(math.rad(-15), 0, 0), x % 32 == 0 and C.Purple or C.Cyan)
	end
	for z = -100, -60, 20 do
		lib.tank(lab, LX1 + 4, LY, z, C.Purple, 3, 8)
		lib.tank(lab, LX2 - 4, LY, z, C.Cyan, 3, 8)
	end
	part(lab, "StatusScreen", V3.new(10, 5, 0.3), CF.lookAt(V3.new(85, LY + 15, -116.5), V3.new(85, LY + 15, -100)), C.Dark, M.SmoothPlastic, {
		tags = { "StatusScreen" },
		attrs = { ScreenTitle = "SUBLEVEL Ø" },
	})
	-- the prize: Plasma Lance prototype case
	lib.cylY(lab, "LanceDais", 85, LY + 0.5, -98, 1, 10, rgb(255, 200, 40), M.Foil)
	block(lab, "LanceCaseGlass", 82, LY + 1, -100, 88, LY + 8, -96, C.Glass, M.Glass, { transparency = 0.6 })
	I(lab, "LanceCase", V3.new(1, 6, 1), CF.new(85, LY + 4, -98) * CF.Angles(0, 0, math.rad(20)), rgb(190, 255, 80), M.Neon, { Action = "Open the case", Object = "Prototype Case", Hold = 2, MissionOnly = true }, { shadow = false })
	lib.sign(lab, "PROTOTYPE • PLASMA LANCE", V3.new(85, LY + 9.5, -95.9), V3.new(0, 0, 1), 12, 1.6, { bg = rgb(30, 20, 50), color = rgb(190, 255, 80) })
	-- secrets & exit lever
	I(lab, "Secret", V3.new(1.6, 1.6, 1.6), CF.new(130, LY + 0.8, -114), C.Green, M.SmoothPlastic, {
		Action = "Hug",
		Object = "Alien Plushie",
		Hold = 0.5,
		SecretId = "alien_plush",
		Text = "A well-loved alien plushie with a name tag: 'Subject 001 (unofficial mascot)'. It's oddly warm.",
	}, { shape = lib.Enum.PartType.Ball })
	I(lab, "SecretValve", V3.new(1, 3, 1), CF.new(78, LY + 1.5, -50.5), C.Red, M.SmoothPlastic, { Action = "Pull lever", Object = "Wall Lever", Hold = 0.6 })
	-- lab lighting (bright enough to read everything)
	for _, p in ipairs({ { 55, -70 }, { 115, -70 }, { 55, -105 }, { 115, -105 } }) do
		lib.light(lib.neon(lab, "LabLamp", V3.new(10, 0.4, 2), CF.new(p[1], LCEIL - 0.3, p[2]), rgb(220, 230, 255)), rgb(220, 230, 255), 34, 1.1)
	end

	return lampCount
end
