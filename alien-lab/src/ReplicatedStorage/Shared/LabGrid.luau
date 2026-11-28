--!nonstrict
-- Pure grid math for lab plots (no Roblox services) so it can be unit-tested.

local LabConfig = require(script.Parent.LabConfig)

local LabGrid = {}

local CELLS = LabConfig.Cells
local CELL = LabConfig.Cell

function LabGrid.Footprint(itemId: string, rot: number): (number, number)
	local def = LabConfig.Items[itemId]
	if not def then
		return 0, 0
	end
	local w, d = def.size[1], def.size[2]
	if rot % 2 == 1 then
		return d, w
	end
	return w, d
end

function LabGrid.Layer(itemId: string): string
	return itemId == "FloorTile" and "floor" or "object"
end

function LabGrid.BuildBounds(level: number): (number, number)
	local b = LabConfig.BuildCells(level)
	local lo = math.floor((CELLS - b) / 2)
	return lo, lo + b - 1
end

-- Returns true if the item fits inside the buildable area for this level.
function LabGrid.InBounds(itemId: string, cx: number, cz: number, rot: number, level: number): boolean
	if typeof(cx) ~= "number" or typeof(cz) ~= "number" then
		return false
	end
	if cx ~= math.floor(cx) or cz ~= math.floor(cz) then
		return false
	end
	local w, d = LabGrid.Footprint(itemId, rot)
	if w == 0 then
		return false
	end
	local lo, hi = LabGrid.BuildBounds(level)
	return cx >= lo and cz >= lo and (cx + w - 1) <= hi and (cz + d - 1) <= hi
end

-- items: array of {id=, x=, z=, r=, uid=}
function LabGrid.Overlaps(items, itemId: string, cx: number, cz: number, rot: number, ignoreUid): boolean
	local w, d = LabGrid.Footprint(itemId, rot)
	local layer = LabGrid.Layer(itemId)
	for _, it in ipairs(items) do
		if it.uid ~= ignoreUid and LabGrid.Layer(it.id) == layer then
			local iw, id = LabGrid.Footprint(it.id, it.r or 0)
			local sepX = (cx + w - 1) < it.x or (it.x + iw - 1) < cx
			local sepZ = (cz + d - 1) < it.z or (it.z + id - 1) < cz
			if not (sepX or sepZ) then
				return true
			end
		end
	end
	return false
end

-- Local offset (studs) of the item's center from the plot center, on the plot surface.
function LabGrid.LocalOffset(itemId: string, cx: number, cz: number, rot: number): (number, number)
	local w, d = LabGrid.Footprint(itemId, rot)
	local x = (cx + w / 2 - CELLS / 2) * CELL
	local z = (cz + d / 2 - CELLS / 2) * CELL
	return x, z
end

-- Convert a local offset (studs from plot center) to the cell the item's corner would occupy.
function LabGrid.CellFromLocal(itemId: string, lx: number, lz: number, rot: number): (number, number)
	local w, d = LabGrid.Footprint(itemId, rot)
	local cx = math.floor(lx / CELL + CELLS / 2 - w / 2 + 0.5)
	local cz = math.floor(lz / CELL + CELLS / 2 - d / 2 + 0.5)
	return cx, cz
end

-- Full validation used by the server.
-- ctx = {level=, items=, unlockedPass = function(passKey) -> bool, credits=}
function LabGrid.Validate(ctx, itemId: string, cx: number, cz: number, rot: number): (boolean, string?)
	local def = LabConfig.Items[itemId]
	if not def then
		return false, "Unknown item"
	end
	if typeof(rot) ~= "number" or rot ~= math.floor(rot) or rot < 0 or rot > 3 then
		return false, "Bad rotation"
	end
	if def.level > ctx.level then
		return false, ("Requires lab level %d"):format(def.level)
	end
	if def.pass and not (ctx.unlockedPass and ctx.unlockedPass(def.pass)) then
		return false, "Requires the Lab Decor pass"
	end
	if #ctx.items >= LabConfig.MaxItems(ctx.level) then
		return false, "Item limit reached for this lab level"
	end
	if (ctx.credits or 0) < def.cost then
		return false, "Not enough credits"
	end
	if not LabGrid.InBounds(itemId, cx, cz, rot, ctx.level) then
		return false, "Outside your build area"
	end
	if LabGrid.Overlaps(ctx.items, itemId, cx, cz, rot) then
		return false, "Something is already there"
	end
	return true, nil
end

return LabGrid
