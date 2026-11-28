--!nonstrict
-- Builds lab-item models out of primitive parts (no uploaded meshes needed).
-- Used by the server for placed items and by the client for the build preview ghost.
-- Every model's pivot is the bottom-center of its footprint.

local LabConfig = require(script.Parent.LabConfig)
local LabGrid = require(script.Parent.LabGrid)

local PropLibrary = {}

local WHITE = Color3.fromRGB(236, 240, 245)
local GRAY = Color3.fromRGB(170, 178, 190)
local CHAR = Color3.fromRGB(52, 56, 66)
local CYAN = Color3.fromRGB(0, 200, 255)
local GREEN = Color3.fromRGB(120, 255, 90)

local function part(model, name, size, cf, color, material, shape, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color or WHITE
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Transparency = transparency or 0
	p.Parent = model
	return p
end

local function cyl(model, name, height, diameter, cf, color, material, transparency)
	-- vertical cylinder: Roblox cylinders run along X, so rotate onto Y
	return part(
		model,
		name,
		Vector3.new(height, diameter, diameter),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		Enum.PartType.Cylinder,
		transparency
	)
end

local function neon(model, name, size, cf, color)
	local p = part(model, name, size, cf, color or CYAN, Enum.Material.Neon)
	p.CastShadow = false
	return p
end

local builders = {}

builders.FloorTile = function(m, W, D)
	part(m, "Tile", Vector3.new(W - 0.1, 0.3, D - 0.1), CFrame.new(0, 0.15, 0), Color3.fromRGB(210, 240, 250))
	neon(m, "Edge", Vector3.new(W - 0.4, 0.05, 0.25), CFrame.new(0, 0.32, D / 2 - 0.3))
end

builders.Wall = function(m, W, D)
	part(m, "Panel", Vector3.new(W, 10, 1), CFrame.new(0, 5, 0), WHITE)
	part(m, "Trim", Vector3.new(W, 1.2, 1.2), CFrame.new(0, 0.6, 0), CHAR)
	neon(m, "Strip", Vector3.new(W, 0.3, 1.25), CFrame.new(0, 3, 0))
end

builders.GlassWall = function(m, W, D)
	part(m, "Glass", Vector3.new(W, 9, 0.5), CFrame.new(0, 5.3, 0), Color3.fromRGB(180, 230, 255), Enum.Material.Glass, nil, 0.55)
	part(m, "Base", Vector3.new(W, 0.8, 1.2), CFrame.new(0, 0.4, 0), CHAR)
	part(m, "Top", Vector3.new(W, 0.6, 1.2), CFrame.new(0, 10, 0), GRAY)
end

builders.Desk = function(m, W, D)
	part(m, "Top", Vector3.new(W - 0.6, 0.6, D - 0.8), CFrame.new(0, 3.3, 0), WHITE)
	part(m, "LegL", Vector3.new(0.6, 3, D - 1.2), CFrame.new(-W / 2 + 0.8, 1.5, 0), CHAR)
	part(m, "LegR", Vector3.new(0.6, 3, D - 1.2), CFrame.new(W / 2 - 0.8, 1.5, 0), CHAR)
	part(m, "Paper", Vector3.new(1.4, 0.05, 1.8), CFrame.new(-1.5, 3.63, 0.2) * CFrame.Angles(0, 0.3, 0), Color3.fromRGB(255, 255, 240))
	cyl(m, "Beaker", 1.2, 0.7, CFrame.new(2, 4.2, 0), Color3.fromRGB(150, 255, 120), Enum.Material.Glass, 0.3)
end

builders.Plant = function(m)
	cyl(m, "Pot", 1.6, 2, CFrame.new(0, 0.8, 0), Color3.fromRGB(240, 130, 60))
	part(m, "Leaves", Vector3.new(2.6, 2.6, 2.6), CFrame.new(0, 2.8, 0), Color3.fromRGB(80, 190, 70), Enum.Material.Grass, Enum.PartType.Ball)
	part(m, "Leaves2", Vector3.new(1.8, 1.8, 1.8), CFrame.new(0.4, 3.9, 0.3), Color3.fromRGB(100, 215, 80), Enum.Material.Grass, Enum.PartType.Ball)
end

builders.Lamp = function(m)
	cyl(m, "Base", 0.4, 1.6, CFrame.new(0, 0.2, 0), CHAR)
	cyl(m, "Pole", 5.4, 0.3, CFrame.new(0, 3, 0), GRAY, Enum.Material.Metal)
	local bulb = part(m, "Bulb", Vector3.new(1.4, 1.4, 1.4), CFrame.new(0, 6, 0), Color3.fromRGB(255, 245, 200), Enum.Material.Neon, Enum.PartType.Ball)
	local l = Instance.new("PointLight")
	l.Range = 14
	l.Brightness = 1.2
	l.Color = Color3.fromRGB(255, 240, 210)
	l.Parent = bulb
end

builders.Terminal = function(m)
	part(m, "Body", Vector3.new(2.6, 3.4, 1.6), CFrame.new(0, 1.7, 0.4), CHAR)
	part(m, "Screen", Vector3.new(2.6, 2, 0.3), CFrame.new(0, 4.3, 0.1) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(30, 34, 40))
	neon(m, "Display", Vector3.new(2.2, 1.6, 0.05), CFrame.new(0, 4.32, -0.08) * CFrame.Angles(math.rad(-12), 0, 0))
	neon(m, "Keys", Vector3.new(2, 0.08, 0.8), CFrame.new(0, 3.42, -0.1), Color3.fromRGB(120, 255, 160))
end

builders.SpecimenTank = function(m)
	cyl(m, "Base", 1, 3.2, CFrame.new(0, 0.5, 0), CHAR, Enum.Material.Metal)
	cyl(m, "Glass", 4.6, 2.8, CFrame.new(0, 3.3, 0), Color3.fromRGB(170, 255, 170), Enum.Material.Glass, 0.5)
	cyl(m, "Fluid", 3.8, 2.5, CFrame.new(0, 3, 0), Color3.fromRGB(120, 255, 100), Enum.Material.Neon, 0.55)
	part(m, "Specimen", Vector3.new(1.1, 1.3, 1.1), CFrame.new(0, 3.4, 0), Color3.fromRGB(80, 170, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	cyl(m, "Cap", 0.6, 3.2, CFrame.new(0, 5.9, 0), CHAR, Enum.Material.Metal)
end

builders.Shelf = function(m, W, D)
	for i = 0, 2 do
		part(m, "Board" .. i, Vector3.new(W - 0.6, 0.35, D - 1), CFrame.new(0, 0.8 + i * 2.4, 0), GRAY, Enum.Material.Metal)
	end
	part(m, "SideL", Vector3.new(0.35, 6.2, D - 1), CFrame.new(-W / 2 + 0.5, 3.1, 0), CHAR)
	part(m, "SideR", Vector3.new(0.35, 6.2, D - 1), CFrame.new(W / 2 - 0.5, 3.1, 0), CHAR)
	local colors = { Color3.fromRGB(255, 200, 60), Color3.fromRGB(80, 180, 255), Color3.fromRGB(255, 110, 110) }
	for i = 0, 2 do
		part(m, "Box" .. i, Vector3.new(1.6, 1.4, 1.6), CFrame.new(-2.2 + i * 2.2, 1.7 + (i % 2) * 2.4, 0), colors[i + 1])
	end
end

builders.Centrifuge = function(m)
	cyl(m, "Body", 2.4, 3.4, CFrame.new(0, 1.2, 0), WHITE)
	cyl(m, "Lid", 0.5, 3.2, CFrame.new(0, 2.65, 0), Color3.fromRGB(160, 220, 255), Enum.Material.Glass, 0.3)
	neon(m, "Ring", Vector3.new(3.45, 0.25, 3.45), CFrame.new(0, 2.2, 0))
end

builders.Pod = function(m, W, D)
	cyl(m, "Base", 1.2, 6.6, CFrame.new(0, 0.6, 0), CHAR, Enum.Material.Metal)
	cyl(m, "Glass", 7, 5.6, CFrame.new(0, 4.7, 0), Color3.fromRGB(190, 240, 255), Enum.Material.Glass, 0.55)
	cyl(m, "Cap", 1, 6.6, CFrame.new(0, 8.7, 0), CHAR, Enum.Material.Metal)
	neon(m, "RingLow", Vector3.new(6.7, 0.3, 6.7), CFrame.new(0, 1.25, 0))
	neon(m, "RingHigh", Vector3.new(6.7, 0.3, 6.7), CFrame.new(0, 8.15, 0))
	part(m, "Alien", Vector3.new(1.8, 2.2, 1.8), CFrame.new(0, 4.8, 0), Color3.fromRGB(110, 205, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
end

builders.Generator = function(m, W, D)
	part(m, "Body", Vector3.new(W - 1.4, 4, D - 2), CFrame.new(0, 2, 0), Color3.fromRGB(255, 190, 40))
	part(m, "Panel", Vector3.new(W - 2.4, 2.4, 0.3), CFrame.new(0, 2.4, -(D - 2) / 2 - 0.1), CHAR)
	neon(m, "Light", Vector3.new(0.8, 0.8, 0.2), CFrame.new(-1.5, 3, -(D - 2) / 2 - 0.3), Color3.fromRGB(120, 255, 100))
	cyl(m, "Exhaust", 3, 1, CFrame.new(1.8, 5.2, 0.8), GRAY, Enum.Material.Metal)
	part(m, "Stripe", Vector3.new(W - 1.38, 0.5, D - 1.98), CFrame.new(0, 0.6, 0), CHAR)
end

builders.HoloTable = function(m, W, D)
	cyl(m, "Base", 3, 4, CFrame.new(0, 1.5, 0), CHAR)
	cyl(m, "Top", 0.5, 6.4, CFrame.new(0, 3.2, 0), WHITE)
	neon(m, "Disc", Vector3.new(6, 0.1, 6), CFrame.new(0, 3.5, 0))
	local holo = part(m, "Hologram", Vector3.new(2.6, 2.6, 2.6), CFrame.new(0, 5.4, 0), CYAN, Enum.Material.ForceField, Enum.PartType.Ball)
	holo.CastShadow = false
end

local function statue(m, color, material)
	part(m, "Plinth", Vector3.new(3.4, 1.2, 3.4), CFrame.new(0, 0.6, 0), CHAR)
	part(m, "Body", Vector3.new(1.4, 2.6, 1), CFrame.new(0, 2.5, 0), color, material)
	local head = part(m, "Head", Vector3.new(2.4, 2.4, 2.4), CFrame.new(0, 4.8, 0), color, material, Enum.PartType.Ball)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1, 1.2, 0.95)
	mesh.Parent = head
	for _, side in ipairs({ -1, 1 }) do
		local eye = part(m, "Eye", Vector3.new(0.9, 0.5, 0.3), CFrame.new(side * 0.5, 4.75, -1.05) * CFrame.Angles(0, 0, side * math.rad(-25)), Color3.fromRGB(15, 15, 20))
		local em = Instance.new("SpecialMesh")
		em.MeshType = Enum.MeshType.Sphere
		em.Parent = eye
	end
end

builders.AlienStatue = function(m)
	statue(m, Color3.fromRGB(200, 205, 215), Enum.Material.Marble)
end

builders.GoldStatue = function(m)
	statue(m, Color3.fromRGB(255, 200, 40), Enum.Material.Foil)
end

builders.Teleporter = function(m, W, D)
	cyl(m, "Pad", 0.8, 7, CFrame.new(0, 0.4, 0), CHAR, Enum.Material.Metal)
	neon(m, "Glow", Vector3.new(6.2, 0.1, 6.2), CFrame.new(0, 0.85, 0), Color3.fromRGB(200, 120, 255))
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		cyl(m, "Coil" .. i, 5, 0.6, CFrame.new(math.cos(a) * 3, 3, math.sin(a) * 3), GRAY, Enum.Material.Metal)
		neon(m, "Tip" .. i, Vector3.new(0.9, 0.9, 0.9), CFrame.new(math.cos(a) * 3, 5.7, math.sin(a) * 3), Color3.fromRGB(200, 120, 255))
	end
end

builders.Reactor = function(m, W, D)
	cyl(m, "Base", 1.5, 11, CFrame.new(0, 0.75, 0), CHAR, Enum.Material.Metal)
	cyl(m, "Core", 8, 5, CFrame.new(0, 5.5, 0), Color3.fromRGB(120, 255, 90), Enum.Material.Neon, 0.2)
	cyl(m, "Shell", 8.2, 6, CFrame.new(0, 5.5, 0), Color3.fromRGB(200, 240, 255), Enum.Material.Glass, 0.6)
	cyl(m, "Top", 1.5, 9, CFrame.new(0, 10.2, 0), WHITE)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		part(m, "Strut" .. i, Vector3.new(0.8, 9, 0.8), CFrame.new(math.cos(a) * 4, 5.5, math.sin(a) * 4), Color3.fromRGB(255, 190, 40))
	end
	local core = m:FindFirstChild("Core")
	local l = Instance.new("PointLight")
	l.Color = GREEN
	l.Range = 18
	l.Brightness = 1.4
	l.Parent = core
end

builders.NeonSign = function(m, W, D)
	part(m, "Board", Vector3.new(W - 0.5, 3.4, 0.6), CFrame.new(0, 4.5, 0), Color3.fromRGB(30, 30, 40))
	part(m, "Post", Vector3.new(0.5, 3, 0.5), CFrame.new(0, 1.5, 0), CHAR)
	-- L A B letters as neon bars
	local c = Color3.fromRGB(255, 70, 200)
	neon(m, "L1", Vector3.new(0.35, 2.4, 0.2), CFrame.new(-2.6, 4.5, -0.35), c)
	neon(m, "L2", Vector3.new(1.2, 0.35, 0.2), CFrame.new(-2.1, 3.45, -0.35), c)
	neon(m, "A1", Vector3.new(0.35, 2.4, 0.2), CFrame.new(-0.8, 4.5, -0.35), c)
	neon(m, "A2", Vector3.new(0.35, 2.4, 0.2), CFrame.new(0.4, 4.5, -0.35), c)
	neon(m, "A3", Vector3.new(1.2, 0.35, 0.2), CFrame.new(-0.2, 5.5, -0.35), c)
	neon(m, "A4", Vector3.new(1.2, 0.35, 0.2), CFrame.new(-0.2, 4.5, -0.35), c)
	neon(m, "B1", Vector3.new(0.35, 2.4, 0.2), CFrame.new(1.6, 4.5, -0.35), c)
	neon(m, "B2", Vector3.new(1, 0.35, 0.2), CFrame.new(2.1, 5.55, -0.35), c)
	neon(m, "B3", Vector3.new(1, 0.35, 0.2), CFrame.new(2.1, 4.5, -0.35), c)
	neon(m, "B4", Vector3.new(1, 0.35, 0.2), CFrame.new(2.1, 3.45, -0.35), c)
	neon(m, "B5", Vector3.new(0.35, 2.3, 0.2), CFrame.new(2.7, 4.5, -0.35), c)
end

builders.Aquarium = function(m, W, D)
	part(m, "Stand", Vector3.new(W - 0.6, 2.4, D - 1), CFrame.new(0, 1.2, 0), CHAR)
	part(m, "Water", Vector3.new(W - 0.8, 3.2, D - 1.2), CFrame.new(0, 4, 0), Color3.fromRGB(80, 200, 255), Enum.Material.Glass, nil, 0.45)
	part(m, "Sand", Vector3.new(W - 1, 0.4, D - 1.4), CFrame.new(0, 2.6, 0), Color3.fromRGB(240, 220, 160), Enum.Material.Sand)
	for i = 0, 2 do
		local f = part(m, "Fish" .. i, Vector3.new(0.7, 0.45, 0.3), CFrame.new(-2 + i * 1.8, 3.6 + (i % 2) * 0.8, 0), Color3.fromRGB(255, 150 + i * 30, 60), Enum.Material.Neon, Enum.PartType.Ball)
		f.CastShadow = false
	end
end

builders.DiscoFloor = function(m, W, D)
	local colors = {
		Color3.fromRGB(255, 70, 200),
		Color3.fromRGB(0, 200, 255),
		Color3.fromRGB(255, 220, 60),
		Color3.fromRGB(120, 255, 90),
	}
	local n = 4
	local s = (W - 0.2) / n
	for ix = 0, n - 1 do
		for iz = 0, n - 1 do
			local tile = neon(m, ("T%d_%d"):format(ix, iz), Vector3.new(s - 0.1, 0.3, s - 0.1), CFrame.new(-W / 2 + 0.1 + s * (ix + 0.5), 0.15, -D / 2 + 0.1 + s * (iz + 0.5)), colors[((ix + iz) % #colors) + 1])
			tile.Material = Enum.Material.Neon
		end
	end
end

-- Builds the model for an item. Returns Model (pivot = bottom center, unrotated).
-- Position it with model:PivotTo(PropLibrary.WorldCFrame(...)).
function PropLibrary.Build(itemId: string)
	local def = LabConfig.Items[itemId]
	assert(def, "unknown lab item " .. tostring(itemId))
	local w, d = def.size[1] * LabConfig.Cell, def.size[2] * LabConfig.Cell
	local model = Instance.new("Model")
	model.Name = itemId
	local base = part(model, "Base", Vector3.new(w - 0.2, 0.2, d - 0.2), CFrame.new(0, 0.1, 0), CHAR, Enum.Material.SmoothPlastic, nil, 1)
	base.CanCollide = false
	model.PrimaryPart = base
	local b = builders[itemId]
	if b then
		b(model, w, d)
	end
	model.WorldPivot = CFrame.new()
	return model
end

function PropLibrary.WorldCFrame(plotCFrame: CFrame, itemId: string, cx: number, cz: number, rot: number): CFrame
	local lx, lz = LabGrid.LocalOffset(itemId, cx, cz, rot)
	return plotCFrame * CFrame.new(lx, 0, lz) * CFrame.Angles(0, math.rad(90 * rot), 0)
end

return PropLibrary
