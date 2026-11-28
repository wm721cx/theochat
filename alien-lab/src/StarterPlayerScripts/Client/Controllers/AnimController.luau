--!nonstrict
-- Procedural animation layer on top of Roblox's default Animate script (idle/walk/run/
-- jump/fall come from Roblox). Adds: turn lean, landing dip, stop/decelerate settle,
-- ability poses (swipe, slam, pounce, hover, dash), transformation pose, downed/stunned
-- poses and emotes. Offsets are applied to Motor6D.Transform after the Animator runs and
-- removed again before the next animation step, so nothing accumulates.
-- Runs on every client for every nearby character (no animation assets needed).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AnimController = {}
local player = Players.LocalPlayer
local applied = {} -- [Motor6D] = CFrame offset applied this frame
local oneShots = {} -- [Model] = {name=, t0=, dur=}
local motion = {} -- [Model] = {yaw=, speed=, lean=, settle=, dip=}

local R15 = {
	Root = { "LowerTorso", "Root" },
	Waist = { "UpperTorso", "Waist" },
	Neck = { "Head", "Neck" },
	RightShoulder = { "RightUpperArm", "RightShoulder" },
	LeftShoulder = { "LeftUpperArm", "LeftShoulder" },
	RightElbow = { "RightLowerArm", "RightElbow" },
	LeftElbow = { "LeftLowerArm", "LeftElbow" },
	RightHip = { "RightUpperLeg", "RightHip" },
	LeftHip = { "LeftUpperLeg", "LeftHip" },
	RightKnee = { "RightLowerLeg", "RightKnee" },
	LeftKnee = { "LeftLowerLeg", "LeftKnee" },
}
local R6 = {
	Root = { "HumanoidRootPart", "RootJoint" },
	Neck = { "Torso", "Neck" },
	RightShoulder = { "Torso", "Right Shoulder" },
	LeftShoulder = { "Torso", "Left Shoulder" },
	RightHip = { "Torso", "Right Hip" },
	LeftHip = { "Torso", "Left Hip" },
}

local function joint(character, name)
	local map = character:FindFirstChild("UpperTorso") and R15 or R6
	local spec = map[name]
	if not spec then
		return nil, map == R6
	end
	local part = character:FindFirstChild(spec[1])
	local m = part and part:FindFirstChild(spec[2])
	if m and m:IsA("Motor6D") then
		return m, map == R6
	end
	return nil, map == R6
end

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- pose description (R15 semantics). Angles in radians.
-- armR/armL: forward raise, outR/outL: sideways, elbowR/L, waistPitch, waistYaw,
-- rootPitch, rootRoll, rootYaw, rootDrop (studs), hipR/hipL, headPitch, headYaw
local function blank()
	return {
		armR = 0, armL = 0, outR = 0, outL = 0, elbowR = 0, elbowL = 0,
		waistPitch = 0, waistYaw = 0, rootPitch = 0, rootRoll = 0, rootYaw = 0, rootDrop = 0,
		hipR = 0, hipL = 0, headPitch = 0, headYaw = 0,
	}
end

local function add(pose, key, v)
	pose[key] += v
end

local ONE_SHOTS = {
	Swipe = function(p, t)
		-- wind up then sweep
		local a = t < 0.35 and ease(t / 0.35) or 1 - ease((t - 0.35) / 0.65)
		add(p, "armR", 2.2 * a - 0.6 * (1 - a) * (t > 0.35 and 1 or 0))
		add(p, "outR", 0.4 * a)
		add(p, "waistYaw", t < 0.35 and 0.35 * a or -0.4 * (1 - ease((t - 0.35) / 0.65)))
	end,
	Slam = function(p, t)
		local up = t < 0.35 and ease(t / 0.35) or 0
		local down = t >= 0.35 and (1 - ease((t - 0.35) / 0.65)) or 0
		add(p, "armR", 2.8 * up + 0.6 * down)
		add(p, "armL", 2.8 * up + 0.6 * down)
		add(p, "rootPitch", 0.15 * up - 0.45 * down)
		add(p, "rootDrop", 0.9 * down)
	end,
	Pounce = function(p, t)
		local crouch = t < 0.25 and ease(t / 0.25) or 1 - ease((t - 0.25) / 0.75)
		add(p, "rootPitch", -0.55 * crouch)
		add(p, "armR", 1.3 * crouch)
		add(p, "armL", 1.3 * crouch)
		add(p, "hipR", -0.5 * crouch)
		add(p, "hipL", 0.4 * crouch)
	end,
}

local EMOTES = {
	Wave = function(p, t)
		add(p, "outR", 2.6)
		add(p, "elbowR", 0.3 + math.sin(t * 14) * 0.35)
		add(p, "headYaw", 0.15)
	end,
	Salute = function(p, t)
		add(p, "armR", 1.5)
		add(p, "outR", 0.9)
		add(p, "elbowR", 2.3)
		add(p, "headPitch", 0.08)
	end,
	Spin = function(p, t)
		add(p, "rootYaw", (t * math.pi * 2 * 1.2) % (math.pi * 2))
		add(p, "outR", 1.3)
		add(p, "outL", -1.3)
	end,
	Flex = function(p, t)
		add(p, "outR", 1.5)
		add(p, "outL", -1.5)
		add(p, "elbowR", 1.9 + math.sin(t * 8) * 0.15)
		add(p, "elbowL", 1.9 + math.sin(t * 8) * 0.15)
		add(p, "waistPitch", 0.1)
	end,
}

function AnimController.Play(character, name, duration)
	if character then
		oneShots[character] = { name = name, t0 = os.clock(), dur = duration or 0.5 }
	end
end

local function apply(character, name, offset)
	local m = joint(character, name)
	if m then
		m.Transform = m.Transform * offset
		applied[m] = offset
	end
end

local function applyPose(character, p)
	local isR6 = character:FindFirstChild("UpperTorso") == nil
	-- root
	local root = CFrame.new(0, -p.rootDrop, 0) * CFrame.Angles(p.rootPitch, p.rootYaw, p.rootRoll)
	if root ~= CFrame.identity then
		if isR6 then
			-- R6 RootJoint axes: X right, Y forward(-Z rotated), use a simple remap
			apply(character, "Root", CFrame.new(0, 0, -p.rootDrop) * CFrame.Angles(-p.rootPitch, -p.rootRoll, p.rootYaw))
		else
			apply(character, "Root", root)
		end
	end
	if not isR6 then
		if p.waistPitch ~= 0 or p.waistYaw ~= 0 then
			apply(character, "Waist", CFrame.Angles(p.waistPitch, p.waistYaw, 0))
		end
		if p.armR ~= 0 or p.outR ~= 0 then
			apply(character, "RightShoulder", CFrame.Angles(p.armR, 0, p.outR))
		end
		if p.armL ~= 0 or p.outL ~= 0 then
			apply(character, "LeftShoulder", CFrame.Angles(p.armL, 0, p.outL))
		end
		if p.elbowR ~= 0 then
			apply(character, "RightElbow", CFrame.Angles(p.elbowR, 0, 0))
		end
		if p.elbowL ~= 0 then
			apply(character, "LeftElbow", CFrame.Angles(p.elbowL, 0, 0))
		end
		if p.hipR ~= 0 then
			apply(character, "RightHip", CFrame.Angles(p.hipR, 0, 0))
		end
		if p.hipL ~= 0 then
			apply(character, "LeftHip", CFrame.Angles(p.hipL, 0, 0))
		end
	else
		if p.armR ~= 0 or p.outR ~= 0 then
			apply(character, "RightShoulder", CFrame.Angles(p.outR, 0, p.armR))
		end
		if p.armL ~= 0 or p.outL ~= 0 then
			apply(character, "LeftShoulder", CFrame.Angles(p.outL, 0, -p.armL))
		end
	end
	if p.headPitch ~= 0 or p.headYaw ~= 0 then
		apply(character, "Neck", isR6 and CFrame.Angles(-p.headPitch, 0, p.headYaw) or CFrame.Angles(p.headPitch, p.headYaw, 0))
	end
end

local function poseFor(character, owner, dt)
	local p = blank()
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil
	end
	local now = os.clock()

	-- locomotion polish: turn lean + decelerate settle + landing dip
	local m = motion[character]
	if not m then
		m = { yaw = 0, speed = 0, lean = 0, settle = 0, dip = 0, wasAir = false }
		motion[character] = m
		local _, y = root.CFrame:ToOrientation()
		m.yaw = y
	end
	local _, yaw = root.CFrame:ToOrientation()
	local dyaw = yaw - m.yaw
	if dyaw > math.pi then
		dyaw -= 2 * math.pi
	elseif dyaw < -math.pi then
		dyaw += 2 * math.pi
	end
	m.yaw = yaw
	local vel = root.AssemblyLinearVelocity
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local yawRate = dt > 0 and dyaw / dt or 0
	local targetLean = speed > 4 and math.clamp(-yawRate * 0.045 * math.min(speed / 16, 1.5), -0.22, 0.22) or 0
	m.lean += (targetLean - m.lean) * math.min(1, dt * 10)
	if m.speed - speed > 8 and speed < 3 then
		m.settle = 1
	end
	m.speed = speed
	local inAir = hum.FloorMaterial == Enum.Material.Air
	if m.wasAir and not inAir and vel.Y < -20 then
		m.dip = math.clamp(-vel.Y / 80, 0.15, 0.45)
	end
	m.wasAir = inAir
	m.settle = math.max(0, m.settle - dt * 4)
	m.dip = math.max(0, m.dip - dt * 2.2)
	p.rootRoll += m.lean
	p.rootPitch += 0.12 * m.settle
	p.rootDrop += m.dip
	if speed > 18 then
		p.rootPitch -= math.min((speed - 18) / 40, 0.2) -- lean into sprints/dashes
	end

	-- states
	if owner then
		if owner:GetAttribute("Downed") then
			p.rootDrop += 1.4
			p.rootPitch -= 0.45
			p.armR += 0.5
			p.armL += 0.5
			p.headPitch -= 0.35
			p.hipR += 0.9
			p.hipL += 0.9
		elseif owner:GetAttribute("Stunned") then
			p.headYaw += math.sin(now * 12) * 0.25
			p.waistYaw += math.sin(now * 9) * 0.12
			p.outR += 0.3
			p.outL -= 0.3
		end
		if owner:GetAttribute("Transforming") then
			local w = 0.5 + 0.5 * math.sin(now * 10)
			p.outR += 1.1 + 0.1 * w
			p.outL -= 1.1 + 0.1 * w
			p.armR += 0.3
			p.armL += 0.3
			p.rootPitch += 0.22
			p.headPitch += 0.35
		end
		if owner:GetAttribute("Hovering") then
			p.rootPitch -= 0.3
			p.hipR -= 0.35
			p.hipL -= 0.25
			p.outR += 0.7
			p.outL -= 0.7
		end
		if owner:GetAttribute("Dashing") then
			p.rootPitch -= 0.25
			p.armR -= 0.5
			p.armL -= 0.5
		end
	end

	local emote = character:GetAttribute("Emote")
	if emote and EMOTES[emote] then
		local t0 = character:GetAttribute("EmoteAt") or 0
		EMOTES[emote](p, workspace:GetServerTimeNow() - t0)
	end

	local shot = oneShots[character]
	if shot then
		local t = (now - shot.t0) / shot.dur
		if t >= 1 then
			oneShots[character] = nil
		elseif ONE_SHOTS[shot.name] then
			ONE_SHOTS[shot.name](p, t)
		end
	end
	return p
end

function AnimController.Start()
	-- remove last frame's offsets before the Animator writes this frame
	RunService.PreAnimation:Connect(function()
		for m, off in pairs(applied) do
			if m.Parent then
				m.Transform = m.Transform * off:Inverse()
			end
		end
		table.clear(applied)
	end)

	RunService.PreSimulation:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero
		for _, other in ipairs(Players:GetPlayers()) do
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - camPos).Magnitude < 160 then
				local pose = poseFor(character, other, dt)
				if pose then
					applyPose(character, pose)
				end
			end
		end
		for character in pairs(motion) do
			if not character.Parent then
				motion[character] = nil
				oneShots[character] = nil
			end
		end
	end)
end

return AnimController
