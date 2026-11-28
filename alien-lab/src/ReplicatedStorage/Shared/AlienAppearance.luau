--!nonstrict
-- Builds the ALIEN LAB alien family look out of primitive parts welded to a character.
-- One shared base (big egg-shaped head, large dark eyes, narrow jaw) + per-variant
-- proportions, glowing chevron markings, wings (Flying) and energy motes (Teleport).
--
-- Honest note: this is a "model swap" style transformation (parts are rebuilt on the
-- character during the transform VFX), not a true mesh morph.

local AlienConfig = require(script.Parent.AlienConfig)

local AlienAppearance = {}

local FOLDER = "AlienParts"

local R6_MAP = {
	UpperTorso = "Torso",
	LowerTorso = "Torso",
	LeftUpperArm = "Left Arm",
	LeftLowerArm = "Left Arm",
	LeftHand = "Left Arm",
	RightUpperArm = "Right Arm",
	RightLowerArm = "Right Arm",
	RightHand = "Right Arm",
	LeftUpperLeg = "Left Leg",
	LeftLowerLeg = "Left Leg",
	LeftFoot = "Left Leg",
	RightUpperLeg = "Right Leg",
	RightLowerLeg = "Right Leg",
	RightFoot = "Right Leg",
}

local BODY_PARTS = {
	"Head", "UpperTorso", "LowerTorso",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
	"Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg",
}

local SKINS = {
	Chrome = { material = Enum.Material.Foil, tint = 0.55, tintColor = Color3.fromRGB(225, 230, 240) },
	Galaxy = { material = Enum.Material.SmoothPlastic, tint = 0.75, tintColor = Color3.fromRGB(35, 20, 70), stars = true },
}
AlienAppearance.SkinOrder = { "Chrome", "Galaxy" }

local function getPart(model, name)
	local p = model:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		return p
	end
	local alt = R6_MAP[name]
	if alt then
		p = model:FindFirstChild(alt)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

local function makePart(folder, name, size, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	if shape then
		p.Shape = shape
	end
	p.Parent = folder
	return p
end

local function ellipsoid(folder, name, size, color, material)
	local p = makePart(folder, name, Vector3.new(1, 1, 1), color, material)
	p.Size = size
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function attach(p, target, offset: CFrame)
	p.CFrame = target.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = target
	w.Part1 = p
	w.Parent = p
	return p
end

local function lerpColor(a: Color3, b: Color3, t: number)
	return a:Lerp(b, t)
end

-- Colors for a form after applying an optional cosmetic skin.
function AlienAppearance.Colors(formKey: string, skinKey: string?)
	local form = AlienConfig.Forms[formKey] or AlienConfig.Forms.Basic
	local skin = form.Skin
	local dark = form.SkinDark
	local glow = form.Glow
	local material = Enum.Material.SmoothPlastic
	local s = skinKey and SKINS[skinKey]
	if s then
		skin = lerpColor(skin, s.tintColor, s.tint)
		dark = lerpColor(dark, s.tintColor, s.tint * 0.8)
		material = s.material
	end
	-- Strong alien: dark body with red head/shoulders (per approved concept)
	local body = formKey == "Strong" and dark or skin
	return {
		Head = skin,
		Body = body,
		Accent = formKey == "Strong" and skin or dark,
		Glow = glow,
		Material = material,
		Stars = s and s.stars or false,
	}
end

-- Decorate a set of body parts (real character or display rig) with the alien look.
-- container: Instance the AlienParts folder goes into.
function AlienAppearance.Decorate(model: Instance, formKey: string, skinKey: string?)
	local old = model:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER

	local c = AlienAppearance.Colors(formKey, skinKey)
	local head = getPart(model, "Head")
	local upper = getPart(model, "UpperTorso")
	if not head or not upper then
		folder.Parent = model
		return folder
	end

	-- Body colors
	for _, name in ipairs(BODY_PARTS) do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") and name ~= "Head" then
			p.Color = c.Body
			p.Material = c.Material
		end
	end
	head.Transparency = 1
	for _, d in ipairs(head:GetChildren()) do
		if d:IsA("Decal") then
			d.Transparency = 1
		end
	end

	-- Head: big cranium + narrow jaw (inverted egg), scaled from the real head size
	local hs = head.Size.Y
	local headScale = (AlienConfig.Forms[formKey] or AlienConfig.Forms.Basic).Scale.Head
	local H = hs * 2.35 * headScale
	local cranium = ellipsoid(folder, "Cranium", Vector3.new(H * 0.92, H * 0.82, H * 0.9), c.Head, c.Material)
	attach(cranium, head, CFrame.new(0, hs * 0.55 + H * 0.12, 0))
	local jaw = ellipsoid(folder, "Jaw", Vector3.new(H * 0.5, H * 0.55, H * 0.52), c.Head, c.Material)
	attach(jaw, head, CFrame.new(0, hs * 0.05, -H * 0.04))
	local neck = makePart(folder, "Neck", Vector3.new(hs * 0.55, hs * 0.5, hs * 0.55), c.Body, c.Material, Enum.PartType.Cylinder)
	attach(neck, head, CFrame.new(0, -hs * 0.45, 0) * CFrame.Angles(0, 0, math.rad(90)))

	-- Eyes: large, dark, tilted, with a bright glint (the family's signature)
	for _, side in ipairs({ -1, 1 }) do
		local eye = ellipsoid(folder, "Eye", Vector3.new(H * 0.36, H * 0.2, H * 0.1), Color3.fromRGB(10, 10, 14), Enum.Material.SmoothPlastic)
		attach(
			eye,
			head,
			CFrame.new(side * H * 0.19, hs * 0.55 + H * 0.02, -H * 0.4)
				* CFrame.Angles(0, side * math.rad(18), side * math.rad(-28))
		)
		local glint = ellipsoid(folder, "Glint", Vector3.new(H * 0.11, H * 0.08, H * 0.04), Color3.new(1, 1, 1), Enum.Material.Neon)
		glint.CastShadow = false
		attach(glint, eye, CFrame.new(-side * H * 0.04, H * 0.02, -H * 0.045))
	end

	-- Head markings (variants): two glowing stripes running back over the cranium
	if formKey ~= "Basic" then
		for _, side in ipairs({ -1, 1 }) do
			local stripe = makePart(folder, "HeadStripe", Vector3.new(H * 0.08, H * 0.32, H * 0.06), c.Glow, Enum.Material.Neon)
			stripe.CastShadow = false
			attach(stripe, cranium, CFrame.new(side * H * 0.16, H * 0.22, -H * 0.36) * CFrame.Angles(math.rad(-35), 0, side * math.rad(-14)))
		end
	end

	-- Chest chevron "V"
	local ts = upper.Size
	local function chevron(target, size: Vector3, frontZ: number, y: number, scale: number)
		for _, side in ipairs({ -1, 1 }) do
			local bar = makePart(folder, "Chevron", Vector3.new(size.X * 0.42 * scale, size.Y * 0.13 * scale, 0.08), c.Glow, Enum.Material.Neon)
			bar.CastShadow = false
			attach(bar, target, CFrame.new(side * size.X * 0.17 * scale, y, frontZ) * CFrame.Angles(0, 0, side * math.rad(35)))
		end
	end
	if formKey == "Basic" then
		-- Basic: no glow, darker organic spots like the green concept sheet
		local spots = {
			{ "UpperTorso", Vector3.new(0.25, 0.15, -0.5) },
			{ "UpperTorso", Vector3.new(-0.3, -0.2, -0.5) },
			{ "LeftUpperLeg", Vector3.new(0.1, 0.1, -0.5) },
			{ "RightLowerLeg", Vector3.new(-0.1, 0.0, -0.5) },
			{ "LeftUpperArm", Vector3.new(0.0, 0.1, -0.5) },
		}
		for _, s in ipairs(spots) do
			local bp = getPart(model, s[1])
			if bp then
				local sz = math.min(bp.Size.X, bp.Size.Y) * 0.45
				local spot = ellipsoid(folder, "Spot", Vector3.new(sz, sz * 0.8, 0.12), c.Accent, c.Material)
				attach(spot, bp, CFrame.new(s[2].X * bp.Size.X, s[2].Y * bp.Size.Y, s[2].Z * bp.Size.Z - 0.02))
			end
		end
		local crown = ellipsoid(folder, "CrownSpot", Vector3.new(H * 0.3, H * 0.08, H * 0.24), c.Accent, c.Material)
		attach(crown, cranium, CFrame.new(H * 0.15, H * 0.36, -H * 0.08) * CFrame.Angles(math.rad(-10), 0, math.rad(-15)))
	else
		chevron(upper, ts, -ts.Z * 0.5 - 0.02, ts.Y * 0.12, 1)
		-- limb chevrons
		for _, limb in ipairs({ "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg" }) do
			local bp = getPart(model, limb)
			if bp then
				local sz = bp.Size
				local scale = 0.9
				if bp.Name == "Left Arm" or bp.Name == "Right Arm" or bp.Name == "Left Leg" or bp.Name == "Right Leg" then
					scale = 0.6 -- R6 long limbs
				end
				chevron(bp, Vector3.new(sz.X * 1.5, sz.X * 1.4, sz.Z), -sz.Z * 0.5 - 0.02, 0, scale)
			end
		end
	end

	-- Strong: chunky red shoulder pads + glowing knuckles
	if formKey == "Strong" then
		for _, limb in ipairs({ "LeftUpperArm", "RightUpperArm" }) do
			local bp = getPart(model, limb)
			if bp then
				local pad = ellipsoid(folder, "ShoulderPad", Vector3.new(bp.Size.X * 1.7, bp.Size.X * 1.2, bp.Size.Z * 1.7), c.Head, c.Material)
				attach(pad, bp, CFrame.new(0, bp.Size.Y * 0.32, 0))
			end
		end
		for _, limb in ipairs({ "LeftHand", "RightHand" }) do
			local bp = getPart(model, limb)
			if bp then
				local fist = ellipsoid(folder, "Fist", Vector3.new(bp.Size.X * 1.8, bp.Size.Y * 1.6, bp.Size.Z * 1.8), c.Body, c.Material)
				attach(fist, bp, CFrame.new(0, -bp.Size.Y * 0.1, 0))
			end
		end
	end

	-- Flying: membrane fins with neon edges on the back
	if formKey == "Flying" then
		for _, side in ipairs({ -1, 1 }) do
			local fin = Instance.new("WedgePart")
			fin.Name = "Wing"
			fin.Size = Vector3.new(0.2, ts.Y * 1.0, ts.X * 1.3)
			fin.Color = c.Body
			fin.Material = c.Material
			fin.CanCollide = false
			fin.CanQuery = false
			fin.CanTouch = false
			fin.Massless = true
			fin.Parent = folder
			attach(fin, upper, CFrame.new(side * ts.X * 0.75, ts.Y * 0.25, ts.Z * 0.55) * CFrame.Angles(0, side * math.rad(-90 + 25), math.rad(10)))
			local edge = makePart(folder, "WingEdge", Vector3.new(0.12, 0.18, ts.X * 1.35), c.Glow, Enum.Material.Neon)
			edge.CastShadow = false
			attach(edge, fin, CFrame.new(0, ts.Y * 0.5, 0))
		end
	end

	-- Teleport: floating energy motes around the head
	if formKey == "Teleport" then
		for i = 1, 3 do
			local a = (i / 3) * math.pi * 2
			local mote = makePart(folder, "Mote", Vector3.new(0.35, 0.35, 0.35), c.Glow, Enum.Material.Neon, Enum.PartType.Ball)
			mote.CastShadow = false
			attach(mote, head, CFrame.new(math.cos(a) * H * 0.62, hs * 0.5 + H * 0.3, math.sin(a) * H * 0.62))
		end
		local halo = makePart(folder, "Halo", Vector3.new(0.15, H * 0.9, H * 0.9), c.Glow, Enum.Material.Neon, Enum.PartType.Cylinder)
		halo.Transparency = 0.6
		halo.CastShadow = false
		attach(halo, head, CFrame.new(0, hs * 0.5 + H * 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)))
	end

	-- Galaxy skin: twinkling star dots
	if c.Stars then
		local i = 0
		for _, name in ipairs({ "UpperTorso", "LeftUpperLeg", "RightUpperArm", "LowerTorso" }) do
			local bp = getPart(model, name)
			if bp then
				i += 1
				local star = makePart(folder, "Star", Vector3.new(0.18, 0.18, 0.1), Color3.new(1, 1, 1), Enum.Material.Neon)
				star.CastShadow = false
				attach(star, bp, CFrame.new((i % 2 == 0 and 0.25 or -0.2) * bp.Size.X, 0.2 * bp.Size.Y, -bp.Size.Z * 0.51))
			end
		end
	end

	-- Soft glow light (Variants only, cheap: one light per alien)
	if formKey ~= "Basic" then
		local light = Instance.new("PointLight")
		light.Color = c.Glow
		light.Range = 7
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = upper
		light.Name = "AlienGlow"
	end

	folder.Parent = model
	return folder
end

function AlienAppearance.Clear(model: Instance)
	local old = model:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	local upper = getPart(model, "UpperTorso")
	if upper then
		local g = upper:FindFirstChild("AlienGlow")
		if g then
			g:Destroy()
		end
	end
	local head = getPart(model, "Head")
	if head then
		head.Transparency = 0
		for _, d in ipairs(head:GetChildren()) do
			if d:IsA("Decal") then
				d.Transparency = 0
			end
		end
	end
end

-- Standalone display rig (no Humanoid) for viewport frames, statues and the Index.
function AlienAppearance.BuildDisplayModel(formKey: string, skinKey: string?)
	local form = AlienConfig.Forms[formKey] or AlienConfig.Forms.Basic
	local sc = form.Scale
	local model = Instance.new("Model")
	model.Name = formKey .. "Display"
	local c = AlienAppearance.Colors(formKey, skinKey)
	local function body(name, size, cf)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = false
		p.Color = c.Body
		p.Material = c.Material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local w, h, d = sc.Width, sc.Height, sc.Depth
	body("LowerTorso", Vector3.new(2 * w, 0.6 * h, 1 * d), CFrame.new(0, 3.1 * h, 0))
	body("UpperTorso", Vector3.new(2 * w, 1.6 * h, 1 * d), CFrame.new(0, 4.2 * h, 0))
	body("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 5.6 * h, 0))
	for _, side in ipairs({ -1, 1 }) do
		local s = side < 0 and "Left" or "Right"
		local ax = side * (1.5 * w)
		body(s .. "UpperArm", Vector3.new(1 * w, 1.2 * h, 1 * d), CFrame.new(ax, 4.4 * h, 0))
		body(s .. "LowerArm", Vector3.new(1 * w, 1.1 * h, 1 * d), CFrame.new(ax, 3.3 * h, 0))
		body(s .. "Hand", Vector3.new(1 * w, 0.5 * h, 1 * d), CFrame.new(ax, 2.5 * h, 0))
		local lx = side * 0.5 * w
		body(s .. "UpperLeg", Vector3.new(1 * w, 1.2 * h, 1 * d), CFrame.new(lx, 2.2 * h, 0))
		body(s .. "LowerLeg", Vector3.new(1 * w, 1.2 * h, 1 * d), CFrame.new(lx, 1.0 * h, 0))
		body(s .. "Foot", Vector3.new(1.1 * w, 0.4 * h, 1.4 * d), CFrame.new(lx, 0.2 * h, -0.15))
	end
	AlienAppearance.Decorate(model, formKey, skinKey)
	-- Display models are anchored; welded decorations follow because the body is anchored.
	model.PrimaryPart = model:FindFirstChild("UpperTorso")
	return model
end

return AlienAppearance
