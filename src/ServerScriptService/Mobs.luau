local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local PFS = game:GetService("PathfindingService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local G = require(script.Parent.G)
local Fx = RS.Net.Fx
local ship = workspace.Ship
local rng = Random.new()
local flat = Vector3.new(1, 0, 1)
local up = Vector3.yAxis

local folder = Instance.new("Folder")
folder.Name = "Mobs"
folder.Parent = workspace

local graves = Instance.new("Folder")
graves.Name, graves.Parent = "Dead", workspace

local Mobs = { list = {}, folder = folder }
local bolts = {}
-- h - высота центра над полом, fly - живёт в космосе
local body = {
	crawler = { m = "Crawler", s = 1.15, h = 3.15 }, queen = { m = "Crawler", s = 2.7, h = 7.86 }, spitter = { m = "Spitter", s = 1.35, h = 2.75 }, bomber = { m = "Bomber", s = 1, h = 1.8 },
	brute = { m = "Brute", s = 1.25, h = 5.2 }, boss = { m = "Boss", s = 1.7, h = 11.5 }, sentry = { m = "Sentry", s = 1.05, h = 1.6 },
	gunner = { m = "Pirate", s = 1.08, h = 3.2, gun = "rifle" }, raider = { m = "Pirate", s = 1.08, h = 3.2, gun = "sword" },
	sniper = { m = "Pirate", s = 1.05, h = 3.2, gun = "sniper" }, shield = { m = "Pirate", s = 1.18, h = 3.2, gun = "pistol" }, grenadier = { m = "Pirate", s = 1.14, h = 3.2, gun = "launcher" },
	captain = { m = "Pirate", s = 1.55, h = 3.2, gun = "sword" },
	bot = { m = "Bot", alt = "Sentry", s = 1, h = 3.4 }, lynx = { m = "Lynx", alt = "Crawler", s = 1.15, h = 2.6 }, bastion = { m = "Bastion", alt = "Brute", s = 0.8, h = 7 },
	core = { m = "Core", s = 1, h = 4 }, mine = { m = "Mine", s = 1, fly = true },
	drone = { m = "Drone", s = 1.35, fly = true }, fighter = { m = "Fighter", s = 1.25, fly = true }, frigate = { m = "Frigate", s = 1, fly = true },
}
for _, b in body do
	-- пока новой модели нет в плейсе, враг выходит в старой
	if b.alt and not RS.Models:FindFirstChild(b.m) then b.m = b.alt end
	local m = RS.Models[b.m]
	local h = m:FindFirstChildOfClass("Humanoid")
	if h then b.h = (h.HipHeight + m.PrimaryPart.Size.Y / 2) * b.s elseif m:GetAttribute("H") then b.h = m:GetAttribute("H") * b.s end
end
-- пираты носят те же костюмы, но в своих цветах; tone умножает цвета модели
local suits = {
	gunner = { kit = "assault", tone = Color3.fromRGB(255, 150, 130), blade = Color3.fromRGB(255, 80, 50) },
	sniper = { kit = "sniper", tone = Color3.fromRGB(210, 130, 130), blade = Color3.fromRGB(255, 40, 60) },
	shield = { kit = "tank", tone = Color3.fromRGB(255, 170, 110), blade = Color3.fromRGB(255, 150, 60) },
	grenadier = { kit = "engineer", tone = Color3.fromRGB(255, 190, 120), blade = Color3.fromRGB(255, 120, 40) },
	captain = { kit = "tank", tone = Color3.fromRGB(255, 90, 90), blade = Color3.fromRGB(255, 60, 90) },
	raider = { kit = "ghost", tone = Color3.fromRGB(230, 70, 76), blade = Color3.fromRGB(255, 50, 50) },
}

local function rig(e, cf)
	local b = body[e.k]
	local src = RS.Models[b.m]
	local kinds = src:FindFirstChild("Kinds")
	-- у ползунов несколько обличий
	if kinds then src = kinds:GetChildren()[rng:NextInteger(1, #kinds:GetChildren())] end
	local m = src:Clone()
	m.Name = e.k
	if b.s ~= 1 then m:ScaleTo(b.s) end
	m:PivotTo(cf)
	local root = m.PrimaryPart
	local h = m:FindFirstChildOfClass("Humanoid")
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanTouch, p.Anchored, p.Massless = false, false, false, p ~= root
			-- пули ищут врага лучом, поэтому тело обязано его ловить
			p.CanQuery = p.Name ~= "Glow"
			if p ~= root and not h then
				local w = Instance.new("Weld")
				-- свечение держится за свою конечность, а не за корпус
				local on = p:GetAttribute("On") and m:FindFirstChild(p:GetAttribute("On")) or root
				w.Name, w.Part0, w.Part1, w.C0, w.Parent = "Leg", on, p, on.CFrame:ToObjectSpace(p.CFrame), p
			end
		end
	end
	local at = Instance.new("Attachment")
	at.Name, at.Parent = "Drive", root
	local ap = Instance.new("AlignPosition")
	ap.Mode, ap.Attachment0, ap.MaxForce, ap.Position = Enum.PositionAlignmentMode.OneAttachment, at, math.huge, cf.Position
	ap.Responsiveness, ap.MaxVelocity = b.fly and 10 or 16, b.fly and 170 or 45
	ap.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode, ao.Attachment0, ao.MaxTorque, ao.Responsiveness, ao.CFrame = Enum.OrientationAlignmentMode.OneAttachment, at, math.huge, e.k == "boss" and 7 or 16, cf.Rotation
	ao.Parent = root
	m.Parent = folder
	if h then
		h.EvaluateStateMachine = false
		h.HealthDisplayType, h.DisplayDistanceType = Enum.HumanoidHealthDisplayType.AlwaysOff, Enum.HumanoidDisplayDistanceType.None
		local Gear = require(script.Parent.Gear)
		Gear.dress(m, suits[e.k])
		Gear.hold(m, b.gun, suits[e.k].blade)
		e.man = true
		if e.k == "shield" then
			-- энергощит спереди: в лоб почти не пробить, надо обходить
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material, p.Transparency = "Wall", Vector3.new(5.4, 6.6, 0.3), Color3.fromRGB(255, 160, 70), Enum.Material.ForceField, 0.1
			p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, true, false
			p.CFrame = root.CFrame * CFrame.new(0, 0, -2.6)
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, p, p
			p.Parent = m
		end
	end
	root:SetNetworkOwner(nil)
	e.m, e.root, e.ap, e.ao = m, root, ap, ao
end

function Mobs.add(k, at, stop, look)
	local c = Cfg.mobs[k]
	local e = { k = k, c = c, stop = stop, t = -rng:NextNumber(0.3, 1.2), hp = c.hp * G.crew.ehp * (1 + 0.09 * (G.level or 0)), side = rng:NextNumber() < 0.5 and 1 or -1 }
	if k == "boss" or k == "frigate" or k == "queen" or k == "captain" or k == "bastion" then e.hp *= 0.75 + 0.35 * G.count() end
	e.max = e.hp
	e.fly = body[k].fly
	local p = at + up * (body[k].h or 0)
	rig(e, look and CFrame.lookAt(p, Vector3.new(look.X, p.Y, look.Z)) or CFrame.new(p))
	e.pos, e.home = p, p
	e.m:SetAttribute("Hp", 1)
	if k == "boss" or k == "frigate" or k == "captain" or k == "bastion" then
		e.big = true
		workspace:SetAttribute("BossHp", 1)
		workspace:SetAttribute("Boss", c.name)
	end
	table.insert(Mobs.list, e)
	return e
end

function Mobs.left(stop)
	local n = 0
	for _, e in Mobs.list do if e.stop == stop then n += 1 end end
	return n
end

-- последних врагов показывает метка, чтобы не искать их по углам
function Mobs.last(stop, wave, k)
	local n, at = 0, nil
	for _, e in Mobs.list do
		if e.stop == stop and (not wave or e.wave == wave) and (not k or e.k == k) then n += 1 at = e.pos end
	end
	return n > 0 and n < 5 and at or nil
end

local function scrap(e)
	local m, v = e.m, e.fly and 40 or 16
	if e.fly then m:Destroy() return end
	if e.man then
		-- люди падают, а не разваливаются
		local w = m:FindFirstChild("Wall")
		if w then w:Destroy() end
		m:SetAttribute("Dead", true)
		m.Parent = graves
		Debris:AddItem(m, 4)
		return
	end
	for _, x in m:GetDescendants() do
		if x:IsA("AlignPosition") or x:IsA("AlignOrientation") or x:IsA("Weld") or x:IsA("Motor6D") or x:IsA("AnimationConstraint") or x:IsA("BallSocketConstraint") then x:Destroy() end
	end
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") and x.Name ~= "HumanoidRootPart" then
			x.CanCollide, x.CanQuery = x.Massless == false or x.Name ~= "Helmet", false
			x.Massless = false
			x.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-v, v), rng:NextNumber(6, v * 1.6), rng:NextNumber(-v, v))
			x.AssemblyAngularVelocity = rng:NextUnitVector() * 9
		end
	end
	m.Name = "Scrap"
	m.Parent = workspace.Live
	Debris:AddItem(m, 2.6)
end

function Mobs.dmg(e, n, p)
	if e.dead then return false end
	e.hp -= n
	e.wake = os.clock() + 8
	-- выстрел слышат соседи
	for _, o in Mobs.list do if o ~= e and o.stop == e.stop and not o.fly and (o.pos - e.pos).Magnitude < 40 then o.wake = math.max(o.wake or 0, os.clock() + 5) end end
	if e.man and not e.big and os.clock() > (e.rollAt or 0) and rng:NextNumber() < 0.4 then Mobs.roll(e, p) end
	e.m:SetAttribute("Hp", math.max(0, e.hp / e.max))
	if e.big then workspace:SetAttribute("BossHp", math.max(0, e.hp / e.max)) end
	if e.hp > 0 then return false end
	e.dead = true
	local i = table.find(Mobs.list, e)
	if i then table.remove(Mobs.list, i) end
	if not e.man then local r = ({ drone = 14, fighter = 18, mine = 20, frigate = 90, boss = 34, queen = 20, brute = 14, bomber = 12 })[e.k] or 6
	Fx:FireAllClients("boom", e.root.Position, r) end
	if e.big then workspace:SetAttribute("Boss", nil) end
	scrap(e)
	Mobs.onDead(e, p)
	return true
end

local function owner(inst)
	for _, e in Mobs.list do if inst:IsDescendantOf(e.m) then return e end end
end
function Mobs.hit(inst, n, p)
	local e = owner(inst)
	if not e then return false end
	local from = e.c.front and G.root(p)
	if from and e.root.CFrame.LookVector:Dot((from.Position - e.root.Position).Unit) > 0.35 then
		n *= e.c.front
		Fx:FireAllClients("clash", e.root.Position + e.root.CFrame.LookVector * 2.8)
	end
	return true, Mobs.dmg(e, n, p)
end
function Mobs.burn(inst, n, p)
	local e = owner(inst)
	if not e or e.burnT and os.clock() < e.burnT then return end
	e.burnT = os.clock() + 2.4
	local f = Instance.new("Fire")
	f.Size, f.Heat, f.Parent = 5, 9, e.root
	Debris:AddItem(f, 2.6)
	for i = 1, 5 do task.delay(i * 0.5, function() if not e.dead then Mobs.dmg(e, n, p) end end) end
end
-- лёд замедляет, молния перескакивает на соседей
function Mobs.chill(inst, k, t)
	local e = owner(inst)
	if e and not e.big then e.coldK, e.coldT = k, os.clock() + t end
end
function Mobs.chain(at, n, cnt, p, col)
	local hit, from = {}, at
	for _ = 1, cnt + 1 do
		local best, bd
		for _, e in Mobs.list do
			local d = (e.root.Position - from).Magnitude
			if not hit[e] and d < (bd or 24) then best, bd = e, d end
		end
		if not best then return end
		hit[best] = true
		local to = best.root.Position
		-- первый это тот, в кого и попали
		if from ~= at or bd > 4 then
			Fx:FireAllClients("arc", from, to, col)
			Mobs.dmg(best, n, p)
		end
		from = to
	end
end
function Mobs.blast(at, r, n, p, push)
	local sum, dead = 0, false
	for _, e in table.clone(Mobs.list) do
		local d = (e.root.Position - at).Magnitude - (e.k == "boss" and 8 or e.k == "frigate" and 60 or 2)
		if d < r then
			local x = n * (1 - 0.55 * math.clamp(d / r, 0, 1))
			sum += x
			if push and not e.fly and e.k ~= "boss" and e.k ~= "sentry" and e.k ~= "core" then
				local v = (e.pos - at) * flat
				if v.Magnitude > 0.1 then Mobs.step(e, v.Unit, 9) e.t = -0.8 end
			end
			dead = Mobs.dmg(e, x, p) or dead
		end
	end
	return sum, dead
end
function Mobs.slash(from, look, reach, dot, n, p)
	local sum, dead, at = 0, false, nil
	local l = (look * flat).Magnitude > 0.01 and (look * flat).Unit or -Vector3.zAxis
	for _, e in table.clone(Mobs.list) do
		local v = e.root.Position - from
		local f = v * flat
		local far = f.Magnitude - (e.k == "boss" and 7 or e.k == "brute" and 3 or 1)
		if far < reach and math.abs(v.Y) < 13 and (f.Magnitude < 3 or f.Unit:Dot(l) > dot) then
			sum += n
			at = e.root.Position
			if not e.fly and e.k ~= "boss" and e.k ~= "queen" and e.k ~= "brute" and e.k ~= "sentry" and e.k ~= "core" then Mobs.step(e, l, 2.5) e.t = math.min(e.t, 0) end
			dead = Mobs.dmg(e, n, p) or dead
		end
	end
	return sum, dead, at
end

-- улетели от станции, её обитатели больше не нужны
function Mobs.drop(stop)
	for i = #Mobs.list, 1, -1 do
		local e = Mobs.list[i]
		if e.stop == stop then e.dead = true e.m:Destroy() table.remove(Mobs.list, i) end
	end
	workspace:SetAttribute("Boss", nil)
end
function Mobs.clear()
	table.clear(Mobs.list)
	table.clear(bolts)
	folder:ClearAllChildren()
	graves:ClearAllChildren()
	workspace:SetAttribute("Boss", nil)
end

local wallP = RaycastParams.new()
wallP.FilterType, wallP.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.World, workspace.Terrain }
Mobs.walls = wallP
local function free(p, dir, len)
	local h = workspace:Raycast(p, dir * len, wallP)
	return not (h and h.Instance.CanCollide), h
end
local function feet(e) return e.pos - up * body[e.k].h end
-- шаг со скольжением вдоль стен; высота берётся с пола, поэтому работают и лестницы
function Mobs.step(e, dir, len)
	if e.coldT and os.clock() < e.coldT then len *= e.coldK end
	local p = feet(e) + up * 2.7
	local ok, h = free(p, dir, len + 2)
	if not ok then
		dir = (dir - h.Normal * dir:Dot(h.Normal)) * flat
		if dir.Magnitude < 0.1 then return end
		dir = dir.Unit
		if not free(p, dir, len + 2) then return end
	end
	local g = workspace:Raycast(p + dir * (len + 0.8), Vector3.new(0, -7, 0), wallP)
	if not g then return end
	g = workspace:Raycast(p + dir * len, Vector3.new(0, -7, 0), wallP) or g
	local y = g.Position.Y + body[e.k].h
	if y - e.pos.Y > 3 then return end
	e.pos = Vector3.new(e.pos.X + dir.X * len, y, e.pos.Z + dir.Z * len)
	return true
end
function Mobs.roll(e, p)
	local r = p and G.root(p)
	e.rollAt = os.clock() + rng:NextNumber(2.6, 4.2)
	local away = r and (e.pos - r.Position) * flat or e.root.CFrame.LookVector
	if away.Magnitude < 0.1 then return end
	local side = away.Unit:Cross(up) * (rng:NextNumber() < 0.5 and 1 or -1)
	e.rolling = { d = side, till = os.clock() + 0.6 }
	e.m:SetAttribute("Act", "roll")
	e.m:SetAttribute("ActT", workspace:GetServerTimeNow())
end
-- идём напрямую, а если мешает стена, спрашиваем навигацию
local function walk(e, to, len)
	local from = feet(e) + up * 2.7
	local v = (to - from) * flat
	if v.Magnitude < 0.6 then return false end
	local now = os.clock()
	local near = math.min(v.Magnitude, 26)
	if math.abs(to.Y - from.Y) < 5 and free(from, v.Unit, near) then
		e.way = nil
		if Mobs.step(e, v.Unit, math.min(len, v.Magnitude)) then return true end
	end
	if now > (e.pathAt or 0) and not e.asking then
		e.pathAt, e.asking = now + rng:NextNumber(0.8, 1.3), true
		task.spawn(function()
			local path = PFS:CreatePath({ AgentRadius = e.k == "queen" and 5 or 2.2, AgentHeight = 5.5, AgentCanJump = false, WaypointSpacing = 6 })
			local ok = pcall(path.ComputeAsync, path, feet(e) + up, to)
			e.asking = false
			if ok and path.Status == Enum.PathStatus.Success then
				e.way, e.wayI = {}, 2
				for _, w in path:GetWaypoints() do table.insert(e.way, w.Position) end
			end
		end)
	end
	if e.way then
		local w = e.way[e.wayI]
		while w and ((w - from) * flat).Magnitude < 2.2 do e.wayI += 1 w = e.way[e.wayI] end
		if w then return Mobs.step(e, ((w - from) * flat).Unit, len) end
		e.way = nil
	end
	return Mobs.step(e, v.Unit, len)
end

local function prey(e, r)
	local best, bd
	for _, plr in Players:GetPlayers() do
		local root = G.root(plr)
		if root and math.abs(root.Position.Y - e.pos.Y) < 24 and not (Mobs.hidden and Mobs.hidden(plr)) then
			local d = (root.Position - e.pos).Magnitude
			if d < (bd or r) then best, bd = plr, d end
		end
	end
	return best, bd
end

local function power(e, n) return n * (1 + 0.07 * (G.level or 0)) end
local function bolt(e, from, dir, spd)
	table.insert(bolts, { p = from, v = dir * spd, t = 3.2, e = e, dmg = power(e, e.c.bolt or e.c.dmg) })
	Fx:FireAllClients("bolt", from, dir * spd, e.c.col, 3.2, e.k)
	e.m:SetAttribute("ShotT", workspace:GetServerTimeNow())
end
local function lead(e, from, root, miss)
	local d = (root.Position - from).Magnitude
	local to = root.Position + root.AssemblyLinearVelocity * (d / e.c.shot) * 0.55
	return (to + rng:NextUnitVector() * miss * d / 40 - from).Unit
end
local function act(e, n)
	e.m:SetAttribute("Act", n)
	e.m:SetAttribute("ActT", workspace:GetServerTimeNow())
end
local function later(e, t, fn) task.delay(t, function() if not e.dead and e.m.Parent then fn() end end) end
local function smash(e, at, r, n)
	for _, plr in Players:GetPlayers() do
		local root = G.root(plr)
		if root and ((root.Position - at) * flat).Magnitude < r and math.abs(root.Position.Y - at.Y) < 12 then Mobs.hurtP(plr, power(e, n), at) end
	end
end
-- одновременно бьют только несколько врагов, остальные занимают места
local turns = {}
local function turn_(e, plr, kind, max, t)
	local k = turns[plr]
	if not k then k = {} turns[plr] = k end
	local n, now = 0, os.clock()
	for o, q in k do if q.t < now or o.dead then k[o] = nil elseif q.k == kind and o ~= e then n += 1 end end
	if n >= max + math.floor((G.level or 0) / 3) then return false end
	k[e] = { k = kind, t = now + t }
	return true
end
Players.PlayerRemoving:Connect(function(p) turns[p] = nil end)

-- выбор места: видит цель, сбоку или сзади от неё, не рядом со своими; cover наоборот ищет укрытие
local function spot(e, root, cover)
	local best, bs
	local floor = feet(e)
	for _ = 1, 11 do
		local a, d = rng:NextNumber(0, 6.283), (e.c.keep or 30) * rng:NextNumber(0.55, 1.15)
		local c = cover and floor or root.Position
		if cover then d = rng:NextNumber(8, 30) end
		local q = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local g = workspace:Raycast(Vector3.new(q.X, floor.Y + 5, q.Z), Vector3.new(0, -14, 0), wallP)
		if g and g.Normal.Y > 0.8 then
			local h = g.Position + up * 2.8
			local v = root.Position - h
			local see = free(h, v.Unit, math.max(1, v.Magnitude - 2))
			local s = (see ~= (cover == true)) and 10 or 0
			s -= (g.Position - floor).Magnitude * 0.07
			s -= root.CFrame.LookVector:Dot(-v.Unit) * 2.6
			for _, o in Mobs.list do if o ~= e and not o.fly and (o.pos - h).Magnitude < 8 then s -= 4 end end
			-- низкая баррикада перед собой это удача
			if not cover and workspace:Raycast(g.Position + up * 1.2, (v * flat).Unit * 5, wallP) then s += 3.5 end
			if s > (bs or -1e9) then best, bs = g.Position, s end
		end
	end
	return best
end
local function move(e, root, dt, fast)
	local now = os.clock()
	if not e.spot or now > (e.spotT or 0) or ((e.spot - e.pos) * flat).Magnitude < 1.5 and now > (e.stay or 0) then
		local weak = e.man and e.hp < e.max * 0.35 and not e.hid
		if weak then e.hid = true end
		e.spot = spot(e, root, weak) or feet(e)
		e.spotT = now + rng:NextNumber(3.5, 6)
		e.stay = now + rng:NextNumber(1.6, 3.4) + (weak and 1.5 or 0)
	end
	return walk(e, e.spot + up * 2.7, e.c.speed * dt * (fast or 1))
end

local think = {}
function think.core() end
local function chase(e, root, d, dt)
	local v = (root.Position - e.pos) * flat
	if v.Magnitude > (e.c.reach or 16) * 0.62 or math.abs(root.Position.Y - e.pos.Y) > 6 then
		local push = Vector3.zero
		for _, o in Mobs.list do
			if o ~= e and not o.fly and (o.pos - e.pos).Magnitude < 6 then push += (e.pos - o.pos) * flat end
		end
		return walk(e, root.Position + push * 1.4, e.c.speed * dt)
	end
end
local function melee(wind)
	return function(e, plr, root, d, dt)
		local go = e.t > -0.25 and chase(e, root, d, dt)
		if d < e.c.reach and e.t > e.c.cd then
			e.t = -wind
			act(e, rng:NextInteger(1, 2))
			later(e, wind, function()
				local r = G.root(plr)
				if r and (r.Position - e.pos).Magnitude < e.c.reach * 1.2 then
					Mobs.hurtP(plr, power(e, e.c.dmg), e.pos)
					Fx:FireAllClients("bite", r.Position)
				end
			end)
		end
		return go
	end
end
-- стая: двое кусают, остальные обходят сбоку и ждут очереди
local bite = melee(0.3)
function think.crawler(e, plr, root, d, dt)
	if d < 26 and not turn_(e, plr, "bite", 3, 1.4) then
		e.ang = (e.ang or math.atan2(e.pos.Z - root.Position.Z, e.pos.X - root.Position.X)) + dt * 0.9 * e.side
		return walk(e, root.Position + Vector3.new(math.cos(e.ang), 0, math.sin(e.ang)) * 17, e.c.speed * dt)
	end
	return bite(e, plr, root, d, dt)
end
local function hitNear(e, plr, n, reach)
	local r = G.root(plr)
	if r and (r.Position - e.pos).Magnitude < reach and e.root.CFrame.LookVector:Dot(((r.Position - e.pos) * flat + e.root.CFrame.LookVector * 0.1).Unit) > 0.1 then
		Mobs.hurtP(plr, power(e, n), e.pos)
		Fx:FireAllClients("bite", r.Position)
	end
end
-- мечник: кружит, выбирает момент, рывком сближается и бьёт серией
function think.raider(e, plr, root, d, dt)
	if e.t < 0 then
		if e.lunge and os.clock() < e.lunge then
			local v = (root.Position - e.pos) * flat
			if v.Magnitude > 4 then Mobs.step(e, v.Unit, e.c.speed * 2.3 * dt) end
			return true
		end
		return false
	end
	if d > 24 then return chase(e, root, d, dt) end
	if e.t > e.c.cd and turn_(e, plr, "cut", 2, 1.7) then
		e.lunge = os.clock() + 0.3
		e.t = -1
		for i, w in { 0.22, 0.6 } do
			later(e, w, function() act(e, i) end)
			later(e, w + 0.18, function() hitNear(e, plr, e.c.dmg, e.c.reach * 1.25) end)
		end
		return true
	end
	e.ang = (e.ang or math.atan2(e.pos.Z - root.Position.Z, e.pos.X - root.Position.X)) + dt * 0.8 * e.side
	if rng:NextNumber() < dt * 0.4 then e.side *= -1 end
	return walk(e, root.Position + Vector3.new(math.cos(e.ang), 0, math.sin(e.ang)) * 13, e.c.speed * 0.75 * dt)
end
local maul = melee(0.5)
function think.queen(e, plr, root, d, dt)
	if os.clock() > (e.brood or 0) then
		-- первый выводок не сразу, дальше раз в 9 секунд
		if e.brood and #Mobs.list < 14 then
			act(e, 1)
			Fx:FireAllClients("roar", e.pos)
			for i = 1, G.count() + 1 do
				local h = workspace:Raycast(e.pos + Vector3.new(math.cos(i * 2.2) * 9, 0, math.sin(i * 2.2) * 9), Vector3.new(0, -16, 0), wallP)
				if h then Mobs.add("crawler", h.Position, e.stop) end
			end
		end
		e.brood = os.clock() + 9
	end
	return maul(e, plr, root, d, dt)
end
function think.brute(e, plr, root, d, dt)
	local go = e.t > -0.4 and chase(e, root, d, dt)
	if d < e.c.reach and e.t > e.c.cd then
		e.t = -0.75
		act(e, 1)
		local at = e.pos + e.root.CFrame.LookVector * 5
		Fx:FireAllClients("warn", at - up * body.brute.h, 10, 0.75)
		later(e, 0.75, function()
			smash(e, at, 10, e.c.dmg)
			Fx:FireAllClients("slam", at - up * body.brute.h, 10)
		end)
	end
	return go
end
function think.bomber(e, plr, root, d, dt)
	if e.fuse then
		if os.clock() > e.fuse then
			smash(e, e.pos, e.c.boom, e.c.dmg)
			Mobs.dmg(e, 1e9)
		end
		return
	end
	if d < e.c.reach then
		e.fuse = os.clock() + 0.7
		act(e, 1)
		Fx:FireAllClients("warn", e.pos - up * body.bomber.h, e.c.boom, 0.7)
		return
	end
	-- бежит зигзагом, чтобы в него было трудно попасть
	local v = (root.Position - e.pos) * flat
	local side = v.Magnitude > 12 and v.Unit:Cross(up) * math.sin(os.clock() * 4 + e.side) * 9 or Vector3.zero
	return walk(e, root.Position + side, e.c.speed * dt)
end
local function sees(e, root, d) return free(e.pos + up, (root.Position - e.pos - up).Unit, math.max(1, d - 2)) end
local function ranged(e, plr, root, d, dt)
	local go = e.t > -0.5 and move(e, root, dt)
	if e.t > e.c.cd and sees(e, root, d) and turn_(e, plr, "shot", 2, 0.9) then
		e.t = -0.2
		if e.k == "spitter" then act(e, 1) end
		for i = 1, e.c.burst or 1 do
			later(e, 0.25 + i * 0.13, function()
				local r = G.root(plr)
				if not r then return end
				local from = e.pos + up * (e.k == "spitter" and 1.6 or 1.3) + e.root.CFrame.LookVector * 2.6
				bolt(e, from, lead(e, from, r, 2.6), e.c.shot)
			end)
		end
	end
	return go
end
think.spitter, think.gunner, think.bot = ranged, ranged, ranged
-- рысь: крадётся по дуге и прыгает
function think.lynx(e, plr, root, d, dt)
	if e.t < 0 then
		if e.lunge and os.clock() < e.lunge then
			local v = (root.Position - e.pos) * flat
			if v.Magnitude > 4 then Mobs.step(e, v.Unit, e.c.speed * 2.6 * dt) end
			return true
		end
		return false
	end
	if d < 34 and e.t > e.c.cd and turn_(e, plr, "leap", 2, 1.3) then
		act(e, "leap")
		e.t = -1.1
		later(e, 0.28, function() e.lunge = os.clock() + 0.42 end)
		later(e, 0.62, function() hitNear(e, plr, e.c.dmg, e.c.reach * 1.3) end)
		return false
	end
	if d > 30 then return chase(e, root, d, dt) end
	e.ang = (e.ang or math.atan2(e.pos.Z - root.Position.Z, e.pos.X - root.Position.X)) + dt * 1.1 * e.side
	return walk(e, root.Position + Vector3.new(math.cos(e.ang), 0, math.sin(e.ang)) * 20, e.c.speed * 0.7 * dt)
end
-- бастион: очередь, залп ракет по площади, вблизи топот
function think.bastion(e, plr, root, d, dt)
	local go = e.t > 0 and d > 26 and chase(e, root, d, dt)
	if e.t < e.c.cd * (e.hp < e.max * 0.4 and 0.6 or 1) then return go end
	e.n = (e.n or 0) + 1
	if d < 17 then
		e.t = -0.9
		act(e, 1)
		local at = e.pos - up * body.bastion.h
		Fx:FireAllClients("warn", at, 15, 0.8)
		later(e, 0.8, function() smash(e, at + up * 3, 15, e.c.dmg) Fx:FireAllClients("slam", at, 15) end)
	elseif e.n % 3 == 0 then
		e.t = -1.6
		act(e, 3)
		for i = 0, 4 do
			later(e, 0.4 + i * 0.22, function()
				local r = G.root(plr)
				if not r then return end
				local g = workspace:Raycast(r.Position + Vector3.new(rng:NextNumber(-7, 7), 0, rng:NextNumber(-7, 7)), Vector3.new(0, -12, 0), wallP)
				local to = g and g.Position or r.Position
				Fx:FireAllClients("rocket", e.pos + up * 5, to, 1)
				Fx:FireAllClients("warn", to, 9, 1)
				task.delay(1, function() Fx:FireAllClients("boom", to, 9) if e.m then smash(e, to + up * 2, 9, e.c.dmg * 0.8) end end)
			end)
		end
	else
		e.t = -1.5
		act(e, 2)
		for i = 0, 13 do
			later(e, 0.5 + i * 0.075, function()
				local r = G.root(plr)
				if not r then return end
				local from = e.pos + up * 1.5 + e.root.CFrame.LookVector * 4 + e.root.CFrame.RightVector * (i % 2 == 0 and 3 or -3)
				bolt(e, from, lead(e, from, r, 3), e.c.shot)
			end)
		end
	end
	return go
end
-- осада: пока рядом нет игроков, враг идёт ломать то, что они защищают
local function siege(e, dt)
	local at = Mobs.target.Position
	local v = (at - e.pos) * flat
	local far = (e.c.keep and 34 or 9) + (e.big and 4 or 0)
	if v.Magnitude > far then return walk(e, at + up * 2.7, e.c.speed * dt) end
	if e.t > (e.c.cd or 1.5) then
		e.t = 0
		act(e, 1)
		if e.c.keep then bolt(e, e.pos + up * 1.4, (at + up * 4 - e.pos).Unit, e.c.shot or 80) end
		Mobs.onTarget(power(e, e.c.dmg) * (e.c.burst or 1) * 0.5)
		if e.k == "bomber" then Mobs.dmg(e, 1e9) end
	end
end
function think.shield(e, plr, root, d, dt)
	local go = d > 14 and chase(e, root, d, dt)
	if e.t > e.c.cd and d < 60 and sees(e, root, d) then
		e.t = -0.2
		for i = 1, e.c.burst do
			later(e, i * 0.2, function()
				local r = G.root(plr)
				if not r then return end
				local from = e.pos + up * 1.3 + e.root.CFrame.LookVector * 3
				bolt(e, from, lead(e, from, r, 2), e.c.shot)
			end)
		end
	end
	return go
end
-- снайпер: красный луч секунду ведёт цель, потом выстрел туда, где она была
function think.sniper(e, plr, root, d, dt)
	if e.aim then return false end
	local go = move(e, root, dt)
	if e.t > e.c.cd and sees(e, root, d) then
		e.t = -1.2
		e.aim = true
		Fx:FireAllClients("laser", e.m, plr, 1.15)
		local at
		later(e, 0.95, function() local r = G.root(plr) at = r and r.Position end)
		task.delay(1.2, function()
			e.aim = nil
			if e.dead or not at then return end
			local from = e.pos + up * 1.4
			local dir = (at - from).Unit
			local ok, h = free(from, dir, 200)
			local to = ok and from + dir * 200 or h.Position
			if Mobs.block and Mobs.block(from, to, power(e, e.c.dmg)) then return end
			Fx:FireAllClients("beam", from + dir * 3, to)
			e.m:SetAttribute("ShotT", workspace:GetServerTimeNow())
			local r = G.root(plr)
			if r then
				local k = math.clamp((r.Position - from):Dot(dir), 0, (to - from).Magnitude)
				if (from + dir * k - r.Position).Magnitude < 2.3 then Mobs.hurtP(plr, power(e, e.c.dmg), e.pos, e) end
			end
		end)
	end
	return go
end
function think.grenadier(e, plr, root, d, dt)
	local go = e.t > -0.6 and move(e, root, dt)
	if e.t > e.c.cd and d < 75 then
		e.t = -0.6
		act(e, "throw")
		later(e, 0.45, function()
			local r = G.root(plr)
			if not r then return end
			local g = workspace:Raycast(r.Position + r.AssemblyLinearVelocity * flat * 0.5, Vector3.new(0, -12, 0), wallP)
			local to = g and g.Position or r.Position
			local t = 0.7 + d / 90
			Fx:FireAllClients("nade", e.pos + up * 2, to, t)
			Fx:FireAllClients("warn", to, e.c.boom, t)
			task.delay(t, function()
				if not e.m then return end
				Fx:FireAllClients("boom", to, e.c.boom)
				smash(e, to + up * 2, e.c.boom, e.c.dmg)
			end)
		end)
	end
	return go
end
function think.captain(e, plr, root, d, dt)
	local f = e.hp / e.max
	if (e.stage or 0) < (f < 0.33 and 2 or f < 0.66 and 1 or 0) then
		e.stage = (e.stage or 0) + 1
		e.t = -1.2
		act(e, "cast")
		Fx:FireAllClients("roar", e.pos)
		G.say("Капитан зовёт абордажную команду!")
		for i = 1, math.max(2, math.floor(3 * G.crew.count + 0.5)) do
			local a = i * 2
			local h = workspace:Raycast(e.pos + Vector3.new(math.cos(a) * 15, 4, math.sin(a) * 15), Vector3.new(0, -14, 0), wallP)
			if h then later(e, 0.6, function() Mobs.add(({ "raider", "gunner", "grenadier" })[i % 3 + 1], h.Position, e.stop) end) end
		end
		return false
	end
	if e.t < 0 then
		if e.lunge and os.clock() < e.lunge then
			local v = (root.Position - e.pos) * flat
			if v.Magnitude > 5 then Mobs.step(e, v.Unit, e.c.speed * 2.4 * dt) end
		end
		return true
	end
	if e.t > e.c.cd then
		e.n = (e.n or 0) + 1
		if e.n % 3 == 0 or d > 40 then
			-- веер выстрелов
			e.t = -0.9
			act(e, "cast")
			for k = 0, 1 do
				later(e, 0.35 + k * 0.35, function()
					local r = G.root(plr)
					if not r then return end
					local from = e.pos + up * 1.8 + e.root.CFrame.LookVector * 3.5
					for i = -3, 3 do bolt(e, from, CFrame.Angles(0, math.rad(i * 8 + k * 4), 0) * (r.Position - from).Unit, e.c.shot * 0.7) end
				end)
			end
		else
			e.lunge = os.clock() + 0.42
			e.t = -1.35
			for i, w in { 0.32, 0.66, 1.0 } do
				later(e, w, function() act(e, i) end)
				later(e, w + (i == 3 and 0.32 or 0.18), function() hitNear(e, plr, i == 3 and e.c.dmg * 1.5 or e.c.dmg, e.c.reach * 1.35) end)
			end
		end
		return true
	end
	return d > 9 and chase(e, root, d, dt)
end
function think.sentry(e, plr, root, d)
	local from = e.pos + up * 3
	local dir = (root.Position - from).Unit
	if e.t > e.c.cd and free(from, dir, d - 2) then
		e.t = -0.4
		act(e, 1)
		for i = 1, e.c.burst do
			later(e, 0.4 + i * 0.1, function()
				local r = G.root(plr)
				if r then bolt(e, from + dir * 2.5, lead(e, from, r, 2.2), e.c.shot) end
			end)
		end
	end
end
function think.boss(e, plr, root, d, dt)
	local f = e.hp / e.max
	local go = e.t > 0 and d > 15 and chase(e, root, d, dt)
	if (e.stage or 0) < (f < 0.33 and 2 or f < 0.66 and 1 or 0) then
		e.stage = (e.stage or 0) + 1
		e.t = -1.4
		act(e, 3)
		Fx:FireAllClients("roar", e.pos)
		G.say("Хранитель зовёт стаю!")
		for i = 1, math.max(2, math.floor(4 * G.crew.count + 0.5)) do
			local a = i * 1.5
			local p = e.pos + Vector3.new(math.cos(a) * 24, 0, math.sin(a) * 24)
			local h = workspace:Raycast(p, Vector3.new(0, -30, 0), wallP)
			if h then later(e, 0.8, function() Mobs.add(i % 2 == 0 and "bomber" or "crawler", h.Position, e.stop) end) end
		end
		return go
	end
	if e.t < e.c.cd * (f < 0.4 and 0.65 or 1) then return go end
	e.n = (e.n or 0) + 1
	if d < e.c.reach + 6 and e.n % 3 ~= 0 then
		e.t = -1
		act(e, 1)
		local at = e.pos + e.root.CFrame.LookVector * 9 - up * body.boss.h
		Fx:FireAllClients("warn", at, 21, 1)
		later(e, 1, function()
			smash(e, at + up * 3, 21, e.c.dmg)
			Fx:FireAllClients("slam", at, 21)
		end)
	else
		e.t = -1.6
		act(e, 2)
		for i = 0, 11 do
			later(e, 0.6 + i * 0.08, function()
				local r = G.root(plr)
				if not r then return end
				local from = e.pos + up * 3 + e.root.CFrame.LookVector * 6
				local dir = CFrame.Angles(0, math.rad((i % 6 - 2.5) * 9), 0) * (r.Position - from).Unit
				bolt(e, from, dir, e.c.shot)
			end)
		end
	end
	return go
end

local function shipShot(e, from)
	local miss = rng:NextNumber() < 0.35
	local to = ship:GetPivot() * Vector3.new(rng:NextNumber(-10, 10), miss and 26 or 6, rng:NextNumber(-18, 18))
	Fx:FireAllClients("shot", from, to, Color3.fromRGB(255, 70, 60), true)
	if not miss then Mobs.onShip(e.c.dmg, e.c.hole) end
end
local space = {}
function space.drone(e, sp, sv, dt)
	e.ang = (e.ang or rng:NextNumber(0, 6.28)) + dt * 0.55
	e.ap.Position = sp + Vector3.new(math.cos(e.ang) * e.c.orbit, 14 + math.sin(e.ang * 2.3) * 22, math.sin(e.ang) * e.c.orbit) + sv * 0.25
	e.ao.CFrame = CFrame.lookAt(e.root.Position, sp).Rotation
	if e.t > e.c.cd and (e.root.Position - sp).Magnitude < 150 then
		e.t = rng:NextNumber(0, 0.8)
		shipShot(e, e.root.Position)
	end
end
-- истребитель заходит в лоб, проносится мимо и разворачивается
function space.fighter(e, sp, sv, dt)
	local p = e.root.Position
	if not e.to or (p - sp - e.to).Magnitude < 40 or os.clock() > e.till then
		e.run2 = not e.run2
		local u = rng:NextUnitVector() * Vector3.new(1, 0.35, 1)
		e.to = e.run2 and u.Unit * 24 + up * 22 or u.Unit * rng:NextNumber(190, 260) + up * 25
		e.till = os.clock() + 7
	end
	e.vel = (e.vel or Vector3.zero):Lerp((sp + e.to - p).Unit * 95 + sv, math.min(1, dt * 1.7))
	e.ap.Position = p + e.vel * 0.22
	local v = e.vel - sv
	if v.Magnitude > 5 then e.ao.CFrame = CFrame.lookAt(Vector3.zero, v) * CFrame.Angles(0, 0, math.clamp(v.Unit:Cross(up):Dot((sp + e.to - p).Unit) * -1.2, -1, 1)) end
	local d = sp - p
	if e.run2 and e.t > e.c.cd and d.Magnitude < 170 and v.Magnitude > 1 and v.Unit:Dot(d.Unit) > 0.75 then
		e.t = 0
		shipShot(e, p)
	end
end
function space.mine(e, sp)
	local d = sp - e.root.Position
	e.ap.Position = e.home + up * math.sin(e.t) * 3
	if d.Magnitude < 130 and d.Magnitude > 1 then e.home += d.Unit * 0.14 end
	if d.Magnitude < 34 then
		Mobs.onShip(e.c.dmg, e.c.hole)
		Mobs.dmg(e, 1e9)
	end
end
function space.frigate(e, sp, sv, dt)
	e.ang = (e.ang or 0) + dt * 0.09
	local off = Vector3.new(math.cos(e.ang) * 190, 34 + math.sin(e.ang * 3) * 14, math.sin(e.ang) * 190)
	e.vel = (e.vel or e.root.Position):Lerp(sp + off + sv * 0.6, math.min(1, dt * 0.8))
	e.ap.Position = e.vel
	local tan = Vector3.new(-math.sin(e.ang), 0, math.cos(e.ang))
	e.ao.CFrame = CFrame.lookAt(Vector3.zero, tan)
	if e.t > e.c.cd and (e.root.Position - sp).Magnitude < 330 then
		e.t = rng:NextNumber(0, 0.5)
		for i = 1, 3 do later(e, i * 0.14, function() shipShot(e, e.root.Position + tan * rng:NextNumber(-55, 55) + up * 8) end) end
	end
	if (e.spawnAt or 0) == 0 then e.spawnAt = os.clock() + 14 end
	if os.clock() > e.spawnAt and Mobs.left(0) < 4 then
		e.spawnAt = os.clock() + 20
		Mobs.add("fighter", e.root.Position + up * 30, 0)
	end
end

function Mobs.mines(from, to, n)
	local d = to - from
	for i = 1, n do
		local p = from + d * (0.3 + 0.45 * i / n) + rng:NextUnitVector() * Vector3.new(1, 0.35, 1) * rng:NextNumber(20, 85)
		if not workspace:GetPartBoundsInRadius(p, 24)[1] then Mobs.add("mine", p, -1) end
	end
end
function Mobs.space(k, n)
	for _ = 1, n do
		local v = rng:NextUnitVector() * flat
		Mobs.add(k, ship:GetPivot().Position + (v.Magnitude > 0.1 and v.Unit or Vector3.xAxis) * (k == "frigate" and 460 or 300) + up * rng:NextNumber(20, 90), 0)
	end
end

RunService.Heartbeat:Connect(function(dt)
	local sp, sv = ship:GetPivot().Position, ship.Core.AssemblyLinearVelocity
	local few = {}
	for _, e in Mobs.list do few[e.stop] = (few[e.stop] or 0) + 1 end
	for _, e in table.clone(Mobs.list) do
		if e.dead then continue end
		e.t += dt
		if e.fly then space[e.k](e, sp, sv, dt) continue end
		-- когда осталась пара врагов, они сами идут искать игрока
		local plr, d = prey(e, e.stop > 0 and few[e.stop] < 4 and e.c.speed and 260 or os.clock() < (e.wake or 0) and 190 or e.c.see)
		local root = plr and G.root(plr)
		local go = false
		if Mobs.target and e.stop == Mobs.targetStop and e.c.speed and (not root or d > 42 and os.clock() > (e.wake or 0)) then
			local v = (Mobs.target.Position - e.pos) * flat
			if v.Magnitude > 0.5 then e.ao.CFrame = CFrame.lookAt(Vector3.zero, v) end
			siege(e, dt)
			if e.dead then continue end
		elseif root then
			local q = e.rolling
			if q and os.clock() < q.till then Mobs.step(e, q.d, 19 * dt) go = true else
				e.rolling = nil
				-- ошибка в одном враге не должна останавливать остальных
				local ok, r_ = pcall(think[e.k], e, plr, root, d, dt)
				if ok then go = r_ elseif not e.bad then e.bad = true warn(e.k, r_) end
			end
			if e.dead then continue end
			local v = (root.Position - e.pos) * flat
			if v.Magnitude > 0.5 and e.k ~= "core" then e.ao.CFrame = CFrame.lookAt(Vector3.zero, v) end
			if e.man then e.m:SetAttribute("Aim", math.asin(math.clamp((root.Position - e.pos).Unit.Y, -0.9, 0.9))) end
		elseif e.c.speed then
			local v = (e.home - e.pos) * flat
			-- пока никого нет, патрулируют вокруг своего места
			if not e.beat or os.clock() > e.beatT then
				e.beat, e.beatT = Vector3.new(rng:NextNumber(-9, 9), 0, rng:NextNumber(-9, 9)), os.clock() + rng:NextNumber(3, 7)
			end
			v += e.beat
			if v.Magnitude > 2 then
				Mobs.step(e, v.Unit, e.c.speed * 0.4 * dt)
				e.ao.CFrame = CFrame.lookAt(Vector3.zero, v)
				go = true
			end
		end
		e.ap.Position = e.pos
	end
	for i = #bolts, 1, -1 do
		local b = bolts[i]
		local st = b.v * dt
		b.t -= dt
		local gone = b.t <= 0 or not free(b.p, st.Unit, st.Magnitude) or Mobs.block and Mobs.block(b.p, b.p + st, b.dmg)
		if not gone then
			for _, plr in Players:GetPlayers() do
				local root = G.root(plr)
				if root then
					local k = math.clamp((root.Position - b.p):Dot(st) / st:Dot(st), 0, 1)
					if (b.p + st * k - root.Position).Magnitude < 2.7 then
						Mobs.hurtP(plr, b.dmg, b.e.pos, b.e)
						gone = true
						break
					end
				end
			end
		end
		b.p += st
		if gone then table.remove(bolts, i) end
	end
end)

return Mobs
