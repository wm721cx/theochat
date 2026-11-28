--!nonstrict
-- ALIEN LAB UI kit. One design system for every screen:
--  * dark charcoal panels, thick dark outlines, moderate rounding (not pills)
--  * chunky "stud" buttons: bright gradient face + darker bottom lip + outlined bold text
--  * cyan facility accent; team colors only where they mean "team"
--  * short motion: hover 1.04, press 0.94, release Back-out, windows pop 0.86 -> 1
-- Built after studying the MIT-licensed Stud-UI-Clean-Roblox design notes; no code or
-- assets were copied — values are re-tuned for ALIEN LAB's own palette.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local UIKit = {}

local P = Config.Palette
UIKit.Colors = {
	Panel = P.Panel,
	Panel2 = P.Panel2,
	Outline = P.Outline,
	Text = P.Text,
	TextDim = P.TextDim,
	Accent = P.Accent,
	Gold = P.Gold,
	Good = P.Good,
	Bad = P.Bad,
	Warn = P.Warn,
}

UIKit.Fonts = {
	Title = Enum.Font.FredokaOne,
	Button = Enum.Font.FredokaOne,
	Body = Enum.Font.GothamBold,
	Number = Enum.Font.GothamBlack,
}

UIKit.Radius = 10
UIKit.Stroke = 3

-- button themes: face top, face bottom, lip, text outline
UIKit.Themes = {
	Cyan = { Color3.fromRGB(140, 235, 255), Color3.fromRGB(0, 150, 235), Color3.fromRGB(0, 70, 120), Color3.fromRGB(0, 40, 70) },
	Green = { Color3.fromRGB(190, 255, 120), Color3.fromRGB(60, 200, 60), Color3.fromRGB(20, 110, 30), Color3.fromRGB(15, 60, 10) },
	Red = { Color3.fromRGB(255, 140, 140), Color3.fromRGB(230, 40, 50), Color3.fromRGB(130, 10, 20), Color3.fromRGB(70, 5, 12) },
	Gold = { Color3.fromRGB(255, 240, 140), Color3.fromRGB(255, 170, 20), Color3.fromRGB(160, 90, 0), Color3.fromRGB(90, 45, 0) },
	Purple = { Color3.fromRGB(230, 160, 255), Color3.fromRGB(140, 60, 230), Color3.fromRGB(70, 20, 130), Color3.fromRGB(40, 10, 70) },
	Pink = { Color3.fromRGB(255, 150, 210), Color3.fromRGB(235, 60, 160), Color3.fromRGB(130, 20, 90), Color3.fromRGB(70, 10, 50) },
	Orange = { Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 130, 30), Color3.fromRGB(150, 60, 0), Color3.fromRGB(80, 30, 0) },
	Dark = { Color3.fromRGB(80, 86, 100), Color3.fromRGB(44, 48, 58), Color3.fromRGB(20, 22, 28), Color3.fromRGB(8, 10, 14) },
	Gray = { Color3.fromRGB(200, 205, 215), Color3.fromRGB(130, 138, 152), Color3.fromRGB(70, 75, 88), Color3.fromRGB(30, 32, 40) },
}

-- Theme generated from an arbitrary color (team colors)
function UIKit.ThemeFrom(c: Color3)
	local h, s, v = c:ToHSV()
	return {
		Color3.fromHSV(h, math.max(0, s - 0.35), math.min(1, v + 0.25)),
		c,
		Color3.fromHSV(h, s, v * 0.5),
		Color3.fromHSV(h, s, v * 0.25),
	}
end

local sound -- injected by Sound controller
function UIKit.SetSound(fn)
	sound = fn
end
local function play(name)
	if sound then
		sound(name)
	end
end
UIKit.Play = play

-- ---------------------------------------------------------------- primitives

function UIKit.New(className, props, children)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end
local New = UIKit.New

function UIKit.Corner(parent, r)
	return New("UICorner", { CornerRadius = UDim.new(0, r or UIKit.Radius), Parent = parent })
end

function UIKit.StrokeOf(parent, thickness, color, transparency)
	return New("UIStroke", {
		Thickness = thickness or UIKit.Stroke,
		Color = color or P.Outline,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = parent,
	})
end

function UIKit.Padding(parent, all)
	return New("UIPadding", {
		PaddingLeft = UDim.new(0, all),
		PaddingRight = UDim.new(0, all),
		PaddingTop = UDim.new(0, all),
		PaddingBottom = UDim.new(0, all),
		Parent = parent,
	})
end

function UIKit.List(parent, padding, dir, align)
	return New("UIListLayout", {
		Padding = UDim.new(0, padding or 8),
		FillDirection = dir or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		Parent = parent,
	})
end

-- Text with the signature outlined look
function UIKit.Label(props)
	local label = New("TextLabel", {
		BackgroundTransparency = 1,
		Font = props.Font or UIKit.Fonts.Body,
		Text = props.Text or "",
		TextColor3 = props.Color or P.Text,
		TextSize = props.TextSize or 18,
		TextScaled = props.Scaled or false,
		TextWrapped = props.Wrapped or false,
		TextXAlignment = props.XAlign or Enum.TextXAlignment.Left,
		TextYAlignment = props.YAlign or Enum.TextYAlignment.Center,
		Size = props.Size or UDim2.new(1, 0, 0, 24),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		RichText = props.Rich or false,
		LayoutOrder = props.Order or 0,
		Name = props.Name or "Label",
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	if props.Stroke ~= false then
		New("UIStroke", {
			Thickness = props.StrokeThickness or 2,
			Color = props.StrokeColor or P.Outline,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
			Parent = label,
		})
	end
	if props.Scaled and props.MaxSize then
		New("UITextSizeConstraint", { MaxTextSize = props.MaxSize, MinTextSize = props.MinSize or 8, Parent = label })
	end
	return label
end

-- Dark panel (optionally slightly transparent)
function UIKit.Panel(props)
	local f = New("Frame", {
		Name = props.Name or "Panel",
		BackgroundColor3 = props.Color or P.Panel,
		BackgroundTransparency = props.Transparency or 0.08,
		Size = props.Size or UDim2.fromOffset(200, 100),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.Order or 0,
		ZIndex = props.ZIndex or 1,
		ClipsDescendants = props.Clip or false,
		Visible = props.Visible ~= false,
		Parent = props.Parent,
	})
	UIKit.Corner(f, props.Radius)
	UIKit.StrokeOf(f, props.StrokeThickness, props.StrokeColor)
	return f
end

-- ---------------------------------------------------------------- motion

local function tween(inst, t, style, dir, goal)
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end
UIKit.Tween = tween

local function attachPressMotion(button, scaleObj, hoverScale, pressScale)
	hoverScale = hoverScale or 1.04
	pressScale = pressScale or 0.94
	local hovering = false
	button.MouseEnter:Connect(function()
		hovering = true
		if button:GetAttribute("Disabled") then
			return
		end
		tween(scaleObj, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = hoverScale })
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		tween(scaleObj, 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		tween(scaleObj, 0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = pressScale })
	end)
	button.MouseButton1Up:Connect(function()
		tween(scaleObj, 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = hovering and hoverScale or 1 })
	end)
end

-- ---------------------------------------------------------------- stud button

-- props: Text, Theme (name or table), Size, Position, AnchorPoint, Parent, Icon, TextSize, OnClick, Order
function UIKit.Button(props)
	local theme = props.Theme
	if type(theme) == "string" then
		theme = UIKit.Themes[theme]
	end
	theme = theme or UIKit.Themes.Cyan
	local lip = 5

	local root = New("TextButton", {
		Name = props.Name or "Button",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = theme[3],
		Size = props.Size or UDim2.fromOffset(160, 52),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.Order or 0,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	UIKit.Corner(root, props.Radius or 9)
	UIKit.StrokeOf(root, 3, theme[4])
	local scale = New("UIScale", { Parent = root })

	-- bright face sits above the darker lip
	local face = New("Frame", {
		Name = "Face",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(1, 0, 1, -lip),
		ZIndex = (props.ZIndex or 1) + 1,
		Parent = root,
	})
	UIKit.Corner(face, props.Radius or 9)
	New("UIGradient", {
		Color = ColorSequence.new(theme[1], theme[2]),
		Rotation = 90,
		Parent = face,
	})
	-- glossy highlight streak
	local gloss = New("Frame", {
		Name = "Gloss",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.72,
		Size = UDim2.new(1, -10, 0.32, 0),
		Position = UDim2.new(0, 5, 0, 3),
		ZIndex = (props.ZIndex or 1) + 2,
		Parent = face,
	})
	UIKit.Corner(gloss, 6)

	local textX = 0
	if props.Icon then
		New("TextLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			Text = props.Icon,
			TextScaled = true,
			Font = Enum.Font.GothamBlack,
			TextColor3 = Color3.new(1, 1, 1),
			Size = UDim2.new(0, 0, 0.62, 0),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = UDim2.new(0, 8, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			ZIndex = (props.ZIndex or 1) + 3,
			Parent = face,
		})
		textX = 1
	end
	local label = UIKit.Label({
		Name = "Text",
		Text = props.Text or "",
		Font = UIKit.Fonts.Button,
		Scaled = true,
		MaxSize = props.TextSize or 26,
		XAlign = Enum.TextXAlignment.Center,
		Size = textX == 1 and UDim2.new(1, -46, 0.66, 0) or UDim2.new(1, -14, 0.66, 0),
		Position = textX == 1 and UDim2.new(0, 40, 0.5, 0) or UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = textX == 1 and Vector2.new(0, 0.5) or Vector2.new(0.5, 0.5),
		StrokeColor = theme[4],
		StrokeThickness = 2.5,
		ZIndex = (props.ZIndex or 1) + 3,
		Parent = face,
	})

	attachPressMotion(root, scale)
	root.MouseButton1Click:Connect(function()
		if root:GetAttribute("Disabled") then
			play("UIDeny")
			return
		end
		play("UIClick")
		if props.OnClick then
			props.OnClick()
		end
	end)

	local api = { Instance = root, Label = label, Face = face }
	function api.SetText(t)
		label.Text = t
	end
	function api.SetDisabled(d)
		root:SetAttribute("Disabled", d or nil)
		face.BackgroundTransparency = d and 0.45 or 0
		label.TextTransparency = d and 0.35 or 0
	end
	function api.SetTheme(t)
		if type(t) == "string" then
			t = UIKit.Themes[t]
		end
		face.UIGradient.Color = ColorSequence.new(t[1], t[2])
		root.BackgroundColor3 = t[3]
		root.UIStroke.Color = t[4]
		label.UIStroke.Color = t[4]
	end
	return api
end

-- Round dark icon button (HUD side buttons, like the left column in the references)
function UIKit.HudButton(props)
	local root = New("TextButton", {
		Name = props.Name or "HudButton",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = props.Size or UDim2.fromOffset(78, 74),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.Order or 0,
		Parent = props.Parent,
	})
	local scale = New("UIScale", { Parent = root })
	New("TextLabel", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Text = props.Icon or "?",
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = props.IconColor or Color3.new(1, 1, 1),
		Size = UDim2.new(0.62, 0, 0.62, 0),
		Position = UDim2.new(0.5, 0, 0.02, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 3,
		Parent = root,
	})
	local plate = UIKit.Panel({
		Name = "Plate",
		Size = UDim2.new(1, 0, 0.36, 0),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		Radius = 7,
		Transparency = 0.05,
		Parent = root,
	})
	plate.ZIndex = 2
	UIKit.Label({
		Text = props.Text or "",
		Font = UIKit.Fonts.Button,
		Scaled = true,
		MaxSize = 20,
		XAlign = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -6, 0.86, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		Parent = plate,
	})
	local badge = New("TextLabel", {
		Name = "Badge",
		Visible = false,
		BackgroundColor3 = P.Bad,
		Text = "!",
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(1, -4, 0, 2),
		AnchorPoint = Vector2.new(1, 0),
		ZIndex = 5,
		Parent = root,
	})
	UIKit.Corner(badge, 11)
	UIKit.StrokeOf(badge, 2)
	attachPressMotion(root, scale, 1.06, 0.92)
	root.MouseButton1Click:Connect(function()
		play("UIClick")
		if props.OnClick then
			props.OnClick()
		end
	end)
	return root
end

function UIKit.ProgressBar(props)
	local bg = UIKit.Panel({
		Name = props.Name or "Progress",
		Size = props.Size or UDim2.new(1, 0, 0, 12),
		Position = props.Position or UDim2.new(),
		Color = Color3.fromRGB(14, 16, 22),
		Transparency = 0,
		Radius = 6,
		StrokeThickness = 2,
		Order = props.Order,
		Parent = props.Parent,
	})
	local fill = New("Frame", {
		Name = "Fill",
		BackgroundColor3 = props.Color or P.Accent,
		Size = UDim2.new(0, 0, 1, 0),
		Parent = bg,
	})
	UIKit.Corner(fill, 6)
	New("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)),
		Rotation = 90,
		Parent = fill,
	})
	local api = { Instance = bg, Fill = fill }
	function api.Set(ratio, instant)
		ratio = math.clamp(ratio or 0, 0, 1)
		if instant then
			fill.Size = UDim2.new(ratio, 0, 1, 0)
		else
			tween(fill, 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Size = UDim2.new(ratio, 0, 1, 0) })
		end
	end
	function api.SetColor(c)
		fill.BackgroundColor3 = c
	end
	return api
end

-- ---------------------------------------------------------------- windows

local openWindows = {}

-- props: Title, Theme (header), Size, Parent (ScreenGui), Icon
function UIKit.Window(props)
	local theme = props.Theme
	if type(theme) == "string" then
		theme = UIKit.Themes[theme]
	end
	theme = theme or UIKit.Themes.Cyan

	local holder = New("Frame", {
		Name = props.Name or "Window",
		BackgroundTransparency = 1,
		Size = props.Size or UDim2.fromOffset(720, 480),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		ZIndex = 20,
		Parent = props.Parent,
	})
	local scale = New("UIScale", { Parent = holder })
	local body = UIKit.Panel({
		Name = "Body",
		Size = UDim2.new(1, 0, 1, -30),
		Position = UDim2.new(0, 0, 0, 30),
		Color = Color3.fromRGB(18, 20, 26),
		Transparency = 0.04,
		Radius = 12,
		Parent = holder,
	})
	body.ZIndex = 20
	local header = New("Frame", {
		Name = "Header",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(0, 0, 0, 58),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.new(0, 18, 0, 0),
		ZIndex = 22,
		Parent = holder,
	})
	UIKit.Corner(header, 10)
	UIKit.StrokeOf(header, 3, theme[4])
	New("UIGradient", { Color = ColorSequence.new(theme[1], theme[2]), Rotation = 90, Parent = header })
	New("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 18), Parent = header })
	local title = UIKit.Label({
		Text = (props.Icon and (props.Icon .. "  ") or "") .. (props.Title or ""),
		Font = UIKit.Fonts.Title,
		TextSize = 34,
		Size = UDim2.new(0, 0, 1, 0),
		StrokeColor = theme[4],
		StrokeThickness = 3,
		ZIndex = 23,
		Parent = header,
	})
	title.AutomaticSize = Enum.AutomaticSize.X

	local content = New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -28, 1, -58),
		Position = UDim2.new(0, 14, 0, 44),
		ZIndex = 21,
		Parent = body,
	})

	local api = { Instance = holder, Content = content, Body = body, Title = title, IsOpen = false }

	local close = UIKit.Button({
		Name = "Close",
		Text = "X",
		Theme = "Red",
		Size = UDim2.fromOffset(50, 50),
		Position = UDim2.new(1, 8, 0, 6),
		AnchorPoint = Vector2.new(1, 0),
		ZIndex = 24,
		Parent = holder,
		OnClick = function()
			api.Close()
		end,
	})
	api.CloseButton = close

	function api.Open()
		if api.IsOpen then
			return
		end
		for w in pairs(openWindows) do
			if w ~= api then
				w.Close(true)
			end
		end
		openWindows[api] = true
		api.IsOpen = true
		holder.Visible = true
		holder.Position = UDim2.new(0.5, 0, 0.5, 24)
		scale.Scale = 0.86
		tween(scale, 0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
		tween(holder, 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Position = UDim2.fromScale(0.5, 0.5) })
		play("UIOpen")
		if api.OnOpen then
			api.OnOpen()
		end
	end
	function api.Close(silent)
		if not api.IsOpen then
			return
		end
		openWindows[api] = nil
		api.IsOpen = false
		tween(scale, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Scale = 0.88 })
		local tw = tween(holder, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Position = UDim2.new(0.5, 0, 0.5, 18) })
		tw.Completed:Once(function()
			if not api.IsOpen then
				holder.Visible = false
			end
		end)
		if not silent then
			play("UIClose")
		end
		if api.OnClose then
			api.OnClose()
		end
	end
	function api.Toggle()
		if api.IsOpen then
			api.Close()
		else
			api.Open()
		end
	end
	return api
end

function UIKit.CloseAllWindows()
	for w in pairs(openWindows) do
		w.Close(true)
	end
end

function UIKit.AnyWindowOpen()
	return next(openWindows) ~= nil
end

-- Tabs: returns api with Add(name, label) -> page frame, Select(name)
function UIKit.Tabs(parent, theme)
	local bar = New("Frame", {
		Name = "TabBar",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
		Parent = parent,
	})
	UIKit.List(bar, 8, Enum.FillDirection.Horizontal)
	local pages = New("Frame", {
		Name = "Pages",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, -54),
		Position = UDim2.new(0, 0, 0, 54),
		Parent = parent,
	})
	local api = { tabs = {}, current = nil }
	function api.Add(name, label, order)
		local page = New("ScrollingFrame", {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = P.Accent,
			BorderSizePixel = 0,
			Visible = false,
			Parent = pages,
		})
		local btn
		btn = UIKit.Button({
			Text = label,
			Theme = "Dark",
			Size = UDim2.fromOffset(132, 40),
			Order = order or (#api.tabs + 1),
			TextSize = 20,
			Parent = bar,
			OnClick = function()
				api.Select(name)
			end,
		})
		table.insert(api.tabs, { name = name, page = page, button = btn })
		return page
	end
	function api.Select(name)
		for _, t in ipairs(api.tabs) do
			local on = t.name == name
			t.page.Visible = on
			t.button.SetTheme(on and (theme or "Cyan") or "Dark")
		end
		api.current = name
		if api.OnSelect then
			api.OnSelect(name)
		end
	end
	return api
end

-- Card used inside lists (missions, shop items, plots)
function UIKit.Card(props)
	local card = UIKit.Panel({
		Name = props.Name or "Card",
		Size = props.Size or UDim2.new(1, -12, 0, 96),
		Color = props.Color or P.Panel2,
		Transparency = 0,
		Radius = 10,
		Order = props.Order,
		Parent = props.Parent,
	})
	if props.Accent then
		local stripe = New("Frame", {
			Name = "Accent",
			BackgroundColor3 = props.Accent,
			Size = UDim2.new(0, 6, 1, -12),
			Position = UDim2.new(0, 6, 0, 6),
			Parent = card,
		})
		UIKit.Corner(stripe, 3)
	end
	return card
end

-- Responsive root ScreenGui with one UIScale
function UIKit.Screen(name, displayOrder, ignoreInset)
	local gui = New("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder or 1,
		IgnoreGuiInset = ignoreInset or false,
		ScreenInsets = ignoreInset and Enum.ScreenInsets.None or Enum.ScreenInsets.CoreUISafeInsets,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local scale = New("UIScale", { Parent = gui })
	local function update()
		local cam = workspace.CurrentCamera
		local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(v.X / 1150, v.Y / 650), 0.5, 1.15)
	end
	update()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	return gui, scale
end

function UIKit.IsTouch()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

return UIKit
