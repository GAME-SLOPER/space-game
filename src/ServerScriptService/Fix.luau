-- поломки корабля: пробоины, пожар, двигатель и орудия. Чинятся мини-игрой у места поломки
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local G = require(script.Parent.G)
local Net = RS.Net
local ship = workspace.Ship
local core = ship.Core
local rng = Random.new()
local rgb = Color3.fromRGB

local kinds = {
	hole = { name = "Пробоина", act = "Заварить", at = "Hole", max = 12, hits = 3, col = rgb(255, 96, 40), w = 50, say = "Пробоина! Корпус теряет прочность" },
	fire = { name = "Пожар", act = "Потушить", at = "Fire", max = 6, hits = 3, col = rgb(255, 150, 50), w = 22, say = "Пожар на борту! Потуши, пока не разошёлся" },
	engine = { name = "Двигатель", act = "Перезапустить", at = "Engine", max = 1, hits = 4, col = rgb(90, 220, 255), w = 14, say = "Двигатель заглох! Скорость упала, прыжок не работает" },
	guns = { name = "Орудия", act = "Починить", at = "Guns", max = 1, hits = 4, col = rgb(255, 90, 90), w = 14, say = "Орудия заклинило! Пушки молчат" },
}
local Fix = { kinds = kinds, live = nil, warn = function() end }
local list, open = {}, {}
local id = 0

local function show()
	local n, t = 0, {}
	for i, b in list do
		if b.k == "hole" then n += 1 end
		table.insert(t, b.k)
	end
	ship:SetAttribute("Holes", n)
	ship:SetAttribute("Breaks", table.concat(t, ","))
end
function Fix.has(k) for _, b in list do if b.k == k then return true end end return false end
function Fix.count() local n = 0 for _ in list do n += 1 end return n end
function Fix.where() local _, b = next(list) return b and b.p.Position, b and kinds[b.k].act:lower() .. ": " .. kinds[b.k].name:lower() end
local function drop(i)
	local b = list[i]
	if not b then return end
	list[i] = nil
	b.p:Destroy()
	show()
end
function Fix.clear() for i in list do drop(i) end end
-- дроны заделывают самую старую поломку
function Fix.oldest(after)
	local best, hand = nil, {}
	-- то, что уже чинит человек, дрон не трогает
	for _, o in open do if os.clock() - o.t < 14 then hand[o.i] = true end end
	for i, b in list do if not hand[i] and os.clock() - b.t > after * (b.k == "hole" and 1 or 2) and (not best or b.t < list[best].t) then best = i end end
	if best then local k = list[best].k drop(best) return kinds[k].name end
end
function Fix.add(k)
	if not k then
		local x = rng:NextNumber() * 100
		for n, c in kinds do x -= c.w if x <= 0 then k = n break end end
		k = k or "hole"
	end
	local c = kinds[k]
	local busy = {}
	for _, b in list do if b.k == k then busy[b.i] = true end end
	local free = {}
	for i = 1, c.max do if not busy[i] then table.insert(free, i) end end
	if #free == 0 or Fix.count() >= (G.crew.holes or Cfg.maxHoles) then return end
	local i = free[rng:NextInteger(1, #free)]
	local at = core[c.at .. i]
	id += 1
	local me = id
	local p = Instance.new("Part")
	p.Name, p.Size, p.Shape = "Breach", Vector3.one * (k == "hole" and 2 or 1.4), Enum.PartType.Ball
	p.Color, p.Material = c.col, Enum.Material.Neon
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CFrame = at.WorldCFrame
	p:SetAttribute("Kind", k)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = core, p, p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = c.col, 16, 3, p
	if k == "fire" then
		p.Transparency = 1
		local f = Instance.new("Fire")
		f.Size, f.Heat, f.Parent = 7, 9, p
		local s = Instance.new("Smoke")
		s.Opacity, s.RiseVelocity, s.Size, s.Color, s.Parent = 0.12, 3, 3, rgb(60, 56, 60), p
	else
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Color = "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(c.col:Lerp(rgb(255, 255, 255), 0.4))
		e.Rate, e.Lifetime, e.Speed = 45, NumberRange.new(0.3, 0.7), NumberRange.new(8, 16)
		e.SpreadAngle, e.Size, e.Parent = Vector2.new(180, 180), NumberSequence.new(0.5, 0), p
	end
	local q = Instance.new("ProximityPrompt")
	q.Name, q.ActionText, q.ObjectText = "Fix", c.act, c.name
	q.HoldDuration, q.MaxActivationDistance, q.RequiresLineOfSight, q.Style, q.Parent = 0, 9, false, Enum.ProximityPromptStyle.Custom, p
	q.Triggered:Connect(function(plr)
		if not list[me] or not G.close(plr, p.Position, 15) then return end
		local pro = G.class(plr).fix
		local hits = c.hits - (pro and 1 or 0)
		open[plr] = { i = me, t = os.clock(), hits = hits }
		Net.Fx:FireClient(plr, "fix", me, k, hits, pro and 0.3 or 0.2, pro and 0.85 or 1.15)
	end)
	list[me] = { k = k, i = i, p = p, t = os.clock() }
	p.Parent = Fix.live or workspace
	show()
	Fix.warn(c.say)
	return me
end
-- клиент прошёл мини-игру; быстрее, чем физически возможно, не бывает
Net.Fix.OnServerEvent:Connect(function(p, i)
	local o = open[p]
	if type(i) ~= "number" or not o or o.i ~= i or not list[i] then return end
	if os.clock() - o.t < 0.25 * o.hits or not G.close(p, list[i].p.Position, 18) then return end
	open[p] = nil
	local at, k = list[i].p.Position, list[i].k
	drop(i)
	ship:SetAttribute("Hull", math.min(ship:GetAttribute("HullMax"), ship:GetAttribute("Hull") + Cfg.patch * (G.class(p).fix and 2 or 1)))
	G.pay(8, p)
	Net.Fx:FireAllClients("fixed", at, k)
end)
Players.PlayerRemoving:Connect(function(p) open[p] = nil end)

-- раз в полсекунды: огонь жжёт людей и расползается
function Fix.tick()
	local fires = 0
	for _, b in list do if b.k == "fire" then fires += 1 end end
	for _, b in list do
		if b.k ~= "fire" then continue end
		for _, p in Players:GetPlayers() do
			local r, h = G.root(p)
			if r and (r.Position - b.p.Position).Magnitude < 6 then h:TakeDamage(3) end
		end
		if fires < 3 and os.clock() - b.t > 24 then b.t = os.clock() fires += 1 Fix.add("fire") end
	end
	return fires
end
return Fix
