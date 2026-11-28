--!nonstrict
-- Player-owned lab plots: sizes, level curve, build catalog.

local LabConfig = {}

LabConfig.PlotSize = 44 -- studs (square)
LabConfig.Cell = 4 -- grid cell size in studs
LabConfig.Cells = 11 -- PlotSize / Cell

-- Buildable area (in cells, centered) per lab level
function LabConfig.BuildCells(level: number): number
	if level >= 7 then
		return 11
	elseif level >= 5 then
		return 10
	elseif level >= 3 then
		return 9
	else
		return 7
	end
end

function LabConfig.MaxItems(level: number): number
	return math.min(12 + (level - 1) * 5, 70)
end

function LabConfig.XpForLevel(level: number): number
	return math.floor(150 * (level ^ 1.3) + 0.5)
end

LabConfig.MaxLevel = 10
LabConfig.BaseSlots = 1 -- saved layout slots without the Extra Lab Slots pass
LabConfig.PassSlots = 3 -- with the pass
LabConfig.ResearchTickSeconds = 60
LabConfig.ResearchCapPerTick = 30

-- Catalog. size = {w, d} in cells. research = lab XP per tick while you're online.
-- pass = gamepass key required (cosmetic decorations only).
LabConfig.Items = {
	Wall = { name = "Wall Panel", size = { 1, 1 }, level = 1, cost = 15, category = "Structure" },
	GlassWall = { name = "Glass Wall", size = { 1, 1 }, level = 2, cost = 25, category = "Structure" },
	FloorTile = { name = "Cyan Floor Tile", size = { 1, 1 }, level = 1, cost = 8, category = "Structure" },
	Desk = { name = "Lab Desk", size = { 2, 1 }, level = 1, cost = 60, category = "Furniture" },
	Plant = { name = "Potted Plant", size = { 1, 1 }, level = 1, cost = 20, category = "Decor" },
	Lamp = { name = "Floor Lamp", size = { 1, 1 }, level = 1, cost = 30, category = "Decor" },
	Terminal = { name = "Research Terminal", size = { 1, 1 }, level = 1, cost = 80, research = 3, category = "Research" },
	SpecimenTank = { name = "Specimen Tank", size = { 1, 1 }, level = 2, cost = 120, research = 4, category = "Research" },
	Shelf = { name = "Storage Shelf", size = { 2, 1 }, level = 2, cost = 90, category = "Furniture" },
	Centrifuge = { name = "Centrifuge", size = { 1, 1 }, level = 3, cost = 150, research = 5, category = "Research" },
	Pod = { name = "Containment Pod", size = { 2, 2 }, level = 3, cost = 300, research = 6, category = "Research" },
	Generator = { name = "Generator", size = { 2, 2 }, level = 4, cost = 350, category = "Machines" },
	HoloTable = { name = "Hologram Table", size = { 2, 2 }, level = 5, cost = 450, research = 8, category = "Research" },
	AlienStatue = { name = "Alien Statue", size = { 1, 1 }, level = 6, cost = 500, category = "Decor" },
	Teleporter = { name = "Teleporter Pad", size = { 2, 2 }, level = 7, cost = 800, category = "Machines" },
	Reactor = { name = "Mega Reactor", size = { 3, 3 }, level = 9, cost = 1500, research = 14, category = "Machines" },
	-- Lab Decor Pack (gamepass) — cosmetic only
	NeonSign = { name = "Neon 'LAB' Sign", size = { 2, 1 }, level = 1, cost = 0, pass = "LabDecor", category = "Decor" },
	Aquarium = { name = "Alien Aquarium", size = { 2, 1 }, level = 1, cost = 0, pass = "LabDecor", category = "Decor" },
	GoldStatue = { name = "Gold Alien Statue", size = { 1, 1 }, level = 1, cost = 0, pass = "LabDecor", category = "Decor" },
	DiscoFloor = { name = "Disco Floor", size = { 2, 2 }, level = 1, cost = 0, pass = "LabDecor", category = "Decor" },
}

LabConfig.ItemOrder = {
	"FloorTile", "Wall", "GlassWall", "Desk", "Plant", "Lamp", "Terminal", "SpecimenTank", "Shelf",
	"Centrifuge", "Pod", "Generator", "HoloTable", "AlienStatue", "Teleporter", "Reactor",
	"NeonSign", "Aquarium", "GoldStatue", "DiscoFloor",
}

return LabConfig
