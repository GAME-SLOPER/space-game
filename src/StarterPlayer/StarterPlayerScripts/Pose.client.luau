-- движения: записанные клипы задают всё тело, поверх них руки с оружием держит IK
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local E = game:GetService("EncodingService")
local Cfg = require(RS:WaitForChild("Cfg"))
local Zones = require(RS:WaitForChild("Zones"))
local Me = require(RS:WaitForChild("Me"))
local me = Players.LocalPlayer
local cam = workspace.CurrentCamera
local ship = workspace:WaitForChild("Ship")

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local r = math.rad
local clips = {}
for _, m in RS:WaitForChild("Clips"):GetChildren() do
	for k, c in require(m) do clips[k] = { dur = c.dur, n = c.n, b = E:Base64Decode(buffer.fromstring(c.d)) } end
end
local joints = {
	{ "LowerTorso", "Root" }, { "UpperTorso", "Waist" }, { "Head", "Neck" },
	{ "RightUpperArm", "RightShoulder" }, { "RightLowerArm", "RightElbow" }, { "RightHand", "RightWrist" },
	{ "LeftUpperArm", "LeftShoulder" }, { "LeftLowerArm", "LeftElbow" }, { "LeftHand", "LeftWrist" },
	{ "RightUpperLeg", "RightHip" }, { "RightLowerLeg", "RightKnee" }, { "RightFoot", "RightAnkle" },
	{ "LeftUpperLeg", "LeftHip" }, { "LeftLowerLeg", "LeftKnee" }, { "LeftFoot", "LeftAnkle" },
}
local i16 = buffer.readi16
local function frame(c, f, i)
	local b, o = c.b, f * 126
	local q = o + 6 + (i - 1) * 8
	local x, y, z = 0, 0, 0
	if i == 1 then x, y, z = i16(b, o) / 4000, i16(b, o + 2) / 4000, i16(b, o + 4) / 4000 end
	return CF(x, y, z, i16(b, q), i16(b, q + 2), i16(b, q + 4), i16(b, q + 6))
end
-- поза клипа в момент x от 0 до 1
local function sample(name, x, out)
	local c = clips[name]
	local f = math.clamp(x, 0, 1) * (c.n - 1)
	local a = math.min(math.floor(f), c.n - 2)
	for i = 1, 15 do out[i] = frame(c, a, i):Lerp(frame(c, a + 1, i), f - a) end
	return out
end
local function mix(a, b, w, from, to)
	if w <= 0.001 then return end
	for i = from or 1, to or 15 do a[i] = a[i]:Lerp(b[i], w) end
end
local function ease(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end

-- положение оружия относительно верхней части торса, вперёд это -Z
local long = { g = CF(0.62, 0.12, -1.35), l = CF(-0.05, 0.02, -1.25) }
local hold = {
	pistol = { g = CF(0.35, 0.42, -2.0), l = CF(-0.22, -0.18, 0.18) },
	smg = { g = CF(0.5, 0.2, -1.6), l = CF(-0.08, -0.05, -0.8) },
	rifle = long, flame = { g = CF(0.7, -0.25, -1.2), l = CF(-0.08, 0.02, -1.2) },
	shotgun = { g = CF(0.62, 0.05, -1.3), l = CF(-0.05, 0.02, -1.2) },
	sniper = { g = CF(0.6, 0.2, -1.3), l = CF(-0.05, 0.02, -1.45) },
	beam = { g = CF(0.62, 0.15, -1.25), l = CF(-0.05, 0.02, -1.4) },
	lmg = { g = CF(0.72, -0.28, -1.2), l = CF(-0.1, 0.1, -1.25) },
	launcher = { g = CF(0.78, 0.45, -1.0), l = CF(-0.15, -0.1, -1.1) },
	plasma = { g = CF(0.72, -0.2, -1.25), l = CF(-0.1, 0.05, -1.3) },
}
-- новые стволы держат как ближайший старый
for k, g in Cfg.guns do hold[k] = hold[k] or hold[g.look or ""] end
-- клип, скорость, сколько длится удар до возврата
local cuts = { { "cut1", 1.25, "rec1" }, { "cut2", 1.45, "rec2" }, { "cut3", 1.75 } }

local rigs = {}
local function make(c)
	local h, ut = c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("UpperTorso")
	local rh, lh = c:FindFirstChild("RightHand"), c:FindFirstChild("LeftHand")
	local root = c:FindFirstChild("HumanoidRootPart")
	local anim = h and h:FindFirstChildOfClass("Animator")
	if not h or not ut or not rh or not lh or not root or not anim then return end
	local o = { c = c, h = h, root = root, w = 0, twist = 0, aim = 0, strafe = 0, ph = math.random(), t0 = os.clock() - math.random() * 3, sp = 0, air = 0, float = 0, act = {}, pose = {}, tmp = {}, j = {}, hp = h.Health }
	for i, q in joints do
		local p = c:FindFirstChild(q[1])
		o.j[i] = p and p:FindFirstChild(q[2])
		if not o.j[i] then return end
	end
	-- стандартные анимации Roblox спорили бы с нашими
	local std = c:FindFirstChild("Animate")
	if std then std:Destroy() end
	for _, t in anim:GetPlayingAnimationTracks() do t:Stop(0) end
	for k, hand in { R = rh, L = lh } do
		local side = k == "R" and "Right" or "Left"
		local at = Instance.new("Attachment")
		at.Name, at.Parent = "Ik" .. k, ut
		local ik = Instance.new("IKControl")
		ik.Name, ik.Type = "Ik" .. k, Enum.IKControlType.Transform
		ik.ChainRoot, ik.EndEffector, ik.Target = c:FindFirstChild(side .. "UpperArm"), hand, at
		local pole = Instance.new("Attachment")
		pole.Name, pole.Position, pole.Parent = "Pole" .. k, V(k == "R" and 2.2 or -2.2, -3, 0.6), ut
		ik.Pole = pole
		ik.SmoothTime, ik.Weight, ik.Enabled = 0, 0, false
		ik.Parent = h
		local g = hand:FindFirstChild(side .. "GripAttachment")
		o[k], o["T" .. k] = ik, at
		o["G" .. k] = (g and g.CFrame or A(-math.pi / 2, 0, 0)):Inverse()
	end
	for _, x in c:GetDescendants() do
		if x:IsA("BallSocketConstraint") or x:IsA("HingeConstraint") then x.LimitsEnabled = false end
	end
	o.k = ut.Size.Y / 1.6
	o.hip = (h.HipHeight + root.Size.Y / 2) / 3
	return o
end

local function play(o, name, speed, mode, hold_)
	o.act = { name = name, at = os.clock(), speed = speed or 1, mode = mode or "full", hold = hold_ }
end
-- бросок, перекат и прочее своё запускают другие скрипты
function Me.act(name, speed, mode)
	local o = me.Character and rigs[me.Character]
	if o then play(o, name, speed, mode) end
end

local function step(o, dt)
	local c, h, root = o.c, o.h, o.root
	local mine = c == me.Character
	local id = c:GetAttribute("Gun")
	local now = os.clock()
	local dead = h.Health <= 0 or c:GetAttribute("Dead")
	local seat = h.SeatPart
	local fix = mine and Me.fix and Me.fix.Parent and Me.fix
	local vel = root.AssemblyLinearVelocity
	if Zones.inShip(root.Position) then vel -= ship.Core:GetVelocityAtPosition(root.Position) end
	local flat = vel * V(1, 0, 1)
	if root.Anchored or seat then flat = Vector3.zero end
	o.sp += (flat.Magnitude - o.sp) * math.min(1, dt * 12)
	local sp = o.sp
	local P, T = o.pose, o.tmp

	-- основа: стойка, шаг, бег
	local ang, back = 0, 1
	if sp > 1.5 and flat.Magnitude > 0.5 then
		local l = root.CFrame:VectorToObjectSpace(flat.Unit)
		ang = math.atan2(-l.X, -l.Z)
		if math.abs(ang) > 1.8 then ang -= math.sign(ang) * math.pi back = -1 end
		ang = math.clamp(ang, -1.1, 1.1)
	end
	o.strafe += (ang - o.strafe) * math.min(1, dt * 10)
	local size = o.hip
	local stride = (sp < 9 and 7 or sp < 20 and 7 + (sp - 9) * 0.55 or 14) * size
	o.ph = (o.ph + dt * sp / stride * back) % 1
	local stand = c:GetAttribute("Idle") or (id == "sword" and "sword" or id and "pistol" or "idle")
	if not clips[stand] then stand = "idle" end
	sample(stand, ((now - o.t0) / clips[stand].dur) % 1, P)
	if sp > 0.6 then
		local w = ease((sp - 0.6) / 3.5)
		if sp < 9 then sample("walk", o.ph, T) else
			sample("jog", o.ph, T)
			if sp > 19 then
				local x = {}
				sample("sprint", o.ph, x)
				mix(T, x, ease((sp - 19) / 5))
			end
		end
		mix(P, T, w)
	end
	-- прыжок и падение
	local st = h:GetState()
	local fall = mine and (st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping) or not mine and not root.Anchored and math.abs(vel.Y) > 14 and not c:FindFirstAncestor("Mobs")
	if fall and not o.fell then o.fellAt = now elseif not fall and o.fell and now - (o.fellAt or now) > 0.45 and not seat then play(o, "land", 2.2, "legs") end
	o.fell = fall
	o.air += ((fall and 1 or 0) - o.air) * math.min(1, dt * 11)
	if o.air > 0.02 then sample("air", (now / clips.air.dur) % 1, T) mix(P, T, o.air) end
	-- невесомость
	local zero = not seat and not dead and not root.Anchored and not Zones.grav(root.Position)
	o.float += ((zero and 1 or 0) - o.float) * math.min(1, dt * 5)
	if o.float > 0.02 then
		sample("hover", (now / clips.hover.dur) % 1, T)
		local x = {}
		sample("fly", (now / (clips.fly.dur * 1.6)) % 1, x)
		mix(T, x, ease((vel.Magnitude - 5) / 14) * (id and 0.45 or 0.9))
		mix(P, T, o.float)
	end
	if seat then
		sample(seat.Name == "Helm" and "drive" or "sit", (now / 1.67) % 1, P)
		P[1] = CF(0, -0.55, 0.25) * P[1].Rotation
	end

	-- удары, попадания, перекаты
	local n, stamp
	if mine then n, stamp = Me.swing, Me.swingAt else n, stamp = c:GetAttribute("Swing") or c:GetAttribute("Act"), c:GetAttribute("SwingT") or c:GetAttribute("ActT") end
	if stamp ~= o.stamp then
		local first = o.stamp == nil and not mine
		o.stamp = stamp
		if stamp and stamp ~= 0 and not first then
			if n == "roll" then play(o, "roll", 1.7)
			elseif n == "throw" then play(o, "throw", 1.5, "upper")
			elseif n == "cast" then play(o, "cast", 1, "upper")
			elseif n == "knock" then play(o, "knock", 1)
			elseif id == "sword" and type(n) == "number" then
				local k = (n - 1) % 3 + 1
				play(o, cuts[k][1], cuts[k][2], "legs-free")
				o.next = cuts[k][3]
				o.cutAt = now
			end
		end
	end
	local hp = c:GetAttribute("Hp") or h.Health / math.max(1, h.MaxHealth)
	if hp < o.hp - 0.03 and not dead and not seat and (not o.act.name or o.act.name == "hit") and now - (o.hitAt or 0) > 0.35 then
		o.hitAt = now
		play(o, math.random() < 0.5 and "hit" or "hithead", 1, "add")
	end
	o.hp = hp
	if dead and not o.dead then o.dead = true play(o, "death", 1.25, "full", true) end
	if not dead and o.dead then o.dead = false o.act = {} end
	local a = o.act
	local busy, slash = false, false
	if a.name then
		local dur = clips[a.name].dur / a.speed
		local x = (now - a.at) / dur
		if x >= 1 and not a.hold then
			if o.next and a.name:sub(1, 3) == "cut" then play(o, o.next, 1.3, "legs-free") o.next = nil else o.act = {} end
		else
			sample(a.name, x, T)
			local w = math.min(1, (now - a.at) / 0.07)
			if not a.hold then w = math.min(w, (1 - x) * dur / 0.16) end
			w = ease(w)
			local still = 1 - ease((sp - 2) / 6)
			if a.mode == "upper" then mix(P, T, w, 2, 9)
			elseif a.mode == "add" then mix(P, T, w * 0.7, 2, 3) if not id then mix(P, T, w * 0.7, 4, 9) end
			elseif a.mode == "legs" then mix(P, T, w * still, 1, 1) mix(P, T, w * still, 10, 15)
			elseif a.mode == "legs-free" then
				-- на бегу ноги бегут, а верх рубит; стоя работает всё тело
				local turn = T[1].Rotation
				mix(P, T, w * still, 1, 1)
				mix(P, T, w * still, 10, 15)
				T[2] = A(0, select(2, turn:ToOrientation()) * (1 - still), 0) * T[2]
				mix(P, T, w, 2, 9)
			else mix(P, T, w) end
			busy = a.mode == "full" or a.mode == "legs-free"
			slash = a.name:sub(1, 3) == "cut" and x < (a.name == "cut3" and 0.5 or 0.95)
		end
	end
	if id == "sword" and (c:GetAttribute("Guarding") or mine and Me.guard) and not dead then
		sample("block", 0.42, T)
		mix(P, T, 0.95, 2, 9)
	end

	-- руки на оружии
	local post = not dead and (fix and "fix" or seat and (seat.Name == "Helm" and "pilot" or seat.Name == "Gunner" and "gunner"))
	local armed = id and id ~= "sword" and hold[id] and not h.Sit and not busy and a.mode ~= "upper"
	local on = not dead and (armed or post) and true or false
	o.w += ((on and 1 or 0) - o.w) * math.min(1, dt * 13)
	local use = o.w > 0.02
	o.R.Enabled, o.L.Enabled = use, use
	o.R.Weight, o.L.Weight = o.w, o.w
	local aim = mine and Me.aim or c:GetAttribute("Aim") or 0
	local free = id and not post and not dead and not (busy and a.mode == "full")
	o.aim += ((free and aim or 0) - o.aim) * math.min(1, dt * (mine and 30 or 10))
	if use then
		local g, l
		if post == "fix" then
			local d = c.UpperTorso.CFrame:PointToObjectSpace(fix.Position)
			d = d.Magnitude > 0.1 and d.Unit or V(0, 0, -1)
			d = V(math.clamp(d.X, -0.5, 0.5), math.clamp(d.Y, -0.6, 0.6), -0.9).Unit * 1.75
			g = CF(d + V(0.45, math.sin(now * 19) * 0.16, math.cos(now * 19) * 0.12)) * A(math.sin(now * 19) * 0.35, 0, 0)
			l = CF(d + V(-0.55, -0.25, 0.1)) * A(0.3, 0, 0)
			o.snap = 22
		elseif post then
			local s = mine and Me.steer or Vector2.zero
			g = CF(0.62, -0.5 - s.X * 0.22, -1.35 + s.Y * 0.15) * A(r(20), 0, r(-s.X * 30))
			l = CF(-0.62, -0.5 + s.X * 0.22, -1.35 + s.Y * 0.15) * A(r(20), 0, r(-s.X * 30))
			o.snap = 22
		else
			local q = hold[id] or o.lastHold or long
			o.lastHold = q
			-- ствол отстаёт от шага и поворота, поэтому выглядит тяжёлым
			local go = math.clamp(sp / 16, 0, 1.3)
			local b = o.ph * math.pi * 2
			g = q.g * CF(math.sin(b) * 0.05 * go, math.abs(math.cos(b)) * -0.07 * go + math.sin(now * 1.7) * 0.018, 0) * A(math.sin(b * 2) * 0.03 * go, math.sin(b) * 0.05 * go, 0)
			if mine then
				local yaw = select(2, cam.CFrame:ToOrientation())
				local turn = (yaw - (o.yaw or yaw) + math.pi) % (math.pi * 2) - math.pi
				o.yaw = yaw
				o.lag = (o.lag or 0) + (math.clamp(turn / math.max(dt, 0.004) * 0.05, -0.35, 0.35) - (o.lag or 0)) * math.min(1, dt * 10)
				g *= A(0, -o.lag, o.lag * 0.6) * CF(0, 0, Me.kick * 0.11) * A(r(Me.kick * 1.3), 0, 0)
				if Me.ads then g *= CF(-0.12, 0.12, 0.1) end
				if Me.run then g *= CF(-0.15, -0.35, 0.1) * A(r(-18), r(34), 0) end
			else
				local s = c:GetAttribute("ShotT")
				if s ~= o.shotT then o.shotT, o.shotAt = s, now end
				local k = math.exp(-(now - (o.shotAt or -9)) * 14)
				g *= CF(0, 0, 0.3 * k) * A(r(7) * k, 0, 0)
			end
			l = g * q.l
			local ra = mine and Me.reloadAt or c:GetAttribute("Reload")
			if not mine and ra ~= o.rs then o.rs, o.rsAt = ra, now end
			local t = ra and now - (mine and ra or o.rsAt or 0)
			local need = (Cfg.guns[id] and Cfg.guns[id].reload or 1.5) * (mine and (Cfg.classes[me:GetAttribute("class")] or {}).reload or 1)
			if t and t < need then
				local x = t / need
				local k = math.sin(math.min(1, x * 4) * math.pi / 2) * math.sin(math.min(1, (1 - x) * 5) * math.pi / 2)
				g = q.g * CF(-0.15 * k, -0.1 * k, 0.15 * k) * A(r(28) * k, r(14) * k, r(-32) * k)
				local mag = g * CF(0, -0.55, -0.35)
				local hand = x < 0.25 and mag or x < 0.5 and CF(-0.75, -1.15, -0.35) or mag
				o.lh = (o.lh or l):Lerp(hand, math.min(1, dt * 13))
				l = o.lh
				if x > 0.72 and x < 0.8 then g *= CF(0, 0.12, 0) end
			else o.lh = l end
			o.snap = 40
		end
		o.g = (o.g or g):Lerp(g, math.min(1, dt * (o.snap or 30)))
		o.TR.CFrame = CF(o.g.Position * o.k) * o.g.Rotation * o.GR
		o.TL.CFrame = CF(l.Position * o.k) * l.Rotation * A(0, 0, r(post and 0 or 70)) * o.GL
	else o.g = nil end

	local held = c:FindFirstChild("Held")
	local tr = held and held:FindFirstChild("Trail", true)
	if tr then tr.Enabled = slash end

	-- бёдра идут по ходу, грудь смотрит на цель
	local s = seat and 0 or o.strafe * (1 - o.float) * (dead and 0 or 1)
	P[1] = CF(P[1].Position * size) * A(0, s, 0) * P[1].Rotation
	if o.float > 0.1 and not dead then
		local l = root.CFrame:VectorToObjectSpace(vel) / 26
		P[1] = P[1] * A(math.clamp(l.Z, -1, 0.6) * 0.5 * o.float, 0, math.clamp(l.X, -1, 1) * -0.4 * o.float)
	end
	local steady = o.w * (post and 0.3 or 0.75)
	P[2] = A(0, -s, 0) * A(o.aim * 0.85, 0, 0) * P[2]:Lerp(P[1].Rotation:Inverse() * A(0, s, 0), steady)
	P[3] = A(o.aim * 0.1, 0, 0) * P[3]:Lerp(CFrame.identity, steady * 0.8)
	for i, j in o.j do j.Transform = P[i] end
end

local function scan()
	local seen = {}
	local function add(c)
		if not c:FindFirstChild("UpperTorso") then return end
		seen[c] = true
		if not rigs[c] then rigs[c] = make(c) end
	end
	for _, p in Players:GetPlayers() do if p.Character then add(p.Character) end end
	for _, f in { "Mobs", "Dolls", "Dead" } do
		local x = workspace:FindFirstChild(f)
		if x then for _, c in x:GetChildren() do add(c) end end
	end
	for c, o in rigs do if not seen[c] or o.h.Parent == nil then rigs[c] = nil end end
end
task.spawn(function() while true do scan() task.wait(0.3) end end)
local tick_ = 0
RunService.PreSimulation:Connect(function(dt)
	local eye = cam.CFrame.Position
	tick_ += 1
	for c, o in rigs do
		if c.Parent and o.root.Parent then
			local d = (o.root.Position - eye).Magnitude
			o.dt = (o.dt or 0) + dt
			-- дальние считаем через кадр
			if d < 110 or d < 300 and tick_ % 2 == 0 then step(o, math.min(o.dt, 0.1)) o.dt = 0 end
		end
	end
end)
