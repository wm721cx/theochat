-- Player Lab District: 12 adjacent plots (3 x 4) west of the facility + hub plaza.
local lib = require("./lib")
local V3, CF, C, M, rgb = lib.Vector3, lib.CFrame, lib.C, lib.M, lib.rgb
local block, part = lib.block, lib.part

return function(ctx)
	local map = ctx.map
	local district = lib.folder(map, "LabDistrict")
	local plots = lib.folder(district, "Plots")
	local signs = lib.folder(district, "Signs")
	local deco = lib.folder(district, "Decor")
	local I = ctx.interact

	-- paving
	block(deco, "DistrictPaving", -392, 0, -92, -190, 0.4, 136, rgb(196, 204, 214), M.Concrete, { shadow = false })
	local cols = { -360, -306, -252 }
	local rows = { -60, -6, 48, 102 }
	local index = 0
	for _, z in ipairs(rows) do
		for _, x in ipairs(cols) do
			index += 1
			local plot = part(plots, "Plot", V3.new(44, 1, 44), CF.new(x, 0.9, z), rgb(222, 236, 244), M.SmoothPlastic, {
				attrs = { Index = index },
			})
			local _ = plot
			-- plot rim + corner posts
			block(deco, "PlotRim", x - 22.5, 0.4, z - 22.5, x + 22.5, 1.5, z - 22, C.Char, M.SmoothPlastic)
			block(deco, "PlotRim", x - 22.5, 0.4, z + 22, x + 22.5, 1.5, z + 22.5, C.Char, M.SmoothPlastic)
			block(deco, "PlotRim", x - 22.5, 0.4, z - 22.5, x - 22, 1.5, z + 22.5, C.Char, M.SmoothPlastic)
			block(deco, "PlotRim", x + 22, 0.4, z - 22.5, x + 22.5, 1.5, z + 22.5, C.Char, M.SmoothPlastic)
			for _, o in ipairs({ { -22, -22 }, { 22, -22 }, { -22, 22 }, { 22, 22 } }) do
				lib.cylY(deco, "PlotPost", x + o[1], 2.5, z + o[2], 4, 1.2, C.Cyan, M.SmoothPlastic)
			end
			-- owner sign (LabService draws the text)
			local sp = V3.new(x - 14, 5, z + 24.2)
			part(signs, "Sign_" .. index, V3.new(12, 4, 0.4), CF.lookAt(sp, sp + V3.new(0, 0, 1)), C.Dark, M.SmoothPlastic)
			block(deco, "SignPost", x - 14.3, 0.4, z + 24, x - 13.7, 3, z + 24.4, C.Char, M.Metal)
		end
	end
	-- hub plaza
	block(deco, "HubPlaza", -222, 0.4, -20, -192, 0.6, 80, rgb(235, 240, 246), M.Marble, { shadow = false })
	lib.neon(deco, "HubGuide", V3.new(0.6, 0.1, 96), CF.new(-207, 0.65, 30), C.Cyan)
	lib.sign(deco, "LAB DISTRICT", V3.new(-207, 14, -14), V3.new(0, 0, 1), 24, 4, { bg = rgb(20, 26, 36), color = C.Green })
	block(deco, "HubArchPost", -220, 0.4, -15, -218, 16, -13, C.Char, M.SmoothPlastic)
	block(deco, "HubArchPost", -196, 0.4, -15, -194, 16, -13, C.Char, M.SmoothPlastic)
	lib.marker(ctx.markers, "DistrictArrive", -207, 1.5, 30)
	lib.cylY(deco, "WarpPad", -207, 0.9, 64, 0.8, 9, C.Char, M.Metal)
	I(deco, "Warp", V3.new(7, 0.3, 7), CF.new(-207, 1.4, 64), C.Cyan, M.Neon, { Action = "Warp to Facility Lobby", Object = "Warp Pad", Hold = 0.6, Link = "LobbyWarpArrive" }, { shadow = false })
	lib.sign(deco, "FACILITY WARP", V3.new(-207, 9, 70), V3.new(0, 0, -1), 10, 1.8, { bg = C.Cyan, color = C.Dark })
	block(deco, "TerminalBase", -200, 0.6, 20, -196, 5, 24, C.Char, M.SmoothPlastic)
	I(deco, "LabTerminal", V3.new(3.6, 2.6, 0.4), CF.lookAt(V3.new(-198, 6.5, 22), V3.new(-210, 6.5, 22)), C.Green, M.Neon, { Action = "Open lab menu", Object = "Lab Terminal", Hold = 0 }, { shadow = false })
	block(deco, "TerminalBase", -200, 0.6, 36, -196, 5, 40, C.Char, M.SmoothPlastic)
	I(deco, "MissionBoard", V3.new(3.6, 2.6, 0.4), CF.lookAt(V3.new(-198, 6.5, 38), V3.new(-210, 6.5, 38)), C.Cyan, M.Neon, { Action = "Open missions", Object = "Mission Terminal", Hold = 0 }, { shadow = false })
	lib.plant(deco, -219, 0.6, 0, 1.2)
	lib.plant(deco, -195, 0.6, 0, 1.2)
	lib.plant(deco, -219, 0.6, 60, 1.2)
	lib.bench(deco, -217, 0.6, 30, 90, C.Green)
	-- UFO fragment secret (stuck in a planter)
	block(deco, "Planter", -228, 0.4, 92, -216, 2.4, 104, C.Concrete, M.Concrete)
	I(deco, "Secret", V3.new(3, 0.6, 3), CF.new(-222, 2.8, 98) * CF.Angles(math.rad(25), 0, math.rad(10)), rgb(200, 210, 225), M.Foil, {
		Action = "Inspect",
		Object = "Strange Metal",
		Hold = 0.6,
		SecretId = "ufo_fragment",
		Text = "A curved shard of silver metal, warm to the touch. Faint symbols glow when you look away. Definitely not a hubcap.",
	})
	for i = 0, 3 do
		lib.streetLight(deco, -390 + i * 0.1, 0.4, -60 + i * 54 + 27, 90)
	end
end
