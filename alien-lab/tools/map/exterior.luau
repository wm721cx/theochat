-- Exterior: perimeter fence + gate + towers, courtyard, roads, Red Response HQ,
-- industrial outskirts and the Gang Hideout. Bright daytime, compact layout.
local lib = require("./lib")
local V3, CF, C, M, rgb = lib.Vector3, lib.CFrame, lib.C, lib.M, lib.rgb
local block, part = lib.block, lib.part

local FX1, FX2, FZ1, FZ2 = -150, 150, -100, 120 -- perimeter fence

return function(ctx)
	local map = ctx.map
	local root = lib.folder(map, "Exterior")
	local ground = lib.folder(root, "Ground")
	local I = ctx.interact
	local doors, spawns, zones, markers = ctx.doors, ctx.spawns, ctx.zones, ctx.markers

	-- ---------------------------------------------------------------- ground & roads
	block(ground, "Grass", -420, -4, -170, 300, 0, 330, C.Grass, M.Grass, { shadow = false })
	-- courtyard paving inside the fence
	block(ground, "Courtyard", FX1, 0, FZ1, FX2, 0.2, FZ2, rgb(200, 204, 210), M.Concrete, { shadow = false })
	local function road(name, x1, z1, x2, z2)
		block(ground, name, x1, 0.2, z1, x2, 0.35, z2, C.Asphalt, M.Asphalt, { shadow = false })
	end
	road("GateRoad", -10, 120, 10, 210)
	road("MainRoad", -400, 190, 280, 210)
	road("HQRoad", 160, -120, 180, 190)
	road("DistrictRoad", -300, 130, -280, 190)
	-- lane markings
	for x = -390, 270, 16 do
		lib.neon(ground, "LaneMark", V3.new(7, 0.05, 0.6), CF.new(x, 0.38, 200), rgb(255, 230, 120))
	end
	for z = -110, 180, 16 do
		lib.neon(ground, "LaneMark", V3.new(0.6, 0.05, 7), CF.new(170, 0.38, z), rgb(255, 230, 120))
	end
	-- invisible map boundary walls (keeps players on the compact map)
	local bwall = { transparency = 1, shadow = false }
	block(ground, "Boundary", -425, -4, -175, -420, 120, 335, C.Cyan, M.SmoothPlastic, bwall)
	block(ground, "Boundary", 300, -4, -175, 305, 120, 335, C.Cyan, M.SmoothPlastic, bwall)
	block(ground, "Boundary", -425, -4, -175, 305, 120, -170, C.Cyan, M.SmoothPlastic, bwall)
	block(ground, "Boundary", -425, -4, 330, 305, 120, 335, C.Cyan, M.SmoothPlastic, bwall)
	-- edge hills to frame the world
	for i = 0, 11 do
		local x = -410 + i * 62
		lib.ball(ground, "Hill", x, -10, 345, 70, rgb(95, 170, 80), M.Grass)
		lib.ball(ground, "Hill", x, -10, -185, 70, rgb(95, 170, 80), M.Grass)
	end
	for i = 0, 7 do
		local z = -150 + i * 64
		lib.ball(ground, "Hill", -435, -10, z, 70, rgb(95, 170, 80), M.Grass)
		lib.ball(ground, "Hill", 315, -10, z, 70, rgb(95, 170, 80), M.Grass)
	end

	-- ---------------------------------------------------------------- perimeter fence
	local fence = lib.folder(root, "Fence")
	local FH = 14
	local function fenceRun(x1, z1, x2, z2, gaps)
		local alongX = z1 == z2
		local len = alongX and (x2 - x1) or (z2 - z1)
		local segs = {}
		local cur = 0
		for _, g in ipairs(gaps or {}) do
			table.insert(segs, { cur, g[1] - g[2] / 2 })
			cur = g[1] + g[2] / 2
		end
		table.insert(segs, { cur, len })
		for _, s in ipairs(segs) do
			local a, b = s[1], s[2]
			if b - a > 0.5 then
				local mid = (a + b) / 2
				local cx = alongX and (x1 + mid) or x1
				local cz = alongX and z1 or (z1 + mid)
				local size = alongX and V3.new(b - a, FH, 0.4) or V3.new(0.4, FH, b - a)
				part(fence, "FenceMesh", size, CF.new(cx, FH / 2, cz), rgb(180, 190, 200), M.DiamondPlate, { transparency = 0.55 })
				-- top rail + barbed wire
				local rail = alongX and V3.new(b - a, 0.5, 0.6) or V3.new(0.6, 0.5, b - a)
				part(fence, "FenceRail", rail, CF.new(cx, FH, cz), C.Char, M.Metal)
				part(fence, "Barbs", rail, CF.new(cx, FH + 1.2, cz), rgb(200, 200, 210), M.Metal)
				for p = a, b, 12 do
					local px = alongX and (x1 + p) or x1
					local pz = alongX and z1 or (z1 + p)
					lib.cylY(fence, "FencePost", px, FH / 2 + 0.5, pz, FH + 3, 0.7, C.Char, M.Metal)
				end
			end
		end
	end
	fenceRun(FX1, FZ1, FX2, FZ1)
	fenceRun(FX1, FZ1, FX1, FZ2)
	fenceRun(FX2, FZ1, FX2, FZ2)
	fenceRun(FX1, FZ2, FX2, FZ2, { { 150, 26 } }) -- main gate gap at x=0
	-- main gate
	lib.door(doors, "MainGate", V3.new(0, 0.2, FZ2), true, 24, 13, {
		Access = "Security,Scientist,Red",
		Auto = true,
		Radius = 14,
		StripeColor = C.Red,
	}, "double", rgb(200, 60, 60))
	lib.sign(fence, "SECTOR 7 • AUTHORISED PERSONNEL ONLY", V3.new(0, 16.5, FZ2 + 1.2), V3.new(0, 0, 1), 26, 2.4, { bg = C.Red })
	lib.marker(markers, "MainGate", 0, 1, FZ2 + 6)
	-- perimeter zone (escape = leaving this box above ground)
	lib.zone(zones, "Perimeter", FX1, -8, FZ1, FX2, 140, FZ2)

	-- guard booth + gate panel (inside the fence)
	local booth = lib.folder(root, "GuardBooth")
	block(booth, "BoothBase", 16, 0.2, 104, 28, 1, 116, C.Concrete, M.Concrete)
	block(booth, "BoothWallBack", 16, 1, 104, 28, 9, 105, C.White, M.SmoothPlastic)
	block(booth, "BoothWallSide", 27, 1, 104, 28, 9, 116, C.White, M.SmoothPlastic)
	block(booth, "BoothGlass", 16, 4, 115, 27, 8.5, 115.6, C.Glass, M.Glass, { transparency = 0.5 })
	block(booth, "BoothRoof", 15, 9, 103, 29, 10, 117, C.Red, M.SmoothPlastic, { shadow = false })
	I(booth, "GatePanel", V3.new(2.4, 3, 1.2), CF.new(25, 3.5, 108), C.Char, M.SmoothPlastic, { Action = "Override gate", Object = "Main Gate Control", Hold = 3.5 })
	lib.neon(booth, "PanelGlow", V3.new(2, 1.4, 0.1), CF.new(25, 4.2, 108.65), C.Red)
	lib.sign(booth, "GATE", V3.new(22, 10.8, 116.6), V3.new(0, 0, 1), 6, 1.4, { bg = C.Red })

	-- guard towers in the 4 corners (truss ladders + beacon on top)
	local towers = lib.folder(root, "Towers")
	for _, t in ipairs({ { -138, -88 }, { 138, -88 }, { -138, 108 }, { 138, 108 } }) do
		local x, z = t[1], t[2]
		for _, o in ipairs({ { -3.5, -3.5 }, { 3.5, -3.5 }, { -3.5, 3.5 }, { 3.5, 3.5 } }) do
			block(towers, "TowerLeg", x + o[1] - 0.6, 0, z + o[2] - 0.6, x + o[1] + 0.6, 24, z + o[2] + 0.6, C.Char, M.Metal)
		end
		block(towers, "TowerDeck", x - 5, 24, z - 5, x + 5, 25, z + 5, C.Concrete, M.DiamondPlate)
		block(towers, "TowerRail", x - 5, 25, z - 5, x + 5, 28, z - 4.6, C.Red, M.SmoothPlastic)
		block(towers, "TowerRail", x - 5, 25, z + 4.6, x + 5, 28, z + 5, C.Red, M.SmoothPlastic)
		block(towers, "TowerRail", x - 5, 25, z - 5, x - 4.6, 28, z + 5, C.Red, M.SmoothPlastic)
		block(towers, "TowerRoof", x - 6, 33, z - 6, x + 6, 34, z + 6, C.Red, M.SmoothPlastic, { shadow = false })
		for _, o in ipairs({ { -5, -5 }, { 5, -5 }, { -5, 5 }, { 5, 5 } }) do
			block(towers, "RoofPost", x + o[1] - 0.3, 25, z + o[2] - 0.3, x + o[1] + 0.3, 33, z + o[2] + 0.3, C.Char, M.Metal)
		end
		local truss = part(towers, "Ladder", V3.new(2, 24, 2), CF.new(x + 6, 12, z), C.Char, M.Metal, { class = "TrussPart" })
		local _ = truss
		I(towers, "TowerBeacon", V3.new(1.6, 1.6, 1.6), CF.new(x, 26.6, z), C.Red, M.Neon, { Action = "Ping beacon", Object = "Tower Beacon", Hold = 1, Teams = "Red", MissionOnly = true }, { shape = lib.Enum.PartType.Ball, shadow = false })
		local spot = lib.neon(towers, "Spotlight", V3.new(1.6, 1.6, 1.2), CF.new(x, 31, z) * CF.Angles(math.rad(-30), 0, 0), rgb(255, 250, 220))
		local _ = spot
	end

	-- courtyard dressing: parking, flags, water tower, helipad, planters
	local yard = lib.folder(root, "Courtyard")
	for i = 0, 4 do
		block(yard, "ParkingLine", -120 + i * 12, 0.21, 84, -119.6 + i * 12, 0.3, 100, rgb(250, 250, 250), M.SmoothPlastic, { shadow = false })
	end
	lib.car(yard, -114, 0.2, 92, 0, rgb(240, 240, 245))
	lib.car(yard, -102, 0.2, 92, 0, C.Blue)
	lib.car(yard, -78, 0.2, 92, 0, C.SecBlue)
	for _, x in ipairs({ -30, 10 }) do
		lib.cylY(yard, "FlagPole", x, 12, 100, 24, 0.6, C.Light, M.Metal)
		block(yard, "Flag", x + 0.3, 19, 99.9, x + 7.3, 23, 100.1, C.Cyan, M.Fabric)
	end
	-- water tower landmark (+ a secret on top)
	for _, o in ipairs({ { -4, -4 }, { 4, -4 }, { -4, 4 }, { 4, 4 } }) do
		block(yard, "WTLeg", -124 + o[1] - 0.6, 0, -78 + o[2] - 0.6, -124 + o[1] + 0.6, 36, -78 + o[2] + 0.6, C.Char, M.Metal)
	end
	lib.cylY(yard, "WTTank", -124, 43, -78, 14, 16, C.White, M.SmoothPlastic)
	lib.cylY(yard, "WTBand", -124, 43, -78, 2, 16.3, C.Cyan, M.SmoothPlastic)
	lib.cylY(yard, "WTRoof", -124, 51, -78, 2, 12, C.Red, M.SmoothPlastic)
	part(yard, "WTLadder", V3.new(2, 50, 2), CF.new(-124, 25, -69.5), C.Char, M.Metal, { class = "TrussPart" })
	I(yard, "Secret", V3.new(1.2, 1.2, 1.2), CF.new(-124, 52.6, -78), C.Green, M.Neon, {
		Action = "Inspect",
		Object = "Tiny Flag",
		Hold = 0.5,
		SecretId = "water_tower",
		Text = "A tiny alien flag planted on the water tower. Someone has been up here before you...",
	}, { shape = lib.Enum.PartType.Ball })
	block(yard, "Helipad", 115, 0.2, -10, 141, 0.45, 16, C.Asphalt, M.Asphalt, { shadow = false })
	lib.cylY(yard, "HeliRing", 128, 0.5, 3, 0.1, 20, C.Yellow, M.Neon, { shadow = false })
	block(yard, "HeliH", 126, 0.5, -3, 127.2, 0.6, 9, rgb(250, 250, 250), M.SmoothPlastic, { shadow = false })
	block(yard, "HeliH", 128.8, 0.5, -3, 130, 0.6, 9, rgb(250, 250, 250), M.SmoothPlastic, { shadow = false })
	block(yard, "HeliH", 127, 0.5, 2.5, 129, 0.6, 3.5, rgb(250, 250, 250), M.SmoothPlastic, { shadow = false })
	for _, p in ipairs({ { -60, 85 }, { 40, 85 }, { -60, 110 }, { 40, 110 }, { 120, 60 }, { -130, 30 } }) do
		block(yard, "Planter", p[1] - 4, 0.2, p[2] - 4, p[1] + 4, 2, p[2] + 4, C.Concrete, M.Concrete)
		lib.tree(yard, p[1], 2, p[2], 0.7)
	end
	lib.streetLight(yard, -20, 0.2, 116, 180)
	lib.streetLight(yard, 30, 0.2, 116, 180)
	-- back-of-house generators
	for i = 0, 2 do
		block(yard, "BackGenerator", -40 + i * 26, 0.2, -96, -26 + i * 26, 8, -82, C.Yellow, M.SmoothPlastic)
		lib.cylY(yard, "BackGenPipe", -33 + i * 26, 11, -90, 6, 2, C.Concrete, M.Metal)
	end
	lib.marker(markers, "CourtyardArrive", 10, 1, 100)

	-- ---------------------------------------------------------------- RED RESPONSE HQ
	local hq = lib.folder(root, "RedHQ")
	local hx1, hz1, hx2, hz2 = 190, -140, 262, -70
	block(hq, "HQFloor", hx1, 0, hz1, hx2, 1, hz2, rgb(220, 200, 200), M.SmoothPlastic, { shadow = false })
	lib.wallX(hq, "HQWallN", hx1, hx2, hz1, 1, 18, 2, rgb(245, 240, 240), {}, C.Red)
	lib.wallX(hq, "HQWallS", hx1, hx2, hz2, 1, 18, 2, rgb(245, 240, 240), { { 205, 12, 12 }, { 240, 20, 14 } }, C.Red)
	lib.wallZ(hq, "HQWallW", hz1, hz2, hx1, 1, 18, 2, rgb(245, 240, 240), { { -105, 10, 12 } }, C.Red)
	lib.wallZ(hq, "HQWallE", hz1, hz2, hx2, 1, 18, 2, rgb(245, 240, 240), {}, C.Red)
	block(hq, "HQRoof", hx1 - 1, 19, hz1 - 1, hx2 + 1, 20.5, hz2 + 1, rgb(170, 40, 45), M.SmoothPlastic, { shadow = false })
	lib.sign(hq, "RED RESPONSE HQ", V3.new(226, 16, hz2 + 1.2), V3.new(0, 0, 1), 30, 3.6, { bg = C.Red })
	lib.door(doors, "HQGarage", V3.new(240, 1, hz2), true, 18, 13, { Access = "Red,Security", Auto = true, Radius = 12, StripeColor = C.Red }, "lift", rgb(200, 70, 70))
	-- briefing area + vehicles + spawn
	block(hq, "BriefingTable", 198, 1, -130, 216, 4.2, -122, C.Char, M.SmoothPlastic)
	lib.neon(hq, "BriefingHolo", V3.new(16, 0.2, 6), CF.new(207, 4.3, -126), C.Red)
	block(hq, "BriefingBoard", 196, 6, -139, 218, 15, -138.4, C.Dark, M.SmoothPlastic)
	lib.sign(hq, "ESCAPE RESPONSE PROTOCOL\n1. WAIT FOR ALERT  2. TRACK  3. STUN  4. CUFF", V3.new(207, 10.5, -138.1), V3.new(0, 0, 1), 20, 7, { bg = C.Dark, color = rgb(255, 150, 150), border = false })
	lib.car(hq, 236, 1, -110, 0, C.Red)
	lib.car(hq, 250, 1, -110, 0, C.Red)
	lib.spawnPad(spawns, "Red", 205, 1, -100)
	lib.spawnPad(spawns, "Red", 212, 1, -95)
	lib.spawnPad(spawns, "Red", 198, 1, -95)
	part(hq, "StatusScreen", V3.new(10, 5, 0.3), CF.lookAt(V3.new(207, 10, -71.4), V3.new(207, 10, -60)), C.Dark, M.SmoothPlastic, {
		tags = { "StatusScreen" },
		attrs = { ScreenTitle = "RED RESPONSE" },
	})
	lib.marker(markers, "DroneBay", 226, 26, -105)
	block(hq, "DroneBayPad", 218, 20.5, -112, 234, 21, -98, C.Dark, M.SmoothPlastic)
	lib.neon(hq, "DroneBayRing", V3.new(14, 0.2, 0.6), CF.new(226, 21.1, -105), C.Red)
	-- HQ range (spots face +X toward the counter)
	local hqRange = lib.folder(ctx.ranges, "HQRange")
	for lane = 0, 4 do
		local z = -136 + lane * 5
		lib.marker(hqRange, "Spot", 230, 5, z)
	end
	block(hq, "HQRangeBack", 228, 1, -139, 229, 12, -112, rgb(120, 90, 70), M.WoodPlanks)
	block(hq, "HQRangeCounter", 252, 1, -139, 254, 4.4, -114, C.Red, M.SmoothPlastic)
	I(hq, "RangeConsole", V3.new(2.4, 4, 2), CF.new(258, 3, -116), C.Char, M.SmoothPlastic, { Action = "Start drill", Object = "Range Console", Hold = 0.5, Teams = "Red,Security", RangeName = "HQRange" })
	lib.light(lib.neon(hq, "HQLamp", V3.new(20, 0.4, 1.4), CF.new(226, 18.6, -105), rgb(255, 240, 240)), rgb(255, 235, 235), 40, 1)

	-- ---------------------------------------------------------------- INDUSTRIAL OUTSKIRTS
	local out = lib.folder(root, "Outskirts")
	lib.container(out, 50, 0, 240, 90, C.Orange)
	lib.container(out, 50, 10, 240, 90, C.Blue)
	lib.container(out, 80, 0, 262, 0, C.Green)
	lib.container(out, 118, 0, 236, 90, C.Red)
	lib.container(out, 130, 0, 280, 0, C.Yellow)
	-- garages
	for i = 0, 1 do
		local gx = 40 + i * 30
		block(out, "GarageWall", gx, 0, 290, gx + 24, 14, 292, rgb(150, 120, 100), M.Brick)
		block(out, "GarageWall", gx, 0, 274, gx + 2, 14, 292, rgb(150, 120, 100), M.Brick)
		block(out, "GarageWall", gx + 22, 0, 274, gx + 24, 14, 292, rgb(150, 120, 100), M.Brick)
		block(out, "GarageRoof", gx - 1, 14, 273, gx + 25, 15, 293, C.Char, M.CorrodedMetal, { shadow = false })
		block(out, "GarageShutter", gx + 2, 8, 273.6, gx + 22, 14, 274.4, rgb(180, 180, 185), M.DiamondPlate)
	end
	lib.car(out, 52, 0.2, 282, 90, rgb(240, 200, 60))
	for i = 0, 5 do
		lib.crate(out, 96 + (i % 3) * 5, 0.2, 228 + math.floor(i / 3) * 5, 4, i % 2 == 0 and C.Wood or rgb(150, 110, 70), i * 13)
	end
	lib.barrel(out, 140, 0.2, 252, C.Red)
	lib.barrel(out, 143, 0.2, 254, C.Yellow)
	lib.streetLight(out, 90, 0.2, 214, 0)
	lib.streetLight(out, 30, 0.2, 214, 0)
	-- salvage crates (Gang missions)
	for _, p in ipairs({ { 64, 226 }, { 104, 252 }, { 140, 244 }, { 90, 296 }, { 36, 260 } }) do
		I(out, "SalvageCrate", V3.new(3.4, 2.6, 3.4), CF.new(p[1], 1.5, p[2]) * CF.Angles(0, math.rad(p[1] % 40), 0), C.Pink, M.WoodPlanks, { Action = "Loot salvage", Object = "Salvage Crate", Hold = 1.6, Teams = "Gang" })
	end
	lib.sign(out, "OUTSKIRTS • SCRAPYARD", V3.new(70, 10, 213), V3.new(0, 0, -1), 20, 2.6, { bg = C.Dark, color = C.Orange })
	-- manhole (to sewer T3) next to the scrapyard
	lib.cylY(out, "Manhole", 150, 0.4, 220, 0.3, 5, C.Char, M.Metal)
	I(out, "Ladder", V3.new(4, 0.3, 4), CF.new(150, 0.6, 220), rgb(90, 95, 105), M.DiamondPlate, { Action = "Climb down", Object = "Manhole", Hold = 0.8, Link = "SewerManholeArrive" })
	lib.marker(markers, "ManholeArrive", 154, 1, 224)

	-- perimeter power box (Gang sabotage) outside the SE fence corner
	local pb = lib.folder(root, "PowerBox")
	block(pb, "PowerBoxBody", 118, 0, 124, 124, 9, 130, rgb(120, 125, 135), M.Metal)
	I(pb, "PowerBox", V3.new(4, 4, 0.6), CF.new(121, 5, 130.4), C.Yellow, M.SmoothPlastic, { Action = "Sabotage power", Object = "Perimeter Power Box", Hold = 6, Teams = "Gang" })
	lib.sign(pb, "⚡ DANGER • HIGH VOLTAGE", V3.new(121, 10, 130.4), V3.new(0, 0, 1), 9, 1.6, { bg = C.Yellow, color = C.Dark })
	lib.pipe(pb, "PowerCable", V3.new(121, 1, 124), V3.new(121, 1, 120.5), 1, C.Char)

	-- sewer outlet ditch (outside the east fence)
	local ditch = lib.folder(root, "SewerOutlet")
	block(ditch, "DitchFloor", 192, 0, 55, 218, 0.4, 85, rgb(110, 140, 130), M.Concrete, { shadow = false })
	block(ditch, "DitchWall", 190, 0, 55, 192, 2.4, 85, C.Concrete, M.Concrete)
	block(ditch, "DitchWall", 218, 0, 55, 220, 2.4, 85, C.Concrete, M.Concrete)
	lib.pipe(ditch, "OutletPipe", V3.new(205, 4, 50), V3.new(205, 4, 58), 8, C.Concrete, M.Concrete)
	block(ditch, "OutletWater", 196, 0.4, 58, 214, 0.55, 85, C.Water, M.SmoothPlastic, { transparency = 0.25, shadow = false })
	I(ditch, "Ladder", V3.new(4, 0.3, 4), CF.new(205, 0.8, 62), rgb(90, 95, 105), M.DiamondPlate, { Action = "Climb into the sewer", Object = "Outlet Grate", Hold = 0.8, Link = "SewerOutletArrive" })
	lib.marker(markers, "OutletSurfaceArrive", 205, 1, 78)
	lib.sign(ditch, "STORM DRAIN 7", V3.new(205, 9.5, 54), V3.new(0, 0, 1), 10, 1.6, { bg = C.Teal })

	-- ---------------------------------------------------------------- GANG HIDEOUT
	local hide = lib.folder(root, "Hideout")
	local gx1, gz1, gx2, gz2 = 172, 222, 262, 302
	local wallC = rgb(70, 50, 90)
	block(hide, "HideoutFloor", gx1, 0, gz1, gx2, 1, gz2, rgb(90, 80, 100), M.Concrete, { shadow = false })
	lib.wallX(hide, "HideWallN", gx1, gx2, gz1, 1, 18, 2, wallC, { { 215, 16, 13 } }, C.Pink)
	lib.wallX(hide, "HideWallS", gx1, gx2, gz2, 1, 18, 2, wallC, {}, C.Pink)
	lib.wallZ(hide, "HideWallW", gz1, gz2, gx1, 1, 18, 2, wallC, { { 262, 10, 12 } }, C.Pink)
	lib.wallZ(hide, "HideWallE", gz1, gz2, gx2, 1, 18, 2, wallC, {}, C.Pink)
	block(hide, "HideoutRoof", gx1 - 1, 19, gz1 - 1, gx2 + 1, 20.5, gz2 + 1, rgb(60, 40, 75), M.CorrodedMetal, { shadow = false })
	lib.sign(hide, "★ THE HIDEOUT ★", V3.new(215, 16, gz1 - 1.3), V3.new(0, 0, -1), 26, 3.6, { bg = rgb(40, 20, 50), color = C.Pink })
	-- graffiti stripes (bold colours to contrast with the clean lab)
	for i, col in ipairs({ C.Pink, C.Yellow, C.Cyan, C.Orange }) do
		block(hide, "Graffiti", gx1 + 4 + i * 9, 4, gz1 - 1.2, gx1 + 10 + i * 9, 11, gz1 - 1.05, col, M.SmoothPlastic)
	end
	lib.neon(hide, "HideoutNeon", V3.new(80, 0.4, 0.3), CF.new(217, 18, gz1 - 1.3), C.Pink)
	-- interior: couches, rug, workbench, stash, arcade cabinet
	block(hide, "Rug", 190, 1, 250, 220, 1.1, 276, rgb(150, 50, 120), M.Fabric, { shadow = false })
	for _, c in ipairs({ { 195, 270, 0 }, { 215, 270, 0 } }) do
		block(hide, "Couch", c[1] - 6, 1, c[2] - 2, c[1] + 6, 3.4, c[2] + 2, rgb(140, 60, 160), M.Fabric)
		block(hide, "CouchBack", c[1] - 6, 3.4, c[2] + 1, c[1] + 6, 6, c[2] + 2, rgb(120, 50, 140), M.Fabric)
	end
	block(hide, "CoffeeTable", 200, 1, 258, 210, 3, 264, C.Wood, M.WoodPlanks)
	I(hide, "Workbench", V3.new(12, 4, 4), CF.new(250, 3, 290), C.Wood, M.WoodPlanks, { Action = "Assemble", Object = "Workbench", Hold = 3, Teams = "Gang", MissionOnly = true })
	block(hide, "Toolboard", 244, 5, 300.6, 256, 12, 301, rgb(120, 90, 60), M.WoodPlanks)
	I(hide, "GangStash", V3.new(6, 4, 4), CF.new(182, 3, 290), rgb(60, 40, 70), M.CorrodedMetal, { Action = "Stash salvage", Object = "Gang Stash", Hold = 1, Teams = "Gang" })
	lib.sign(hide, "STASH", V3.new(182, 7, 287.8), V3.new(0, 0, -1), 6, 1.4, { bg = C.Pink, color = C.Dark })
	block(hide, "Arcade", 254, 1, 232, 258, 9, 236, rgb(40, 30, 60), M.SmoothPlastic)
	lib.neon(hide, "ArcadeScreen", V3.new(0.1, 3, 3), CF.new(253.9, 6, 234), C.Cyan)
	I(hide, "Secret", V3.new(0.6, 0.6, 0.6), CF.new(253.6, 2.5, 234), C.Pink, M.Neon, {
		Action = "Insert coin",
		Object = "Arcade",
		Hold = 0.5,
		SecretId = "arcade",
		Text = "HIGH SCORE: 'XQZ-7' — 999,999. You're pretty sure that's one of the aliens.",
	})
	lib.light(lib.neon(hide, "HideLamp", V3.new(20, 0.4, 1.4), CF.new(215, 18.6, 262), rgb(255, 210, 240)), rgb(255, 200, 235), 40, 1)
	-- more hangout dressing so the Hideout feels lived-in
	block(hide, "PoolTable", 228, 1, 250, 244, 3.2, 258, rgb(90, 60, 40), M.WoodPlanks)
	block(hide, "PoolFelt", 228.6, 3.2, 250.6, 243.4, 3.4, 257.4, rgb(40, 150, 90), M.Fabric)
	for i, c in ipairs({ C.Yellow, C.Red, C.Blue, C.Orange }) do
		lib.ball(hide, "PoolBall", 232 + i * 2, 3.9, 253 + (i % 2), 0.9, c, M.SmoothPlastic)
	end
	lib.shelf(hide, 259, 1, 266, 90, 10)
	lib.shelf(hide, 259, 1, 280, 90, 10)
	lib.crate(hide, 177, 1, 248, 4, C.Pink, 10)
	lib.crate(hide, 177, 1, 253, 4, C.Wood, -8)
	lib.crate(hide, 177, 5, 250, 4, C.Purple, 25)
	block(hide, "TVWall", 196, 4, 300.6, 214, 13, 301, C.Dark, M.SmoothPlastic)
	lib.neon(hide, "TVScreen", V3.new(16, 7.4, 0.1), CF.new(205, 8.5, 300.5), C.Cyan)
	lib.sign(hide, "GANG TV • CH.7", V3.new(205, 14.2, 300.5), V3.new(0, 0, -1), 10, 1.4, { bg = C.Pink, color = C.Dark })
	lib.sign(hide, "MOST WANTED\nEscapees welcome • Red Response NOT", V3.new(173.2, 9, 278), V3.new(1, 0, 0), 12, 4, { bg = rgb(40, 20, 50), color = C.Yellow })
	lib.sign(hide, "★ CREW ★", V3.new(260.8, 12, 250), V3.new(-1, 0, 0), 10, 2.4, { bg = rgb(40, 20, 50), color = C.Pink })
	for _, p in ipairs({ { 190, 236 }, { 240, 236 }, { 190, 292 }, { 240, 292 } }) do
		lib.light(lib.neon(hide, "HangLamp", V3.new(2, 1.2, 2), CF.new(p[1], 16, p[2]), rgb(255, 170, 230)), rgb(255, 180, 230), 22, 0.8)
		block(hide, "LampCord", p[1] - 0.1, 16.6, p[2] - 0.1, p[1] + 0.1, 19, p[2] + 0.1, C.Char, M.SmoothPlastic)
	end
	lib.barrel(hide, 182, 1, 232, C.Orange)
	lib.neon(hide, "BarrelFire", V3.new(2, 0.4, 2), CF.new(182, 5.2, 232), rgb(255, 150, 40))
	lib.bench(hide, 222, 1, 290, 0, rgb(140, 60, 160))
	lib.plant(hide, 258, 1, 298)
	lib.plant(hide, 176, 1, 298)
	lib.spawnPad(spawns, "Gang", 235, 1, 280)
	lib.spawnPad(spawns, "Gang", 242, 1, 272)
	lib.spawnPad(spawns, "RatSafe", 200, 1, 285)
	lib.spawnPad(spawns, "RatSafe", 208, 1, 285)
	lib.zone(zones, "Hideout", gx1 - 6, -6, gz1 - 12, gx2 + 4, 40, gz2 + 4)
	lib.marker(markers, "Hideout", 215, 1, 228)
	-- roof lookout (truss ladder outside) + yard lookout
	part(hide, "RoofLadder", V3.new(2, 20, 2), CF.new(gx2 + 2, 10, 240), C.Char, M.Metal, { class = "TrussPart" })
	I(hide, "LookoutPost", V3.new(2, 4, 2), CF.new(255, 22.5, 240), C.Pink, M.SmoothPlastic, { Action = "Keep watch", Object = "Lookout Post", Hold = 2, Teams = "Gang", MissionOnly = true })
	block(out, "LookoutTowerLeg", 118, 0, 210, 120, 18, 212, C.Char, M.Metal)
	block(out, "LookoutDeck", 115, 18, 207, 123, 19, 215, rgb(120, 90, 60), M.WoodPlanks)
	part(out, "LookoutLadder", V3.new(2, 18, 2), CF.new(124, 9, 211), C.Char, M.Metal, { class = "TrussPart" })
	I(out, "LookoutPost", V3.new(2, 4, 2), CF.new(119, 21, 211), C.Pink, M.SmoothPlastic, { Action = "Keep watch", Object = "Lookout Post", Hold = 2, Teams = "Gang", MissionOnly = true })
	-- basement ladder down into the sewer
	block(hide, "BasementHatchRim", 196, 1, 236, 204, 1.2, 244, C.Char, M.Metal)
	I(hide, "Ladder", V3.new(6, 0.3, 6), CF.new(200, 1.3, 240), rgb(90, 95, 105), M.DiamondPlate, { Action = "Climb down", Object = "Basement Hatch", Hold = 0.8, Link = "SewerHideoutArrive" })
	lib.marker(markers, "HideoutBasementArrive", 206, 2, 246)
	-- yard props
	lib.car(hide, 180, 0.2, 212, 90, C.Pink)
	lib.barrel(hide, 168, 0.2, 230, C.Pink)
	lib.barrel(hide, 168, 0.2, 234, C.Purple)

	-- trees along the roads
	for x = -380, 260, 40 do
		if math.abs(x) > 20 and math.abs(x - 170) > 15 and math.abs(x + 290) > 15 then
			lib.tree(root, x, 0, 182, 0.9)
		end
	end
	for z = -150, 170, 45 do
		lib.tree(root, 280, 0, z, 1)
		lib.tree(root, -170, 0, z, 0.9)
	end
end
