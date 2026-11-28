--!nonstrict
-- Small shared helpers.

local Util = {}

function Util.FormatNumber(n: number): string
	n = math.floor(n or 0)
	local s = tostring(math.abs(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (n < 0 and "-" or "") .. out
end

function Util.FormatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local m = math.floor(seconds / 60)
	local s = seconds % 60
	if m >= 60 then
		return ("%dh %02dm"):format(math.floor(m / 60), m % 60)
	end
	return ("%d:%02d"):format(m, s)
end

function Util.DeepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local c = {}
	for k, v in pairs(t) do
		c[k] = Util.DeepCopy(v)
	end
	return c
end

-- Fill missing keys in `data` from `template` (recursive). Used for save migrations.
function Util.Reconcile(data, template)
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = Util.DeepCopy(v)
		elseif type(v) == "table" and type(data[k]) == "table" and next(v) ~= nil and #v == 0 then
			Util.Reconcile(data[k], v)
		end
	end
	return data
end

-- Simple per-key rate limiter: returns true if allowed.
function Util.NewRateLimiter(maxPerWindow: number, window: number)
	local buckets = {}
	return function(key): boolean
		local now = os.clock()
		local b = buckets[key]
		if not b or now - b.start > window then
			buckets[key] = { start = now, count = 1 }
			return true
		end
		b.count += 1
		return b.count <= maxPerWindow
	end, function(key)
		buckets[key] = nil
	end
end

function Util.SplitCsv(s: string?)
	local out = {}
	if not s or s == "" then
		return out
	end
	for item in string.gmatch(s, "[^,]+") do
		out[(item:gsub("^%s+", ""):gsub("%s+$", ""))] = true
	end
	return out
end

-- Point inside an (optionally rotated) box part
function Util.PointInPart(point: Vector3, part: BasePart): boolean
	local rel = part.CFrame:PointToObjectSpace(point)
	local h = part.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

return Util
