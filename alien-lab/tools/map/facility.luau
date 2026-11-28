-- ALIEN LAB facility: bright white/cyan containment complex.
-- Footprint x[-110,110] z[-70,70]. North: Security | Research Labs | Containment.
-- Middle: Main Hall. South: Utility | Lobby | Loading Bay.
local lib = require("./lib")
local V3, CF, C, M, rgb = lib.Vector3, lib.CFrame, lib.C, lib.M, lib.rgb
local block, part = lib.block, lib.part

local FY = 1 -- floor top
local H = 20 -- wall height
local TOP = FY + H
local T = 2 -- wall thickness

local STAFF = "Security,Scientist,Red"

return function(ctx)
	local map = ctx.map
	local root = lib.folder(map, "Facility")
	local shell = lib.folder(root, "Shell")
	local props = lib.folder(root, "Props")
	local doors = ctx.doors
	local I = ctx.interact
	local spawns, zones, markers = ctx.spawns, ctx.zones, ctx.markers

	-- ---------------------------------------------------------------- slab, roof
	block(shell, "Foundation", -112, -2, -72, 112, FY, 72, C.Concrete, M.Concrete, { shadow = false })
	-- floors per zone (slightly different tints, thin overlay slabs)
	local function floor(name, x1, z1, x2, z2, color, material)
		block(shell, name, x1, FY - 0.05, z1, x2, FY + 0.05, z2, color, material or M.SmoothPlastic, { shadow = false })
	end
	floor("HallFloor", -110, -8, 110, 8, rgb(222, 230, 240))
	floor("SecurityFloor", -110, -70, -40, -8, rgb(196, 210, 236))
	floor("LabsFloor", -40, -70, 40, -8, rgb(214, 238, 226))
	floor("ContainFloor", 40, -70, 110, -8, rgb(232, 226, 214))
	floor("UtilityFloor", -110, 8, -50, 70, rgb(186, 190, 198), M.DiamondPlate)
	floor("LobbyFloor", -50, 8, 30, 70, rgb(236, 240, 246), M.Marble)
	floor("LoadingFloor", 30, 8, 110, 70, rgb(190, 194, 200), M.Concrete)
	-- cyan guide stripe down the main hall
	lib.neon(shell, "HallGuide", V3.new(216, 0.12, 0.8), CF.new(0, FY + 0.08, 0), C.Cyan)

	-- ceiling (CastShadow off keeps the interior sunlit and bright)
	block(shell, "Ceiling", -111, TOP, -71, 111, TOP + 1, 71, rgb(232, 236, 242), M.SmoothPlastic, { shadow = false })
	block(shell, "Roof", -113, TOP + 1, -73, 113, TOP + 2, 73, rgb(160, 168, 180), M.Concrete, { shadow = false })
	-- roof details: AC units + vents
	for _, p in ipairs({ { -80, -40 }, { -20, -50 }, { 60, -30 }, { -70, 40 }, { 70, 45 } }) do
		block(shell, "ACUnit", p[1] - 5, TOP + 2, p[2] - 4, p[1] + 5, TOP + 6, p[2] + 4, C.Light, M.Metal)
		lib.cylY(shell, "ACFan", p[1], TOP + 6.1, p[2], 0.3, 6, C.Char, M.Metal)
	end

	-- ---------------------------------------------------------------- outer walls
	-- south facade has the lobby entrance (x=-10) and the loading bay door (x=70)
	lib.wallX(shell, "WallN", -112, 112, -71, FY, H, T, C.White, {}, nil)
	lib.wallX(shell, "WallS", -112, 112, 71, FY, H, T, C.White, { { -10, 16, 14 }, { 70, 22, 16 } }, nil)
	lib.wallZ(shell, "WallW", -70, 70, -111, FY, H, T, C.White, {}, nil)
	lib.wallZ(shell, "WallE", -70, 70, 111, FY, H, T, C.White, {}, nil)
	-- facade trim and the big name sign
	block(shell, "FacadeTrim", -112, TOP - 1.5, 71.2, 112, TOP + 1.5, 72.6, C.Char, M.SmoothPlastic)
	lib.neon(shell, "FacadeGlow", V3.new(224, 0.4, 0.3), CF.new(0, TOP - 1.6, 72.7), C.Cyan)
	lib.sign(shell, "ALIEN LAB", V3.new(-10, FY + 17, 72.6), V3.new(0, 0, 1), 34, 5.5, { bg = rgb(20, 26, 36), color = C.Cyan })
	lib.sign(shell, "LOADING BAY", V3.new(70, FY + 18, 72.6), V3.new(0, 0, 1), 18, 2.6, { bg = C.Yellow, color = C.Dark })

	-- ---------------------------------------------------------------- interior walls
	-- hall north wall (z=-8) with doors to Security (-75), Labs (0), Containment (75)
	lib.wallX(shell, "HallN", -110, 110, -8, FY, H, T, C.White, { { -75, 12, 12 }, { 0, 14, 12 }, { 75, 14, 12 } }, C.Cyan)
	-- hall south wall (z=8): Utility door (-80), open lobby arch (-30..10), Loading door (70)
	lib.wallX(shell, "HallS", -110, 110, 8, FY, H, T, C.White, { { -80, 12, 12 }, { -10, 40, 16 }, { 70, 16, 12 } }, C.Cyan)
	-- north wing dividers
	lib.wallZ(shell, "DivSecLabs", -70, -8, -40, FY, H, T, C.White, {}, C.SecBlue)
	lib.wallZ(shell, "DivLabsCont", -70, -8, 40, FY, H, T, C.White, {}, C.Orange)
	-- south wing dividers
	lib.wallZ(shell, "DivUtilLobby", 8, 70, -50, FY, H, T, C.White, {}, C.Yellow)
	lib.wallZ(shell, "DivLobbyLoad", 8, 70, 30, FY, H, T, C.White, { { 40, 10, 12 } }, C.Cyan)

	-- coloured wainscot bands on the outer walls per zone (inside faces)
	local function bandX(x1, x2, z, color)
		block(shell, "Band", x1, FY, z - 0.4, x2, FY + 4, z + 0.4, color, M.SmoothPlastic)
		block(shell, "BandTrim", x1, FY + 4, z - 0.55, x2, FY + 4.6, z + 0.55, C.Char, M.SmoothPlastic)
	end
	local function bandZ(z1, z2, x, color)
		block(shell, "Band", x - 0.4, FY, z1, x + 0.4, FY + 4, z2, color, M.SmoothPlastic)
		block(shell, "BandTrim", x - 0.55, FY + 4, z1, x + 0.55, FY + 4.6, z2, C.Char, M.SmoothPlastic)
	end
	bandX(-110, -40, -69.8, C.SecBlue)
	bandX(-40, 40, -69.8, C.Teal)
	bandX(40, 110, -69.8, C.Orange)
	bandZ(-70, -8, -109.8, C.SecBlue)
	bandZ(-70, -8, 109.8, C.Orange)
	bandZ(8, 70, -109.8, C.Yellow)
	bandZ(8, 70, 109.8, C.Yellow)

	-- ceiling lamps (a few with real lights; neon strips do the rest)
	for x = -100, 100, 25 do
		lib.ceilingLamp(props, x, TOP - 0.3, 0, 10, x % 50 == 0)
		lib.alarmLight(props, x + 12, TOP - 0.6, -6.5)
	end
	for _, p in ipairs({ { -75, -40 }, { -20, -40 }, { 20, -40 }, { 75, -25 }, { -80, 40 }, { -10, 40 }, { 70, 40 } }) do
		lib.ceilingLamp(props, p[1], TOP - 0.3, p[2], 12, true)
		lib.ceilingLamp(props, p[1], TOP - 0.3, p[2] - 16, 12, false)
		lib.ceilingLamp(props, p[1], TOP - 0.3, p[2] + 16, 12, false)
	end

	-- ceiling pipes along the hall (industrial detail)
	lib.pipe(props, "HallPipe", V3.new(-108, TOP - 2, -5.5), V3.new(108, TOP - 2, -5.5), 1.6, C.White)
	lib.pipe(props, "HallPipe", V3.new(-108, TOP - 3.2, -3.5), V3.new(108, TOP - 3.2, -3.5), 1.0, C.Cyan)
	lib.pipe(props, "HallPipe", V3.new(-108, TOP - 2, 5.5), V3.new(108, TOP - 2, 5.5), 1.2, C.Yellow)
	for x = -100, 100, 20 do
		block(props, "PipeClamp", x - 0.3, TOP - 3.6, -6.6, x + 0.3, TOP, -2.6, C.Char, M.Metal)
	end

	-- ---------------------------------------------------------------- doors
	lib.door(doors, "SecurityDoor", V3.new(-75, FY, -8), true, 10, 11, { Access = STAFF, Auto = true, Keycard = true, StripeColor = C.SecBlue }, "double")
	lib.door(doors, "LabsDoor", V3.new(0, FY, -8), true, 12, 11, { Access = STAFF, Auto = true, Keycard = true, StripeColor = C.Teal }, "double")
	lib.door(doors, "ContainmentDoor", V3.new(75, FY, -8), true, 12, 11, { Access = STAFF, Auto = true, Keycard = true, Breakable = true, StripeColor = C.Orange }, "double", rgb(240, 225, 205))
	lib.door(doors, "UtilityDoor", V3.new(-80, FY, 8), true, 10, 11, { Access = STAFF, Auto = true, Keycard = true, Breakable = true, StripeColor = C.Yellow }, "double")
	lib.door(doors, "LoadingInnerDoor", V3.new(70, FY, 8), true, 14, 11, { Access = STAFF, Auto = true, Keycard = true, Breakable = true, StripeColor = C.Yellow }, "double")
	lib.door(doors, "LobbyFrontDoor", V3.new(-10, FY, 71), true, 14, 13, { Access = STAFF, Auto = true, Radius = 11, StripeColor = C.Cyan }, "double", C.Glass)
	lib.door(doors, "LoadingBayDoor", V3.new(70, FY, 71), true, 20, 15, { Access = STAFF, Auto = true, Keycard = true, Breakable = true, Radius = 12, StripeColor = C.Yellow }, "lift", rgb(200, 205, 212))
	lib.door(doors, "LobbyLoadingSide", V3.new(30, FY, 40), false, 8, 11, { Access = STAFF, Auto = true, Keycard = true, StripeColor = C.Cyan }, "double")

	-- door signs
	lib.sign(props, "SECURITY", V3.new(-75, FY + 14, -6.9), V3.new(0, 0, 1), 14, 2.4, { bg = C.SecBlue })
	lib.sign(props, "RESEARCH LABS", V3.new(0, FY + 14, -6.9), V3.new(0, 0, 1), 16, 2.4, { bg = C.Teal })
	lib.sign(props, "CONTAINMENT", V3.new(75, FY + 14, -6.9), V3.new(0, 0, 1), 16, 2.4, { bg = C.Orange })
	lib.sign(props, "UTILITY", V3.new(-80, FY + 14, 6.9), V3.new(0, 0, -1), 12, 2.4, { bg = C.Yellow, color = C.Dark })
	lib.sign(props, "LOADING BAY", V3.new(70, FY + 14, 6.9), V3.new(0, 0, -1), 14, 2.4, { bg = C.Yellow, color = C.Dark })
	lib.sign(props, "LOBBY", V3.new(-10, FY + 18, 6.9), V3.new(0, 0, -1), 12, 2.2, { bg = C.Cyan })
	lib.sign(props, "SECTOR 7 • MAIN HALL", V3.new(-109.9, FY + 12, 0), V3.new(1, 0, 0), 14, 2.4, { bg = C.Dark, color = C.Cyan })

	-- ================================================================ CONTAINMENT WING
	local cont = lib.folder(root, "Containment")
	-- cells: 5 along the north wall, x 40..110, z -70..-52
	for i = 1, 5 do
		local x1 = 40 + (i - 1) * 14
		local cx = x1 + 7
		if i > 1 then
			block(cont, "CellWall", x1 - 0.6, FY, -70, x1 + 0.6, TOP, -52, C.White, M.SmoothPlastic)
			block(cont, "CellWallBand", x1 - 0.75, FY, -70, x1 + 0.75, FY + 4, -52, C.Orange, M.SmoothPlastic)
		end
		-- bars (Teleport aliens can blink through these)
		for _, bx in ipairs({ x1 + 0.8, x1 + 1.8, x1 + 2.8, x1 + 3.8, x1 + 10.2, x1 + 11.2, x1 + 12.2, x1 + 13.2 }) do
			lib.cylY(cont, "Bars", bx, FY + 6, -52, 12, 0.45, C.Light, M.Metal, { tags = { "BlinkThrough" } })
		end
		block(cont, "CellHeader", x1, FY + 12, -52.6, x1 + 14, TOP, -51.4, C.White, M.SmoothPlastic)
		block(cont, "CellHeaderStripe", x1, FY + 12, -51.3, x1 + 14, FY + 12.6, -51.2, C.Orange, M.SmoothPlastic)
		lib.door(doors, "CellDoor" .. i, V3.new(cx, FY, -52), true, 5.4, 11.5, {
			Access = "Security,Scientist",
			Cell = true,
			Keycard = true,
			Breakable = true,
			StripeColor = C.Orange,
		}, "slide", C.Glass)
		lib.sign(cont, ("CELL %d"):format(i), V3.new(cx, FY + 13.4, -51.0), V3.new(0, 0, 1), 6, 1.4, { bg = C.Dark, color = C.Orange })
		-- furniture: bed + bench + loose vent
		block(cont, "Bed", x1 + 1.5, FY, -69, x1 + 5.5, FY + 2, -61, C.White, M.SmoothPlastic)
		block(cont, "Blanket", x1 + 1.4, FY + 2, -66, x1 + 5.6, FY + 2.4, -61, C.Orange, M.Fabric)
		block(cont, "Pillow", x1 + 2, FY + 2, -68.6, x1 + 5, FY + 2.8, -67, C.White, M.Fabric)
		block(cont, "Bench", x1 + 9, FY, -69, x1 + 13, FY + 2.2, -66, C.Light, M.SmoothPlastic)
		I(cont, "Vent", V3.new(4, 3, 0.6), CF.new(cx + 3.5, FY + 3, -69.6), C.Concrete, M.DiamondPlate, {
			Action = "Pry open & crawl",
			Object = "Loose Vent",
			Hold = 4.5,
			Link = "VentExit",
			Teams = "LabRat,Security",
		})
		lib.block(cont, "VentFrame", cx + 1.3, FY + 1.3, -70, cx + 5.7, FY + 4.7, -69.8, C.Char, M.SmoothPlastic)
		lib.spawnPad(spawns, "LabRat", cx - 2, FY, -60)
		lib.light(lib.neon(cont, "CellLamp", V3.new(5, 0.3, 1), CF.new(cx, TOP - 0.3, -61), rgb(255, 240, 220)), rgb(255, 235, 210), 16, 0.7)
	end
	lib.sign(cont, "SUBJECT HOLDING", V3.new(75, FY + 16, -40.9), V3.new(0, 0, -1), 20, 2.6, { bg = C.Orange })
	-- cell block gate wall (z=-40) with the gate at x=75
	lib.wallX(cont, "CellBlockWall", 40, 110, -40, FY, H, T, C.White, { { 75, 10, 12 } }, C.Orange)
	lib.door(doors, "CellBlockGate", V3.new(75, FY, -40), true, 10, 11, { Access = STAFF, Auto = true, Keycard = true, Breakable = true, StripeColor = C.Orange }, "double", rgb(240, 225, 205))
	lib.hazard(cont, 70, -38.5, 80, -36.5, FY + 0.05)
	lib.zone(zones, "CellBlock", 40, -5, -70, 110, 30, -40)
	lib.marker(markers, "CellBlockExit", 75, FY + 1, -26)
	lib.camera(cont, 108, TOP - 1, -45, -60)
	lib.camera(cont, 42, TOP - 1, -45, 60)

	-- containment chambers south of the cell block (z -40..-8), walkway x 68..82
	-- Chamber A: sealed specimen holding behind observation glass
	block(cont, "ChamberAWall", 66.5, FY, -40, 67.5, FY + 3, -8, C.Char, M.SmoothPlastic)
	block(cont, "ObservationGlassA", 66.6, FY + 3, -39, 67.4, TOP - 2, -9, C.Glass, M.Glass, { transparency = 0.55 })
	block(cont, "ChamberAFloor", 40, FY + 0.06, -40, 66.5, FY + 0.2, -8, rgb(30, 40, 55), M.SmoothPlastic, { shadow = false })
	lib.neon(cont, "ChamberARing", V3.new(14, 0.2, 14), CF.new(53, FY + 0.25, -24) * CF.Angles(0, math.rad(45), 0), C.Green)
	lib.tank(cont, 46, FY, -34, C.Green, 4, 9)
	lib.tank(cont, 46, FY, -14, C.Green, 4, 9)
	lib.tank(cont, 60, FY, -34, rgb(60, 210, 255), 4, 9)
	lib.tank(cont, 60, FY, -14, rgb(255, 90, 60), 4, 9)
	-- giant specimen statue (green alien) in the middle of chamber A
	local s = lib.folder(cont, "SpecimenStatue")
	lib.cylY(s, "Plinth", 53, FY + 1, -24, 2, 8, C.Char, M.Metal)
	block(s, "Body", 51.5, FY + 2, -25, 54.5, FY + 8, -23, C.Green, M.SmoothPlastic)
	lib.ball(s, "Head", 53, FY + 10.5, -24, 5.4, C.Green, M.SmoothPlastic)
	block(s, "EyeL", 51.4, FY + 10.2, -26.8, 52.8, FY + 11.1, -26.2, C.Dark, M.SmoothPlastic)
	block(s, "EyeR", 53.2, FY + 10.2, -26.8, 54.6, FY + 11.1, -26.2, C.Dark, M.SmoothPlastic)
	lib.sign(cont, "SPECIMEN A-1 • DO NOT TAP THE GLASS", V3.new(67.6, FY + 15, -24), V3.new(1, 0, 0), 18, 2, { bg = C.Dark, color = C.Green })

	-- Mutation chamber (enterable)
	block(cont, "ChamberBWall", 82.5, FY, -40, 83.5, FY + 3, -30, C.Char, M.SmoothPlastic)
	block(cont, "ChamberBWall", 82.5, FY, -18, 83.5, FY + 3, -8, C.Char, M.SmoothPlastic)
	block(cont, "ObservationGlassB", 82.6, FY + 3, -39, 83.4, TOP - 2, -31, C.Glass, M.Glass, { transparency = 0.55 })
	block(cont, "ObservationGlassB", 82.6, FY + 3, -17, 83.4, TOP - 2, -9, C.Glass, M.Glass, { transparency = 0.55 })
	block(cont, "ChamberBHeader", 82.5, FY + 12, -30, 83.5, TOP, -18, C.White, M.SmoothPlastic)
	lib.door(doors, "MutationDoor", V3.new(83, FY, -24), false, 10, 11, { Access = "All", Auto = true, StripeColor = C.Purple }, "double", C.Glass)
	lib.cylY(cont, "MutationPodBase", 97, FY + 0.5, -24, 1, 9, C.Char, M.Metal)
	lib.neon(cont, "MutationPodGlow", V3.new(8, 0.2, 8), CF.new(97, FY + 1.1, -24) * CF.Angles(0, math.rad(45), 0), C.Purple)
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		lib.cylY(cont, "PodPillar", 97 + math.cos(a) * 4.6, FY + 7, -24 + math.sin(a) * 4.6, 12, 0.8, C.Light, M.Metal)
	end
	lib.cylY(cont, "PodCap", 97, FY + 13.5, -24, 1, 10, C.Char, M.Metal)
	lib.neon(cont, "PodCapGlow", V3.new(9, 0.2, 9), CF.new(97, FY + 12.9, -24) * CF.Angles(0, math.rad(45), 0), C.Purple)
	lib.zone(zones, "MutationPod", 92, FY - 1, -29, 102, FY + 9, -19)
	I(cont, "MutationConsole", V3.new(3, 4, 2), CF.new(90, FY + 2, -34) * CF.Angles(0, math.rad(-30), 0), C.Char, M.SmoothPlastic, {
		Action = "Inject Mutation",
		Object = "Mutation Console",
		Hold = 1.2,
		Teams = "Scientist",
	})
	lib.neon(cont, "ConsoleScreen", V3.new(2.6, 1.6, 0.1), CF.new(90, FY + 4.3, -34) * CF.Angles(0, math.rad(-30), 0) * CF.new(0, 0, -1.05), C.Purple)
	lib.sign(cont, "MUTATION CHAMBER", V3.new(83.6, FY + 14, -24), V3.new(-1, 0, 0), 14, 2.2, { bg = C.Purple })
	lib.tank(cont, 106, FY, -36, C.Purple, 3, 7)
	lib.tank(cont, 106, FY, -12, C.Purple, 3, 7)
	I(cont, "Scanner", V3.new(2.6, 6, 2.6), CF.new(104, FY + 3, -24), C.White, M.SmoothPlastic, { Action = "Calibrate", Object = "Bio-Scanner", Hold = 2, Teams = "Scientist", MissionOnly = true })
	lib.neon(cont, "ScannerRing", V3.new(2.8, 0.3, 2.8), CF.new(104, FY + 5, -24), C.Cyan)
	lib.marker(ctx.keycards, "KC_CellBlock", 108, FY + 0.6, -44)

	-- walkway details: alarm panel, patrol, status screen
	I(cont, "AlarmPanel", V3.new(3, 3.5, 0.8), CF.new(69, FY + 4, -39.4) * CF.Angles(0, 0, 0), C.Red, M.SmoothPlastic, {
		Action = "Reset Alarm",
		Object = "Containment Alarm",
		Hold = 1.5,
		Teams = "Security",
	})
	part(cont, "StatusScreen", V3.new(8, 4.5, 0.3), CF.lookAt(V3.new(75, FY + 13, -9.4), V3.new(75, FY + 13, 0)), C.Dark, M.SmoothPlastic, {
		tags = { "StatusScreen" },
		attrs = { ScreenTitle = "CONTAINMENT" },
	})
	lib.hazard(cont, 68, -12, 82, -10, FY + 0.05)
	lib.alarmLight(cont, 68, TOP - 1, -20)
	lib.alarmLight(cont, 82, TOP - 1, -30)

	-- ================================================================ RESEARCH LABS
	local labs = lib.folder(root, "Labs")
	-- glass partition between Lab A (west) and Lab B (east)
	block(labs, "LabPartitionBase", -0.5, FY, -70, 0.5, FY + 3, -32, C.Char, M.SmoothPlastic)
	block(labs, "LabPartitionGlass", -0.4, FY + 3, -70, 0.4, TOP - 3, -32, C.Glass, M.Glass, { transparency = 0.6 })
	lib.sign(labs, "LAB A • ANALYSIS", V3.new(-20, FY + 16, -69.5), V3.new(0, 0, 1), 18, 2.4, { bg = C.Teal })
	lib.sign(labs, "LAB B • SPECIMENS", V3.new(20, FY + 16, -69.5), V3.new(0, 0, 1), 18, 2.4, { bg = C.Teal })
	-- Lab A
	for i, x in ipairs({ -32, -20, -8 }) do
		lib.desk(labs, x, FY, -64, 180, true)
		lib.chair(labs, x, FY, -60, 0, C.Teal)
		local _ = i
	end
	I(labs, "AnalysisTerminal", V3.new(3, 5, 2), CF.new(-36, FY + 2.5, -45), C.Char, M.SmoothPlastic, { Action = "Log results", Object = "Analysis Terminal", Hold = 1.5, Teams = "Scientist" })
	lib.neon(labs, "TerminalGlow", V3.new(2.6, 2, 0.1), CF.new(-36, FY + 4, -46.05), C.Green)
	I(labs, "AnalysisTerminal", V3.new(3, 5, 2), CF.new(-36, FY + 2.5, -30), C.Char, M.SmoothPlastic, { Action = "Log results", Object = "Analysis Terminal", Hold = 1.5, Teams = "Scientist" })
	lib.neon(labs, "TerminalGlow", V3.new(2.6, 2, 0.1), CF.new(-36, FY + 4, -31.05), C.Green)
	I(labs, "Scanner", V3.new(2.6, 6, 2.6), CF.new(-20, FY + 3, -48), C.White, M.SmoothPlastic, { Action = "Calibrate", Object = "Bio-Scanner", Hold = 2, Teams = "Scientist", MissionOnly = true })
	lib.neon(labs, "ScannerRing", V3.new(2.8, 0.3, 2.8), CF.new(-20, FY + 5, -48), C.Cyan)
	block(labs, "Whiteboard", -30, FY + 5, -69.6, -14, FY + 12, -69.3, rgb(250, 250, 250), M.SmoothPlastic)
	lib.plant(labs, -37, FY, -67)
	lib.plant(labs, -3, FY, -67)
	part(labs, "StatusScreen", V3.new(8, 4.5, 0.3), CF.lookAt(V3.new(-20, FY + 13, -9.4), V3.new(-20, FY + 13, 0)), C.Dark, M.SmoothPlastic, {
		tags = { "StatusScreen" },
		attrs = { ScreenTitle = "RESEARCH" },
	})
	-- Lab B
	I(labs, "SampleCrate", V3.new(4, 3, 3), CF.new(36, FY + 1.5, -64), C.White, M.SmoothPlastic, { Action = "Take sample", Object = "Specimen Crate", Hold = 1, Teams = "Scientist" })
	lib.neon(labs, "CrateStripe", V3.new(4.05, 0.4, 3.05), CF.new(36, FY + 2.4, -64), C.Green)
	I(labs, "SampleCrate", V3.new(4, 3, 3), CF.new(30, FY + 1.5, -66), C.White, M.SmoothPlastic, { Action = "Take sample", Object = "Specimen Crate", Hold = 1, Teams = "Scientist" })
	lib.neon(labs, "CrateStripe", V3.new(4.05, 0.4, 3.05), CF.new(30, FY + 2.4, -66), C.Green)
	for _, p in ipairs({ { 8, -60 }, { 8, -44 } }) do
		local c = lib.cylY(labs, "Centrifuge", p[1], FY + 1.4, p[2], 2.8, 4, C.White, M.SmoothPlastic, {
			tags = { "Interactable" },
			attrs = { Group = "Centrifuge", Uid = lib.uid("Centrifuge"), Action = "Spin sample", Object = "Centrifuge", Hold = 2.5, Teams = "Scientist" },
		})
		local _ = c
		lib.neon(labs, "CentrifugeRing", V3.new(4.1, 0.3, 4.1), CF.new(p[1], FY + 2.6, p[2]), C.Cyan)
	end
	for _, p in ipairs({ { 22, -45 }, { 30, -45 } }) do
		lib.tank(labs, p[1], FY, p[2], C.Slime, 3.4, 6)
		I(labs, "MutagenVat", V3.new(3.6, 1.2, 3.6), CF.new(p[1], FY + 9, p[2]), C.Char, M.Metal, { Action = "Synthesise mutagen", Object = "Mutagen Vat", Hold = 3, Teams = "Scientist", MissionOnly = true })
	end
	I(labs, "Scanner", V3.new(2.6, 6, 2.6), CF.new(20, FY + 3, -30), C.White, M.SmoothPlastic, { Action = "Calibrate", Object = "Bio-Scanner", Hold = 2, Teams = "Scientist", MissionOnly = true })
	lib.neon(labs, "ScannerRing", V3.new(2.8, 0.3, 2.8), CF.new(20, FY + 5, -30), C.Cyan)
	I(labs, "CargoDrop", V3.new(6, 0.4, 6), CF.new(32, FY + 0.2, -16), C.Yellow, M.SmoothPlastic, { Action = "Deliver cargo", Object = "Cargo Drop", Hold = 1, Teams = "Scientist", MissionOnly = true })
	lib.sign(labs, "CARGO DROP", V3.new(32, FY + 6, -9.5), V3.new(0, 0, -1), 8, 1.6, { bg = C.Yellow, color = C.Dark })
	lib.shelf(labs, 37, FY, -30, 90, 10)
	lib.desk(labs, 20, FY, -64, 180, true)
	lib.spawnPad(spawns, "Scientist", -20, FY, -24)
	lib.spawnPad(spawns, "Scientist", -28, FY, -20)
	lib.spawnPad(spawns, "Scientist", -12, FY, -20)
	lib.camera(labs, 38, TOP - 1, -10, -140)

	-- ================================================================ SECURITY WING
	local sec = lib.folder(root, "Security")
	lib.wallX(sec, "SecInner", -110, -40, -40, FY, H, T, C.White, { { -92, 10, 12 }, { -58, 10, 12 } }, C.SecBlue)
	lib.wallZ(sec, "OfficeArmory", -70, -40, -75, FY, H, T, C.White, { { -55, 8, 12 } }, C.SecBlue)
	lib.sign(sec, "SECURITY OFFICE", V3.new(-92, FY + 16, -69.5), V3.new(0, 0, 1), 18, 2.4, { bg = C.SecBlue })
	lib.sign(sec, "ARMORY", V3.new(-58, FY + 16, -69.5), V3.new(0, 0, 1), 12, 2.4, { bg = C.SecBlue })
	lib.sign(sec, "FIRING RANGE", V3.new(-75, FY + 16, -38.9), V3.new(0, 0, 1), 16, 2.4, { bg = C.SecBlue })
	-- office
	lib.desk(sec, -100, FY, -60, 90, true)
	lib.desk(sec, -88, FY, -62, 180, true)
	lib.chair(sec, -96, FY, -60, -90, C.SecBlue)
	block(sec, "MonitorWall", -108, FY + 4, -68, -80, FY + 12, -67.4, C.Dark, M.SmoothPlastic)
	for i = 0, 5 do
		local x = -105 + (i % 3) * 8.5
		local y = FY + 6 + math.floor(i / 3) * 3.8
		lib.neon(sec, "CamFeed", V3.new(7, 3, 0.1), CF.new(x + 1.2, y, -67.3), i % 2 == 0 and C.Cyan or rgb(120, 200, 255))
	end
	I(sec, "ArchiveTerminal", V3.new(3, 5, 2), CF.new(-80, FY + 2.5, -66), C.Char, M.SmoothPlastic, { Action = "Upload drive", Object = "Archive Terminal", Hold = 2, Teams = "Security", MissionOnly = true })
	lib.neon(sec, "ArchiveGlow", V3.new(2.6, 2, 0.1), CF.new(-80, FY + 4, -64.95), C.Cyan)
	I(sec, "PatrolPanel", V3.new(2, 3, 0.6), CF.new(-108.6, FY + 4, -50) * CF.Angles(0, math.rad(90), 0), C.SecBlue, M.SmoothPlastic, { Action = "Check in", Object = "Patrol Panel", Hold = 1, Teams = "Security", MissionOnly = true })
	lib.spawnPad(spawns, "Security", -95, FY, -50)
	lib.spawnPad(spawns, "Security", -88, FY, -46)
	lib.spawnPad(spawns, "Security", -102, FY, -46)
	-- armory: racks + glowing pedestals (earned gear showcase)
	for i = 0, 2 do
		local z = -66 + i * 8
		I(sec, "ArmoryRack", V3.new(1, 7, 6), CF.new(-41.5, FY + 3.5, z), C.Char, M.DiamondPlate, { Action = "Open armory", Object = "Weapon Rack", Hold = 0, Teams = "Security,Red" })
		for k = -1, 1 do
			lib.neon(sec, "RackLight", V3.new(0.2, 0.3, 4.6), CF.new(-42.1, FY + 2 + (k + 1) * 2, z), C.Cyan)
		end
	end
	for i, col in ipairs({ C.Cyan, C.Purple, C.Yellow }) do
		local x = -70 + (i - 1) * 9
		lib.cylY(sec, "Pedestal", x, FY + 1, -52, 2, 4, C.Char, M.Metal)
		local glow = lib.cylY(sec, "PedestalGlow", x, FY + 2.1, -52, 0.2, 4.2, col, M.Neon, { shadow = false })
		lib.light(glow, col, 10, 1)
		block(sec, "DisplayGear", x - 0.3, FY + 3, -53.6, x + 0.3, FY + 4, -50.4, C.White, M.SmoothPlastic)
	end
	lib.sign(sec, "EARNED GEAR • COMPLETE MISSIONS TO UNLOCK", V3.new(-61, FY + 9, -69.5), V3.new(0, 0, 1), 26, 2, { bg = C.Dark, color = C.Yellow })
	-- firing range (z -40..-8): lanes face west
	local range = lib.folder(ctx.ranges, "FacilityRange")
	for lane = 0, 4 do
		local z = -36 + lane * 6
		block(sec, "LaneDivider", -104, FY, z - 3.1, -60, FY + 3, z - 2.9, C.Light, M.SmoothPlastic)
		lib.marker(range, "Spot", -103, FY + 4, z, nil).Name = "Spot"
		block(sec, "TargetStand", -104, FY, z - 0.2, -103.6, FY + 2.6, z + 0.2, C.Char, M.SmoothPlastic)
	end
	block(sec, "RangeBackstop", -110, FY, -40, -106, TOP, -8, rgb(120, 90, 70), M.WoodPlanks)
	block(sec, "ShootingCounter", -60, FY, -38, -57, FY + 3.4, -14, C.SecBlue, M.SmoothPlastic)
	I(sec, "RangeConsole", V3.new(2.4, 4, 2), CF.new(-54, FY + 2, -36), C.Char, M.SmoothPlastic, {
		Action = "Start drill",
		Object = "Range Console",
		Hold = 0.5,
		Teams = "Security,Red",
		RangeName = "FacilityRange",
	})
	lib.hazard(sec, -60, -38, -58, -14, FY + 0.06)

	-- ================================================================ UTILITY / POWER
	local util = lib.folder(root, "Utility")
	lib.sign(util, "UTILITY & POWER", V3.new(-80, FY + 16, 69.5), V3.new(0, 0, -1), 18, 2.4, { bg = C.Yellow, color = C.Dark })
	-- breakers on the west wall
	for i, z in ipairs({ 20, 30, 40 }) do
		block(util, "BreakerBox", -110, FY + 3, z - 2.5, -108.5, FY + 9, z + 2.5, C.Char, M.SmoothPlastic)
		I(util, "Breaker", V3.new(0.8, 2.4, 1.2), CF.new(-108.1, FY + 6, z), C.Red, M.SmoothPlastic, { Action = "Switch on", Object = ("Breaker %d"):format(i), Hold = 1.2 })
		lib.neon(util, "BreakerLed", V3.new(0.1, 0.5, 0.5), CF.new(-108.4, FY + 8.3, z), C.Green)
	end
	lib.sign(util, "SECTOR C BREAKERS", V3.new(-109.5, FY + 11, 30), V3.new(1, 0, 0), 14, 1.8, { bg = C.Yellow, color = C.Dark })
	-- generator
	block(util, "Generator", -74, FY, 50, -58, FY + 8, 62, C.Yellow, M.SmoothPlastic)
	block(util, "GeneratorTrim", -74.2, FY, 50, -57.8, FY + 1.4, 62, C.Char, M.SmoothPlastic)
	lib.cylY(util, "GenExhaust", -70, FY + 11, 58, 6, 2, C.Concrete, M.Metal)
	lib.neon(util, "GenLight", V3.new(4, 1, 0.2), CF.new(-66, FY + 6, 49.9), C.Green)
	-- big pipes
	lib.pipe(util, "UtilPipe", V3.new(-108, FY + 14, 12), V3.new(-52, FY + 14, 12), 2.4, C.White)
	lib.pipe(util, "UtilPipe", V3.new(-56, FY + 14, 12), V3.new(-56, FY + 14, 48), 2.4, C.White)
	lib.pipe(util, "UtilPipe", V3.new(-56, FY + 1, 48), V3.new(-56, FY + 14, 48), 2.4, C.White)
	lib.pipe(util, "UtilPipeRed", V3.new(-104, FY + 17, 14), V3.new(-104, FY + 17, 66), 1.4, C.Red)
	lib.shelf(util, -96, FY, 66, 0, 10)
	lib.shelf(util, -84, FY, 66, 0, 10)
	lib.barrel(util, -60, FY, 20)
	lib.barrel(util, -63, FY, 22, C.Blue)
	lib.crate(util, -96, FY, 14, 4)
	-- sewer hatch (to sewer hub A)
	lib.cylY(util, "HatchRim", -80, FY + 0.15, 30, 0.3, 7, C.Char, M.Metal)
	I(util, "Hatch", V3.new(5, 0.4, 5), CF.new(-80, FY + 0.3, 30), C.Concrete, M.DiamondPlate, { Action = "Climb down", Object = "Sewer Hatch", Hold = 0.8, Link = "SewerHubArrive" })
	lib.sign(util, "SEWER ACCESS ↓", V3.new(-80, FY + 6, 33), V3.new(0, 0, -1), 9, 1.6, { bg = C.Teal })
	lib.marker(markers, "UtilityHatchArrive", -84, FY + 1, 26)
	lib.marker(markers, "VentExit", -100, FY + 1, 34)
	block(util, "VentExitGrate", -103, FY + 1, 39.6, -97, FY + 5, 40, C.Concrete, M.DiamondPlate)
	I(util, "Vent", V3.new(5, 3.5, 0.6), CF.new(-100, FY + 3, 40.2), C.Concrete, M.DiamondPlate, {
		Action = "Crawl back in",
		Object = "Maintenance Vent",
		Hold = 2,
		Link = "VentBackArrive",
		Teams = "LabRat,Security",
	})
	lib.marker(markers, "VentBackArrive", 47, FY + 1, -56)
	lib.sign(util, "VENT CRAWLSPACE", V3.new(-100, FY + 7, 39.6), V3.new(0, 0, -1), 10, 1.4, { bg = C.Dark, color = C.Yellow })
	-- keycard spawn points (also in loading bay & sewer)
	lib.marker(ctx.keycards, "KC_Utility", -92, FY + 2.2, 66)
	lib.marker(ctx.keycards, "KC_Shelf", -84, FY + 4.8, 66)
	-- Sector C vault (opens when all breakers are on)
	lib.wallX(util, "VaultWall", -110, -78, 50, FY, H, T, C.White, { { -94, 10, 12 } }, C.Yellow)
	lib.wallZ(util, "VaultSide", 50, 70, -78, FY, H, T, C.White, {}, C.Yellow)
	lib.door(doors, "VaultDoor", V3.new(-94, FY, 50), true, 10, 11, { Access = "", Auto = false, StripeColor = C.Yellow }, "lift", rgb(150, 155, 165))
	lib.sign(util, "SECTOR C VAULT", V3.new(-94, FY + 14, 48.9), V3.new(0, 0, -1), 14, 2.2, { bg = C.Yellow, color = C.Dark })
	I(util, "CargoCrate", V3.new(4, 4, 4), CF.new(-100, FY + 2, 62), C.Teal, M.SmoothPlastic, { Action = "Take cargo", Object = "Research Cargo", Hold = 1.5, MissionOnly = true })
	lib.neon(util, "CargoStripe", V3.new(4.05, 0.5, 4.05), CF.new(-100, FY + 3, 62), C.Cyan)
	I(util, "Secret", V3.new(1.2, 1.2, 1.2), CF.new(-108, FY + 0.6, 68), C.Yellow, M.Neon, {
		Action = "Inspect",
		Object = "Golden Fuse",
		Hold = 0.6,
		SecretId = "golden_fuse",
		Text = "A golden fuse labelled 'DO NOT USE — ALIEN VOLTAGE'. You pocket it for science.",
	}, { shape = lib.Enum.PartType.Ball })
	I(util, "PatrolPanel", V3.new(2, 3, 0.6), CF.new(-51.4, FY + 4, 25) * CF.Angles(0, math.rad(90), 0), C.SecBlue, M.SmoothPlastic, { Action = "Check in", Object = "Patrol Panel", Hold = 1, Teams = "Security", MissionOnly = true })

	-- ================================================================ LOBBY
	local lobby = lib.folder(root, "Lobby")
	-- reception desk
	block(lobby, "Reception", -24, FY, 30, 4, FY + 4, 34, C.White, M.SmoothPlastic)
	block(lobby, "ReceptionTop", -24.5, FY + 4, 29.5, 4.5, FY + 4.6, 34.5, C.Cyan, M.SmoothPlastic)
	lib.neon(lobby, "ReceptionGlow", V3.new(28, 0.4, 0.2), CF.new(-10, FY + 2, 29.4), C.Cyan)
	lib.sign(lobby, "WELCOME TO ALIEN LAB", V3.new(-10, FY + 16, 9.2), V3.new(0, 0, 1), 26, 3, { bg = rgb(20, 26, 36), color = C.Cyan })
	-- centrepiece: hologram planet + alien statue
	lib.cylY(lobby, "HoloBase", -10, FY + 0.6, 50, 1.2, 12, C.Char, M.Metal)
	lib.neon(lobby, "HoloRing", V3.new(11, 0.2, 11), CF.new(-10, FY + 1.3, 50) * CF.Angles(0, math.rad(45), 0), C.Cyan)
	local holo = lib.ball(lobby, "HoloPlanet", -10, FY + 9, 50, 7, C.Cyan, M.ForceField, { shadow = false, attrs = { Spin = true } })
	lib.light(holo, C.Cyan, 20, 0.8)
	-- MISSIONS board (wall-mounted 3D panel on the west lobby wall, facing east)
	local boardPos = V3.new(-48.6, FY + 9, 38)
	block(lobby, "MissionBoardFrame", -49, FY + 2.5, 27, -48.2, FY + 15.5, 49, C.Dark, M.SmoothPlastic)
	lib.neon(lobby, "MissionBoardGlow", V3.new(0.2, 13.4, 22.4), CF.new(-48.15, FY + 9, 38), C.Cyan)
	part(lobby, "MissionBoardScreen", V3.new(20, 12, 0.3), CF.lookAt(boardPos + V3.new(0.45, 0, 0), boardPos + V3.new(5, 0, 0)), rgb(20, 24, 32), M.SmoothPlastic, {
		tags = { "MissionBoardScreen" },
	})
	I(lobby, "MissionBoard", V3.new(2, 1, 20), CF.new(-47.6, FY + 2, 38), C.Cyan, M.SmoothPlastic, { Action = "Open missions", Object = "MISSIONS Board", Hold = 0, Reach = 14 })
	-- kiosks
	local function kiosk(group, x, z, color, label, action)
		block(lobby, "KioskBase", x - 2, FY, z - 1.5, x + 2, FY + 4.5, z + 1.5, C.Char, M.SmoothPlastic)
		I(lobby, group, V3.new(3.6, 2.6, 0.4), CF.lookAt(V3.new(x, FY + 6, z), V3.new(x, FY + 6, z + 5)), color, M.Neon, { Action = action, Object = label, Hold = 0 }, { shadow = false })
		lib.sign(lobby, label, V3.new(x, FY + 8.4, z + 0.3), V3.new(0, 0, 1), 5, 1.2, { bg = color, color = C.Dark })
	end
	kiosk("TeamKiosk", 14, 20, C.Orange, "TEAMS", "Choose team")
	kiosk("ShopKiosk", 22, 20, C.Yellow, "SHOP", "Open shop")
	kiosk("IndexTerminal", -40, 20, C.Purple, "INDEX", "Open index")
	-- warp pad to the lab district
	lib.cylY(lobby, "WarpPad", 18, FY + 0.4, 58, 0.8, 9, C.Char, M.Metal)
	I(lobby, "Warp", V3.new(7, 0.3, 7), CF.new(18, FY + 0.9, 58), C.Green, M.Neon, { Action = "Warp to Lab District", Object = "Warp Pad", Hold = 0.6, Link = "DistrictArrive" }, { shadow = false })
	lib.sign(lobby, "LAB DISTRICT WARP", V3.new(18, FY + 9, 63), V3.new(0, 0, -1), 12, 1.8, { bg = C.Green, color = C.Dark })
	lib.marker(markers, "LobbyWarpArrive", 10, FY + 1, 58)
	-- easter egg: the button
	lib.cylY(lobby, "ButtonStand", 26, FY + 2, 66, 4, 1.6, C.Char, M.SmoothPlastic)
	I(lobby, "DoNotPress", V3.new(1.2, 0.6, 1.2), CF.new(26, FY + 4.3, 66), C.Red, M.Neon, { Action = "Press", Object = "DO NOT PRESS", Hold = 0 }, { shape = lib.Enum.PartType.Ball })
	lib.sign(lobby, "DO NOT PRESS", V3.new(26, FY + 6.2, 66.9), V3.new(0, 0, -1), 4, 0.9, { bg = C.Red })
	-- benches, plants, lobby spawn
	lib.bench(lobby, -30, FY, 60, 0, C.Cyan)
	lib.bench(lobby, 8, FY, 44, 90, C.Cyan)
	lib.plant(lobby, -46, FY, 66, 1.2)
	lib.plant(lobby, 26, FY, 12, 1.2)
	lib.plant(lobby, -46, FY, 12, 1.2)
	local sl = part(lobby, "LobbySpawn", V3.new(8, 1, 8), CF.new(-10, FY + 0.5, 62), C.Cyan, M.SmoothPlastic, { class = "SpawnLocation" })
	sl.Neutral = true
	sl.Duration = 0
	lib.spawnPad(spawns, "Lobby", -10, FY, 60)
	lib.spawnPad(spawns, "Lobby", -20, FY, 56)
	lib.spawnPad(spawns, "Lobby", 0, FY, 56)
	part(lobby, "StatusScreen", V3.new(8, 4.5, 0.3), CF.lookAt(V3.new(-10, FY + 11, 28.6), V3.new(-10, FY + 11, 40)), C.Dark, M.SmoothPlastic, {
		tags = { "StatusScreen" },
		attrs = { ScreenTitle = "ALIEN LAB" },
	})
	I(lobby, "PatrolPanel", V3.new(2, 3, 0.6), CF.new(29.4, FY + 4, 60) * CF.Angles(0, math.rad(90), 0), C.SecBlue, M.SmoothPlastic, { Action = "Check in", Object = "Patrol Panel", Hold = 1, Teams = "Security", MissionOnly = true })

	-- ================================================================ LOADING BAY
	local load = lib.folder(root, "LoadingBay")
	for i = 0, 3 do
		lib.crate(load, 40 + i * 5, FY, 62, 4, i % 2 == 0 and C.Wood or C.Blue)
	end
	lib.crate(load, 42, FY + 4, 62, 4)
	lib.crate(load, 96, FY, 20, 5, C.Orange, 20)
	lib.crate(load, 100, FY, 26, 4, C.Wood, -10)
	lib.container(load, 100, FY, 50, 0, C.Blue)
	lib.shelf(load, 50, FY, 12, 0, 12)
	lib.shelf(load, 66, FY, 12, 0, 12)
	-- static forklift
	block(load, "Forklift", 80, FY, 34, 86, FY + 4, 42, C.Yellow, M.SmoothPlastic)
	block(load, "ForkliftCab", 80.5, FY + 4, 37, 85.5, FY + 8, 42, C.Yellow, M.SmoothPlastic)
	block(load, "Forks", 81, FY + 0.5, 28, 85, FY + 1, 34, C.Char, M.Metal)
	lib.hazard(load, 58, 64, 82, 68, FY + 0.06)
	lib.marker(ctx.keycards, "KC_Loading", 96, FY + 5.8, 20)
	I(load, "PatrolPanel", V3.new(2, 3, 0.6), CF.new(109.4, FY + 4, 30) * CF.Angles(0, math.rad(90), 0), C.SecBlue, M.SmoothPlastic, { Action = "Check in", Object = "Patrol Panel", Hold = 1, Teams = "Security", MissionOnly = true })
	lib.sign(load, "TO PERIMETER GATE →", V3.new(70, FY + 13, 69.2), V3.new(0, 0, -1), 16, 1.8, { bg = C.Dark, color = C.Yellow })
	part(load, "StatusScreen", V3.new(8, 4.5, 0.3), CF.lookAt(V3.new(40, FY + 12, 9.4), V3.new(40, FY + 12, 20)), C.Dark, M.SmoothPlastic, {
		tags = { "StatusScreen" },
		attrs = { ScreenTitle = "LOGISTICS" },
	})

	-- hall props
	block(props, "GuardDesk", 20, FY, -5, 28, FY + 4, 0, C.SecBlue, M.SmoothPlastic)
	block(props, "GuardDeskTop", 19.5, FY + 4, -5.5, 28.5, FY + 4.5, 0.5, C.White, M.SmoothPlastic)
	lib.bench(props, -40, FY, 5, 0, C.Cyan)
	lib.bench(props, 45, FY, 5, 0, C.Cyan)
	lib.plant(props, -108, FY, 5)
	lib.plant(props, 108, FY, 5)
	lib.camera(props, -108, TOP - 1, -6, 120)
	lib.camera(props, 108, TOP - 1, 6, -60)
	part(props, "StatusScreen", V3.new(8, 4.5, 0.3), CF.lookAt(V3.new(-40, FY + 12, 7.4), V3.new(-40, FY + 12, 0)), C.Dark, M.SmoothPlastic, {
		tags = { "StatusScreen" },
		attrs = { ScreenTitle = "MAIN HALL" },
	})
end
