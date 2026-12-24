local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local Zones = require(RS.Zones)
local G = require(script.Parent.G)
local Data = require(script.Parent.Data)
local Mobs = require(script.Parent.Mobs)
local Net = RS.Net

local ship, world = workspace.Ship, workspace.World
local core, helm, gunner, door = ship.Core, ship.Helm, ship.Gunner, ship.Door
local move, turn = core.Move, core.Turn
local start = ship:GetPivot()
local shut = door.Slide.C0
local rng = Random.new()
local LAST = 7
local SHOP, SIDE = { [4] = true, [10] = true }, 12

local live = Instance.new("Folder")
live.Name = "Live"
live.Parent = workspace
local Gear = require(script.Parent.Gear)
local Loot = require(script.Parent.Loot)
local Fix = require(script.Parent.Fix)
local Stations = require(script.Parent.Stations)
Fix.live = live
local Bays = require(script.Parent.Bays)
Players.RespawnTime = 4

local docks, keys, crystals, vault, sockets, lootAt, mobAt = {}, {}, {}, {}, {}, {}, {}
for _, x in world.Temple:GetDescendants() do
	if x.Name == "Vault" and x:IsA("BasePart") then vault[x] = x.CFrame elseif x.Name == "Socket" then sockets[x:GetAttribute("N")] = x end
end
local open = world.Temple.Panel.Open
local chest = world.Temple.Treasure
local lid, lidCF = chest.chest_lid, chest.chest_lid.CFrame
local loot = chest.PrimaryPart.Loot
local home = world.Hangar.Home

local dolls = Instance.new("Folder")
dolls.Name, dolls.Parent = "Dolls", workspace
local function doll(name, look, cf, gun, col)
	local m = RS.Models.Pirate:Clone()
	m.Name = name
	local h = m.Humanoid
	h.EvaluateStateMachine, h.DisplayDistanceType, h.HealthDisplayType = false, Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	m:PivotTo(cf * CFrame.new(0, h.HipHeight + m.PrimaryPart.Size.Y / 2, 0))
	m.PrimaryPart.Anchored = true
	m.Parent = dolls
	Gear.dress(m, look)
	if gun then Gear.hold(m, gun, col) end
	return m
end
G.doll = doll
for _, x in world.Hangar:GetDescendants() do
	if x.Name == "Pedestal" then
		local id = x:GetAttribute("Id")
		local c = Cfg.classes[id]
		doll(id, id, CFrame.new(x.Position) * CFrame.Angles(0, math.rad(x:GetAttribute("Yaw") or 90), 0), c.main)
		x.Class.ObjectText = c.name
	elseif x.Name == "Npc" then
		local y = math.rad(x:GetAttribute("Yaw"))
		doll("Npc", x:GetAttribute("Look"), CFrame.new(x.Position) * CFrame.Angles(0, y, 0)):SetAttribute("Idle", x:GetAttribute("Clip"))
	end
end
local traders = {}
local vendor = { hat = "mech", kit = "engineer", suit = Color3.fromRGB(86, 60, 120), trim = Color3.fromRGB(255, 200, 90), blade = Color3.fromRGB(255, 220, 120) }
for n, m in { [4] = world.Lighthouse, [10] = world.Market } do
	local at = m.Trader.Position
	local t = doll("Trader", n == 4 and vendor or "ghost", CFrame.lookAt(at, at - Vector3.xAxis))
	t:SetAttribute("Idle", "talk")
	traders[n] = { m = t, at = t:GetPivot() }
	local q = Instance.new("ProximityPrompt")
	q.Name, q.ActionText, q.ObjectText, q.MaxActivationDistance, q.RequiresLineOfSight, q.Style, q.Parent = "Trade", "Торговать", n == 4 and "Хозяин маяка" or "Скупщик", 15, false, Enum.ProximityPromptStyle.Custom, m.Trader
	q.Triggered:Connect(function(p) Net.Fx:FireClient(p, "trade", n) end)
end
local gang = {}
for _, x in world.Hangar:FindFirstChild("Gangway") and world.Hangar.Gangway:GetChildren() or {} do gang[x] = x.CFrame end
local function gangway(on)
	for x, cf in gang do TweenService:Create(x, TweenInfo.new(on and 0.1 or 1), { CFrame = on and cf or cf + Vector3.new(21, 0, 0) }):Play() end
end

local near, spd, vy, boost = 0, 0, 0, 1
local bounce, sealT
local fly = { s = 0, l = 0, t = 0, b = false }
local goal, stage, stageT, crashT, t0, legFrom, kills, autoT
local spawned, done, deals, chosen, carry = {}, {}, {}, {}, {}
local runId = 0

local function get(k) return ship:GetAttribute(k) end
local function set(k, v) ship:SetAttribute(k, v) end
local function setMode(m) G.mode = m set("Mode", m) end
local msgId = 0
local function say(s)
	msgId += 1
	set("Msg", s)
	set("MsgId", msgId)
end
G.say = say
local function tw(o, t, p) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), p):Play() end
local fx = Net.Fx
local rootOf, close = G.root, G.close

local dockQ = Instance.new("ProximityPrompt")
dockQ.Name, dockQ.KeyboardKeyCode, dockQ.GamepadKeyCode, dockQ.HoldDuration = "DockQ", Enum.KeyCode.F, Enum.KeyCode.ButtonB, 0.25
dockQ.MaxActivationDistance, dockQ.RequiresLineOfSight, dockQ.Enabled = 9, false, false
dockQ.Style = Enum.ProximityPromptStyle.Custom
dockQ.Parent = helm

local function slideDoor(on)
	tw(door.Slide, 0.9, { C0 = on and shut * CFrame.new(0, 0, -8) or shut })
	ship.Lamp.Color = on and Color3.fromRGB(90, 255, 140) or Color3.fromRGB(255, 60, 50)
	fx:FireAllClients("door", door.Position)
end
local Jobs = require(script.Parent.Jobs)
local cellsN, saved, warp, event, lastShield, sideWon = 0, false, nil, nil, 0, false
local function pay(n, p)
	set("Credits", get("Credits") + math.floor(n * (p and G.class(p).loot or 1)))
end
G.pay = pay
-- маршрут в одну сторону: цель всегда следующая, тёмный сектор только если его выбрали
local function nextStop()
	for _, n in Cfg.order do if not done[n] and (n ~= SIDE or chosen[n]) then return n end end
end
local function autoGoal() local n = nextStop() if n then set("Goal", n) end end
local function fork()
	for i, n in Cfg.order do
		if not done[n] then
			if n == SIDE and not chosen[n] then set("Fork", n) return end
			break
		end
	end
	set("Fork", nil)
end
local lampOn, lampOff = Color3.fromRGB(90, 240, 255), Color3.fromRGB(40, 46, 60)
local function cellLamps()
	for i = 1, 6 do
		local l = ship:FindFirstChild("CellLamp" .. i)
		if l then l.Color, l.Material = i <= cellsN and lampOn or lampOff, i <= cellsN and Enum.Material.Neon or Enum.Material.Metal end
	end
end
local function finishStop(n)
	if done[n] then return end
	done[n] = true
	local list = {}
	for k in done do table.insert(list, k) end
	set("Done", table.concat(list, ","))
	autoGoal()
	fork()
	if SHOP[n] or n == SIDE then return end
	G.level = (G.level or 0) + 1
	cellsN += 1
	for _, p in Players:GetPlayers() do Data.step(p, 4, "Первый заряд") end
	set("Cells", cellsN)
	cellLamps()
end

-- раскраска: корпус из модели подкрашивается цветом скина
local paint = {}
for _, p in ship:GetDescendants() do if p:IsA("BasePart") and p:GetAttribute("Tint") then paint[p] = p:GetAttribute("Tint") end end
local head = ship.Turret
head.Transparency = 1
local function tint(c, k)
	local m = math.max(c.R, c.G, c.B, 0.01)
	return Color3.new(1, 1, 1):Lerp(Color3.new(c.R / m, c.G / m, c.B / m), k)
end
local function outfit(skin, gun)
	local s = Cfg.skins[skin]
	for p, r in paint do
		if r == "glow" then p.Color = s.glow
		elseif skin == "base" then p.Color = Color3.new(1, 1, 1)
		else p.Color = tint(s[r == "dark" and "mid" or r], r == "hull" and 0.85 or 0.6) end
	end
	for _, x in ship:GetDescendants() do if x.Name == "Flame" or x.Name == "Wake" then x.Color = ColorSequence.new(s.glow) end end
	set("Skin", skin)
	set("Gun", gun)
	G.gun = Cfg.shipGuns[gun]
	local old = ship:FindFirstChild("TopGun")
	if old then old:Destroy() end
	local m = RS.Models.ShipGuns:FindFirstChild(gun)
	if m then
		m = m:Clone()
		m.Name = "TopGun"
		m.Anchored, m.CanCollide, m.CanQuery, m.Massless = false, false, false, true
		local w = Instance.new("Weld")
		w.Name, w.Part0, w.Part1, w.C0, w.C1, w.Parent = "Aim", head, m, CFrame.new(0, 0.6, 0), CFrame.new(-m:GetAttribute("Off")), m
		m.CFrame = head.CFrame * w.C0 * w.C1:Inverse()
		m.Parent = ship
	end
end

-- случайная карта: какие станции попадутся, их порядок, планировка и задания
local spots, built, rocks = {}, {}, world.Rocks:GetChildren()
for _, m in { world.City, world.Lighthouse, world.Market } do
	local d = m:FindFirstChild("Dock", true)
	spots[d:GetAttribute("N")] = { m = m, at = m:GetPivot(), dock = d.Position }
end
local homeOf = {}
local function scan()
	for _, t in { docks, keys, crystals, lootAt, mobAt } do table.clear(t) end
	Jobs.clear()
	for _, m in world:GetChildren() do
		if m.Name == "Hangar" or m.Name == "Rocks" or m.Name == "Sky" then continue end
		local n
		for _, x in m:GetDescendants() do
			if not x:IsA("BasePart") then continue end
			if x.Name == "Dock" then n = x:GetAttribute("N") docks[n] = x
			elseif x.Name == "Key" then keys[x:GetAttribute("N")] = x
			elseif x.Name == "Crystal" then table.insert(crystals, x)
			elseif x.Name == "Loot" then table.insert(lootAt, x)
			elseif x.Name == "Mob" then table.insert(mobAt, x) end
			-- декор без столкновений не должен ловить лучи
			if not x.CanCollide then x.CanQuery = false end
		end
		if n then Jobs.scan(n, m) end
	end
end
local function roll()
	for _, m in built do m:Destroy() end
	table.clear(built)
	local easy, mid, shops = { 1, 2, 3, 5 }, { 6, 8 }, { 4, 10 }
	rng:Shuffle(easy) rng:Shuffle(mid) rng:Shuffle(shops)
	local o = { easy[1], easy[2], shops[1], easy[3], 11, SIDE, mid[1], shops[2], 9, LAST }
	-- колония и третья станция иногда меняются местами
	if rng:NextNumber() < 0.5 then o[4], o[5] = o[5], o[4] end
	for _, s in spots do s.m.Parent = nil end
	local jobs = {}
	for i, n in o do
		if n == LAST then continue end
		local at = Vector3.new(rng:NextNumber(-60, 120), rng:NextNumber(1190, 1310), -2400 * i + rng:NextNumber(-260, 260))
		local s = spots[n]
		if s then
			s.m.Parent = world
			local v = at - s.dock
			s.m:PivotTo(s.at + v)
			if traders[n] then traders[n].m:PivotTo(traders[n].at + v) end
		else
			local seed = rng:NextInteger(1, 1e6)
			local m
			if n == 11 then m = Stations.outpost(n, at, seed) elseif n == 9 then m = Stations.flagship(n, at, seed) else
				-- два одинаковых задания подряд скучны
				local list = Stations.themes[Cfg.stops[n].theme].jobs
				local pick = {}
				for _, j in list do if not jobs[j] then table.insert(pick, j) end end
				local job = #pick > 0 and pick[rng:NextInteger(1, #pick)] or list[1]
				jobs[job] = true
				m = Stations.build(n, at, seed, job)
			end
			m.Parent = world
			table.insert(built, m)
		end
		task.wait()
	end
	-- камни кучками по три, между станциями и сбоку от пути
	local c
	for i, r in rocks do
		if i % 3 == 1 then c = Vector3.new(rng:NextNumber() < 0.5 and rng:NextNumber(-720, -520) or rng:NextNumber(450, 640), rng:NextNumber(1120, 1400), -1200 - 2400 * (i // 3 % 10) + rng:NextNumber(-350, 350)) end
		r:PivotTo(CFrame.new(c + rng:NextUnitVector() * rng:NextNumber(30, 75)) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0))
	end
	scan()
	local s = table.concat(o, ",")
	Cfg:sync(s)
	ship:SetAttribute("Seed", rng:NextInteger(1, 1e6))
	ship:SetAttribute("Order", s)
end

local finish
Fix.warn = function(s) fx:FireAllClients("alarm") say(s) end
function G.patch()
	Fix.clear()
	set("Hull", math.min(get("HullMax"), get("Hull") + get("HullMax") * 0.25))
end

local function hurt(n, chance)
	if G.mode == "end" or G.mode == "hangar" or G.mode == "tow" then return end
	n *= G.crew.taken * Cfg.armorLv ^ get("Lv1") * (G.mod("armor") and 0.8 or 1)
	local sh = Fix.has("guns") and 0 or get("Sh") or 0
	if sh > 0 then
		lastShield = os.clock()
		set("Sh", math.max(0, sh - n))
		if sh >= n then return end
		n -= sh
	elseif G.mod("shield") then lastShield = os.clock() end
	set("Hull", math.max(0, get("Hull") - n))
	if rng:NextNumber() < chance then Fix.add() end
	if get("Hull") <= 0 then finish(false) end
end
Mobs.onShip = function(n, hole) if G.mode == "fly" or G.mode == "warp" then hurt(n, hole) end end

local function crew(fresh)
	G.crew = Cfg.crew[G.count()]
	local k = 1
	for _, p in Players:GetPlayers() do k = math.max(k, G.class(p).hull or 1) end
	local max = math.floor(G.crew.hull * k * (G.mod("armor") and 1.4 or 1))
	local was = get("HullMax") or max
	set("Hull", fresh and max or max * get("Hull") / was)
	set("HullMax", max)
end

Loot.apply = function()
	if get("Hull") then crew() end
	set("ShMax", G.mod("shield") and 80 or 0)
	set("Sh", math.min(get("Sh") or 0, get("ShMax")))
	-- поставленный модуль видно на корпусе
	for _, m in ship.Mods:GetChildren() do
		local on = G.mod(m.Name)
		for _, x in m:GetDescendants() do
			if x:IsA("BasePart") then x.Transparency = on and x:GetAttribute("T") or 1
			elseif x:IsA("ParticleEmitter") then x.Enabled = on end
		end
	end
end
local function place(n, wave)
	local at = {}
	for _, s in mobAt do if s:GetAttribute("Stop") == n and (s:GetAttribute("Wave") or 0) == wave then table.insert(at, s) end end
	table.sort(at, function(a, b) return a.Position.X < b.Position.X end)
	local lv = G.level or 0
	local solo = {}
	for i = #at, 1, -1 do
		local k = at[i]:GetAttribute("Kind") or "crawler"
		if k == "boss" or k == "brute" or k == "core" or k == "queen" or k == "captain" or k == "bastion" then
			local s = table.remove(at, i)
			if k ~= "brute" or lv >= 2 or n == LAST or wave > 0 then table.insert(solo, s) end
		end
	end
	local soft = n == LAST and 1 or math.min(1.1, 0.62 + lv * 0.12)
	local cnt = #at > 0 and math.max(1, math.floor(#at * G.crew.count * soft + 0.5)) or 0
	for i = 1, cnt do
		local s = at[(math.floor((i - 1) * #at / math.min(cnt, #at)) % #at) + 1]
		local off = i > #at and Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)) or Vector3.zero
		Mobs.add(s:GetAttribute("Kind") or "crawler", s.Position + off, n, docks[n].Position).wave = wave
	end

	for _, s in solo do Mobs.add(s:GetAttribute("Kind"), s.Position, n, docks[n].Position).wave = wave end
end

G.place = place
local function openVault()
	for p, cf in vault do tw(p, 3, { CFrame = cf + Vector3.new(0, 0, p:GetAttribute("Side") * 13.4) }) end
	fx:FireAllClients("rumble")
	loot.Enabled = true
	say("Хранитель повержен! Клад твой, открывай сундук")
end
Mobs.onDead = function(e, p)
	kills += 1
	pay((e.c.pay or 10) * 0.55, p)
	Loot.kill(e)
	if e.k == "mine" then return end
	if e.k == "boss" then
		openVault()
		for _, m in table.clone(Mobs.list) do if m.stop == LAST then task.delay(rng:NextNumber(0.2, 1.4), Mobs.dmg, m, 1e9) end end
		return
	end
	if e.k == "frigate" then say("Фрегат уничтожен! Путь открыт") if G.level and G.level > 2 then Loot.addMod("armor") end return end
	if e.stop > 0 then Jobs.dead(e) return end
	if e.stop == 0 and Mobs.left(0) == 0 then
		if event and event.k == "sos" and not event.done then
			event.done = true
			pay(150)
			say("Караван спасён! Они отдали тебе модуль")
			Loot.gift()
		else say("Чисто! Можно снова прыгать") end
	end
end

-- пушка корабля: стреляет и турель, и пилот вперёд по курсу
local tok = {}
function Gear.cannon(p, to, pilot)
	if G.mode ~= "fly" and G.mode ~= "docked" or Fix.has("guns") then return end
	local g = G.gun
	local cf = ship:GetPivot()
	local from = pilot and cf * Vector3.new(0, 1, -58) or head.Position
	local dir = to - from
	if dir.Magnitude < 1 then return end
	dir = dir.Unit
	if pilot and dir:Dot(cf.LookVector) < 0.4 then return end
	if G.mod("aim") then
		local best, bk
		for _, e in Mobs.list do
			local v = e.fly and e.root.Position - from
			if v and v.Magnitude < g.range then
				local k = v.Unit:Dot(dir)
				if k > (bk or 0.93) then best, bk = v.Unit, k end
			end
		end
		dir = best or dir
	end
	local now = os.clock()
	local s = tok[p] or { n = 2, t = now }
	tok[p] = s
	s.n = math.min(3, s.n + (now - s.t) / g.cd)
	s.t = now
	if s.n < 0.85 then return end
	s.n -= 1
	local dmg = g.dmg * (pilot and 0.75 or 1.1) * (1 + 0.35 * get("Lv3")) * (G.mod("wing") and 1.6 or 1) * (G.dmg or 1)
	local hit, e, len = Gear.ray(p, from, dir, g.range, g.near, true)
	local sum, dead = 0, false
	if g.boom then
		sum, dead = Mobs.blast(e, g.boom, dmg, p)
		task.delay((e - from).Magnitude / g.vis, function() fx:FireAllClients("boom", e, 16) end)
	elseif g.pierce then
		for _, m in table.clone(Mobs.list) do
			local v = m.root.Position - from
			local k = v:Dot(dir)
			if k > 0 and k < len and (v - dir * k).Magnitude < (m.k == "frigate" and 40 or 9) then sum += dmg dead = Mobs.dmg(m, dmg, p) or dead end
		end
		e = from + dir * len
	elseif hit then
		local ok
		ok, dead = Mobs.hit(hit.Instance, dmg, p)
		sum = ok and dmg or 0
	end
	set("GunDir", dir)
	for _, o in Players:GetPlayers() do if o ~= p then fx:FireClient(o, "cannon", from, e, get("Gun")) end end
	if sum > 0 then fx:FireClient(p, "dealt", e, sum, false, dead) end
end
Players.PlayerRemoving:Connect(function(p) tok[p] = nil if G.mode ~= "hangar" and #Players:GetPlayers() > 1 then task.defer(crew) end end)

local function price(i) return Cfg.prices[get("Lv" .. i) + 1] end
local function tags()
	for i = 1, 3 do
		local q, c = ship["Up" .. i].Buy, price(i)
		q.ActionText = c and "Улучшить: " .. c .. " гаек" or "Максимум"
	end
end
for i = 1, 3 do
	ship["Up" .. i].Buy.Triggered:Connect(function(plr)
		local c = price(i)
		if G.mode == "hangar" or not c or not close(plr, ship["Up" .. i].Position, 13) then return end
		if get("Credits") < c then say("Не хватает гаек: нужно " .. c) return end
		set("Credits", get("Credits") - c)
		set("Lv" .. i, get("Lv" .. i) + 1)
		tags()
		fx:FireAllClients("coin", ship["Up" .. i].Position)
	end)
end

-- торговец «Маяка»
local deal = {
	fix = function() G.patch() end,
	hp = function() G.bonusHp = (G.bonusHp or 0) + 40 for _, p in Players:GetPlayers() do Gear.fit(p) local _, h = rootOf(p) if h then h.Health = h.MaxHealth end end end,
	dmg = function() G.dmg = 1.25 end,
	armor = function() G.armor = 0.8 end,
}
local stands = world.Lighthouse.Deals:GetChildren()
for _, x in world.Market.Deals:GetChildren() do table.insert(stands, x) end
for _, x in stands do
	local q = x.Buy
	q.Triggered:Connect(function(p)
		local k, c = x:GetAttribute("Deal"), x:GetAttribute("Price")
		if deals[k] or not close(p, x.Position, 15) then return end
		if get("Credits") < c then say("Не хватает гаек: нужно " .. c) return end
		set("Credits", get("Credits") - c)
		if k ~= "fix" then deals[k] = true for _, y in stands do if y:GetAttribute("Deal") == k then y.Buy.Enabled = false end end end
		deal[k]()
		fx:FireAllClients("coin", x.Position)
		say(x:GetAttribute("Title") .. ": готово")
	end)
end

local pod
local wreckAt
local function clearEvent()
	event = nil
	G.merchant = nil
	for _, x in live:GetChildren() do if x.Name == "Event" then x:Destroy() end end
end
function Loot.gift()
	local w = {}
	for id in Cfg.mods do if not G.mod(id) and not table.find(G.bag, id) then table.insert(w, id) end end
	if #w > 0 then Loot.addMod(w[rng:NextInteger(1, #w)]) else pay(200) end
end
function pod(p, crate)
	local c = Instance.new("Part")
	c.Name, c.Shape, c.Size = crate and "Crate" or "Pod", Enum.PartType.Ball, Vector3.one * (crate and 15 or 9)
	c.Color, c.Material, c.Transparency = crate and Color3.fromRGB(190, 100, 255) or Color3.fromRGB(255, 206, 84), Enum.Material.ForceField, 0
	c.Anchored, c.CanCollide, c.CanQuery, c.CastShadow, c.Position = true, false, false, false, p
	local k = Instance.new("Part")
	k.Name, k.Size, k.Color, k.Material = "In", Vector3.new(4, 3, 3) * (crate and 1.8 or 1), crate and Color3.fromRGB(210, 130, 255) or Color3.fromRGB(255, 170, 60), Enum.Material.Neon
	k.Anchored, k.CanCollide, k.CanQuery, k.Position, k.Parent = true, false, false, p, c
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = c.Color, 40, 3, c
	c.Parent = live
end
local function hulk(at, src, scale, tilt)
	local m = src:Clone()
	m.Name = "Event"
	if scale ~= 1 then m:ScaleTo(scale) end
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch = true, false, false, false
		elseif x:IsA("Constraint") or x:IsA("WeldConstraint") then x:Destroy() end
	end
	m:PivotTo(CFrame.new(at) * tilt)
	m.Parent = live
	return m
end
local function wave()
	local w = Cfg.waves[math.min(G.level or 0, #Cfg.waves)]
	local k = w[rng:NextInteger(1, #w)]
	for id, n in k do Mobs.space(id, id == "frigate" and 1 or math.max(1, math.floor(n * G.crew.count * (G.mod("jammer") and 0.6 or 1) + 0.5))) end
	say(k.frigate and "Пиратский фрегат! Расстреляй его из пушек" or "Засада! К орудиям!")
end
-- что случится по пути: место на линии и вид
local function route()
	Mobs.drop(-1)
	clearEvent()
	for _, x in live:GetChildren() do if x.Name == "Pod" or x.Name == "Crate" then x:Destroy() end end
	local n = get("Goal")
	if not n or not docks[n] then return end
	local a, b = ship:GetPivot().Position, docks[n].Position
	for i = 1, 5 do pod(a + (b - a) * (0.05 + 0.035 * i) + Vector3.new(rng:NextNumber(-60, 60), rng:NextNumber(-18, 30), rng:NextNumber(-60, 60))) end
	local lv = G.level or 0
	local w = lv == 0 and { fight = 50, wreck = 50 } or { fight = G.mod("jammer") and 24 or 48, sos = 18, wreck = 18, shop = lv > 1 and 12 or 0, calm = 8 }
	local sum = 0
	for _, x in w do sum += x end
	local x, k = rng:NextNumber() * sum, "fight"
	for id, c in w do x -= c if x <= 0 then k = id break end end
	event = { k = k, at = rng:NextNumber(0.42, 0.62) }
end
local function meet()
	local e = event
	e.met = true
	local at = ship:GetPivot().Position + ship:GetPivot().LookVector * 170
	local side = ship:GetPivot().RightVector * 60
	if e.k == "fight" then wave()
	elseif e.k == "wreck" then
		hulk(at + side + Vector3.new(0, 10, 0), RS.Models.Fighter, 3.4, CFrame.Angles(0.5, 1.2, 0.7))
		hulk(at - side * 0.8 + Vector3.new(0, -24, -50), RS.Models.Drone, 4, CFrame.Angles(1.4, 0.3, 0.2))
		pod(at + side * 0.5, true)
		for _ = 1, 4 do pod(at + rng:NextUnitVector() * 70) end
		if (G.level or 0) > 0 then for _ = 1, 3 do Mobs.add("mine", at + rng:NextUnitVector() * rng:NextNumber(50, 90), -1) end end
		say("Обломки корабля! Подбери фиолетовый контейнер, там модуль")
	elseif e.k == "sos" then
		hulk(at + side, RS.Models.Frigate, 0.55, CFrame.Angles(0, 0.6, 0))
		Mobs.space("fighter", 2 + math.floor((G.level or 0) / 2))
		Mobs.space("drone", 1 + math.floor((G.level or 0) / 2))
		say("Сигнал бедствия! Отбей караван, они наградят")
	elseif e.k == "shop" then
		hulk(at + side, RS.Models.Frigate, 0.7, CFrame.Angles(0, -0.8, 0))
		G.merchant = at + side
		Loot.restock(0)
		say("Бродячий торговец! Подлети и нажми F")
	end
end

local function seatUp()
	for _, s in { helm, gunner } do if s.Occupant then s.Occupant.Sit = false end end
end
local function drop(char, i)
	-- сидящего переносить нельзя: он приварен к креслу и утащит за собой корабль
	local h = char:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	if seat then
		h.Sit = false
		local w = seat:FindFirstChild("SeatWeld")
		if w then w:Destroy() end
	end
	if G.mode == "hangar" then
		char:PivotTo(home.CFrame * CFrame.new((i or 0) % 4 * 4 - 6, 3.2, 0))
	else
		char:PivotTo(ship:GetPivot() * CFrame.new(-2.4 + (i or 0) % 4 * 1.6, 3.3, 9))
	end
end

local function reset()
	runId += 1
	Mobs.clear()
	live:ClearAllChildren()
	seatUp()
	task.wait(0.3)
	spd, vy, near, goal, t0, kills, autoT, boost, legFrom = 0, 0, 0, nil, nil, 0, 0, 1, nil
	spawned, done, deals, chosen, carry = {}, {}, {}, {}, {}
	cellsN, saved, warp, event, G.level, sideWon = 0, false, nil, nil, 0, false
	Fix.clear()
	cellLamps()
	for _, p in Players:GetPlayers() do p:SetAttribute("Carry", nil) end
	G.dmg, G.armor, G.bonusHp = nil, nil, nil
	move.VectorVelocity, turn.AngularVelocity = Vector3.zero, Vector3.zero
	door.Slide.C0 = shut
	roll()
	core:SetNetworkOwner(nil)
	ship:PivotTo(start)
	core.AssemblyLinearVelocity, core.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	setMode("hangar")
	for k, v in { Holes = 0, Breaks = "", Credits = 100, Lv1 = 0, Lv2 = 0, Lv3 = 0, Cells = 0, Done = "", Boost = 1, Hold = 0, Sh = 0, Goal = 1 } do set(k, v) end
	Loot.reset(live)
	autoGoal()
	fork()
	crew(true)
	tags()
	for _, k in keys do k.Transparency = 0 for _, x in k:GetChildren() do if x:IsA("BasePart") then x.Transparency = 0 end end end
	for _, c in crystals do c.Transparency = 0 end
	for _, s in sockets do s.Material, s.Color = Enum.Material.Metal, Color3.fromRGB(40, 40, 50) end
	for p, cf in vault do p.CFrame = cf end
	for _, x in stands do x.Buy.Enabled = true end
	lid.CFrame = lidCF
	open.Enabled, loot.Enabled = true, false
	for _, s in lootAt do
		if rng:NextNumber() < 0.25 then continue end
		local c = Instance.new("Part")
		c.Name, c.Shape, c.Size = "Coin", Enum.PartType.Cylinder, Vector3.new(0.5, 2.4, 2.4)
		c.Color, c.Material = Color3.fromRGB(255, 206, 84), Enum.Material.Neon
		c.Anchored, c.CanCollide, c.CanQuery = true, false, false
		c.CFrame = s.CFrame * CFrame.new(0, 2.4, 0)
		c.Parent = live
	end
	for i, plr in Players:GetPlayers() do
		plr:SetAttribute("O2", Cfg.oxygen)
		if plr.Character then
			drop(plr.Character, i)
			Gear.fit(plr)
			local _, h = rootOf(plr)
			if h then h.Health = h.MaxHealth end
		end
	end
	slideDoor(true)
	gangway(true)
end

local function tow()
	saved = true
	setMode("tow")
	warp = nil
	dockQ.Enabled = false
	Mobs.drop(0)
	Mobs.drop(-1)
	clearEvent()
	G.patch()
	move.VectorVelocity, turn.AngularVelocity = Vector3.zero, Vector3.zero
	fx:FireAllClients("boom", core.Position, 40)
	fx:FireAllClients("tow")
	say("Корпус пробит! Буксир тащит нас в безопасное место. Второго раза не будет")
	set("Credits", math.floor(get("Credits") * 0.7))
	local id = runId
	task.delay(3.2, function()
		if id ~= runId or G.mode ~= "tow" then return end
		ship:PivotTo(CFrame.new(legFrom or start.Position))
		core.AssemblyLinearVelocity, core.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		for i, p in Players:GetPlayers() do if p.Character then local r_ = rootOf(p) if r_ and not Zones.inShip(r_.Position) then drop(p.Character, i) end end end
		set("Hull", get("HullMax") * 0.6)
		spd, vy, near, crashT = 0, 0, 0, os.clock()
		setMode("fly")
		route()
		event = nil
	end)
end
function finish(win)
	if G.mode == "end" then return end
	if not win and not saved then tow() return end
	setMode("end")
	dockQ.Enabled = false
	move.VectorVelocity, turn.AngularVelocity = Vector3.zero, Vector3.zero
	local id = runId
	local n = 0
	for _ in done do n += 1 end
	for k in SHOP do if done[k] then n -= 1 end end
	if done[SIDE] then n -= 1 end
	local s = math.floor(n * Cfg.stars.stop + math.min(kills, 200) * Cfg.stars.kill + math.min(get("Credits"), 1500) / 100 + (win and Cfg.stars.win or 0) + (sideWon and Cfg.stars.side or 0))
	for _, p in Players:GetPlayers() do
		Data.step(p, 5, "Рейс окончен")
		local gift = Data.add(p, s, win)
		if gift then task.delay(4, function() if p.Parent then fx:FireClient(p, "note", "Подарок за первый рейс: +" .. gift .. " кристаллов. Загляни в магазин!") end end) end
	end
	if not win then fx:FireAllClients("boom", core.Position, 40) end
	fx:FireAllClients("result", win, t0 and math.floor(os.clock() - t0) or 0, n, kills, s)
	task.delay(win and 16 or 9, function()
		if id ~= runId then return end
		-- отдельный сервер экипажа своё отработал, все летят в общий ангар
		if G.private then
			Bays.trip(Players:GetPlayers(), true)
			task.wait(1)
			if Bays.home() then task.wait(25) end
			Bays.trip()
		end
		if id == runId and #Players:GetPlayers() > 0 then reset() end
	end)
end

-- магазин ангара
Net.Shop.OnServerEvent:Connect(function(p, k, id)
	if type(k) ~= "string" or type(id) ~= "string" or G.mode ~= "hangar" then return end
	local ok, why = Data.pick(p, k, id)
	if ok then
		if k == "class" or k == "main" then Gear.fit(p) end
		if k == "class" then crew(true) end
		if k == "skin" or k == "gun" then outfit(k == "skin" and id or get("Skin"), k == "gun" and id or get("Gun")) end
	end
	fx:FireClient(p, "bought", ok, why)
end)
local styled = false
local function style(p)
	if styled or not p:GetAttribute("skin") then return end
	styled = true
	outfit(p:GetAttribute("skin"), p:GetAttribute("gun"))
end

open.Triggered:Connect(function(plr)
	if not close(plr, open.Parent.Position, 24) then return end
	open.Enabled = false
	for i, s in sockets do task.delay(i * 0.3, function() s.Material, s.Color = Enum.Material.Neon, lampOn end) end
	local id = runId
	task.wait(2.6)
	if id ~= runId then return end
	fx:FireAllClients("rumble")
	say("Хранитель проснулся! Целься в голову")
	place(LAST, 1)
	fx:FireAllClients("roar", docks[LAST].Position)
end)
loot.Triggered:Connect(function(plr)
	if G.mode ~= "docked" or not close(plr, loot.Parent.Position, 28) then return end
	loot.Enabled = false
	local b = chest.PrimaryPart
	local hinge = b.CFrame * CFrame.new(0, b.Size.Y / 2, b.Size.Z / 2)
	tw(lid, 1.4, { CFrame = hinge * CFrame.Angles(1.25, 0, 0) * hinge:ToObjectSpace(lidCF) })
	fx:FireAllClients("treasure", b.Position)
	done[LAST] = true
	finish(true)
end)

local function launch()
	if G.mode ~= "hangar" then return end
	crew(true)
	setMode("launch")
	t0 = os.clock()
	stageT = os.clock() + 1.2
	slideDoor(false)
	fx:FireAllClients("jet")
	gangway(false)
	for i, p in Players:GetPlayers() do
		if rootOf(p) then drop(p.Character, i) end
		Data.step(p, 2, "Старт рейса")
		Gear.basic(p)
		Gear.fit(p)
		local _, h = rootOf(p)
		if h then h.Health = h.MaxHealth end
	end
	-- первый сразу за штурвал, пересесть можно в любой момент
	task.delay(0.6, function()
		local _, h = rootOf(Players:GetPlayers()[1])
		if G.mode == "launch" and h and not helm.Occupant then helm:Sit(h) end
	end)
	legFrom = start.Position
	route()
	say("Старт! Добывай заряды на станциях: без них реактор не прыгнет дальше")
end
Bays.start = launch
-- насколько не доходить до причала, чтобы борт встал вплотную к шлюзу
local slack = 0
local function fitDock(n)
	local op = OverlapParams.new()
	op.FilterDescendantsInstances = { ship, live, workspace:FindFirstChild("Mobs") }
	op.RespectCanCollide = true
	local cols, cf = {}, ship:GetPivot()
	for _, p in ship:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide and p ~= door then table.insert(cols, { cf:ToObjectSpace(p.CFrame), p.Size - Vector3.one * 0.12 }) end
	end
	for x = 0, 8, 0.25 do
		local at, hit = CFrame.new(docks[n].Position - Vector3.new(x, 0, 0)), false
		for _, q in cols do if #workspace:GetPartBoundsInBox(at * q[1], q[2], op) > 0 then hit = true break end end
		if not hit then return x end
	end
	return 1.25
end
dockQ.Triggered:Connect(function(plr)
	if not close(plr, helm.Position, 14) then return end
	if G.mode == "fly" and near < 0 then fx:FireClient(plr, "trade", 0)
	elseif G.mode == "fly" and near > 0 then
		goal, stage, stageT = near, 1, os.clock()
		slack = fitDock(near)
		setMode("in")
	elseif G.mode == "docked" then
		slideDoor(false)
		stageT = os.clock() + 1
		setMode("out")
		Jobs.leave()
		if done[goal] then Mobs.drop(goal) end
	end
end)

-- развилка: экипаж решает, сворачивать ли в тёмный сектор
Net.Goal.OnServerEvent:Connect(function(plr, yes)
	local n = get("Fork")
	if not n or type(yes) ~= "boolean" or G.mode == "hangar" or G.mode == "end" then return end
	set("Fork", nil)
	if yes then
		chosen[n] = true
		autoGoal()
		if G.mode == "fly" then route() end
		say(plr.DisplayName .. " выбирает тёмный сектор. Держитесь вместе!")
	end
end)

-- гиперпрыжок: корабль сам встаёт на линию и идёт по ней
Net.Warp.OnServerEvent:Connect(function(plr)
	local _, h = rootOf(plr)
	if not h or helm.Occupant ~= h then return end
	if G.mode == "warp" and warp.t > 1.5 then
		warp.stop = true
		return
	end
	local n = get("Goal")
	if G.mode ~= "fly" or not docks[n] then return end
	if Mobs.left(0) > 0 then say("Сначала отбей атаку") return end
	if Fix.has("engine") then say("Двигатель сломан. Перезапусти его в реакторной") return end
	local a, b = ship:GetPivot().Position, docks[n].Position + Vector3.new(-176, 34, 0)
	if (b - a).Magnitude < 500 then say("Уже рядом, долетим так") return end
	warp = { a = a, b = b, t = 0, len = ((b - a) * Vector3.new(1, 0, 1)).Magnitude, v = 0 }
	-- по пути могут стоять станции: такие линии проходят выше
	local d, hit = b - a, nil
	for i = 0, math.ceil(d.Magnitude / 900) - 1 do
		local from = a + d.Unit * i * 900
		hit = hit or workspace:Blockcast(CFrame.lookAt(from, b), Vector3.new(70, 50, 10), d.Unit * math.min(900, math.max(1, d.Magnitude - i * 900)), Mobs.walls)
	end
	warp.high = hit and math.max(a.Y, b.Y, 1560) or nil
	setMode("warp")
	set("WarpTo", b)
	fx:FireAllClients("spool")
end)

local function num(v, m) return type(v) == "number" and v == v and math.clamp(v, -(m or 1), m or 1) or 0 end
Net.Fly.OnServerEvent:Connect(function(plr, s, l, t, b)
	local _, h = rootOf(plr)
	if h and helm.Occupant == h then fly.s, fly.l, fly.t, fly.b = num(s), num(l), num(t), b == true end
end)

local function born(p, char)
	char:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.15)
	if p.Character == char then drop(char, table.find(Players:GetPlayers(), p)) end
end
local function join(p)
	p.CharacterAdded:Connect(function(c) born(p, c) end)
	if p.Character then task.spawn(born, p, p.Character) end
	if G.mode ~= "hangar" and G.mode ~= "end" then crew() end
end
Data.changed.Event:Connect(style)
reset()
outfit("base", "laser")
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do join(p) style(p) end
-- на сервере экипажа забег начинается сам, когда все загрузились
if G.private then
	task.spawn(function()
		local t, want, n = os.clock(), 1, 0
		workspace:SetAttribute("Gather", "")
		repeat
			task.wait(0.5)
			n = 0
			for _, p in Players:GetPlayers() do
				local d = p:GetJoinData().TeleportData
				if type(d) == "table" and type(d.crew) == "number" then want = math.clamp(d.crew, 1, Cfg.party) end
				if p:GetAttribute("class") and rootOf(p) then n += 1 end
			end
			workspace:SetAttribute("Gather", n .. " из " .. want)
			if n == 0 then t = os.clock() end
		until n >= want or n > 0 and os.clock() - t > 25
		task.wait(1.5)
		launch()
		workspace:SetAttribute("Gather", nil)
	end)
end

local function yaw()
	local l = ship:GetPivot().LookVector
	return math.atan2(-l.X, -l.Z)
end

-- коридор полёта: по бокам мягкие стены, мимо станции без ключа не пролететь
local warnT = 0
local function rail(v, p)
	local x, y, z = v.X, v.Y, v.Z
	if p.X > 330 then x = math.min(x, (330 - p.X) * 0.8) elseif p.X < -460 then x = math.max(x, (-460 - p.X) * 0.8) end
	if p.Y > 1600 then y = math.min(y, (1600 - p.Y) * 0.8) elseif p.Y < 1060 then y = math.max(y, (1060 - p.Y) * 0.8) end
	local n = get("Goal")
	local d = docks[n]
	local lim = d and d.Position.Z - 160
	if d and (SHOP[n] or n == SIDE) then
		if p.Z < lim then
			done[n] = true
			autoGoal()
			route()
			fork()
			say("Пролетели мимо. Летим дальше")
		end
	elseif d and p.Z < lim + 70 then
		z = math.max(z, (lim - p.Z) * 0.8)
		if p.Z < lim + 40 and os.clock() - warnT > 6 then warnT = os.clock() say("Без заряда дальше нельзя. Стыкуйся со станцией") end
	end
	return Vector3.new(x, y, z)
end

-- подсказка, что делать прямо сейчас: текст и точка для метки
local function task_()
	local m, n = G.mode, goal
	if m == "hangar" then return G.private and "Собираем экипаж..." or "Встань в капсулу: до 4 игроков, старт сам", nil end
	if m == "launch" or m == "out" then return "Отходим от причала...", nil end
	if m == "in" then return "Автопилот ведёт к причалу...", nil end
	if m == "end" then return "", nil end
	if m == "tow" then return "Буксир тащит нас назад...", nil end
	if m == "warp" then return warp and warp.t < 1.6 and "Разгон гипердвигателя..." or "Гиперпрыжок: " .. docks[get("Goal")]:GetAttribute("Title"), docks[get("Goal")].Position end
	if m == "fly" then
		if Mobs.left(0) > 0 then return "Отбей атаку: осталось " .. Mobs.left(0), nil end
		if not helm.Occupant then return "Садись за штурвал", helm.Position end
		if near < 0 then return "Удерживай F: торговать", G.merchant end
		local nx = get("Goal")
		if near == nx then return "Удерживай F: стыковка", docks[nx].Position + Vector3.new(24, 30, 0) end
		local far = (docks[nx].Position - ship:GetPivot().Position).Magnitude > 560
		return (far and "J: гиперпрыжок к цели " or "Лети к метке: ") .. docks[nx]:GetAttribute("Title"), docks[nx].Position + Vector3.new(24, 30, 0)
	end
	for p in carry do return "Отнеси заряд в реактор корабля", ship:GetPivot() * Vector3.new(0, 5, 27.5) end
	if done[n] then return SHOP[n] and "Закупись у торговца, потом к штурвалу" or "Готово! Обыщи место или лети дальше", helm.Position end
	if n ~= LAST then
		if Jobs.open(n) or not Jobs.text(n) then return "Забери заряд", keys[n] and keys[n].Position end
		return Jobs.text(n)
	else
		if open.Enabled then return "Открой храм", open.Parent.Position end
		if loot.Enabled then return "Открой сундук", chest.PrimaryPart.Position end
		return "Победи Хранителя", nil
	end
end

local hello = { [4] = "«Маяк»: здесь безопасно. Поговори с хозяином, у него оружие и модули", [10] = "«Барахолка»: торгуют всем, что плохо лежало", [7] = "Планета Клад! Прорвись к храму" }

local slow, fast = 0, 0
RunService.Heartbeat:Connect(function(dt)
	local cf = ship:GetPivot()
	local mode = G.mode
	if mode == "fly" then
		if not helm.Occupant then fly.s, fly.l, fly.t, fly.b = 0, 0, 0, false end
		local th = fly.t
		local sick = Fix.has("engine")
		local on = fly.b and th > 0 and boost > 0.02 and not sick
		boost = math.clamp(boost + (on and -dt * (G.mod("engine") and 0.14 or 0.28) or dt * 0.13), 0, 1)
		local top = (Cfg.speed + Cfg.speedLv * get("Lv2")) * (G.mod("engine") and 1.35 or 1) * (on and Cfg.boost or 1) * (sick and 0.5 or 1)
		spd += (math.max(0, th) * top - spd) * math.min(1, dt * Cfg.accel)
		vy += (fly.l * Cfg.lift - vy) * math.min(1, dt * 2.4)
		local want = rail(cf.LookVector * spd + Vector3.new(0, vy, 0), cf.Position)
		if want.Magnitude > 22 and (want - core.AssemblyLinearVelocity).Magnitude > want.Magnitude * 0.6 and os.clock() - (crashT or 0) > 2.2 then
			crashT = os.clock()
			local hard = want.Magnitude / Cfg.speed
			-- отскок от препятствия, иначе корабль упирается и бьётся снова и снова
			local v = core.AssemblyLinearVelocity
			local away = v:Dot(want) > 0 and v - want or -want
			bounce = away.Unit * 34 + Vector3.new(0, rng:NextNumber(-10, 10), 0)
			spd, vy = 0, 0
			hurt(Cfg.crash * hard, 0.3)
			fx:FireAllClients("crash", core.Position)
		end
		if bounce then
			if os.clock() - (crashT or 0) < 0.8 then want = bounce spd, vy = 0, 0 else bounce = nil end
		end
		move.VectorVelocity = want
		local av = turn.AngularVelocity.Y
		local want_, y = -fly.s * Cfg.turn, yaw()
		-- развернуться назад нельзя
		if y > 1 then want_ = math.min(want_, (1 - y) * 2.5) elseif y < -1 then want_ = math.max(want_, (-1 - y) * 2.5) end
		turn.AngularVelocity = Vector3.new(0, av + (want_ - av) * math.min(1, dt * 5), 0)
	elseif mode == "warp" then
		local w = warp
		w.t += dt
		local flat = Vector3.new(1, 0, 1)
		local left = (w.b - cf.Position) * flat
		local dir = left.Magnitude > 1 and left.Unit or cf.LookVector
		local l = cf.LookVector
		local off = math.atan2(l.X * dir.Z - l.Z * dir.X, l:Dot(dir))
		turn.AngularVelocity = Vector3.new(0, math.clamp(-off * 2.6, -2.2, 2.2), 0)
		local gone = 1 - left.Magnitude / w.len
		local high = w.high and left.Magnitude > 300 and w.high or w.a.Y + (w.b.Y - w.a.Y) * math.clamp(gone * 1.05, 0, 1)
		local dy = math.clamp((high - cf.Position.Y) * 1.6, -190, 190)
		local ready = w.t > 1.6 and math.abs(off) < 0.12 and (not w.high or cf.Position.Y > w.high - 40 or w.v > 100)
		if ready then w.v = math.min(Cfg.warp, w.v + dt * 260) end
		-- тормозим заранее, чтобы остановиться у причала
		local v = math.min(w.v, 60 + left.Magnitude * 0.95)
		move.VectorVelocity = (ready or w.v > 0) and Vector3.new(dir.X * v, dy, dir.Z * v) or Vector3.new(0, w.high and math.clamp(dy, 0, 150) or 0, 0)
		local meet_ = event and not event.met and gone > event.at
		if w.t > 9 and w.v < 30 then w.stop = true end
		if left.Magnitude < 30 or w.stop or meet_ or w.t > 40 then
			warp = nil
			spd, vy, crashT = 0, 0, os.clock()
			setMode("fly")
			fx:FireAllClients("drop")
			if meet_ and event.k ~= "calm" then meet() elseif meet_ then event.met = true end
		end
	elseif mode == "tow" then
		move.VectorVelocity, turn.AngularVelocity = Vector3.zero, Vector3.zero
	elseif mode == "hangar" then
		if (cf.Position - start.Position).Magnitude > 0.5 then ship:PivotTo(start) core.AssemblyLinearVelocity, core.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end
	elseif mode == "launch" then
		local go = os.clock() > stageT
		spd = go and math.min(75, spd + dt * 32) or 0
		move.VectorVelocity = cf.LookVector * spd
		if cf.Position.Z < start.Position.Z - 190 or os.clock() > stageT + 9 then crashT = os.clock() setMode("fly") end
	elseif mode == "in" or mode == "docked" then
		local to = docks[goal].Position - Vector3.new(slack, 0, 0)
		if stage == 1 then
			to -= Vector3.new(52, 0, 0)
			-- на планету заходим сверху, иначе цепляем скалы
			if (goal == LAST or goal == 11) and ((to - cf.Position) * Vector3.new(1, 0, 1)).Magnitude > 8 then to += Vector3.new(0, 60, 0) end
		end
		local d = to - cf.Position
		local max = stage == 1 and 55 or 16
		move.VectorVelocity = d.Magnitude * 1.6 > max and d.Unit * max or d * 1.6
		local y = yaw()
		turn.AngularVelocity = Vector3.new(0, math.clamp(-y * 1.8, -0.9, 0.9), 0)
		if mode == "in" then
			if stage == 1 and d.Magnitude < 5 and math.abs(y) < 0.05 then stage = 2
			elseif stage == 2 and d.Magnitude < 0.3 and math.abs(y) < 0.012 then
				spd, vy = 0, 0
				setMode("docked")
				slideDoor(true)
				if not spawned[goal] then
					spawned[goal] = true
					if goal == LAST then place(goal, 0) end
					if SHOP[goal] then finishStop(goal) end
				end
				if hello[goal] then say(hello[goal]) end
				Jobs.dock(goal)
				for _, p in Players:GetPlayers() do Data.step(p, 3, "Первая стыковка") end
			elseif os.clock() - stageT > 25 then
				crashT = os.clock()
				setMode("fly")
				say("Стыковка сорвалась. Подлети ближе и свободнее")
			end
		end
	elseif mode == "out" then
		local go = os.clock() > stageT
		move.VectorVelocity = go and Vector3.new(-26, 0, 0) or Vector3.zero
		turn.AngularVelocity = Vector3.zero
		if os.clock() > stageT + 3.4 then spd, vy, legFrom, crashT = 0, 0, cf.Position, os.clock() setMode("fly") route() end
	end

	fast += dt
	if fast > 0.15 then
		fast = 0
		local coins = live:GetChildren()
		if mode == "fly" then
			for _, c in coins do
				if c.Name ~= "Pod" and c.Name ~= "Crate" then continue end
				local far = (c.Position - cf.Position).Magnitude
				if G.mod("magnet") and (c.Name == "Pod" or c.Name == "Crate") and far < 190 and far > 20 then
					c.Position += (cf.Position - c.Position).Unit * 11
					c.In.Position = c.Position
				end
				if c.Name == "Crate" and far < 36 then
					fx:FireAllClients("coin", c.Position)
					c:Destroy()
					Loot.gift()
				elseif c.Name == "Pod" and far < 34 then
					pay(G.mod("magnet") and 60 or 45)
					set("Hull", math.min(get("HullMax"), get("Hull") + 5))
					fx:FireAllClients("coin", c.Position)
					fx:FireAllClients("pod", c.Position)
					c:Destroy()
				end
			end
		end
		for _, plr in Players:GetPlayers() do
			local root = rootOf(plr)
			if root then
				for _, c in coins do
					if c.Name == "Coin" and c.Parent and (c.Position - root.Position).Magnitude < 7 then
						pay(rng:NextInteger(Cfg.coin[1], Cfg.coin[2]), plr)
						fx:FireAllClients("coin", c.Position)
						c:Destroy()
					end
				end
				for _, c in crystals do
					if c.Transparency == 0 and (c.Position - root.Position).Magnitude < 8 then
						c.Transparency = 1
						pay(Cfg.crystal, plr)
						fx:FireAllClients("coin", c.Position)
					end
				end
				for n, k in keys do
					if done[n] or k.Transparency > 0 or plr:GetAttribute("Carry") or not Jobs.open(n) or (k.Position - root.Position).Magnitude > 8 then continue end
					k.Transparency = 1
					for _, x in k:GetChildren() do if x:IsA("BasePart") then x.Transparency = 1 end end
					fx:FireAllClients("key", k.Position)
					if n == SIDE then
						sideWon = true
						finishStop(n)
						pay(400)
						say("Сердце аномалии твоё: +" .. Cfg.stars.side .. " кристаллов каждому и 400 гаек")
					else
						carry[plr] = n
						plr:SetAttribute("Carry", "cell")
						say("Заряд у тебя! Отнеси его в реактор корабля")
					end
				end
				if carry[plr] and Zones.inShip(root.Position) and (root.Position - cf * Vector3.new(0, 3, 27.5)).Magnitude < 13 then
					local n = carry[plr]
					carry[plr] = nil
					plr:SetAttribute("Carry", nil)
					finishStop(n)
					fx:FireAllClients("cell", cf * Vector3.new(0, 4, 27.5))
					say(cellsN >= Cfg.cells and "Реактор полон! Впереди планета Клад" or "Реактор заряжен: " .. cellsN .. " из " .. Cfg.cells .. ". Можно прыгать дальше")
				end
			end
		end
		-- погиб или вышел с зарядом: заряд снова лежит на станции
		for p, n in carry do
			if not p.Parent or not rootOf(p) then
				carry[p] = nil
				if p.Parent then p:SetAttribute("Carry", nil) end
				local k = keys[n]
				if k then k.Transparency = 0 for _, x in k:GetChildren() do if x:IsA("BasePart") then x.Transparency = 0 end end end
				say("Заряд вернулся на место. Его надо забрать снова")
			end
		end
		Jobs.fast()
	end

	slow += dt
	if slow < 0.5 then return end
	slow = 0
	mode = G.mode
	near = G.merchant and mode == "fly" and (G.merchant - cf.Position).Magnitude < 170 and -1 or 0
	for n, d in docks do if (d.Position - cf.Position).Magnitude < Cfg.dockRange then near = n end end
	dockQ.Enabled = mode == "docked" or mode == "fly" and near ~= 0
	dockQ.ActionText = mode == "docked" and "Отстыковаться" or near < 0 and "Торговать" or "Стыковка"
	dockQ.ObjectText = near > 0 and docks[near]:GetAttribute("Title") or near < 0 and "Бродячий торговец" or ""
	set("Near", near)
	set("Boost", math.floor(boost * 50) / 50)
	set("Foes", Mobs.left(0))
	local t, at = task_()
	set("Task", t)
	set("TaskAt", at)
	-- в малом экипаже дроны сами заделывают старые поломки, на причале корпус чинится
	local seal = G.mod("repair") and 6 or G.crew.seal
	if seal and Fix.count() > 0 and (mode == "fly" or mode == "docked") then
		local s = Fix.oldest(seal)
		if s then say("Ремонтный дрон: " .. s:lower() .. " в порядке") end
	end
	if mode ~= "hangar" and mode ~= "end" and Fix.tick() > 0 and get("Hull") > 15 then set("Hull", get("Hull") - 0.4) end
	Jobs.tick()
	if mode == "docked" then set("Hull", math.min(get("HullMax"), get("Hull") + 0.7)) end
	if mode == "fly" then
		if get("Holes") > 0 and get("Hull") > 20 then hurt(Cfg.leak * get("Holes") * 0.5, 0)
		elseif G.crew.fix and Mobs.left(0) == 0 then set("Hull", math.min(get("HullMax"), get("Hull") + G.crew.fix * 0.5)) end
		-- если летим без прыжка, событие всё равно встретится
		local nx = get("Goal")
		if event and not event.met and legFrom and docks[nx] and event.k ~= "calm" then
			local all = (docks[nx].Position - legFrom).Magnitude
			if (cf.Position - legFrom).Magnitude > all * event.at then meet() end
		end
		local sm = get("ShMax") or 0
		if sm > 0 and not Fix.has("guns") and os.clock() - lastShield > 6 then set("Sh", math.min(sm, get("Sh") + 5)) end
		if G.mod("repair") and Mobs.left(0) == 0 then set("Hull", math.min(get("HullMax"), get("Hull") + 1)) end
		if G.mod("rocket") and os.clock() - (G.rocketT or 0) > 3.5 then
			local best, bd
			for _, e in Mobs.list do
				local d = e.fly and (e.root.Position - cf.Position).Magnitude
				if d and d < (bd or 330) then best, bd = e, d end
			end
			if best then
				G.rocketT = os.clock()
				local at = best.root.Position
				fx:FireAllClients("rocket", cf * Vector3.new(rng:NextNumber() < 0.5 and 9 or -9, 15, 0), at, 0.8)
				task.delay(0.8, function() Mobs.blast(best.root.Parent and best.root.Position or at, 30, 26 * (1 + 0.25 * (G.level or 0))) fx:FireAllClients("boom", at, 18) end)
			end
		end
		-- в малом экипаже турель без стрелка работает сама
		local auto = G.mod("aim") and 0.5 or G.crew.auto
		if auto and not gunner.Occupant and not Fix.has("guns") and os.clock() - autoT > auto then
			local best, bd
			for _, e in Mobs.list do
				local d = e.fly and (e.root.Position - head.Position).Magnitude
				if d and d < (bd or 240) then best, bd = e, d end
			end
			if best then
				autoT = os.clock()
				set("GunDir", (best.root.Position - head.Position).Unit)
				fx:FireAllClients("cannon", head.Position, best.root.Position, "laser")
				Mobs.dmg(best, 2.4 * (1 + 0.35 * get("Lv3")) * (G.mod("wing") and 1.6 or 1))
			end
		end
	end
	for i, plr in Players:GetPlayers() do
		local root, h = rootOf(plr)
		if root then
			local o = plr:GetAttribute("O2") or Cfg.oxygen
			local safe = Zones.grav(root.Position)
			o = safe and math.min(Cfg.oxygen, o + 6) or math.max(0, o - 0.5)
			plr:SetAttribute("O2", o)
			if o <= 0 then h:TakeDamage(Cfg.choke * 0.5) end
			if G.mod("med") and Zones.inShip(root.Position) then h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * 0.05) end
			if (root.Position - cf.Position).Magnitude > 700 then drop(plr.Character, i) end
		end
	end
end)
