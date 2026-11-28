-- Compiles every .luau file under src/ with the real Luau compiler (via Lune).
-- Usage: lune run tools/check_syntax.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local failures, count = 0, 0
local function walk(dir)
	for _, name in ipairs(fs.readDir(dir)) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			walk(path)
		elseif name:match("%.luau$") then
			count += 1
			local ok, err = pcall(luau.compile, fs.readFile(path))
			if not ok then
				failures += 1
				print("FAIL " .. path .. "\n  " .. tostring(err):gsub("\n%[Stack.*", ""))
			end
		end
	end
end
walk("src")
walk("tools")
print(("%d files compiled, %d failed"):format(count, failures))
process.exit(failures == 0 and 0 or 1)
