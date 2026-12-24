-- классы, оружие игроков, урон по игрокам, способности
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local Zones = require(RS.Zones)
local G = require(script.Parent.G)
local Mobs = require(script.Parent.Mobs)
local Net = RS.Net
local ship = workspace.Ship

local Gear = {}
local st = {}
-- в забеге два ствола: g1 и g2, к каждому редкость r1 и r2
local function gunId(p, slot)
	return slot == 3 and "sword" or p:GetAttribute("g" .. slot) or slot == 1 and (p:GetAttribute("main") or "rifle") or "pistol"
end
local function rarity(p, slot) return Cfg.rar[p:GetAttribute("r" .. slot) or 1] or Cfg.rar[1] end
function Gear.basic(p)
	p:SetAttribute("g1", p:GetAttribute("main") or "rifle")
	p:SetAttribute("g2", "pistol")
	p:SetAttribute("r1", 1)
	p:SetAttribute("r2", 1)
	p:SetAttribute("Pal", nil)
	p:SetAttribute("Carry", nil)
end
-- сначала меняется стартовый пистолет, потом то, что в руках; возвращает старый ствол
function Gear.give(p, id, r)
	local s = st[p]
	if not s or not Cfg.guns[id] then return end
	local weak = p:GetAttribute("g2") == "pistol" and (p:GetAttribute("r2") or 1) == 1
	local n = (weak or s.slot == 2) and 2 or 1
	local was, wr = gunId(p, n), p:GetAttribute("r" .. n) or 1
	p:SetAttribute("g" .. n, id)
	p:SetAttribute("r" .. n, r)
	if s.ammo then s.ammo[id] = nil s.ammo[was] = nil end
	s.fill, s.busy = nil, 0
	Gear.wield(p, n)
	return was, wr
end

-- вешает модель в правую руку; этим же пользуются пираты и манекены
function Gear.hold(char, id, col)
	local old = char:FindFirstChild("Held")
	if old then old:Destroy() end
	char:SetAttribute("Gun", id)
	local hand = char:FindFirstChild("RightHand")
	if not id or not hand then return end
	local m = (RS.Models.Guns:FindFirstChild(id) or RS.Models.Guns[Cfg.guns[id].look]):Clone()
	m.Name = "Held"
	if col then for _, x in m:GetDescendants() do
		if x.Name == "Blade" or x.Name == "Glow" then x.Color = col elseif x:IsA("Light") then x.Color = col elseif x:IsA("Trail") then x.Color = ColorSequence.new(col) end
	end end
	local at = hand:FindFirstChild("RightGripAttachment")
	local g = at and at.CFrame or CFrame.Angles(-math.pi / 2, 0, 0)
	-- клинок идёт поперёк кулака, а не продолжает руку
	if id == "sword" then g *= CFrame.Angles(math.rad(68), 0, 0) end
	m:PivotTo(hand.CFrame * g)
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch, x.Massless = false, false, false, false, true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = hand, x, x
		end
	end
	m.Parent = char
end

local function wield(p, slot)
	local s = st[p]
	if not s or not p.Character then return end
	s.slot = slot
	s.guard = false
	p:SetAttribute("Guard", false)
	p:SetAttribute("Slot", slot)
	local id = slot > 0 and gunId(p, slot) or nil
	Gear.hold(p.Character, id, id == "sword" and G.class(p).blade or nil)
end
Gear.wield = wield

-- костюм: цвет тела, шлем, наплечники
local rest = RS.Models.Pirate
function Gear.dress(char, id)
	local c = Cfg.classes[id] or id
	local kit = RS.Models.Suits:FindFirstChild(type(id) == "string" and id or id.kit or "")
	if kit then
		for _, x in char:GetChildren() do
			if x:IsA("Accessory") or x:IsA("Shirt") or x:IsA("Pants") or x:IsA("ShirtGraphic") or x.Name == "Suit" then x:Destroy()
			elseif x:IsA("BasePart") and x.Name ~= "Wall" and x.Name ~= "TankWall" then
				x.Transparency = 1
				for _, d in x:GetChildren() do if d:IsA("Decal") then d:Destroy() end end
			end
		end
		local suit = Instance.new("Model")
		suit.Name = "Suit"
		local root = rest.HumanoidRootPart.CFrame
		for _, q in kit:GetChildren() do
			local on = q:GetAttribute("On")
			local host, was = char:FindFirstChild(on), rest:FindFirstChild(on)
			if not host or not was then continue end
			local p = q:Clone()
			-- тело крупнее образца, значит и костюм крупнее
			local k = host.Size.X / was.Size.X
			if math.abs(k - 1) > 0.01 then p.Size *= k end
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
			if id.tone and not p:GetAttribute("Glow") then p.Color = id.tone elseif id.blade and p:GetAttribute("Glow") and type(id) == "table" then p.Color = id.blade end
			local c0 = root:ToObjectSpace(was.CFrame):Inverse() * q.CFrame
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0, w.Parent = host, p, c0.Rotation + c0.Position * k, p
			p.Parent = suit
		end
		suit.Parent = char
		return
	end
	for _, x in char:GetChildren() do
		if x:IsA("Accessory") or x:IsA("Shirt") or x:IsA("Pants") or x:IsA("ShirtGraphic") or x.Name == "Suit" then x:Destroy() end
	end
	local suit = Instance.new("Model")
	suit.Name = "Suit"
	local function add(part, size, cf, col, mat)
		local host = char:FindFirstChild(part)
		if not host then return end
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = size * host.Size, col, mat or Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.CFrame = host.CFrame * CFrame.new(cf * host.Size)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = host, p, p
		p.Parent = suit
	end
	for _, x in char:GetChildren() do
		if x:IsA("BasePart") and x.Name ~= "HumanoidRootPart" then
			x.Color = (x.Name:find("Hand") or x.Name:find("Foot") or x.Name == "LowerTorso") and c.trim or c.suit
			x.Material = Enum.Material.SmoothPlastic
			if x:IsA("MeshPart") and x.Name ~= "Head" then x.TextureID = "" end
			local sa = x:FindFirstChildOfClass("SurfaceAppearance")
			if sa then sa:Destroy() end
		end
	end
	add("UpperTorso", Vector3.new(0.86, 0.5, 0.3), Vector3.new(0, 0.12, -0.5), c.trim)
	add("UpperTorso", Vector3.new(0.2, 0.12, 0.1), Vector3.new(0, 0.14, -0.67), c.blade, Enum.Material.Neon)
	add("UpperTorso", Vector3.new(0.7, 0.8, 0.5), Vector3.new(0, 0, 0.7), c.trim)
	add("UpperTorso", Vector3.new(0.5, 0.1, 0.1), Vector3.new(0, 0.2, 0.96), c.blade, Enum.Material.Neon)
	for _, side in { "Left", "Right" } do
		add(side .. "UpperArm", Vector3.new(1.3, 0.42, 1.3), Vector3.new(0, 0.32, 0), c.trim)
		add(side .. "LowerLeg", Vector3.new(1.16, 0.55, 1.16), Vector3.new(0, 0.05, 0), c.trim)
		add(side .. "LowerArm", Vector3.new(1.18, 0.4, 1.18), Vector3.new(0, -0.1, 0), c.trim)
	end
	local head = char:FindFirstChild("Head")
	local hat = RS.Models.Hats:FindFirstChild(c.hat or id)
	-- простая голова внутри шлема: видна, если модель шлема не скачалась
	if head then
		for i, q in { { 1.12, Vector3.new(0, 0.06, 0), c.suit }, { 0.86, Vector3.new(0, 0.08, -0.24), c.blade:Lerp(Color3.new(), 0.55) } } do
			add("Head", Vector3.one, q[2], q[3], i == 2 and Enum.Material.Glass or nil)
			local kids = suit:GetChildren()
			local b = kids[#kids]
			b.Name, b.Shape, b.Size = "Skull", Enum.PartType.Ball, Vector3.one * math.min(head.Size.X, head.Size.Y, head.Size.Z) * q[1]
		end
	end
	if head and hat then
		local h = hat:Clone()
		h.Name = "Helmet"
		local k = math.max(head.Size.X, head.Size.Z * 0.95) * 1.42 / math.max(h.Size.X, h.Size.Z)
		h.Size *= k
		h.Anchored, h.CanCollide, h.CanTouch, h.Massless = false, false, false, true
		h.CFrame = head.CFrame * CFrame.new(0, h.Size.Y * 0.5 - head.Size.Y * 0.62, 0)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = head, h, h
		h.Parent = suit
		head.Transparency = 1
		for _, d in head:GetChildren() do if d:IsA("Decal") then d.Transparency = 1 end end
	end
	suit.Parent = char
end

function Gear.fit(p)
	local char = p.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	local s = st[p]
	if not h or not s then return end
	local c = G.class(p)
	local k = h.MaxHealth > 0 and h.Health / h.MaxHealth or 1
	h.MaxHealth = math.floor(c.hp * G.lv(p) * (G.mode == "hangar" and 1 or G.crew.hp) + (G.bonusHp or 0))
	h.Health = h.MaxHealth * k
	h.WalkSpeed = Cfg.walk * (c.walk or 1)
	p:SetAttribute("Walk", h.WalkSpeed)
	Gear.dress(char, p:GetAttribute("class") or "assault")
	s.ammo, s.fill = {}, nil
	wield(p, G.mode == "hangar" and 0 or math.max(1, s.slot or 1))
end

-- щиты танка: держат пули и удары с лицевой стороны, свои выстрелы их не замечают
local walls = {}
Gear.walls = walls
local function crosses(w, a, b)
	local x, y = w.part.CFrame:PointToObjectSpace(a), w.part.CFrame:PointToObjectSpace(b)
	if x.Z > -0.2 or y.Z < -0.2 then return false end
	local q = x:Lerp(y, x.Z / (x.Z - y.Z))
	return math.abs(q.X) < w.part.Size.X / 2 and math.abs(q.Y) < w.part.Size.Y / 2
end
function Gear.block(a, b, n)
	for p, w in walls do
		if w.part.Parent and crosses(w, a, b) then
			w.hp -= n
			p:SetAttribute("WallHp", math.max(0, w.hp / w.max))
			Net.Fx:FireAllClients("clash", a:Lerp(b, 0.5))
			if w.hp <= 0 then Gear.dropWall(p) end
			return true
		end
	end
	return false
end
Mobs.block = Gear.block
function Gear.dropWall(p)
	local w = walls[p]
	if not w then return end
	walls[p] = nil
	p:SetAttribute("Wall", nil)
	if w.part.Parent then Net.Fx:FireAllClients("ring", w.part.Position, 7, Color3.fromRGB(255, 170, 60)) w.part:Destroy() end
end
function Gear.hurt(p, n, from, mob)
	local root, h = G.root(p)
	local s = st[p]
	if not root or not s or G.mode == "hangar" or G.mode == "end" then return end
	local now = os.clock()
	if now < (s.safe or 0) then return end
	if s.guard and from then
		local d = (from - root.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude > 0.1 and root.CFrame.LookVector:Dot(d.Unit) > 0.25 then
			n *= Cfg.sword.block
			Net.Fx:FireAllClients("clash", root.Position + d.Unit * 2.5)
			-- меч отбивает выстрел обратно в стрелка
			if mob and mob.m.Parent and mob.c and mob.c.shot then Mobs.dmg(mob, 25, p) end
		end
	end
	s.hurtAt = now
	if from and Gear.block(from, root.Position, n) then return end
	local pal = p:GetAttribute("Pal") == "wall" and 0.75 or 1
	h:TakeDamage(n * (G.class(p).armor or 1) * (G.armor or 1) * pal)
	Net.Fx:FireClient(p, "hurt", from or root.Position)
end
Mobs.hurtP = Gear.hurt

local function ray(p, from, dir, len, fat, turret)
	local skip = { workspace.Live, workspace.Mobs }
	if turret or not Zones.inShip(from) then table.insert(skip, ship) end
	for _, o in Players:GetPlayers() do if o.Character then table.insert(skip, o.Character) end end
	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = skip
	local wall = workspace:Raycast(from, dir * len, rp)
	local d = wall and wall.Distance or len
	rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Mobs.folder }
	-- цель на экране игрока отстаёт от серверной, поэтому луч толстый
	local hit = workspace:Raycast(from, dir * d, rp) or workspace:Spherecast(from, fat, dir * d, rp)
	return hit, hit and hit.Position or from + dir * d, d
end
Gear.ray = ray

local function vec(v) return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e5 end
-- множитель удара; первый удар из невидимости втрое сильнее и снимает её
local function mult(p)
	local s, c = st[p], G.class(p)
	local k = (c.dmg or 1) * (G.dmg or 1) * G.lv(p)
	if s.cloak then
		k *= 3
		Gear.uncloak(p)
	end
	return k
end
function Gear.uncloak(p)
	local s = st[p]
	if s and s.cloak then
		s.cloak = nil
		p:SetAttribute("Cloak", nil)
	end
end
-- все враги на линии выстрела до первой стены
local function line(p, from, dir, range, n, fat)
	local rp = RaycastParams.new()
	rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.World, workspace.Terrain }
	local w = workspace:Raycast(from, dir * range, rp)
	local len, sum, dead, at = w and w.Distance or range, 0, false, nil
	for _, e in table.clone(Mobs.list) do
		local x = e.root.Position - from
		local k = x:Dot(dir)
		if k > 0 and k < len + 3 and (x - dir * k).Magnitude < (e.big and 9 or fat) then
			sum += n
			at = at or e.root.Position
			dead = Mobs.dmg(e, n, p) or dead
		end
	end
	return sum, dead, at, from + dir * len
end

Net.Shoot.OnServerEvent:Connect(function(p, to)
	local s = st[p]
	if not vec(to) or not s or G.mode == "hangar" or G.mode == "end" then return end
	local root, h = G.root(p)
	if not root then return end
	if h.SeatPart == ship.Gunner or h.SeatPart == ship.Helm then Gear.cannon(p, to, h.SeatPart == ship.Helm) return end
	local id = s.slot and s.slot > 0 and s.slot < 3 and gunId(p, s.slot)
	local g = id and Cfg.guns[id]
	if not g then return end
	local now = os.clock()
	-- жетоны вместо жёсткой паузы: сеть присылает честные выстрелы пачками
	s.tok = math.min(2.5, (s.tok or 2) + (now - (s.shotAt or 0)) / g.cd)
	s.shotAt = now
	if s.tok < 0.85 or now < (s.busy or 0) then return end
	if s.fill then s.ammo[s.fill] = nil s.fill = nil end
	local a = s.ammo[id] or g.mag
	if a <= 0 then return end
	s.tok -= 1
	s.ammo[id] = a - 1
	local from = root.Position + Vector3.new(0, 1.6, 0)
	local dir = to - from
	if dir.Magnitude < 0.5 then return end
	dir = dir.Unit
	local c, sum, crit, dead, last = G.class(p), 0, false, false, nil
	-- один выстрел из невидимости усиливается целиком, а не по дробине
	local up_ = rarity(p, s.slot).k * mult(p)
	local ends = {}
	for i = 1, g.n or 1 do
		local d = dir
		if g.n then
			local r = math.rad(g.spread)
			d = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles((math.random() - 0.5) * 2 * r, (math.random() - 0.5) * 2 * r, 0)).LookVector
		end
		if g.pierce then
			local n, k, at, e = line(p, from, d, g.range, g.dmg * up_, 3)
			table.insert(ends, e)
			sum, dead, last = sum + n, dead or k, at
			continue
		end
		local hit, e = ray(p, from, d, g.range, g.n and 0.7 or 1.1)
		table.insert(ends, e)
		if g.boom then
			local n, k = Mobs.blast(e, g.boom, g.dmg * up_, p)
			sum += n
			dead = dead or k
			last = e
		elseif hit then
			local head = hit.Instance.Name == "Head" or hit.Instance.Name == "head" or hit.Instance.Name == "Helmet" or hit.Instance.Name == "Weak"
			local n = g.dmg * up_ * (head and (hit.Instance.Name == "Weak" and 1.4 or 1.7) * (c.crit or 1) or 1)
			local ok, k = Mobs.hit(hit.Instance, n, p)
			if ok and g.burn then Mobs.burn(hit.Instance, 5 * up_, p) end
			if ok and g.slowed then Mobs.chill(hit.Instance, g.slowed, 2.2) end
			if ok and g.chain then Mobs.chain(hit.Position, n * 0.55, g.chain, p, g.col) end
			if k and g.killboom then
				Mobs.blast(hit.Position, g.killboom, n * 0.8, p)
				Net.Fx:FireAllClients("boom", hit.Position, g.killboom * 0.7)
			end
			if ok then sum += n last = hit.Position crit = crit or head dead = dead or k end
		end
	end
	for _, o in Players:GetPlayers() do if o ~= p then Net.Fx:FireClient(o, "gun", p, id, ends) end end
	if sum > 0 then Net.Fx:FireClient(p, "dealt", last, sum, crit, dead) end
end)

Net.Reload.OnServerEvent:Connect(function(p)
	local s = st[p]
	local id = s and s.slot and s.slot > 0 and s.slot < 3 and gunId(p, s.slot)
	local now = os.clock()
	if not id or id == "sword" or not s.ammo or now < (s.busy or 0) then return end
	s.busy = now + Cfg.guns[id].reload * (G.class(p).reload or 1) * 0.9
	s.fill = id
	if p.Character then p.Character:SetAttribute("Reload", now) end
end)

-- перекат: короткая неуязвимость
Net.Roll.OnServerEvent:Connect(function(p)
	local s = st[p]
	local root = G.root(p)
	local now = os.clock()
	if not s or not root or G.mode == "hangar" or now < (s.rollAt or 0) then return end
	s.rollAt = now + 1.1
	s.safe = math.max(s.safe or 0, now + 0.42)
	s.guard = false
	p.Character:SetAttribute("Swing", "roll")
	p.Character:SetAttribute("SwingT", now)
end)

Net.Slot.OnServerEvent:Connect(function(p, n)
	if n ~= 1 and n ~= 2 and n ~= 3 or not st[p] or G.mode == "hangar" then return end
	st[p].busy, st[p].fill = 0, nil
	wield(p, n)
end)

Net.Guard.OnServerEvent:Connect(function(p, on)
	local s = st[p]
	if not s or type(on) ~= "boolean" then return end
	s.guard = on and s.slot == 3
	p:SetAttribute("Guard", s.guard)
	if p.Character then p.Character:SetAttribute("Guarding", s.guard) end
end)

Net.Swing.OnServerEvent:Connect(function(p, i)
	local s = st[p]
	local root = G.root(p)
	if not s or not root or s.slot ~= 3 or i ~= 1 and i ~= 2 and i ~= 3 then return end
	local now = os.clock()
	if now - (s.swingAt or 0) < Cfg.sword.cd * 0.8 then return end
	-- третий удар сильный, поэтому его нельзя слать подряд
	if i == 3 and s.combo ~= 2 then i = 1 end
	s.swingAt, s.combo = now, i
	s.guard = false
	p.Character:SetAttribute("Swing", i)
	p.Character:SetAttribute("SwingT", now)
	task.wait(0.09)
	if not root.Parent then return end
	local c = G.class(p)
	local n, k, at = Mobs.slash(root.Position, root.CFrame.LookVector, Cfg.sword.reach, i == 3 and -0.3 or 0.2, (i == 3 and Cfg.sword.last or Cfg.sword.dmg) * (c.melee or 1) * mult(p), p)
	if n > 0 then
		Net.Fx:FireClient(p, "dealt", at, n, i == 3, k)
		Net.Fx:FireAllClients("clash", at)
		if c.leech then
			local _, h = G.root(p)
			if h then h.Health = math.min(h.MaxHealth, h.Health + c.leech) end
		end
	end
end)

local ab = {}
local function act(p, k)
	p.Character:SetAttribute("Swing", k)
	p.Character:SetAttribute("SwingT", os.clock())
end
local function sees(from, e)
	local d = e.root.Position - from
	local w = workspace:Raycast(from, d * 0.94, Mobs.walls)
	return not w or not w.Instance.CanCollide
end
function ab.nade(p, root, to)
	local from = root.Position + Vector3.new(0, 1.5, 0)
	local d = to - from
	if d.Magnitude > 70 then to = from + d.Unit * 70 elseif d.Magnitude < 1 then to = from + root.CFrame.LookVector * 5 end
	local _, e = ray(p, from, (to - from).Unit, (to - from).Magnitude, 0.6)
	local t = 0.35 + (e - from).Magnitude / 110
	act(p, "throw")
	Net.Fx:FireAllClients("nade", from, e, t)
	task.delay(t, function()
		if not st[p] then return end
		local n, k = Mobs.blast(e, 17, 120 * mult(p), p)
		Net.Fx:FireAllClients("boom", e, 13)
		if n > 0 then Net.Fx:FireClient(p, "dealt", e, n, true, k) end
	end)
end
function ab.field(p, root)
	act(p, "cast")
	local at = root.Position
	Net.Fx:FireAllClients("field", at - Vector3.new(0, 2.9, 0), 15, 8)
	for i = 1, 16 do
		task.delay(i * 0.5, function()
			for _, o in Players:GetPlayers() do
				local r, h = G.root(o)
				if r and (r.Position - at).Magnitude < 15 then h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * 0.06) end
			end
		end)
	end
end
function ab.turret(p, root)
	act(p, "throw")
	local at = root.Position + root.CFrame.LookVector * 5
	local g = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), Mobs.walls)
	Gear.turret(p, g and g.Position or root.Position - Vector3.new(0, 3, 0), 25, 11 * G.lv(p))
end
-- турель на полу: инженер ставит её сам, на обороне колонии её покупают
function Gear.turret(p, at, life, dmg)
	local m = Instance.new("Model")
	m.Name = "Sentry"
	local yaw = p and G.root(p) and G.root(p).CFrame.Rotation or CFrame.new()
	local function bit(size, off, col, mat)
		local b = Instance.new("Part")
		b.Size, b.CFrame, b.Color, b.Material = size, CFrame.new(at + off) * yaw, col, mat or Enum.Material.Metal
		b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.Parent = true, false, false, false, m
		return b
	end
	bit(Vector3.new(3, 0.5, 3), Vector3.new(0, 0.25, 0), Color3.fromRGB(52, 58, 70))
	bit(Vector3.new(0.9, 2.4, 0.9), Vector3.new(0, 1.6, 0), Color3.fromRGB(120, 128, 142))
	local head = bit(Vector3.new(1.7, 1.2, 2.2), Vector3.new(0, 3.2, 0), Color3.fromRGB(232, 176, 40))
	local gun = bit(Vector3.new(0.5, 0.5, 2.6), Vector3.new(0, 3.2, 0), Color3.fromRGB(255, 220, 110), Enum.Material.Neon)
	m.Parent = workspace.Live
	local from, till = head.Position, os.clock() + life
	gun.CFrame = head.CFrame * CFrame.new(0, 0, -1.6)
	task.spawn(function()
		while m.Parent and os.clock() < till and (not p or st[p]) do
			local best, bd
			for _, e in Mobs.list do
				local d = (e.root.Position - from).Magnitude
				if d < (bd or 80) and e.k ~= "mine" and sees(from, e) then best, bd = e, d end
			end
			if best then
				local to = best.root.Position
				head.CFrame = CFrame.lookAt(from, to)
				gun.CFrame = head.CFrame * CFrame.new(0, 0, -1.6)
				Net.Fx:FireAllClients("turret", gun.Position, to)
				Mobs.dmg(best, dmg * (1 + 0.1 * (G.level or 0)), p)
			end
			task.wait(best and 0.28 or 0.4)
		end
		if m.Parent then Net.Fx:FireAllClients("boom", from, 5) m:Destroy() end
	end)
	return m
end
function ab.pierce(p, root, to)
	act(p, "cast")
	local from = root.Position + Vector3.new(0, 1.6, 0)
	local v = to - from
	if v.Magnitude < 1 then return end
	local dir = v.Unit
	local sum, dead, _, e = line(p, from, dir, 280, 280 * mult(p), 4.5)
	Net.Fx:FireAllClients("cannon", from + dir * 3, e, "rail")
	if sum > 0 then Net.Fx:FireClient(p, "dealt", from + dir * math.min((e - from).Magnitude, 30), sum, true, dead) end
end
-- щит держится перед танком и поворачивается вместе с ним
function ab.wall(p, root)
	Gear.dropWall(p)
	act(p, "cast")
	local w = Instance.new("Part")
	w.Name, w.Size, w.Color, w.Material, w.Transparency = "TankWall", Vector3.new(13, 9.5, 0.4), Color3.fromRGB(255, 176, 70), Enum.Material.ForceField, 0
	w.CanCollide, w.CanQuery, w.CanTouch, w.Massless, w.CastShadow = false, false, false, true, false
	w.CFrame = root.CFrame * CFrame.new(0, 1.7, -4.6)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, w, w
	for _, q in { { 13, 9.5, 0, 0, 0.86 }, { 13.4, 0.3, 0, 4.75, 0.1 }, { 13.4, 0.3, 0, -4.75, 0.1 }, { 0.3, 9.5, 6.55, 0, 0.1 }, { 0.3, 9.5, -6.55, 0, 0.1 }, { 13, 0.12, 0, 1.6, 0.6 }, { 13, 0.12, 0, -1.6, 0.6 }, { 0.12, 9.5, 2.2, 0, 0.6 }, { 0.12, 9.5, -2.2, 0, 0.6 } } do
		local b = Instance.new("Part")
		b.Name, b.Size, b.Color, b.Material, b.Transparency = "TankWall", Vector3.new(q[1], q[2], 0.2), Color3.fromRGB(255, 150, 50), Enum.Material.Neon, q[5]
		b.CanCollide, b.CanQuery, b.CanTouch, b.Massless, b.CastShadow = false, false, false, true, false
		b.CFrame = w.CFrame * CFrame.new(q[3], q[4], 0)
		local k = Instance.new("WeldConstraint")
		k.Part0, k.Part1, k.Parent, b.Parent = w, b, b, w
	end
	w.Parent = p.Character
	local hp = 420 * G.lv(p) * (1 + 0.12 * (G.level or 0))
	local q = { part = w, hp = hp, max = hp }
	walls[p] = q
	p:SetAttribute("Wall", workspace:GetServerTimeNow() + 12)
	p:SetAttribute("WallHp", 1)
	Net.Fx:FireAllClients("ring", w.Position, 8, w.Color)
	task.delay(12, function() if walls[p] == q then Gear.dropWall(p) end end)
end
function ab.cloak(p, root)
	local s = st[p]
	local id = {}
	s.cloak = id
	p:SetAttribute("Cloak", workspace:GetServerTimeNow() + 6)
	Net.Fx:FireAllClients("ring", root.Position, 7, Color3.fromRGB(190, 130, 255))
	task.delay(6, function() if st[p] and st[p].cloak == id then Gear.uncloak(p) end end)
end
Gear.hidden = function(p) return st[p] and st[p].cloak ~= nil end
Mobs.hidden = Gear.hidden

Net.Ability.OnServerEvent:Connect(function(p, to)
	local s = st[p]
	local root = G.root(p)
	if not s or not root or not vec(to) or G.mode == "hangar" or G.mode == "end" then return end
	local c, now = G.class(p), workspace:GetServerTimeNow()
	if now < (s.abAt or 0) then return end
	s.abAt = now + c.cd
	p:SetAttribute("AbAt", s.abAt)
	ab[c.ab](p, root, to)
end)

Net.Aim.OnServerEvent:Connect(function(p, a)
	if type(a) ~= "number" or a ~= a or not p.Character then return end
	p.Character:SetAttribute("Aim", math.clamp(a, -1.3, 1.3))
end)

local function born(p, char)
	st[p] = st[p] or {}
	Gear.dropWall(p)
	Gear.uncloak(p)
	local h = char:WaitForChild("Humanoid", 10)
	if not h then return end
	for _ = 1, 60 do if p:GetAttribute("class") then break end task.wait(0.1) end
	if not p:HasAppearanceLoaded() and not game.StarterPlayer:FindFirstChild("StarterCharacter") then
		local t = os.clock()
		while not p:HasAppearanceLoaded() and os.clock() - t < 6 do task.wait(0.1) end
	end
	if p.Character ~= char then return end
	Gear.fit(p)
	if Gear.onBorn then Gear.onBorn(p, char) end
end
local function join(p)
	st[p] = st[p] or {}
	p:SetAttribute("O2", Cfg.oxygen)
	p.CharacterAdded:Connect(function(c) born(p, c) end)
	if p.Character then task.spawn(born, p, p.Character) end
end
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do join(p) end
Players.PlayerRemoving:Connect(function(p) Gear.dropWall(p) st[p] = nil end)

-- вне боя здоровье возвращается само
task.spawn(function()
	while true do
		task.wait(0.5)
		for p, s in st do
			local root, h = G.root(p)
			local rg = root and G.class(p).regen
			if rg and G.mode ~= "hangar" then h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * rg * 0.5) end
			if root and h.Health < h.MaxHealth and os.clock() - (s.hurtAt or 0) > 6 and (p:GetAttribute("O2") or 1) > 0 then
				h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * 0.04)
			end
		end
	end
end)

return Gear
