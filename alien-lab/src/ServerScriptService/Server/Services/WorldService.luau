--!nonstrict
-- World dressing at runtime: always-daytime lighting lock, readable signs (SurfaceGuis built
-- from part attributes), and the facility status screens.

local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local WorldService = {}
WorldService.Name = "WorldService"

local PX_PER_STUD = 28

local function faceSize(part, face)
	local s = part.Size
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		return s.X, s.Y
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return s.Z, s.Y
	else
		return s.X, s.Z
	end
end

local function buildSign(part)
	local text = part:GetAttribute("SignText")
	if not text or part:FindFirstChild("SignGui") then
		return
	end
	local faceName = part:GetAttribute("SignFace") or "Front"
	local face = Enum.NormalId[faceName] or Enum.NormalId.Front
	local w, h = faceSize(part, face)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(math.floor(w * PX_PER_STUD), math.floor(h * PX_PER_STUD))
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.TextWrapped = true
	label.Font = part:GetAttribute("SignFont") == "Gotham" and Enum.Font.GothamBlack or Enum.Font.FredokaOne
	label.TextColor3 = part:GetAttribute("SignColor") or Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = math.max(2, math.floor(h * 1.2))
	stroke.Color = part:GetAttribute("SignStroke") or Color3.fromRGB(10, 12, 18)
	stroke.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.08, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = part
end

local function lockDaytime()
	Lighting.ClockTime = Config.Lighting.ClockTime
	Lighting.GeographicLatitude = Config.Lighting.GeographicLatitude
end

function WorldService.Init(registry) end

function WorldService.Start()
	lockDaytime()
	-- ALWAYS DAYTIME: undo any change to the clock
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
		if math.abs(Lighting.ClockTime - Config.Lighting.ClockTime) > 0.01 then
			lockDaytime()
		end
	end)

	for _, p in ipairs(CollectionService:GetTagged("Sign")) do
		buildSign(p)
	end
	CollectionService:GetInstanceAddedSignal("Sign"):Connect(buildSign)
end

return WorldService
