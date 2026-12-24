-- эффекты: выстрелы, попадания, взрывы, оживление врагов
local osw = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("SoundService")
local Cfg = require(RS:WaitForChild("Cfg"))
local Me = require(RS:WaitForChild("Me"))
local Art = require(RS:WaitForChild("Art"))
local Zones = require(RS:WaitForChild("Zones"))
local plr = game:GetService("Players").LocalPlayer
local ship = workspace:WaitForChild("Ship")
local core = ship:WaitForChild("Core")
local world = workspace:WaitForChild("World")
local cam = workspace.CurrentCamera
local gui = plr:WaitForChild("PlayerGui")
local V = Vector3.new

local bank = {}
for k, id in Cfg.sound do
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.Volume, s.Parent = k, id, 0.5, SS
	bank[k] = s
end
bank.ambient.Looped, bank.ambient.Volume = true, 0.3
bank.engine.Looped, bank.engine.Volume = true, 0
bank.ambient:Play()
bank.engine:Play()
Me.bank = bank
local function snd(k, pos, vol, pitch)
	local s = bank[k]:Clone()
	s.Volume, s.PlaybackSpeed = vol or 0.5, (pitch or 1) * (0.95 + math.random() * 0.1)
	if pos then s.Volume *= math.clamp(1 - (pos - cam.CFrame.Position).Magnitude / 260, 0, 1) end
	if s.Volume < 0.01 then s:Destroy() return end
	s.Parent = SS
	s:Play()
	Debris:AddItem(s, k == "shot" and 0.8 or 4)
end
Me.snd = snd

local fxf = Instance.new("Folder")
fxf.Name, fxf.Parent = "Fx", workspace
local function part(size, cf, col, shape)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size, p.CFrame, p.Shape = Enum.Material.Neon, col, size, cf, shape or Enum.PartType.Block
	p.Parent = fxf
	return p
end
local function fade(p, t, props)
	props.Transparency = 1
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
	Debris:AddItem(p, t)
end
Me.shake = 0
local function shake(n, pos, r)
	if not pos or (pos - cam.CFrame.Position).Magnitude < (r or 150) then Me.shake = math.max(Me.shake, n) end
end
local function burst(pos, n, col, speed, size)
	local p = part(Vector3.one * 0.2, CFrame.new(pos), col)
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.LightEmission = "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(col), 1
	e.Size, e.Lifetime, e.Speed = NumberSequence.new(size or 1.2, 0), NumberRange.new(0.25, 0.9), NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle, e.Rate, e.Drag, e.Parent = Vector2.new(180, 180), 0, 3, p
	e:Emit(n)
	Debris:AddItem(p, 1.4)
end

-- летящие заряды: рисуются отдельно от расчёта попаданий
local shots = {}
local function fly(from, to, spd, col, w, len, ball, done)
	local d = to - from
	if d.Magnitude < 0.2 then return end
	local p = part(ball and Vector3.one * w or V(w, w, math.min(len, d.Magnitude)), CFrame.lookAt(from, to), col, ball and Enum.PartType.Ball)
	if ball then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Parent = col, 14, 2, p
	end
	table.insert(shots, { p = p, from = from, u = d.Unit, n = d.Magnitude, spd = spd, at = 0, len = ball and 0 or len, done = done })
	return p
end
Me.fly = fly
local function spark(to, col, k)
	fade(part(Vector3.one * 0.7, CFrame.new(to), col, Enum.PartType.Ball), 0.18, { Size = Vector3.one * 2.2 * (k or 1) })
	burst(to, 5, col, 20 * (k or 1), 0.7)
end
local function flash(at, dir, col, k)
	local p = part(V(0.9, 0.9, 2.2) * k, CFrame.lookAt(at + dir * k, at + dir * 9), col)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = col, 16 * k, 4, p
	fade(p, 0.07, { Size = V(0.2, 0.2, 3.4) * k })
end

local fx = {}
function fx.gun(who, id, ends, at)
	local g = Cfg.guns[id]
	local c = who and who.Character
	local m = c and c:FindFirstChild("Held") and c.Held:FindFirstChild("Muzzle", true)
	local from = m and m.WorldPosition or at or c and c:GetPivot().Position
	if not from then return end
	local big = g.boom ~= nil
	for _, e in ends do
		fly(from, e, g.vis, g.col, big and 1.5 or (id == "sniper" or g.pierce) and 0.3 or 0.17, (id == "sniper" or g.pierce) and 60 or 8, big, function()
			if big then
				fade(part(Vector3.one * 3, CFrame.new(e), g.col, Enum.PartType.Ball), 0.35, { Size = Vector3.one * g.boom * 1.7 })
				burst(e, 24, g.col, 46)
				snd("hit", e, 0.5, 1.2)
				shake(0.25, e, 40)
			else spark(e, g.col, id == "sniper" and 1.8 or 0.8) end
		end)
	end
	if ends[1] and (ends[1] - from).Magnitude > 0.5 then flash(from, (ends[1] - from).Unit, g.col, (big or id == "shotgun") and 1.5 or 0.9) end
	snd("shot", from, g.vol, g.pitch)
	if big or id == "sniper" then snd("zap", from, 0.35, big and 0.8 or 1.5) end
end
Me.gunFx = fx.gun
function fx.cannon(from, to, id)
	local g = Cfg.shipGuns[id] or Cfg.shipGuns.laser
	local d = to - from
	if d.Magnitude < 1 then return end
	fly(from, to, g.vis, g.col, g.boom and 6 or g.pierce and 1.6 or 1.1, g.pierce and 260 or 34, g.boom ~= nil, not g.boom and function() spark(to, g.col, 2.4) end or nil)
	flash(from + d.Unit * 6, d.Unit, g.col, g.boom and 4 or 2.4)
	snd("shot", from, 0.3, g.pitch)
	if g.boom or g.pierce then snd("zap", from, 0.4, g.boom and 0.6 or 1) end
end
Me.cannonFx = fx.cannon
function fx.shot(from, to, col, hit)
	fly(from, to, 420, col, 0.6, 16, false, function() if hit then spark(to, col, 2) end end)
	snd("shot", from, 0.28, 1.4)
end
function fx.bolt(from, vel, col, life, kind)
	local rp = RaycastParams.new()
	rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { world, workspace.Terrain }
	local h = workspace:Raycast(from, vel * life, rp)
	local to = h and h.Position or from + vel * life
	local ball = kind == "spitter" or kind == "boss"
	fly(from, to, vel.Magnitude, col, kind == "boss" and 3 or ball and 1.5 or 0.35, 5, ball, h and function() spark(to, col, 1) end)
	snd("shot", from, 0.2, ball and 0.6 or 1.3)
end
local numbers = 0
function fx.dealt(at, n, crit, dead)
	Me.hitAt, Me.hitDead, Me.hitCrit = os.clock(), dead, crit
	snd("coin", nil, dead and 0.5 or 0.22, dead and 0.8 or crit and 2.4 or 1.9)
	if not at then return end
	numbers += 1
	local p = part(Vector3.one * 0.1, CFrame.new(at + V(math.random() * 2 - 1, 2.4, math.random() * 2 - 1)), Color3.new())
	p.Transparency = 1
	local b = Instance.new("BillboardGui")
	b.Size, b.AlwaysOnTop, b.LightInfluence, b.Adornee = UDim2.fromOffset(110, 40), true, 0, p
	b.Parent = gui
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.FontFace = UDim2.fromScale(1, 1), 1, osw
	t.TextSize, t.Text = crit and 27 or 20, tostring(math.max(1, math.floor(n + 0.5)))
	t.TextColor3, t.TextStrokeTransparency = dead and Color3.fromRGB(255, 96, 80) or crit and Color3.fromRGB(255, 214, 90) or Color3.new(1, 1, 1), 0.4
	t.Parent = b
	TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = p.CFrame + V(0, 3.4, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(b, 0.75)
	Debris:AddItem(p, 0.8)
	-- вспышка на том, в кого попали
	local mobs = workspace:FindFirstChild("Mobs")
	local best, bd
	for _, m in mobs and mobs:GetChildren() or {} do
		local d = m.PrimaryPart and (m.PrimaryPart.Position - at).Magnitude
		if d and d < (bd or 60) then best, bd = m, d end
	end
	if best and not best:FindFirstChild("Hot") then
		local h = Instance.new("Highlight")
		h.Name, h.FillColor, h.OutlineTransparency, h.FillTransparency, h.DepthMode = "Hot", Color3.new(1, 1, 1), 1, 0.25, Enum.HighlightDepthMode.Occluded
		h.Parent = best
		TweenService:Create(h, TweenInfo.new(0.16), { FillTransparency = 1 }):Play()
		Debris:AddItem(h, 0.17)
	end
end
function fx.boom(pos, r)
	fade(part(Vector3.one * 2, CFrame.new(pos), Color3.fromRGB(255, 236, 190), Enum.PartType.Ball), 0.22, { Size = Vector3.one * r })
	fade(part(Vector3.one * 2, CFrame.new(pos), Color3.fromRGB(255, 130, 50), Enum.PartType.Ball), 0.45, { Size = Vector3.one * r * 1.9 })
	burst(pos, 40, Color3.fromRGB(255, 160, 70), r * 5, math.clamp(r / 8, 1, 5))
	snd("hit", pos, 0.9, 0.55)
	if r > 13 then snd("rock", pos, 0.5, 1.5) end
	shake(math.clamp(r / 22, 0.25, 1.8), pos, 60 + r * 6)
end
function fx.coin(pos) burst(pos, 12, Color3.fromRGB(255, 214, 100), 14) snd("coin", pos, 0.5, 1.3) end
function fx.pod(pos) burst(pos, 40, Color3.fromRGB(255, 200, 90), 60, 4) if Me.say then Me.say("Капсула поймана: +45 гаек", 2) end end
function fx.key(pos) burst(pos, 50, Color3.fromRGB(150, 240, 255), 30) snd("win", nil, 0.5) end
function fx.crash() shake(1.6) snd("hit", nil, 0.9, 0.5) end
function fx.bite(pos) shake(0.4, pos, 25) snd("hit", pos, 0.6, 1.5) end
function fx.hurt(from) Me.hurtAt, Me.hurtFrom = os.clock(), from shake(0.35) snd("hit", nil, 0.35, 1.7) end
function fx.clash(pos) spark(pos, Color3.fromRGB(230, 245, 255), 1.4) snd("clash", pos, 0.45, 1.2) end
function fx.door(pos) snd("click", pos, 0.7, 0.6) end
function fx.rumble() shake(1.3) snd("rock", nil, 0.5, 0.8) end
function fx.roar(pos) shake(1.6, pos, 200) snd("roar", nil, 0.8, 0.7) end
function fx.jet() shake(0.6) snd("jet", nil, 0.5, 0.8) end
local flat = CFrame.Angles(0, 0, math.pi / 2)
function fx.ring(pos, r, col)
	fade(part(V(0.5, 2, 2), CFrame.new(pos - V(0, 2, 0)) * flat, col, Enum.PartType.Cylinder), 0.5, { Size = V(0.2, r * 2, r * 2) })
	burst(pos, 26, col, r * 3)
	snd("swing", pos, 0.6, 0.6)
end
function fx.warn(pos, r, t)
	local p = part(V(0.25, r * 2, r * 2), CFrame.new(pos + V(0, 0.3, 0)) * flat, Color3.fromRGB(255, 60, 40), Enum.PartType.Cylinder)
	p.Transparency = 0.8
	local q = part(V(0.3, 1, 1), p.CFrame, Color3.fromRGB(255, 90, 50), Enum.PartType.Cylinder)
	q.Transparency = 0.55
	TweenService:Create(q, TweenInfo.new(t, Enum.EasingStyle.Linear), { Size = V(0.3, r * 2, r * 2) }):Play()
	Debris:AddItem(p, t)
	Debris:AddItem(q, t)
end
function fx.slam(pos, r)
	fade(part(V(1.6, 4, 4), CFrame.new(pos) * flat, Color3.fromRGB(255, 190, 120), Enum.PartType.Cylinder), 0.45, { Size = V(0.3, r * 2.3, r * 2.3) })
	burst(pos + V(0, 1, 0), 40, Color3.fromRGB(220, 190, 160), r * 3.4, 2)
	shake(1.3, pos, 70)
	snd("hit", pos, 1, 0.4)
	snd("rock", pos, 0.35, 1.7)
end
function fx.nade(from, to, t)
	local p = part(Vector3.one * 1, CFrame.new(from), Color3.fromRGB(255, 170, 60), Enum.PartType.Ball)
	local t0 = os.clock()
	local c
	c = RunService.PreRender:Connect(function()
		local x = (os.clock() - t0) / t
		if x >= 1 then c:Disconnect() p:Destroy() return end
		p.CFrame = CFrame.new(from:Lerp(to, x) + V(0, math.sin(x * math.pi) * (to - from).Magnitude * 0.16, 0))
	end)
end
function fx.laser(m, who, t)
	-- прицельный луч снайпера: по нему видно, что пора уворачиваться
	local p = part(V(0.09, 0.09, 1), CFrame.new(), Color3.fromRGB(255, 40, 50))
	local t0 = os.clock()
	local c
	c = RunService.PreRender:Connect(function()
		local x = (os.clock() - t0) / t
		local r = m and m.Parent and m.PrimaryPart
		local h = who and who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if x >= 1 or not r or not h then c:Disconnect() p:Destroy() return end
		local a, b = r.Position + V(0, 1.4, 0), h.Position
		p.Size = V(0.07 + x * 0.16, 0.07 + x * 0.16, (b - a).Magnitude)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
		p.Transparency = x > 0.8 and (os.clock() % 0.1 < 0.05 and 0.8 or 0) or 0.35
	end)
	if who == plr then snd("servo", nil, 0.4, 1.6) end
end
function fx.beam(a, b)
	local col = Color3.fromRGB(255, 70, 80)
	fade(part(V(0.5, 0.5, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), col), 0.3, { Size = V(0.05, 0.05, (b - a).Magnitude) })
	spark(b, col, 1.6)
	snd("shot", a, 0.6, 0.6)
	snd("zap", a, 0.4, 1.4)
end
function fx.pal(who, to)
	local d = Me.pals and Me.pals[who]
	if not d then return end
	fly(d.Position, to, 260, Color3.fromRGB(255, 150, 80), 0.22, 4, false, function() spark(to, Color3.fromRGB(255, 150, 80), 0.6) end)
	snd("shot", d.Position, 0.12, 2.4)
end
function fx.rocket(from, to, t)
	local p = part(V(1.4, 1.4, 5), CFrame.lookAt(from, to), Color3.fromRGB(255, 120, 50))
	local t0 = os.clock()
	local mid = (from + to) / 2 + V(0, 26, 0)
	local last = from
	local c
	c = RunService.PreRender:Connect(function()
		local x = (os.clock() - t0) / t
		if x >= 1 then c:Disconnect() p:Destroy() return end
		local q = from:Lerp(mid, x):Lerp(mid:Lerp(to, x), x)
		if (q - last).Magnitude > 0.01 then p.CFrame = CFrame.lookAt(q, q + (q - last)) end
		last = q
		fade(part(V(1.6, 1.6, 1.6), CFrame.new(q), Color3.fromRGB(255, 190, 120), Enum.PartType.Ball), 0.35, { Size = V(0.2, 0.2, 0.2) })
	end)
	snd("jet", from, 0.4, 1.7)
end
function fx.chest(pos, col, tier)
	snd("win", pos, 0.35 + tier * 0.1, 1.5 - tier * 0.12)
	burst(pos + V(0, 1.5, 0), 20 + tier * 18, col, 18 + tier * 6)
	local p = part(V(2.4, 40, 2.4), CFrame.new(pos + V(0, 19, 0)), col)
	p.Transparency = 0.5
	fade(p, 1.1, { Size = V(0.1, 46, 0.1) })
end
function fx.note(s) if Me.say then Me.say(s, 5) end end
function fx.turret(from, to)
	fly(from, to, 420, Color3.fromRGB(255, 210, 80), 0.24, 6, false, function() spark(to, Color3.fromRGB(255, 210, 80), 0.6) end)
	snd("shot", from, 0.14, 2)
end
-- лечебное поле медика
function fx.field(pos, r, t)
	local col = Color3.fromRGB(110, 255, 150)
	local p = part(V(0.25, r * 2, r * 2), CFrame.new(pos) * flat, col, Enum.PartType.Cylinder)
	p.Transparency = 0.72
	local edge = part(V(0.5, 2, 2), CFrame.new(pos) * flat, col, Enum.PartType.Cylinder)
	fade(edge, 0.5, { Size = V(0.3, r * 2.1, r * 2.1) })
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.LightEmission = "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(col), 1
	e.Size, e.Lifetime, e.Speed, e.Rate = NumberSequence.new(0.9, 0), NumberRange.new(0.8, 1.4), NumberRange.new(5, 9), 60
	e.EmissionDirection, e.Parent = Enum.NormalId.Right, p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = col, r * 1.5, 1.6, p
	snd("zap", pos, 0.4, 1.7)
	task.delay(t - 0.5, function() e.Enabled = false TweenService:Create(p, TweenInfo.new(0.5), { Transparency = 1 }):Play() end)
	Debris:AddItem(p, t + 0.8)
end
-- молния между врагами
function fx.arc(a, b, col)
	local last, n = a, 5
	for i = 1, n do
		local q = i == n and b or a:Lerp(b, i / n) + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.4
		local d = (q - last).Magnitude
		if d > 0.1 then fade(part(V(0.24, 0.24, d), CFrame.lookAt((last + q) / 2, q), col or Color3.fromRGB(110, 200, 255)), 0.22, { Size = V(0.04, 0.04, d) }) end
		last = q
	end
	spark(b, col or Color3.fromRGB(110, 200, 255), 0.8)
	snd("zap", b, 0.18, 2.2)
end
function fx.alarm()
	shake(0.7)
	for i = 0, 2 do task.delay(i * 0.32, snd, "servo", nil, 0.35, 2.1) end
end
function fx.fixed(pos, k)
	burst(pos, 34, k == "fire" and Color3.fromRGB(200, 235, 255) or Color3.fromRGB(120, 255, 150), 26)
	snd("win", pos, 0.35, 1.7)
	snd("clang", pos, 0.6, 1.1)
end
-- заряд встал в реактор
function fx.cell(pos)
	local col = Color3.fromRGB(90, 240, 255)
	fade(part(Vector3.one * 2, CFrame.new(pos), col, Enum.PartType.Ball), 0.6, { Size = Vector3.one * 16 })
	for i = 0, 2 do task.delay(i * 0.15, fx.ring, pos, 7 + i * 4, col) end
	burst(pos, 70, col, 60, 1.8)
	snd("win", nil, 0.6)
	snd("zap", pos, 0.6, 0.7)
end
function fx.build(pos, act)
	snd("clang", pos, 0.7, act == "off" and 0.8 or 1)
	if act ~= "off" then snd("servo", pos, 0.4, 1.2) shake(0.25) end
end

function fx.spool() snd("jet", nil, 0.7, 0.55) shake(0.5) end
function fx.drop() snd("hit", nil, 0.6, 0.5) shake(1.1) end
function fx.tow() snd("roar", nil, 0.5, 0.5) shake(2) end
function fx.treasure(pos)
	snd("win", nil, 0.9)
	for i = 0, 11 do task.delay(i * 0.35, burst, pos + V(0, 4 + i % 3 * 3, 0), 60, Color3.fromHSV(i / 12, 0.6, 1), 60, 2) end
end
RS:WaitForChild("Net"):WaitForChild("Fx").OnClientEvent:Connect(function(k, ...) if fx[k] then fx[k](...) end end)

RunService.PreRender:Connect(function(dt)
	for i = #shots, 1, -1 do
		local s = shots[i]
		s.at += s.spd * dt
		if s.at >= s.n then
			s.p:Destroy()
			table.remove(shots, i)
			if s.done then s.done() end
		else
			local l = math.min(s.len, s.at)
			if s.len > 0 then s.p.Size = V(s.p.Size.X, s.p.Size.Y, math.max(0.2, l)) end
			s.p.CFrame = CFrame.lookAt(s.from + s.u * (s.at - l / 2), s.from + s.u * (s.n + 5))
		end
	end
end)

-- у каждого рейса своё небо и свои планеты по сторонам пути
local balls = {}
local function globe(k, at, d)
	local p = part(Vector3.one, CFrame.new(at), Color3.new())
	p.Transparency = 1
	local b = Instance.new("BillboardGui")
	b.Size, b.LightInfluence, b.MaxDistance, b.AlwaysOnTop, b.Adornee, b.ResetOnSpawn = UDim2.fromScale(d, d), 0, math.huge, false, p, false
	local m = Instance.new("ImageLabel")
	m.Size, m.BackgroundTransparency, m.Image, m.Parent = UDim2.fromScale(1, 1), 1, Art.planet[k], b
	b.Parent = gui
	table.insert(balls, { p, b })
end
local function paint()
	local r = Random.new(ship:GetAttribute("Seed") or 1)
	for _, q in balls do q[1]:Destroy() q[2]:Destroy() end
	table.clear(balls)
	local s = game:GetService("Lighting"):FindFirstChildOfClass("Sky")
	if s then for k, v in Art.sky[r:NextInteger(1, 3)] do s["Skybox" .. k] = v end end
	local kinds = { 1, 2, 3, 4, 5, 6, 7 }
	r:Shuffle(kinds)
	-- большая планета рядом с ангаром, дальше по одной на каждый перегон
	globe(1, V(-5200, 900, -1800), 5600)
	globe(2, V(7600, 2300, -1500), 5400)
	globe(4, V(5200, 300, 3200), 1900)
	for i = 1, 9 do
		local side = i % 2 == 0 and -1 or 1
		local d = r:NextNumber(1600, 5200)
		local k = kinds[i % 7 + 1]
		globe(k == 2 and i < 5 and 5 or k == 1 and i < 4 and 7 or k, V(side * (d * 0.9 + r:NextNumber(1800, 4600)), 1200 + r:NextNumber(-2600, 2600), -1800 - 2300 * i + r:NextNumber(-700, 700)), d)
	end
end
ship:GetAttributeChangedSignal("Seed"):Connect(paint)
paint()
-- планета Клад: издалека картинка, вблизи настоящий шар
local clad = world:WaitForChild("Temple"):WaitForChild("Planet")
globe(8, clad.Position, 2320)
local cladB = table.remove(balls)
RunService.Heartbeat:Connect(function() cladB[2].Enabled = (clad.Position - cam.CFrame.Position).Magnitude > 2600 end)

-- оживление мира и врагов
local flames, spin = {}, {}
for _, x in ship:GetDescendants() do if x.Name == "Flame" then table.insert(flames, x) end end
local wakes = {}
for _, x in core:GetChildren() do if x.Name == "Wake" then table.insert(wakes, x) end end
local function spinner(x)
	if not (x.Name == "Key" or x.Name == "Beacon" or x.Name == "Deal") or not x:IsA("BasePart") or spin[x] then return end
	-- лавки переезжают между рейсами, поэтому держимся за причал
	local m = x
	while m.Parent and m.Parent ~= world do m = m.Parent end
	local d = m:FindFirstChild("Dock", true)
	spin[x] = { d or m, (d or m):GetPivot():ToObjectSpace(x.CFrame) }
end
world.DescendantAdded:Connect(function(x) if x.Name == "Key" or x.Name == "Beacon" then task.defer(spinner, x) end end)
world.DescendantRemoving:Connect(function(x) spin[x] = nil end)
for _, x in world:GetDescendants() do spinner(x) end
-- ссылки держим сами: слабые ключи сборщик мусора терял, и лапы уползали от тела
local base, seen, bars = {}, {}, {}
task.spawn(function()
	while true do
		task.wait(5)
		for _, t in { base, seen } do for x in t do if not x:IsDescendantOf(workspace) then t[x] = nil end end end
	end
end)
local CF, A = CFrame.new, CFrame.Angles
local gait = { front_left_leg = 0, back_right_leg = 0, front_right_leg = math.pi, back_left_leg = math.pi }
local function limb(m, n)
	local p = m:FindFirstChild(n)
	local w = p and p:FindFirstChild("Leg")
	if w then base[w] = base[w] or w.C0 return w, base[w], p.Size.Y / 2 end
end
-- поворот конечности вокруг верхнего сустава
local function bend(m, n, x, z, off)
	local w, b, h = limb(m, n)
	if w then w.C0 = b * CF(off or Vector3.zero) * CF(0, h * 0.8, 0) * A(x, 0, z or 0) * CF(0, -h * 0.8, 0) end
end
local function ease(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local function since(m)
	local t = m:GetAttribute("ActT")
	if t ~= seen[m] then seen[m] = t m:SetAttribute("At", os.clock()) end
	return os.clock() - (m:GetAttribute("At") or -9), m:GetAttribute("Act")
end
local move = {}
function move.crawler(m, t, go)
	local s = since(m)
	local jab = s < 0.5 and math.sin(ease(s / 0.5) * math.pi) or 0
	for n, ph in gait do
		local w, b = limb(m, n)
		if w then
			local a = t * 15 + ph
			local f = n:find("front") and jab or 0
			w.C0 = b * CF(0, math.max(0, math.sin(a)) * 0.9 * go + math.sin(t * 2 + ph) * 0.08 + f * 1.6, math.cos(a) * 0.8 * go - f * 1.6)
		end
	end
end
move.queen, move.spitter = move.crawler, move.crawler
function move.lynx(m, t, go)
	local s = since(m)
	local jab = s < 0.45 and math.sin(ease(s / 0.45) * math.pi) or 0
	for n, ph in gait do bend(m, n, math.sin(t * 13 + ph) * 0.75 * go - (n:find("front") and jab * 1.1 or 0)) end
	local w, b = limb(m, "tail")
	if w then w.C0 = b * A(math.sin(t * 3) * 0.12, math.sin(t * 5) * 0.35, 0) end
	w, b = limb(m, "head")
	if w then w.C0 = b * CF(0, math.sin(t * 13) * 0.08 * go, -jab * 0.7) * A(-jab * 0.35, math.sin(t * 1.3) * 0.15 * (1 - go), 0) end
end
-- робот держит руки-пушки вперёд
function move.bot(m, t, go)
	local s = since(m)
	local k = math.sin(t * 7) * 0.5 * go
	bend(m, "left leg", k)
	bend(m, "right leg", -k)
	local up = s < 1.6 and math.min(1, s * 6) * (1 - ease((s - 1.2) / 0.4)) or 0
	local rec = up > 0.5 and math.sin(t * 40) * 0.06 or 0
	bend(m, "left arm", -k * 0.6 * (1 - up) + up * 1.45 + rec, -0.05)
	bend(m, "right arm", k * 0.6 * (1 - up) + up * 1.45 - rec, 0.05)
	local w, b = limb(m, "head")
	if w then w.C0 = b * A(0, math.sin(t * 0.9) * 0.35 * (1 - up), 0) end
end
local function titan(wind, big)
	return function(m, t, go)
		local s, act = since(m)
		local a = t * (big and 4.5 or 6.5)
		local k = math.sin(a) * 0.55 * go
		bend(m, "left leg", k)
		bend(m, "right leg", -k)
		local la, ra, lz, rz = -k * 0.7, k * 0.7, -0.06 - math.sin(t * 1.6) * 0.03, 0.06 + math.sin(t * 1.6) * 0.03
		if s < wind + 0.7 then
			if act == 2 then
				local x = ease(s / 0.35) * (1 - ease((s - wind - 0.3) / 0.4))
				la, ra, lz, rz = 1.5 * x, 1.5 * x, 0.15 * x, -0.15 * x
			elseif act == 3 then
				local x = ease(s / 0.4) * (1 - ease((s - 1.1) / 0.4))
				la, ra, lz, rz = 0.4 * x, 0.4 * x, -1.9 * x, 1.9 * x
			else
				local x = ease(s / (wind * 0.8))
				local d = ease((s - wind * 0.86) / 0.12)
				local back = 1 - ease((s - wind - 0.15) / 0.5)
				la = (x * 2.9 - d * 2.2) * back
				ra = la
			end
		end
		bend(m, "left arm", la, lz)
		bend(m, "right arm", ra, rz)
		local w, b = limb(m, "head")
		if w then w.C0 = b * A(math.sin(t * 1.1) * 0.05, math.sin(t * 0.7) * 0.25, 0) end
	end
end
move.brute, move.boss, move.bastion = titan(0.75), titan(1, true), titan(0.9, true)
function move.sentry(m, t)
	local w, b = limb(m, "head")
	if not w then return end
	local s = since(m)
	local at, r = m:GetAttribute("Look"), m.PrimaryPart
	local want = b * A(0, math.sin(t * 0.8) * 0.9, 0)
	if at then
		local l = r.CFrame:PointToObjectSpace(at) - b.Position
		if l.Magnitude > 1 then want = CFrame.lookAt(b.Position, b.Position + l) * b.Rotation * CF(0, 0, s > 0.4 and s < 0.9 and math.sin(s * 60) * 0.15 or 0) end
	end
	w.C0 = w.C0:Lerp(want, 0.18)
end
local function hop(rate, up)
	return function(m, t, go)
		local w, b = limb(m, "body")
		if not w then return end
		local s, act = since(m)
		local a = t * rate
		local k = CF(0, math.abs(math.sin(a)) * up * go + math.sin(t * 2.4) * 0.06, 0) * A(math.sin(a * 2) * 0.05 * go, 0, math.sin(a) * 0.14 * go)
		if m.Name == "bomber" and s < 0.75 then
			k *= CF(math.random() * 0.2, 0, math.random() * 0.2)
			w.Parent.Color = s % 0.16 < 0.08 and Color3.new(1, 0.25, 0.2) or Color3.new(1, 1, 1)
		elseif act and s < 0.6 then k *= A(math.sin(ease(s / 0.6) * math.pi) * 0.45, 0, 0) end
		w.C0 = b * k
	end
end
move.bomber = hop(13, 0.6)
function move.core(m, t)
	local w, b = limb(m, "crystal")
	if w then w.C0 = b * CF(0, math.sin(t * 1.7) * 0.5, 0) * A(0, t * 1.2, 0) end
end

-- находки на полу: сама вещь крутится в столбе света своей редкости
local models = RS:WaitForChild("Models")
local drops, pals = {}, {}
Me.pals = pals
local function dropView(p)
	local kind, id = p:GetAttribute("Kind"), p:GetAttribute("Id")
	local col = kind == "heal" and Color3.fromRGB(110, 240, 160) or kind == "pal" and Cfg.pals[id].col or Cfg.rar[p:GetAttribute("Rar") or 1].col
	local m
	if kind == "gun" then m = models.Guns[id]:Clone() m:ScaleTo(0.85)
	elseif kind == "pal" then m = models.Drone8:Clone() m:ScaleTo(0.42)
	elseif kind == "mod" and ship.Mods:FindFirstChild(id) then
		m = ship.Mods[id]:Clone()
		for _, x in m:GetDescendants() do
			if x.Name == "Bubble" or not x:IsA("BasePart") and not x:IsA("SpecialMesh") and not x:IsA("Model") and not x:IsA("Folder") then x:Destroy()
			elseif x:IsA("BasePart") then x.Transparency = x:GetAttribute("T") or 0 end
		end
		local _, s = m:GetBoundingBox()
		m:ScaleTo(3 / math.max(s.X, s.Y, s.Z))
	else m = part(V(1.6, 1.6, 1.6), p.CFrame, Color3.fromRGB(240, 246, 250)) m.Material = Enum.Material.SmoothPlastic end
	for _, x in m:GetDescendants() do if x:IsA("BasePart") then x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch = true, false, false, false end end
	if m:IsA("BasePart") then m.Anchored, m.CanCollide, m.CanQuery = true, false, false end
	m.Parent = fxf
	local b = part(V(9, 0.5, 0.5), CFrame.new(p.Position + V(0, 2.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), col, Enum.PartType.Cylinder)
	b.Transparency = 0.6
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = col, 12, 1.8, b
	drops[p] = { m, b }
end
local function palView(p)
	local id = p:GetAttribute("Pal")
	local c = p.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local d = pals[p]
	if d and (d:GetAttribute("Id") ~= id or not root) then d:Destroy() pals[p] = nil d = nil end
	if not id or not root then return end
	if not d then
		d = part(Vector3.one * 0.4, root.CFrame * CF(3, 4, 2), Cfg.pals[id].col)
		d.Transparency = 1
		local m = models.Drone8:Clone()
		m:ScaleTo(0.36)
		local bc = m:GetBoundingBox()
		for _, x in m:GetDescendants() do
			if x:IsA("BasePart") then
				x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch, x.Massless = false, false, false, false, true
				if x.Name == "Glow" then x.Color = Cfg.pals[id].col end
				local w = Instance.new("Weld")
				w.Part0, w.Part1, w.C0, w.Parent = d, x, bc:ToObjectSpace(x.CFrame), x
			end
		end
		m.Parent = d
		d:SetAttribute("Id", id)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Parent = Cfg.pals[id].col, 9, 1.5, d
		d.Parent = fxf
		pals[p] = d
	end
	return d, root
end
-- линия курса: метки летят от носа к цели, в прыжке сливаются в тоннель
local lane, streaks = {}, {}
for i = 1, 16 do
	local a = part(V(5, 0.5, 1.1), CF(), Color3.fromRGB(255, 160, 70))
	local b = part(V(5, 0.5, 1.1), CF(), Color3.fromRGB(255, 160, 70))
	lane[i] = { a, b }
end
for i = 1, 46 do streaks[i] = { p = part(V(0.35, 0.35, 1), CF(), i % 3 == 0 and Color3.fromRGB(180, 130, 255) or Color3.fromRGB(150, 220, 255)), a = math.random() * 6.28, r = 38 + math.random() * 90, z = math.random() } end
local docksAt = Zones.docks
local bubble = ship:WaitForChild("Mods"):WaitForChild("shield"):FindFirstChild("Bubble")
local shWas, shAt = 0, -9
local holo
local function plot()
	Cfg:sync(ship:GetAttribute("Order"))
	if holo then for _, q in holo.l do q[1]:Destroy() end holo = nil end
end
ship:GetAttributeChangedSignal("Order"):Connect(plot)
plot()
local function sky(dt)
	local t = os.clock()
	local mode = ship:GetAttribute("Mode")
	local cf = ship:GetPivot()
	local v = core.AssemblyLinearVelocity.Magnitude
	local goal = docksAt[ship:GetAttribute("Goal") or 0]
	local show = goal and (mode == "fly" or mode == "warp") and (Me.seat or v > 5)
	local from = cf * V(0, 3, -66)
	local to = goal and goal.Position + V(-60, 14, 0) or from
	local d = to - from
	for i, q in lane do
		local x = (i - 1 + (t * (mode == "warp" and 5 or 1.4)) % 1) / #lane
		local at = from + d.Unit * math.min(d.Magnitude, 16 + x * 460)
		local on = show and d.Magnitude > 40 and x * 460 < d.Magnitude
		for k, p in q do
			p.Transparency = on and 0.25 + x * 0.7 or 1
			if on then p.CFrame = CFrame.lookAt(at, at + d) * A(0, k == 1 and 0.6 or -0.6, 0) * CF(k == 1 and -2 or 2, 0, 0) end
		end
	end
	local fast = mode == "warp" and math.clamp((v - 90) / 300, 0, 1) or 0
	for _, s in streaks do
		s.p.Transparency = 1 - fast * 0.75
		if fast > 0 then
			s.z = (s.z + dt * 2.6) % 1
			s.p.Size = V(0.4, 0.4, 20 + 90 * fast)
			s.p.CFrame = cf * CF(math.cos(s.a) * s.r, math.sin(s.a) * s.r, -340 + s.z * 480)
		end
	end
	if bubble then
		local sh = ship:GetAttribute("Sh") or 0
		if sh < shWas then shAt = t end
		shWas = sh
		bubble.LocalTransparencyModifier = sh > 0 and math.clamp(0.75 + (t - shAt) * 0.4, 0.2, 1) or 1
	end
	-- голограмма маршрута в ангаре
	if mode == "hangar" then
		if not holo then
			local at = world.Hangar:FindFirstChild("StarMap")
			if at then
				holo = { at = at.Position, l = {} }
				local k = at:GetAttribute("S") or 1
				for i, n in Cfg.order do
					local s = Cfg.stops[n]
					local col = n == 7 and Color3.fromRGB(196, 110, 255) or s.shop and Color3.fromRGB(255, 214, 100) or s.danger > 2 and Color3.fromRGB(255, 96, 84) or Color3.fromRGB(80, 226, 255)
					local p = part(Vector3.one * (n == 7 and 2.2 or s.big and 0.9 or 0.6) * k, CF(), col, Enum.PartType.Ball)
					p.Transparency = 0.15
					holo.l[n] = { p, V(math.cos(i * 0.62) * (1.6 + i * 0.42), (i - 5) * 0.09, math.sin(i * 0.62) * (1.6 + i * 0.42)) * k }
				end
			end
		end
		if holo then for _, q in holo.l do q[1].CFrame = CF(holo.at) * A(0, t * 0.25, 0) * CF(q[2].X, q[2].Y * 6, q[2].Z) end end
	elseif holo then
		for _, q in holo.l do q[1]:Destroy() end
		holo = nil
	end
	local live = workspace:FindFirstChild("Live")
	for p, q in drops do
		if not p.Parent then q[1]:Destroy() q[2]:Destroy() drops[p] = nil
		else
			local c = CF(p.Position + V(0, math.sin(t * 2.2) * 0.25, 0)) * A(0, t * 1.4, 0)
			if q[1]:IsA("Model") then local bc = q[1]:GetBoundingBox() q[1]:PivotTo(c * bc:ToObjectSpace(q[1]:GetPivot())) else q[1].CFrame = c end
		end
	end
	if live then for _, p in live:GetChildren() do if p.Name == "Drop" and not drops[p] and p:GetAttribute("Kind") then dropView(p) end end end
	for _, p in game.Players:GetPlayers() do
		local d_, root = palView(p)
		if d_ then
			local want = root.CFrame * CF(3.2, 3.6 + math.sin(t * 2) * 0.35, 2.2)
			local k = (d_.Position - want.Position).Magnitude > 60 and 1 or math.min(1, dt * 6)
			d_.CFrame = d_.CFrame:Lerp(want, k)
		end
	end
	for p, d_ in pals do if not p.Parent then d_:Destroy() pals[p] = nil end end
end
RunService.PreRender:Connect(sky)

local cargo = {}
local function carryView(p)
	local k = p:GetAttribute("Carry")
	local c = p.Character
	local host = c and c:FindFirstChild("UpperTorso")
	local q = cargo[p]
	if q and (q.k ~= k or not host or q.host ~= host) then q.m:Destroy() cargo[p] = nil q = nil end
	if not k or not host or q then return end
	local m = Instance.new("Model")
	local col = k == "bat" and Color3.fromRGB(255, 200, 70) or Color3.fromRGB(90, 240, 255)
	local function add(size, off, cl, mat, shape)
		local x = part(size, host.CFrame, cl, shape)
		x.Anchored, x.Massless, x.Material = false, true, mat
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0, w.Parent = host, x, CF(0, -0.2, -1.7) * off, x
		x.Parent = m
		return x
	end
	local up = A(0, 0, math.pi / 2)
	local g = add(V(1.9, 1.15, 1.15), up, col, Enum.Material.Neon, Enum.PartType.Cylinder)
	for _, y in { 1.05, -1.05 } do add(V(0.4, 1.5, 1.5), CF(0, y, 0) * up, Color3.fromRGB(70, 78, 96), Enum.Material.Metal, Enum.PartType.Cylinder) end
	for i = 0, 2 do add(V(0.16, 2, 0.16), A(0, i * 2.09, 0) * CF(0, 0, 0.66), Color3.fromRGB(150, 160, 180), Enum.Material.Metal) end
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = col, 14, 2, g
	m.Parent = fxf
	cargo[p] = { m = m, k = k, host = host }
end
local ghosted = {}
local function cloakView(p)
	local c, on = p.Character, p:GetAttribute("Cloak") ~= nil
	if not c or not on and not ghosted[c] then return end
	ghosted[c] = on or nil
	local k = p == plr and 0.6 or 0.88
	for _, x in c:GetDescendants() do if x:IsA("BasePart") then x.LocalTransparencyModifier = on and k or 0 end end
end
-- на планетах светит местное солнце, а не туманность: иначе песок отливает цветом неба
local L = game:GetService("Lighting")
local out0, env0 = L.OutdoorAmbient, L.EnvironmentDiffuseScale
local suns = { [11] = Color3.fromRGB(168, 138, 120), [7] = Color3.fromRGB(176, 150, 118) }
local sunK = 0
-- таблички над проходами прячутся, когда камера влетает прямо в них
local plates = {}
for _, x in ship:WaitForChild("Inside"):GetChildren() do if x.Name == "Plate" then table.insert(plates, x) end end
RunService.PreRender:Connect(function()
	local at = cam.CFrame.Position
	for _, x in plates do
		local v = x.CFrame:PointToObjectSpace(at)
		local hide = math.abs(v.X) < 5.2 and math.abs(v.Y) < 2.2 and math.abs(v.Z) < 3.4
		x.LocalTransparencyModifier = hide and 1 or 0
		for _, g in x:GetChildren() do if g:IsA("SurfaceGui") then g.Enabled = not hide end end
	end
end)
RunService.Heartbeat:Connect(function(dt)
	for _, p in game.Players:GetPlayers() do carryView(p) cloakView(p) end
	for p, q in cargo do if not p.Parent then q.m:Destroy() cargo[p] = nil end end
	local want, col = 0, nil
	for n, s in suns do
		local d = docksAt[n]
		local r = d and (d.Position - cam.CFrame.Position).Magnitude or 1e5
		if r < 900 then want, col = 1 - math.clamp((r - 420) / 480, 0, 1), s end
	end
	if math.abs(want - sunK) < 0.01 then return end
	sunK += (want - sunK) * math.min(1, dt * 3)
	L.EnvironmentDiffuseScale = env0 + (0.12 - env0) * sunK
	L.OutdoorAmbient = out0:Lerp(col or out0, sunK)
end)

local function bar(m)
	local b = bars[m]
	local hp = m:GetAttribute("Hp") or 1
	if hp >= 1 or m.Name == "boss" or m.Name == "frigate" or m.Name == "captain" then return end
	if not b then
		local g = Instance.new("BillboardGui")
		g.Size, g.StudsOffsetWorldSpace, g.AlwaysOnTop, g.LightInfluence, g.MaxDistance = UDim2.fromOffset(72, 22), V(0, m:GetExtentsSize().Y / 2 + 1.4, 0), true, 0, 320
		local n = Instance.new("TextLabel")
		n.Size, n.BackgroundTransparency, n.FontFace, n.TextSize, n.TextColor3, n.TextStrokeTransparency = UDim2.new(1, 0, 0, 16), 1, osw, 17, Color3.new(1, 1, 1), 0.5
		n.Text = Cfg.mobs[m.Name] and Cfg.mobs[m.Name].name or ""
		n.Parent = g
		local k = Instance.new("Frame")
		k.Position, k.Size, k.BackgroundColor3, k.BorderSizePixel = UDim2.fromOffset(0, 15), UDim2.new(1, 0, 0, 6), Color3.fromRGB(20, 22, 30), 0
		k.Parent = g
		local f = Instance.new("Frame")
		f.Size, f.BackgroundColor3, f.BorderSizePixel, f.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(255, 84, 72), 0, k
		for _, x in { k, f } do Instance.new("UICorner", x).CornerRadius = UDim.new(1, 0) end
		g.Adornee, g.Parent = m.PrimaryPart, gui
		b = { g, f }
		bars[m] = b
	end
	b[2].Size = UDim2.fromScale(math.clamp(hp, 0, 1), 1)
end

RunService.PreRender:Connect(function()
	local t = os.clock()
	local v = core.AssemblyLinearVelocity.Magnitude
	for _, f in flames do f.Rate = v > 4 and 60 + v or 8 end
	for _, w in wakes do w.Enabled = v > 32 end
	for x, q in spin do x.CFrame = q[1]:GetPivot() * q[2] * CF(0, math.sin(t * 2) * 0.5, 0) * A(0, t * 1.5, 0) end
	local live = workspace:FindFirstChild("Live")
	if live then for _, c in live:GetChildren() do if c.Name == "Coin" then c.CFrame = CF(c.Position) * A(0, t * 2.4, 0) end end end
	-- верхняя пушка смотрит туда, куда стреляла
	local top = ship:FindFirstChild("TopGun")
	local dir = Me.gunDir or ship:GetAttribute("GunDir")
	if top and dir and top:FindFirstChild("Aim") then
		local l = ship.Turret.CFrame:VectorToObjectSpace(dir)
		top.Aim.C0 = top.Aim.C0:Lerp(CF(0, 0.6, 0) * CFrame.lookAt(Vector3.zero, l), 0.2)
	end
	local mobs = workspace:FindFirstChild("Mobs")
	if not mobs then return end
	for m, b in bars do if not m.Parent or m.Parent ~= mobs then b[1]:Destroy() bars[m] = nil end end
	for _, m in mobs:GetChildren() do
		local root = m.PrimaryPart
		if root then
			if move[m.Name] and (root.Position - cam.CFrame.Position).Magnitude < 350 then move[m.Name](m, t, math.clamp(root.AssemblyLinearVelocity.Magnitude / 9, 0, 1)) end
			bar(m)
		end
	end
end)
