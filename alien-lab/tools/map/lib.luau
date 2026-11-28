-- Shared helpers for the ALIEN LAB map builder (runs under Lune, not in Roblox).
local roblox = require("@lune/roblox")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Color3 = roblox.Color3
local Enum = roblox.Enum

local lib = {}
lib.Vector3 = Vector3
lib.CFrame = CFrame
lib.Color3 = Color3
lib.Enum = Enum
lib.Instance = Instance

local rgb = Color3.fromRGB
lib.rgb = rgb

-- palette (bright cartoon facility)
lib.C = {
	White = rgb(238, 242, 247),
	Light = rgb(214, 222, 233),
	Floor = rgb(206, 216, 229),
	FloorAlt = rgb(190, 203, 220),
	Char = rgb(52, 56, 66),
	Dark = rgb(34, 37, 45),
	Cyan = rgb(0, 195, 255),
	Blue = rgb(45, 115, 225),
	SecBlue = rgb(60, 105, 190),
	Teal = rgb(40, 175, 155),
	Orange = rgb(240, 135, 40),
	Yellow = rgb(250, 200, 40),
	Red = rgb(225, 50, 55),
	Green = rgb(90, 200, 80),
	Pink = rgb(235, 70, 175),
	Purple = rgb(140, 70, 220),
	Grass = rgb(110, 190, 85),
	Asphalt = rgb(70, 74, 82),
	Concrete = rgb(175, 178, 184),
	Glass = rgb(175, 225, 250),
	Wood = rgb(170, 120, 75),
	SewerWall = rgb(92, 140, 136),
	SewerFloor = rgb(118, 152, 150),
	Water = rgb(40, 180, 165),
	Slime = rgb(130, 235, 90),
}
local C = lib.C

local M = Enum.Material
lib.M = M

local uidCounters = {}
function lib.uid(group)
	uidCounters[group] = (uidCounters[group] or 0) + 1
	return group .. "_" .. uidCounters[group]
end

lib.partCount = 0

-- Core part factory. opts: shape, transparency, collide, shadow, query, touch, tags, attrs,
-- class (WedgePart/TrussPart/SpawnLocation), reflectance
function lib.part(parent, name, size, cf, color, material, opts)
	opts = opts or {}
	local p = Instance.new(opts.class or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color or C.White
	p.Material = material or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts.shape then
		p.Shape = opts.shape
	end
	if opts.transparency then
		p.Transparency = opts.transparency
	end
	if opts.collide == false then
		p.CanCollide = false
	end
	if opts.shadow == false then
		p.CastShadow = false
	end
	if opts.query == false then
		p.CanQuery = false
	end
	if opts.touch == false then
		p.CanTouch = false
	end
	if opts.reflectance then
		p.Reflectance = opts.reflectance
	end
	for _, t in ipairs(opts.tags or {}) do
		p:AddTag(t)
	end
	for k, v in pairs(opts.attrs or {}) do
		p:SetAttribute(k, v)
	end
	p.Parent = parent
	lib.partCount += 1
	return p
end
local part = lib.part

function lib.folder(parent, name)
	local f = parent:FindFirstChild(name)
	if f then
		return f
	end
	f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function lib.model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function lib.at(x, y, z)
	return CFrame.new(x, y, z)
end

-- axis-aligned block from min/max corners
function lib.block(parent, name, x1, y1, z1, x2, y2, z2, color, material, opts)
	local sx, sy, sz = math.abs(x2 - x1), math.abs(y2 - y1), math.abs(z2 - z1)
	return part(parent, name, Vector3.new(sx, sy, sz), CFrame.new((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2), color, material, opts)
end

-- vertical cylinder centered at (x, y, z)
function lib.cylY(parent, name, x, y, z, height, diameter, color, material, opts)
	opts = opts or {}
	opts.shape = Enum.PartType.Cylinder
	return part(parent, name, Vector3.new(height, diameter, diameter), CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(90)), color, material, opts)
end

-- horizontal cylinder from a to b (pipes)
function lib.pipe(parent, name, a, b, diameter, color, material, opts)
	opts = opts or {}
	opts.shape = Enum.PartType.Cylinder
	local len = (b - a).Magnitude
	local mid = (a + b) / 2
	local dir = (b - a).Unit
	local cf
	if math.abs(dir.Y) > 0.99 then
		-- vertical: lookAt is degenerate with the default up vector
		cf = CFrame.new(mid) * CFrame.Angles(0, 0, math.rad(90))
	else
		cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0)
	end
	return part(parent, name, Vector3.new(len, diameter, diameter), cf, color, material or M.SmoothPlastic, opts)
end

function lib.ball(parent, name, x, y, z, d, color, material, opts)
	opts = opts or {}
	opts.shape = Enum.PartType.Ball
	return part(parent, name, Vector3.new(d, d, d), CFrame.new(x, y, z), color, material, opts)
end

function lib.light(p, color, range, brightness, kind)
	local l = Instance.new(kind or "PointLight")
	l.Color = color or rgb(255, 245, 225)
	l.Range = range or 16
	l.Brightness = brightness or 1
	l.Shadows = false
	l.Parent = p
	return l
end

-- neon strip
function lib.neon(parent, name, size, cf, color)
	return part(parent, name, size, cf, color or C.Cyan, M.Neon, { shadow = false })
end

-- Wall along X from x1..x2 at z (centerline), with door gaps {{center, width, height}}.
-- band = colored wainscot color (lower 4 studs), trim stripe at band top.
function lib.wallX(parent, name, x1, x2, z, y0, h, thick, color, gaps, band)
	gaps = gaps or {}
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	local segs = {}
	local cur = x1
	for _, g in ipairs(gaps) do
		local gs, ge = g[1] - g[2] / 2, g[1] + g[2] / 2
		if gs > cur then
			table.insert(segs, { cur, gs })
		end
		-- lintel above the gap
		local gh = g[3] or 12
		if gh < h then
			lib.block(parent, name .. "_Lintel", gs, y0 + gh, z - thick / 2, ge, y0 + h, z + thick / 2, color, M.SmoothPlastic)
		end
		cur = ge
	end
	if cur < x2 then
		table.insert(segs, { cur, x2 })
	end
	for _, s in ipairs(segs) do
		if s[2] - s[1] > 0.05 then
			lib.block(parent, name, s[1], y0, z - thick / 2, s[2], y0 + h, z + thick / 2, color, M.SmoothPlastic)
			if band then
				lib.block(parent, name .. "_Band", s[1], y0, z - thick / 2 - 0.15, s[2], y0 + 4, z + thick / 2 + 0.15, band, M.SmoothPlastic)
				lib.block(parent, name .. "_Trim", s[1], y0 + 4, z - thick / 2 - 0.25, s[2], y0 + 4.6, z + thick / 2 + 0.25, C.Char, M.SmoothPlastic)
			end
		end
	end
end

function lib.wallZ(parent, name, z1, z2, x, y0, h, thick, color, gaps, band)
	gaps = gaps or {}
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	local cur = z1
	local segs = {}
	for _, g in ipairs(gaps) do
		local gs, ge = g[1] - g[2] / 2, g[1] + g[2] / 2
		if gs > cur then
			table.insert(segs, { cur, gs })
		end
		local gh = g[3] or 12
		if gh < h then
			lib.block(parent, name .. "_Lintel", x - thick / 2, y0 + gh, gs, x + thick / 2, y0 + h, ge, color, M.SmoothPlastic)
		end
		cur = ge
	end
	if cur < z2 then
		table.insert(segs, { cur, z2 })
	end
	for _, s in ipairs(segs) do
		if s[2] - s[1] > 0.05 then
			lib.block(parent, name, x - thick / 2, y0, s[1], x + thick / 2, y0 + h, s[2], color, M.SmoothPlastic)
			if band then
				lib.block(parent, name .. "_Band", x - thick / 2 - 0.15, y0, s[1], x + thick / 2 + 0.15, y0 + 4, s[2], band, M.SmoothPlastic)
				lib.block(parent, name .. "_Trim", x - thick / 2 - 0.25, y0 + 4, s[1], x + thick / 2 + 0.25, y0 + 4.6, s[2], C.Char, M.SmoothPlastic)
			end
		end
	end
end

-- Sign: a plate facing direction `facing` (Vector3), with runtime SurfaceGui text.
function lib.sign(parent, text, pos, facing, w, h, opts)
	opts = opts or {}
	local cf = CFrame.lookAt(pos, pos + facing)
	local plate = part(parent, "Sign", Vector3.new(w, h, 0.4), cf, opts.bg or C.Char, opts.material or M.SmoothPlastic, {
		tags = { "Sign" },
		attrs = {
			SignText = text,
			SignColor = opts.color or rgb(255, 255, 255),
			SignFont = opts.font,
		},
		collide = opts.collide,
	})
	if opts.border ~= false then
		part(parent, "SignBorder", Vector3.new(w + 0.5, h + 0.5, 0.3), cf * CFrame.new(0, 0, 0.12), opts.borderColor or C.Dark, M.SmoothPlastic)
	end
	return plate
end

-- Interactable: a visible part that gets a ProximityPrompt at runtime.
function lib.interact(parent, group, size, cf, color, material, attrs, shapeOpts)
	attrs = attrs or {}
	attrs.Group = group
	attrs.Uid = attrs.Uid or lib.uid(group)
	local opts = shapeOpts or {}
	opts.tags = opts.tags or {}
	table.insert(opts.tags, "Interactable")
	opts.attrs = attrs
	return part(parent, group, size, cf, color, material, opts)
end

-- Door model. center = floor-level center of the opening; alongX = wall runs along X.
-- kind: "double" (two leaves slide sideways), "lift" (one leaf slides up), "slide" (one leaf sideways)
function lib.door(parent, name, center, alongX, width, height, attrs, kind, leafColor)
	local m = Instance.new("Model")
	m.Name = name
	local rot = alongX and CFrame.new() or CFrame.Angles(0, math.rad(90), 0)
	local base = CFrame.new(center) * rot
	kind = kind or "double"
	leafColor = leafColor or C.Light
	if kind == "double" then
		local lw = width / 2
		part(m, "LeafL", Vector3.new(lw, height, 0.8), base * CFrame.new(-lw / 2, height / 2, 0), leafColor, M.SmoothPlastic)
		part(m, "LeafR", Vector3.new(lw, height, 0.8), base * CFrame.new(lw / 2, height / 2, 0), leafColor, M.SmoothPlastic)
		-- window strips (cosmetic, non-moving would look odd; keep them as part of the leaf color)
		m:SetAttribute("Slide", Vector3.new(lw - 0.3, 0, 0))
	elseif kind == "lift" then
		-- heavy shutter: sinks into the floor (rising would poke through the roof)
		part(m, "Leaf", Vector3.new(width, height, 0.8), base * CFrame.new(0, height / 2, 0), leafColor, M.DiamondPlate)
		m:SetAttribute("Slide", Vector3.new(0, -(height + 0.5), 0))
	elseif kind == "sink" then
		part(m, "Leaf", Vector3.new(width, height, 1.6), base * CFrame.new(0, height / 2, 0), leafColor, M.SmoothPlastic)
		m:SetAttribute("Slide", Vector3.new(0, -(height + 0.5), 0))
	else -- slide
		part(m, "Leaf", Vector3.new(width, height, 0.6), base * CFrame.new(0, height / 2, 0), leafColor, M.Glass, { transparency = 0.45 })
		m:SetAttribute("Slide", Vector3.new(width - 0.5, 0, 0))
	end
	-- frame
	part(m, "PostL", Vector3.new(1, height + 1, 1.6), base * CFrame.new(-width / 2 - 0.5, (height + 1) / 2, 0), C.Char, M.SmoothPlastic)
	part(m, "PostR", Vector3.new(1, height + 1, 1.6), base * CFrame.new(width / 2 + 0.5, (height + 1) / 2, 0), C.Char, M.SmoothPlastic)
	part(m, "Header", Vector3.new(width + 2, 1, 1.6), base * CFrame.new(0, height + 0.5, 0), C.Char, M.SmoothPlastic)
	local stripeColor = attrs.StripeColor or C.Cyan
	attrs.StripeColor = nil
	lib.neon(m, "Stripe", Vector3.new(width + 2.05, 0.3, 1.65), base * CFrame.new(0, height + 0.2, 0), stripeColor)
	local sensor = part(m, "Sensor", Vector3.new(width, height, 1), base * CFrame.new(0, height / 2, 0), C.Cyan, M.SmoothPlastic, {
		transparency = 1,
		collide = false,
		query = false,
		touch = false,
	})
	for k, v in pairs(attrs) do
		m:SetAttribute(k, v)
	end
	m.PrimaryPart = sensor
	m.Parent = parent
	return m
end

function lib.zone(parent, name, x1, y1, z1, x2, y2, z2)
	return lib.block(parent, name, x1, y1, z1, x2, y2, z2, C.Cyan, M.SmoothPlastic, {
		transparency = 1,
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
end

function lib.marker(parent, name, x, y, z, facing)
	local cf = facing and CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + facing) or CFrame.new(x, y, z)
	return part(parent, name, Vector3.new(2, 0.2, 2), cf, C.Cyan, M.SmoothPlastic, {
		transparency = 1,
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
end

function lib.spawnPad(parent, name, x, y, z)
	return part(parent, name, Vector3.new(6, 0.4, 6), CFrame.new(x, y + 0.2, z), C.Cyan, M.SmoothPlastic, {
		transparency = 1,
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
end

-- ---------------------------------------------------------------- props

function lib.crate(parent, x, y, z, s, color, rotY)
	s = s or 4
	local cf = CFrame.new(x, y + s / 2, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	local c = part(parent, "Crate", Vector3.new(s, s, s), cf, color or C.Wood, M.WoodPlanks)
	part(parent, "CrateBand", Vector3.new(s + 0.1, s * 0.18, s + 0.1), cf, C.Char, M.SmoothPlastic)
	return c
end

function lib.barrel(parent, x, y, z, color)
	lib.cylY(parent, "Barrel", x, y + 2, z, 4, 2.6, color or C.Yellow, M.SmoothPlastic)
	lib.cylY(parent, "BarrelRing", x, y + 2.8, z, 0.3, 2.7, C.Char, M.SmoothPlastic)
	lib.cylY(parent, "BarrelRing", x, y + 1.2, z, 0.3, 2.7, C.Char, M.SmoothPlastic)
end

function lib.plant(parent, x, y, z, s)
	s = s or 1
	lib.cylY(parent, "Pot", x, y + 1 * s, z, 2 * s, 2.2 * s, C.Orange, M.SmoothPlastic)
	lib.ball(parent, "Leaves", x, y + 3.2 * s, z, 3.2 * s, C.Green, M.Grass)
	lib.ball(parent, "Leaves", x + 0.6 * s, y + 4.3 * s, z - 0.3 * s, 2 * s, rgb(120, 220, 90), M.Grass)
end

function lib.desk(parent, x, y, z, rotY, withComputer)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	part(parent, "DeskTop", Vector3.new(8, 0.6, 4), base * CFrame.new(0, 3.3, 0), C.White, M.SmoothPlastic)
	part(parent, "DeskLeg", Vector3.new(0.6, 3, 3.6), base * CFrame.new(-3.5, 1.5, 0), C.Char, M.SmoothPlastic)
	part(parent, "DeskLeg", Vector3.new(0.6, 3, 3.6), base * CFrame.new(3.5, 1.5, 0), C.Char, M.SmoothPlastic)
	if withComputer then
		part(parent, "Monitor", Vector3.new(3, 2, 0.3), base * CFrame.new(-1, 4.8, 1), C.Dark, M.SmoothPlastic)
		lib.neon(parent, "Screen", Vector3.new(2.6, 1.6, 0.05), base * CFrame.new(-1, 4.8, 0.83), C.Cyan)
		part(parent, "Keyboard", Vector3.new(2.4, 0.15, 0.9), base * CFrame.new(-1, 3.68, -0.6), C.Char, M.SmoothPlastic)
	end
	part(parent, "Mug", Vector3.new(0.5, 0.6, 0.5), base * CFrame.new(2.6, 3.9, 0), C.Red, M.SmoothPlastic)
end

function lib.chair(parent, x, y, z, rotY, color)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	part(parent, "Seat", Vector3.new(2.4, 0.5, 2.4), base * CFrame.new(0, 2, 0), color or C.Blue, M.SmoothPlastic)
	part(parent, "Back", Vector3.new(2.4, 2.4, 0.4), base * CFrame.new(0, 3.4, 1.1), color or C.Blue, M.SmoothPlastic)
	lib.cylY(parent, "ChairPole", base.Position.X, y + 1, base.Position.Z, 2, 0.4, C.Char, M.Metal)
end

function lib.bench(parent, x, y, z, rotY, color)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	part(parent, "BenchSeat", Vector3.new(8, 0.6, 2.4), base * CFrame.new(0, 2, 0), color or C.Blue, M.SmoothPlastic)
	part(parent, "BenchLeg", Vector3.new(0.6, 2, 2), base * CFrame.new(-3.4, 1, 0), C.Char, M.SmoothPlastic)
	part(parent, "BenchLeg", Vector3.new(0.6, 2, 2), base * CFrame.new(3.4, 1, 0), C.Char, M.SmoothPlastic)
end

function lib.shelf(parent, x, y, z, rotY, w)
	w = w or 8
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	for i = 0, 2 do
		part(parent, "ShelfBoard", Vector3.new(w, 0.3, 2.4), base * CFrame.new(0, 0.8 + i * 2.6, 0), C.Concrete, M.Metal)
	end
	part(parent, "ShelfSide", Vector3.new(0.3, 7.4, 2.4), base * CFrame.new(-w / 2, 3.7, 0), C.Char, M.SmoothPlastic)
	part(parent, "ShelfSide", Vector3.new(0.3, 7.4, 2.4), base * CFrame.new(w / 2, 3.7, 0), C.Char, M.SmoothPlastic)
	local cols = { C.Yellow, C.Blue, C.Red, C.Green }
	for i = 0, 3 do
		part(parent, "Box", Vector3.new(1.4, 1.4, 1.6), base * CFrame.new(-w / 2 + 1.2 + i * (w - 2.4) / 3, 1.75 + (i % 2) * 2.6, 0), cols[i + 1], M.SmoothPlastic)
	end
end

function lib.tank(parent, x, y, z, fluid, d, h)
	d = d or 3
	h = h or 6
	lib.cylY(parent, "TankBase", x, y + 0.6, z, 1.2, d + 0.6, C.Char, M.Metal)
	lib.cylY(parent, "TankGlass", x, y + 1.2 + h / 2, z, h, d, C.Glass, M.Glass, { transparency = 0.55 })
	lib.cylY(parent, "TankFluid", x, y + 1.2 + h * 0.45, z, h * 0.85, d - 0.4, fluid or C.Slime, M.Neon, { transparency = 0.45, shadow = false })
	lib.cylY(parent, "TankCap", x, y + 1.6 + h, z, 0.8, d + 0.6, C.Char, M.Metal)
end

function lib.camera(parent, x, y, z, rotY)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	part(parent, "CamMount", Vector3.new(0.4, 1, 0.4), base * CFrame.new(0, 0.5, 0), C.Char, M.SmoothPlastic)
	part(parent, "CamBody", Vector3.new(1, 0.9, 2), base * CFrame.new(0, -0.2, -0.6) * CFrame.Angles(math.rad(-20), 0, 0), C.White, M.SmoothPlastic)
	lib.neon(parent, "CamLed", Vector3.new(0.25, 0.25, 0.1), base * CFrame.new(0, -0.1, -1.65), C.Red)
end

function lib.alarmLight(parent, x, y, z)
	return part(parent, "AlarmLight", Vector3.new(1.4, 0.8, 1.4), CFrame.new(x, y, z), rgb(255, 90, 60), M.Neon, {
		tags = { "AlarmLight" },
		shadow = false,
		shape = Enum.PartType.Ball,
	})
end

function lib.ceilingLamp(parent, x, y, z, len, withLight)
	local p = lib.neon(parent, "Lamp", Vector3.new(len or 8, 0.4, 1.4), CFrame.new(x, y, z), rgb(245, 250, 255))
	if withLight then
		lib.light(p, rgb(240, 248, 255), 26, 0.9)
	end
	return p
end

-- simple chunky car for set dressing
function lib.car(parent, x, y, z, rotY, color)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	part(parent, "CarBody", Vector3.new(6, 2.2, 12), base * CFrame.new(0, 2.1, 0), color, M.SmoothPlastic)
	part(parent, "CarCabin", Vector3.new(5.4, 2, 6), base * CFrame.new(0, 4.2, 0.6), color, M.SmoothPlastic)
	part(parent, "CarWindow", Vector3.new(5.5, 1.5, 6.1), base * CFrame.new(0, 4.3, 0.6), C.Glass, M.Glass, { transparency = 0.35 })
	for _, wx in ipairs({ -3, 3 }) do
		for _, wz in ipairs({ -4, 4 }) do
			local w = part(parent, "Wheel", Vector3.new(1, 2.4, 2.4), base * CFrame.new(wx, 1.2, wz), C.Dark, M.SmoothPlastic, { shape = Enum.PartType.Cylinder })
			local _ = w
		end
	end
	lib.neon(parent, "Headlight", Vector3.new(1.2, 0.5, 0.2), base * CFrame.new(-1.8, 2.4, -6.05), rgb(255, 250, 220))
	lib.neon(parent, "Headlight", Vector3.new(1.2, 0.5, 0.2), base * CFrame.new(1.8, 2.4, -6.05), rgb(255, 250, 220))
end

function lib.streetLight(parent, x, y, z, rotY)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	lib.cylY(parent, "LampPole", base.Position.X, y + 7, base.Position.Z, 14, 0.6, C.Char, M.Metal)
	part(parent, "LampArm", Vector3.new(0.5, 0.5, 4), base * CFrame.new(0, 14, -2), C.Char, M.Metal)
	local bulb = lib.neon(parent, "LampBulb", Vector3.new(1.6, 0.5, 2.2), base * CFrame.new(0, 13.7, -3.6), rgb(255, 245, 210))
	return bulb
end

function lib.container(parent, x, y, z, rotY, color)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	part(parent, "Container", Vector3.new(10, 10, 24), base * CFrame.new(0, 5, 0), color, M.CorrodedMetal)
	for i = -2, 2 do
		part(parent, "ContainerRib", Vector3.new(10.3, 9.6, 0.5), base * CFrame.new(0, 5, i * 5), color, M.SmoothPlastic)
	end
end

function lib.tree(parent, x, y, z, s)
	s = s or 1
	lib.cylY(parent, "Trunk", x, y + 4 * s, z, 8 * s, 1.6 * s, C.Wood, M.Wood)
	lib.ball(parent, "Canopy", x, y + 10 * s, z, 9 * s, rgb(80, 180, 70), M.Grass)
	lib.ball(parent, "Canopy", x + 2 * s, y + 12 * s, z + 1 * s, 6 * s, rgb(105, 205, 85), M.Grass)
end

-- hazard stripes on the floor (alternating yellow / dark bars)
function lib.hazard(parent, x1, z1, x2, z2, y)
	local w = math.abs(x2 - x1)
	local d = math.abs(z2 - z1)
	local n = math.floor(math.max(w, d) / 2)
	for i = 0, n - 1 do
		local color = (i % 2 == 0) and C.Yellow or C.Dark
		if w >= d then
			lib.block(parent, "Hazard", x1 + i * w / n, y, z1, x1 + (i + 1) * w / n, y + 0.08, z2, color, M.SmoothPlastic, { shadow = false })
		else
			lib.block(parent, "Hazard", x1, y, z1 + i * d / n, x2, y + 0.08, z1 + (i + 1) * d / n, color, M.SmoothPlastic, { shadow = false })
		end
	end
end

return lib
