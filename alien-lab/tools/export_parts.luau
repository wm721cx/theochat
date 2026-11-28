-- Exports every BasePart in the built place to JSON (for previews / Blender renders).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local game = roblox.deserializePlace(fs.readFile("build/AlienLab.rbxlx"))
local out = {}
for _, d in ipairs(game:GetService("Workspace"):GetDescendants()) do
	if d:IsA("BasePart") then
		local cf = d.CFrame
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		local shape = "Block"
		if d:IsA("Part") then
			shape = d.Shape.Name
		elseif d:IsA("WedgePart") then
			shape = "Wedge"
		elseif d:IsA("TrussPart") then
			shape = "Truss"
		end
		table.insert(out, {
			n = d.Name,
			s = { d.Size.X, d.Size.Y, d.Size.Z },
			p = { x, y, z },
			r = { r00, r01, r02, r10, r11, r12, r20, r21, r22 },
			c = { math.floor(d.Color.R * 255 + 0.5), math.floor(d.Color.G * 255 + 0.5), math.floor(d.Color.B * 255 + 0.5) },
			m = d.Material.Name,
			t = d.Transparency,
			sh = shape,
			path = d:GetFullName(),
		})
	end
end
fs.writeFile("build/parts.json", serde.encode("json", out))
print("exported", #out, "parts")
