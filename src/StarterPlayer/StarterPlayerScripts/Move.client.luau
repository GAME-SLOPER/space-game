local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS:WaitForChild("Cfg"))
local Zones = require(RS:WaitForChild("Zones"))
local plr = game:GetService("Players").LocalPlayer
local core = workspace:WaitForChild("Ship"):WaitForChild("Core")
local S = Enum.HumanoidStateType

local char, hum, root, lv, ao, jet
local off = false
local since = 0

local function bind(c)
	char, hum = c, c:WaitForChild("Humanoid")
	root = c:WaitForChild("HumanoidRootPart")
	off = false
	local at = root:WaitForChild("RootAttachment")
	lv = Instance.new("LinearVelocity")
	lv.Attachment0, lv.MaxForce, lv.RelativeTo, lv.Enabled, lv.Parent = at, 1e5, Enum.ActuatorRelativeTo.World, false, root
	ao = Instance.new("AlignOrientation")
	ao.Mode, ao.Attachment0, ao.MaxTorque, ao.Responsiveness, ao.Enabled, ao.Parent = Enum.OrientationAlignmentMode.OneAttachment, at, 1e5, 10, false, root
	jet = Instance.new("ParticleEmitter")
	jet.Texture = "rbxasset://textures/particles/smoke_main.dds"
	jet.Color, jet.LightEmission = ColorSequence.new(Color3.fromRGB(170, 240, 255)), 1
	jet.Size, jet.Transparency = NumberSequence.new(0.7, 0), NumberSequence.new(0.4, 1)
	jet.Lifetime, jet.Speed, jet.Rate, jet.Enabled = NumberRange.new(0.3), NumberRange.new(9), 45, false
	jet.EmissionDirection, jet.Parent = Enum.NormalId.Bottom, root
end
plr.CharacterAdded:Connect(bind)
if plr.Character then bind(plr.Character) end

local Me = require(RS:WaitForChild("Me"))
PPS.PromptButtonHoldBegan:Connect(function(q) if q.Name == "Fix" or q.Name == "Power" or q.Name == "Hack" then Me.fix = q.Parent end end)
PPS.PromptButtonHoldEnded:Connect(function() Me.fix = nil end)

local vel = Vector3.zero
RunService.PreSimulation:Connect(function(dt)
	if not root or not root.Parent or hum.Health <= 0 then return end
	local p = root.Position
	local float = not Zones.grav(p) and not hum.Sit
	if float ~= off then
		off = float
		hum.PlatformStand = float
		lv.Enabled, ao.Enabled = float, float
		vel = root.AssemblyLinearVelocity
		if vel.Magnitude > 60 then vel = vel.Unit * 60 end
		if not float then hum:ChangeState(S.GettingUp) end
		plr:SetAttribute("Float", float)
	end

	if off then
		local cam = workspace.CurrentCamera.CFrame
		local md = hum.MoveDirection
		local flat = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z)
		flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.zAxis
		-- камера почти всегда чуть смотрит вниз; без мёртвой зоны игрока утягивает под пол
		local ly = cam.LookVector.Y
		ly = math.sign(ly) * math.max(0, math.abs(ly) - 0.3) * 1.4
		local want = (flat + Vector3.new(0, ly, 0)) * md:Dot(flat) + cam.RightVector * md:Dot(cam.RightVector)
		if UIS:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then want += Vector3.yAxis end
		if UIS:IsKeyDown(Enum.KeyCode.C) then want -= Vector3.yAxis end
		vel = vel:Lerp(want * Cfg.float, math.min(1, dt * 1.8))
		lv.VectorVelocity = vel
		ao.CFrame = CFrame.lookAt(Vector3.zero, flat + Vector3.new(0, math.clamp(cam.LookVector.Y, -0.6, 0.6) * want.Magnitude, 0))
		jet.Enabled = want.Magnitude > 0.1
		return
	end
	jet.Enabled = false
	-- Humanoid гасит скорость корабля в воздухе, без этого прыжок на ходу бросает в стену
	local st = hum:GetState()
	if (st == S.Freefall or st == S.Jumping) and core.AssemblyLinearVelocity.Magnitude > 1 and Zones.inShip(p) then
		local v = core:GetVelocityAtPosition(p) + hum.MoveDirection * hum.WalkSpeed
		root.AssemblyLinearVelocity = Vector3.new(v.X, root.AssemblyLinearVelocity.Y, v.Z)
	end
end)
