-- собирает станции из комнат: каждый забег своя планировка, обстановка и задание
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local M = RS.Models
local Art = require(RS.Art)
local rgb, V, CF, A = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local Mat = Enum.Material
local C, H, T = 40, 17, 1.4

local themes = {
	cargo = { wall = rgb(112, 120, 138), low = rgb(66, 74, 92), floor = rgb(74, 80, 94), trim = rgb(255, 138, 42), glow = rgb(255, 206, 140), mobs = { crawler = 3, bomber = 1, gunner = 3, bot = 2 }, boss = "brute",
		props = { "crates", "crates", "crates", "barrier", "machine", "racks", "barrels" }, rooms = { "СКЛАД", "ПОГРУЗКА", "СОРТИРОВКА", "ДИСПЕТЧЕРСКАЯ", "МАСТЕРСКАЯ", "ТРЮМ" }, jobs = { "power", "haul" } },
	bio = { wall = rgb(148, 168, 160), low = rgb(70, 108, 96), floor = rgb(98, 112, 110), trim = rgb(90, 224, 150), glow = rgb(170, 255, 210), mobs = { crawler = 5, spitter = 3, bomber = 2 }, boss = "queen",
		props = { "tank", "tank", "plants", "plants", "desk", "barrier", "bed" }, rooms = { "ТЕПЛИЦА", "ИНКУБАТОР", "ЛАБОРАТОРИЯ", "КАРАНТИН", "ОБРАЗЦЫ", "ПИТОМНИК" }, jobs = { "purge", "cores" } },
	lab = { wall = rgb(130, 142, 168), low = rgb(56, 74, 112), floor = rgb(80, 90, 112), trim = rgb(80, 190, 255), glow = rgb(190, 232, 255), mobs = { bot = 4, sentry = 1, lynx = 2, gunner = 2 }, boss = "bastion",
		props = { "desk", "desk", "racks", "racks", "tank", "machine", "barrier" }, rooms = { "СЕРВЕРНАЯ", "НАБЛЮДЕНИЕ", "РЕАКТОР", "АРХИВ", "СВЯЗЬ", "ИСПЫТАНИЯ" }, jobs = { "hack", "haul", "cores" } },
	mine = { wall = rgb(126, 104, 86), low = rgb(78, 62, 54), floor = rgb(92, 78, 68), trim = rgb(90, 220, 235), glow = rgb(255, 226, 180), mobs = { crawler = 4, spitter = 2, bomber = 2, brute = 0.5 }, boss = "brute", rock = true,
		props = { "ore", "ore", "ore", "crates", "machine", "barrier", "barrels" }, rooms = { "ШТОЛЬНЯ", "ДРОБИЛКА", "ПЕЧЬ", "ЗАБОЙ", "СКЛАД РУДЫ", "ЛИФТОВАЯ" }, jobs = { "cores", "haul", "purge" } },
	pirate = { wall = rgb(104, 62, 62), low = rgb(54, 34, 40), floor = rgb(70, 60, 64), trim = rgb(255, 70, 60), glow = rgb(255, 180, 140), mobs = { gunner = 4, raider = 3, shield = 2, grenadier = 1.5, sniper = 1 }, boss = "bastion",
		props = { "crates", "barrels", "bed", "barrier", "barrier", "desk", "racks" }, rooms = { "КАЗАРМА", "ОРУЖЕЙНАЯ", "ТАВЕРНА", "ДОБЫЧА", "КАРЦЕР", "ШТАБ" }, jobs = { "hack", "rescue", "power" } },
	dark = { wall = rgb(58, 48, 84), low = rgb(34, 26, 52), floor = rgb(48, 42, 70), trim = rgb(190, 100, 255), glow = rgb(214, 170, 255), mobs = { lynx = 3, bot = 3, shield = 2, sniper = 1 }, boss = "bastion",
		props = { "barrier", "machine", "tank", "racks" }, rooms = { "???", "АНОМАЛИЯ" }, jobs = { "arena" } },
}
local St = { themes = themes }

local function part(par, size, cf, col, mat, solid)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, cf, col, mat or Mat.SmoothPlastic
	p.Anchored, p.CanTouch, p.TopSurface, p.BottomSurface = true, false, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if solid == false then p.CanCollide, p.CanQuery, p.CastShadow = false, false, false end
	p.Parent = par
	return p
end
local function cyl(par, d, h, cf, col, mat, solid)
	local p = part(par, V(h, d, d), cf * A(0, 0, math.pi / 2), col, mat, solid)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local function lamp(p, col, r, b)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = col, r, b, p
end
local function mark(par, name, at, t)
	local p = part(par, V(1, 0.2, 1), CF(at), rgb(255, 255, 255), nil, false)
	p.Name, p.Transparency = name, 1
	for k, v in t or {} do p:SetAttribute(k, v) end
	return p
end
local function prompt(p, name, act, obj, hold, dist)
	local q = Instance.new("ProximityPrompt")
	q.Name, q.ActionText, q.ObjectText, q.HoldDuration, q.MaxActivationDistance = name, act, obj, hold or 0.8, dist or 11
	q.RequiresLineOfSight, q.Style, q.Parent = false, Enum.ProximityPromptStyle.Custom, p
	return q
end
St.part, St.cyl, St.lamp, St.mark, St.prompt = part, cyl, lamp, mark, prompt

local function rock(size, col)
	local k = M.Rock:Clone()
	for _, x in k:GetDescendants() do
		if x:IsA("SurfaceAppearance") then x:Destroy()
		elseif x:IsA("BasePart") then
			x.Anchored, x.CanTouch, x.Color, x.Material = true, false, col, Mat.Slate
			if x:IsA("MeshPart") then x.TextureID = "" end
		end
	end
	local _, s = k:GetBoundingBox()
	k:ScaleTo(k:GetScale() * size / math.max(s.X, s.Z))
	return k
end

-- мебель из кораблей, если она уже загружена в плейс
local function kit(par, id, cf)
	local f = M:FindFirstChild("Props")
	local m = f and f:FindFirstChild(id)
	if not m then return end
	m = m:Clone()
	m:PivotTo(cf)
	m.Parent = par
	return m
end

local props = {}
function props.crates(m, cf, t, r)
	if kit(m, ({ "cargoA", "cargoB", "cargoC" })[r:NextInteger(1, 3)], cf * A(0, math.pi / 2 * r:NextInteger(0, 3), 0)) then return end
	local n = r:NextInteger(3, 5)
	for i = 1, n do
		local s = r:NextNumber(3.4, 4.8)
		local up = i > 3
		local at = up and V(-1.5, 4.4 + s / 2, -1.2) or V((i % 2) * 5 - 3, s / 2, i > 2 and 3.6 or -1.8)
		local c = cf * CF(at) * A(0, r:NextNumber(-0.25, 0.25), 0)
		part(m, V(s, s, s), c, i % 2 == 0 and t.low or t.trim:Lerp(t.low, 0.55), Mat.Metal)
		part(m, V(s + 0.16, 0.5, s + 0.16), c * CF(0, s * 0.3, 0), t.low, Mat.Metal, false)
		part(m, V(s + 0.16, 0.5, s + 0.16), c * CF(0, -s * 0.3, 0), t.low, Mat.Metal, false)
		part(m, V(s * 0.4, s * 0.16, 0.12), c * CF(0, 0, -s / 2 - 0.04), t.glow, Mat.Neon, false)
	end
end
function props.barrier(m, cf, t)
	for i = -1, 1, 2 do
		local c = cf * CF(i * 2.6, 0, i * 1.6)
		part(m, V(6.4, 3.6, 1.5), c * CF(0, 1.8, 0), t.low, Mat.Metal)
		part(m, V(6.6, 0.5, 1.8), c * CF(0, 3.7, 0), t.trim, nil)
		part(m, V(5.4, 0.25, 0.1), c * CF(0, 2.4, -0.8), t.glow, Mat.Neon, false)
	end
end
function props.barrels(m, cf, t, r)
	for i = 0, 4 do
		local a = i * 1.26
		local at = i == 0 and V(0, 0, 0) or V(math.cos(a) * 3.4, 0, math.sin(a) * 3.4)
		local col = i % 2 == 0 and t.trim or t.low
		cyl(m, 2.7, 4, cf * CF(at + V(0, 2, 0)), col, Mat.Metal)
		cyl(m, 2.86, 0.3, cf * CF(at + V(0, 2.9, 0)), t.low, Mat.Metal, false)
		cyl(m, 2.86, 0.3, cf * CF(at + V(0, 1.1, 0)), t.low, Mat.Metal, false)
	end
end
function props.racks(m, cf, t, r)
	if kit(m, "racks", cf * A(0, math.pi / 2 * r:NextInteger(0, 3), 0)) then return end
	for i = -1, 1 do
		local c = cf * CF(i * 4.2, 0, 0)
		part(m, V(3.6, 9, 3), c * CF(0, 4.5, 0), rgb(36, 40, 52), Mat.Metal)
		for k = 0, 4 do part(m, V(2.8, 0.22, 0.1), c * CF(0, 1.8 + k * 1.5, -1.54), (k + i) % 3 == 0 and t.trim or t.glow, Mat.Neon, false) end
	end
end
function props.desk(m, cf, t, r)
	if r:NextNumber() < 0.6 and kit(m, ({ "console", "ops", "pilot" })[r:NextInteger(1, 3)], cf * A(0, math.pi / 2 * r:NextInteger(0, 3), 0)) then return end
	part(m, V(9, 2.9, 3.4), cf * CF(0, 1.45, 0), t.low, Mat.Metal)
	part(m, V(9.4, 0.35, 3.8), cf * CF(0, 3.05, 0), rgb(40, 46, 60), Mat.Metal)
	for i = -1, 1 do
		local s = part(m, V(2.5, 1.7, 0.12), cf * CF(i * 2.9, 4.7, 0.9) * A(-0.2, 0, 0), t.trim, Mat.Neon, false)
		s.Transparency = 0.35
		part(m, V(0.25, 1, 0.25), cf * CF(i * 2.9, 3.6, 1.1), rgb(30, 34, 44), Mat.Metal, false)
	end
	part(m, V(2.6, 0.5, 2.6), cf * CF(0, 1.9, -4.2), rgb(40, 46, 60))
	part(m, V(2.6, 3, 0.4), cf * CF(0, 3.4, -5.4), rgb(40, 46, 60))
	cyl(m, 0.7, 1.8, cf * CF(0, 0.9, -4.2), rgb(90, 98, 116), Mat.Metal)
end
function props.machine(m, cf, t)
	part(m, V(10, 1, 7), cf * CF(0, 0.5, 0), t.low, Mat.Metal)
	local b = cyl(m, 5.4, 8.6, cf * CF(0, 4, 0) * A(0, 0, math.pi / 2), rgb(120, 128, 146), Mat.Metal)
	for i = -1, 1 do cyl(m, 5.9, 0.7, cf * CF(i * 2.8, 4, 0) * A(0, 0, math.pi / 2), i == 0 and t.trim or t.low, Mat.Metal, false) end
	cyl(m, 3.4, 0.3, cf * CF(-4.5, 4, 0) * A(0, 0, math.pi / 2), t.glow, Mat.Neon, false)
	cyl(m, 1.1, H - 6.6, cf * CF(3, 6.6 + (H - 6.6) / 2, 0), t.wall, Mat.Metal, false)
	lamp(b, t.glow, 14, 0.8)
end
function props.tank(m, cf, t, r)
	for i = -1, 1, 2 do
		local c = cf * CF(i * 3.6, 0, 0)
		cyl(m, 5.4, 1.4, c * CF(0, 0.7, 0), t.low, Mat.Metal)
		cyl(m, 5.4, 1.4, c * CF(0, 10.3, 0), t.low, Mat.Metal)
		local g = cyl(m, 4.8, 8.2, c * CF(0, 5.5, 0), t.trim, Mat.Glass)
		g.Transparency = 0.45
		local q = part(m, V(1.6, 1.6, 1.6), c * CF(0, 5 + r:NextNumber(-1, 1), 0), t.glow, Mat.Neon, false)
		q.Shape = Enum.PartType.Ball
		lamp(q, t.trim, 12, 0.7)
		-- в биолаборатории в колбах сидят ползуны
		if t == themes.bio then
			q:Destroy()
			local ks = M.Crawler.Kinds:GetChildren()
			local k = ks[r:NextInteger(1, #ks)]:Clone()
			local _, s = k:GetBoundingBox()
			k:ScaleTo(3.6 / math.max(s.X, s.Y, s.Z))
			k:PivotTo(c * CF(0, 5.2, 0) * A(0, r:NextNumber(0, 6), r:NextNumber(-0.4, 0.4)))
			for _, x in k:GetDescendants() do if x:IsA("BasePart") then x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch = true, false, false, false end end
			k.Name, k.Parent = "Jar", m
		end
	end
end
function props.plants(m, cf, t, r)
	part(m, V(11, 1.8, 5.4), cf * CF(0, 0.9, 0), rgb(226, 232, 230))
	part(m, V(10.2, 0.4, 4.6), cf * CF(0, 1.8, 0), rgb(72, 52, 40), Mat.Ground)
	for i = -1, 1 do
		local p = M.Plant:Clone()
		for _, x in p:GetDescendants() do if x:IsA("BasePart") then x.Anchored, x.CanCollide, x.CanQuery = true, false, false end end
		p:ScaleTo(p:GetScale() * r:NextNumber(0.7, 1.1))
		local bc, bs = p:GetBoundingBox()
		p:PivotTo(cf * CF(i * 3.3, 1.9 + bs.Y / 2, 0) * A(0, r:NextNumber(0, 6), 0) * bc:ToObjectSpace(p:GetPivot()))
		p.Parent = m
	end
	part(m, V(10, 0.25, 0.4), cf * CF(0, 11, 0), t.glow, Mat.Neon, false)
end
function props.bed(m, cf, t, r)
	if kit(m, r:NextNumber() < 0.5 and "bunk" or "medbed", cf * A(0, math.pi / 2 * r:NextInteger(0, 3), 0)) then return end
	for i = -1, 1, 2 do
		local c = cf * CF(i * 3.6, 0, 0)
		for k = 0, 1 do
			part(m, V(4, 0.6, 9), c * CF(0, 1.6 + k * 4, 0), rgb(140, 148, 164), Mat.Metal)
			part(m, V(3.6, 0.7, 8.4), c * CF(0, 2.2 + k * 4, 0), t.trim:Lerp(rgb(40, 50, 70), 0.6), Mat.Fabric, false)
			part(m, V(3, 0.6, 1.8), c * CF(0, 2.8 + k * 4, 3), rgb(236, 236, 230), Mat.Fabric, false)
		end
		for k = -1, 1, 2 do part(m, V(0.4, 8, 0.4), c * CF(1.9, 4, k * 4.3), t.low, Mat.Metal, false) part(m, V(0.4, 8, 0.4), c * CF(-1.9, 4, k * 4.3), t.low, Mat.Metal, false) end
	end
end
function props.ore(m, cf, t, r)
	local k = rock(r:NextNumber(8, 11), rgb(104, 88, 78))
	k:PivotTo(cf * CF(0, 1.6, 0) * A(0, r:NextNumber(0, 6), 0))
	k.Parent = m
	for i = 1, 3 do
		local a = i * 2.1 + r:NextNumber(0, 1)
		local w = part(m, V(1.1, r:NextNumber(3, 6), 1.1), cf * CF(math.cos(a) * 4.4, 2, math.sin(a) * 4.4) * A(r:NextNumber(-0.5, 0.5), a, r:NextNumber(-0.5, 0.5)), t.trim, Mat.Neon, false)
		if i == 1 then lamp(w, t.trim, 13, 1.1) end
	end
	mark(m, "Crystal", (cf * CF(6.4, 1.6, 0)).Position)
	local x = m:FindFirstChild("Crystal")
	x.Size, x.Transparency, x.Color, x.Material = V(1.3, 2.4, 1.3), 0, rgb(120, 230, 255), Mat.Neon
	x.Name = "Crystal"
	x.Parent = m
end

local function sign(par, cf, s, col)
	local p = part(par, V(9, 1.9, 0.3), cf, rgb(18, 20, 28), nil, false)
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance, g.Parent = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0, 120, p
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextScaled, t.TextColor3, t.Text = UDim2.fromScale(1, 1), 1, true, col, s
	t.FontFace, t.Parent = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold), g
end
St.sign = sign

-- глухая стена: панели, трубы, экран, вентиляция, иллюминатор или эмблема
local function gloss(m, f, t, r, outer)
	local tone = t.wall:Lerp(t.low, 0.28)
	for i = -1, 1 do
		local at = f * CF(i * 12.2, 8.6, 0)
		local k = r:NextNumber()
		if outer and k < 0.42 then
			-- иллюминатор: за стеклом туманность
			part(m, V(10.2, 7.4, 0.5), at, t.low, Mat.Metal, false)
			local g = part(m, V(8.8, 6, 0.6), at, rgb(8, 10, 20), nil, false)
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				local s = Instance.new("SurfaceGui")
				s.Face, s.LightInfluence, s.CanvasSize, s.MaxDistance, s.Parent = face, 0, Vector2.new(440, 300), 140, g
				local q = Instance.new("ImageLabel")
				q.Size, q.BackgroundTransparency, q.Image, q.ScaleType, q.Parent = UDim2.fromScale(1, 1), 1, Art.sky[r:NextInteger(1, 3)][({ "Ft", "Bk", "Lf", "Rt" })[r:NextInteger(1, 4)]], Enum.ScaleType.Crop, s
			end
			part(m, V(0.4, 6, 0.8), at, t.low, Mat.Metal, false)
		elseif k < 0.56 then
			part(m, V(10, 7, 0.4), at, rgb(26, 30, 42), Mat.Metal, false)
			local s = part(m, V(8.8, 5.8, 0.5), at, t.trim:Lerp(rgb(20, 30, 50), 0.55), Mat.Neon, false)
			s.Transparency = 0.15
			for q = 0, 3 do part(m, V(r:NextNumber(2, 7.4), 0.35, 0.6), at * CF(0, 1.9 - q * 1.25, 0), t.glow, Mat.Neon, false) end
		elseif k < 0.7 then
			part(m, V(9, 6.4, 0.4), at, rgb(30, 34, 46), Mat.Metal, false)
			for q = 0, 4 do part(m, V(8.4, 0.5, 0.9), at * CF(0, 2.4 - q * 1.2, 0) * A(0.5, 0, 0), t.low, Mat.Metal, false) end
		else
			part(m, V(10.4, 8.4, 0.35), at, tone, Mat.Metal, false)
			part(m, V(10.4, 0.5, 0.5), at * CF(0, -3, 0), t.trim, nil, false)
		end
	end
	for i = -1, 1, 2 do part(m, V(0.9, 13, 0.9), f * CF(i * 6.1, 7.5, 0), t.low, Mat.Metal, false) end
	for i = 0, 1 do cyl(m, 0.8, C - 3, f * CF(0, 14 + i * 1.3, 0) * A(0, 0, math.pi / 2), i == 0 and t.trim or rgb(120, 128, 146), Mat.Metal, false) end
end
local function key(i, j) return i * 10 + j end
local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- план: вход, коридор, большой зал и комнаты вокруг него
local function plan(r, want, dark)
	local used, link = {}, {}
	local function add(i, j) local c = used[key(i, j)] if not c then c = { i = i, j = j } used[key(i, j)] = c end return c end
	local function join(a, b) link[key(a.i, a.j) .. ":" .. key(b.i, b.j)] = true link[key(b.i, b.j) .. ":" .. key(a.i, a.j)] = true end
	local s, q = add(0, 0), add(1, 0)
	join(s, q)
	local hall = {}
	local r0, r1, i1 = -1, 1, 4
	if not dark then r0 = r:NextInteger(-1, 0) r1, i1 = r0 + 1, 3 end
	for i = 2, i1 do for j = r0, r1 do local c = add(i, j) c.hall = true table.insert(hall, c) end end
	join(q, used[key(2, 0)])
	local n = 2 + #hall
	while n < want do
		local all = {}
		for _, c in used do for _, d in dirs do
			local i, j = c.i + d[1], c.j + d[2]
			if i >= 0 and i <= 4 and math.abs(j) <= 1 and not used[key(i, j)] and not (c.i == 0 and c.j == 0) then table.insert(all, { c, i, j }) end
		end end
		if #all == 0 then break end
		table.sort(all, function(a, b) return key(a[2], a[3]) * 100 + key(a[1].i, a[1].j) < key(b[2], b[3]) * 100 + key(b[1].i, b[1].j) end)
		local x = all[r:NextInteger(1, #all)]
		join(x[1], add(x[2], x[3]))
		n += 1
	end
	-- пара лишних проходов, чтобы можно было обойти врагов
	for _, c in used do for _, d in dirs do
		local o = used[key(c.i + d[1], c.j + d[2])]
		if o and not (c.hall and o.hall) and c.i > 0 and o.i > 0 and r:NextNumber() < 0.22 then join(c, o) end
	end end
	s.d = 0
	local open = { s }
	while #open > 0 do
		local c = table.remove(open, 1)
		for _, d in dirs do
			local o = used[key(c.i + d[1], c.j + d[2])]
			if o and not o.d and (link[key(c.i, c.j) .. ":" .. key(o.i, o.j)] or c.hall and o.hall) then o.d = c.d + 1 table.insert(open, o) end
		end
	end
	local list = {}
	for _, c in used do table.insert(list, c) end
	table.sort(list, function(a, b) return a.d * 100 + key(a.i, a.j) < b.d * 100 + key(b.i, b.j) end)
	return used, link, list, hall
end

function St.tunnel(m, o, t)
	local w, l = t.wall, t.low
	part(m, V(21, 1, 10), o * CF(10, -0.5, 0), t.floor, Mat.DiamondPlate)
	part(m, V(21, 1, 10), o * CF(10, 10, 0), l, Mat.Metal)
	for k = -1, 1, 2 do
		part(m, V(21, 10.5, 1), o * CF(10, 4.75, k * 5), w)
		part(m, V(21, 0.4, 0.3), o * CF(10, 1.2, k * 4.4), t.trim, Mat.Neon, false)
		for i = 0, 2 do part(m, V(1, 10.6, 1.6), o * CF(1.5 + i * 8, 4.8, k * 4.6), l, Mat.Metal, false) end
	end
	local a = part(m, V(10, 0.3, 1.4), o * CF(10, 9.4, 0), t.glow, Mat.Neon, false)
	lamp(a, t.glow, 22, 1)
	local g = part(m, V(22, 12.4, 10), o * CF(10, 4.7, 0), w, nil, false)
	g.Name, g.Transparency = "Grav", 1
end
-- ключевая вещь станции: заряд для реактора под полем
function St.cell(m, at, n)
	cyl(m, 6, 1.4, CF(at + V(0, 0.7, 0)), rgb(54, 60, 76), Mat.Metal)
	cyl(m, 4.6, 0.3, CF(at + V(0, 1.5, 0)), rgb(110, 240, 255), Mat.Neon, false)
	local k = cyl(m, 1.8, 3.4, CF(at + V(0, 4.4, 0)), rgb(90, 240, 255), Mat.Neon, false)
	k.Name = "Key"
	k:SetAttribute("N", n)
	lamp(k, rgb(90, 240, 255), 16, 1.1)
	for i = -1, 1, 2 do
		local c = cyl(k, 2.4, 0.7, CF(at + V(0, 4.4 + i * 1.9, 0)), rgb(196, 206, 226), Mat.Metal, false)
		c.Name = "Cap"
	end
	local s = part(m, V(8.6, 8.6, 8.6), CF(at + V(0, 4, 0)), rgb(255, 90, 90), Mat.ForceField, false)
	s.Shape, s.Name = Enum.PartType.Ball, "Shield"
	s:SetAttribute("N", n)
	return k, s
end

local function shell(m, o, t, used, link, list, r)
	local names, ni = table.clone(t.rooms), 0
	r:Shuffle(names)
	for _, c in list do
		ni += 1
		c.name = c.d == 0 and "ШЛЮЗ" or c.hall and "ГЛАВНЫЙ ЗАЛ" or names[(ni - 1) % #names + 1]
	end
	for _, c in list do
		local cx, cz = 20.6 + C / 2 + c.i * C, c.j * C
		c.cf = o * CF(cx, 0, cz)
		local h = c.hall and H + 11 or H
		-- пол плитами двух тонов и дорожка
		part(m, V(C, 1, C), c.cf * CF(0, -0.5, 0), t.floor, t.rock and Mat.Rock or Mat.Metal)
		if not t.rock then
			for a = -1, 1, 2 do for b = -1, 1, 2 do part(m, V(14, 0.12, 14), c.cf * CF(a * 11.6, 0.03, b * 11.6), t.floor:Lerp(t.low, 0.45), Mat.DiamondPlate, false) end end
		end
		part(m, V(C, 1, C), c.cf * CF(0, h + 0.5, 0), t.low, t.rock and Mat.Rock or Mat.Metal)
		for k = -1, 1, 2 do
			part(m, V(C, 1.6, 1.6), c.cf * CF(0, h - 0.8, k * 9), t.wall:Lerp(t.low, 0.4), Mat.Metal, false)
			local l = part(m, V(12, 0.3, 1.8), c.cf * CF(0, h - 0.3, k * 13.5), t.glow, Mat.Neon, false)
			if k == 1 or c.hall then lamp(l, t.glow:Lerp(rgb(255, 250, 242), 0.72), 44, c.hall and 1 or 1.1) end
		end
		for q, d in dirs do
			local n = used[key(c.i + d[1], c.j + d[2])]
			if n and c.hall and n.hall then continue end
			-- общую стену строит только одна из соседних комнат
			local mine = not n or key(c.i, c.j) < key(n.i, n.j)
			local w = c.cf * CF(d[1] * C / 2, 0, d[2] * C / 2) * A(0, d[1] ~= 0 and math.pi / 2 or 0, 0)
			local top = n and math.max(h, n.hall and H + 11 or H) or h
			local door = n and link[key(c.i, c.j) .. ":" .. key(n.i, n.j)] or c.d == 0 and d[1] == -1
			if mine then
				if door then
					for k = -1, 1, 2 do part(m, V(14, top, T), w * CF(k * 13, top / 2, 0), t.wall, t.rock and Mat.Slate or nil) end
					part(m, V(12, top - 10.5, T), w * CF(0, 10.5 + (top - 10.5) / 2, 0), t.wall, t.rock and Mat.Slate or nil)
					for k = -1, 1, 2 do
						part(m, V(0.9, 10.5, T + 0.8), w * CF(k * 5.7, 5.25, 0), t.low, Mat.Metal, false)
						part(m, V(0.24, 9.6, T + 1), w * CF(k * 5.3, 5, 0), t.trim, Mat.Neon, false)
					end
					part(m, V(12.4, 1, T + 0.8), w * CF(0, 10.4, 0), t.low, Mat.Metal, false)
				else
					local win = not n and not t.rock and c.d > 0 and (q + ni) % 2 == 0 and not c.hall
					if win then
						part(m, V(C, 4, T), w * CF(0, 2, 0), t.wall)
						part(m, V(C, h - 13, T), w * CF(0, 13 + (h - 13) / 2, 0), t.wall)
						for k = -1, 1, 2 do part(m, V(8, 9, T), w * CF(k * 16, 8.5, 0), t.wall) end
						part(m, V(24, 9, 0.4), w * CF(0, 8.5, 0), rgb(150, 200, 230), Mat.Glass).Transparency = 0.75
						for k = -1, 1 do part(m, V(0.7, 9, T + 0.4), w * CF(k * 8, 8.5, 0), t.low, Mat.Metal, false) end
					else
						part(m, V(C, top, T), w * CF(0, top / 2, 0), t.wall, t.rock and Mat.Slate or nil)
					end
				end
			end
			-- отделка со своей стороны: цоколь, полоса и подпись над дверью
			local inn = -d[1] * (d[1] ~= 0 and 1 or 0) - d[2] * (d[2] ~= 0 and 1 or 0)
			local f = c.cf * CF(d[1] * (C / 2 - T / 2 - 0.15), 0, d[2] * (C / 2 - T / 2 - 0.15)) * A(0, d[1] ~= 0 and math.pi / 2 or 0, 0)
			if door then for k = -1, 1, 2 do part(m, V(13.4, 3, 0.4), f * CF(k * 13.2, 1.5, 0), t.low, Mat.Metal, false) end
			else part(m, V(C - 1, 3, 0.4), f * CF(0, 1.5, 0), t.low, Mat.Metal, false) part(m, V(C - 6, 0.3, 0.5), f * CF(0, 3.3, 0), t.trim, Mat.Neon, false) if not t.rock then gloss(m, f, t, r, not n) end end
			if door and n then
				local look = CFrame.lookAt((c.cf * CF(d[1] * (C / 2 - 1.4), 12, d[2] * (C / 2 - 1.4))).Position, (c.cf * CF(0, 12, 0)).Position)
				sign(m, look, n.name, t.glow)
			end
		end
	end
end

-- снаружи станция тоже должна читаться издалека
local function outside(m, o, t, id, list, r)
	local mid = o * CF(20.6 + C * 2.5, 0, 0)
	-- крыша зала выше остальных, вещи на крыше стоят на своей высоте
	local function roof(cf)
		for _, c in list do
			local l = c.cf:PointToObjectSpace(cf.Position)
			if math.abs(l.X) < C / 2 + 3 and math.abs(l.Z) < C / 2 + 3 and c.hall then return cf * CF(0, 11, 0) end
		end
		return cf
	end
	part(m, V(C * 4.6, 3, 34), mid * CF(0, -3, 0), t.low, Mat.Metal)
	for i = -2, 2 do part(m, V(3, 5, 96), mid * CF(i * C, -4, 0), t.wall, Mat.Metal) end
	if id == "mine" then
		for i = 1, 16 do
			local a = i / 16 * 6.283
			local k = rock(r:NextNumber(60, 95), rgb(116, 98, 86))
			for _, x in k:GetDescendants() do if x:IsA("BasePart") then x.CanCollide, x.CanQuery = false, false end end
			local at = mid * CF(math.cos(a) * 118 + 14, -30 + (i % 3) * 8, math.sin(a) * 92)
			if math.abs(math.sin(a) * 92) < 30 and math.cos(a) < 0 then at *= CF(0, -48, 0) end
			k:PivotTo(CF(at.Position) * A(r:NextNumber(0, 6), r:NextNumber(0, 6), 0))
			k.Parent = m
		end
		return
	end
	-- солнечные крылья, мачта, тарелка и огни
	for k = -1, 1, 2 do
		local at = mid * CF(0, 4, k * 78)
		part(m, V(4, 3, 40), mid * CF(0, 4, k * 72), t.wall, Mat.Metal, false)
		for i = -2, 2 do
			part(m, V(26, 0.8, 34), mid * CF(i * 28, 4, k * 108), id == "pirate" and rgb(60, 24, 28) or id == "dark" and rgb(40, 20, 70) or rgb(30, 54, 120), Mat.Glass, false)
			part(m, V(27, 0.5, 1), mid * CF(i * 28, 4.6, k * 108), t.trim, nil, false)
		end
		part(m, V(142, 1.6, 2), mid * CF(0, 4, k * 90), t.low, Mat.Metal, false)
	end
	local hy = H + 11
	part(m, V(3, 34, 3), mid * CF(10, hy + 17, 0), t.wall, Mat.Metal, false)
	part(m, V(14, 1.4, 1.4), mid * CF(10, hy + 22, 0), t.low, Mat.Metal, false)
	local b = part(m, V(3, 3, 3), mid * CF(10, hy + 36, 0), t.trim, Mat.Neon, false)
	b.Shape = Enum.PartType.Ball
	lamp(b, t.trim, 60, 3)
	for i = -2, 2 do
		local q = part(m, V(5, 3, 5), roof(mid * CF(i * C, H + 2.2, (i % 2 == 0 and 1 or -1) * 24)), t.wall, Mat.Metal, false)
		part(m, V(2, 5, 2), q.CFrame * CF(3, 3, 1), t.low, Mat.Metal, false)
	end
	if id == "lab" then
		for i = 0, 23 do
			local a = i / 24 * 6.283
			part(m, V(9, 6, 34), mid * A(0, 0, 0) * CF(0, 12, 0) * A(0, a, 0) * CF(128, 0, 0), i % 4 == 0 and t.trim or t.wall, Mat.Metal, false)
		end
	elseif id == "bio" then
		local d = part(m, V(70, 70, 70), mid * CF(0, H + 2, 0), rgb(150, 255, 210), Mat.Glass, false)
		d.Shape, d.Transparency = Enum.PartType.Ball, 0.72
	elseif id == "cargo" then
		for i = 0, 11 do part(m, V(18, 9, 9), roof(mid * CF(-60 + i % 6 * 24, H + 6 + i // 6 * 10, -30)), i % 3 == 0 and t.trim or i % 3 == 1 and rgb(60, 110, 170) or t.low, Mat.Metal, false) end
	elseif id == "pirate" or id == "dark" then
		for i = 0, 9 do
			local a = i / 10 * 6.283
			local s = part(m, V(5, 46, 5), mid * CF(math.cos(a) * 96, 10, math.sin(a) * 60) * A(math.sin(a) * 0.6, 0, -math.cos(a) * 0.6), i % 2 == 0 and t.low or t.wall, Mat.Metal, false)
			part(m, V(1.6, 6, 1.6), s.CFrame * CF(0, 25, 0), t.trim, Mat.Neon, false)
		end
	end
end

local function pickw(r, w)
	local sum, ks = 0, {}
	for k, n in w do sum += n table.insert(ks, k) end
	table.sort(ks)
	local x = r:NextNumber() * sum
	for _, k in ks do x -= w[k] if x <= 0 then return k end end
	return ks[1]
end

local function gen(m, cf, t, i)
	cyl(m, 7, 1, cf * CF(0, 0.5, 0), rgb(48, 54, 68), Mat.Metal)
	local g = cyl(m, 4, 6, cf * CF(0, 4, 0), rgb(120, 128, 146), Mat.Metal)
	g.Name = "Gen"
	g:SetAttribute("I", i)
	for k = 0, 2 do
		local l = cyl(m, 4.3, 0.4, cf * CF(0, 2.4 + k * 1.6, 0), rgb(255, 80, 64), Mat.Neon, false)
		l.Name = "GenLamp"
	end
	lamp(m.GenLamp, rgb(255, 120, 90), 14, 1.2)
	prompt(g, "Power", "Запустить", "Генератор", 1.2, 12)
	return g
end
St.gen = gen

-- n номер места, dock точка причала, seed задаёт планировку
function St.build(n, dock, seed, job)
	local id = Cfg.stops[n].theme
	local t = themes[id]
	local r = Random.new(seed)
	job = job or t.jobs[r:NextInteger(1, #t.jobs)]
	local m = Instance.new("Model")
	m.Name = "S" .. n
	local d = part(m, V(1, 1, 1), CF(dock), rgb(0, 0, 0), nil, false)
	d.Name, d.Transparency = "Dock", 1
	d:SetAttribute("N", n)
	d:SetAttribute("Title", Cfg.stops[n].kind)
	m.PrimaryPart = d
	local o = CF(dock + V(12.4, 0, 8))
	St.tunnel(m, o, t)
	local dark = id == "dark"
	local used, link, list, hall = plan(r, dark and 11 or r:NextInteger(10, 11), dark)
	shell(m, o, t, used, link, list, r)
	outside(m, o, t, id, list, r)
	local g = part(m, V(C * 5 + 2, H + 13, C * 3 + 2), o * CF(20.6 + C * 2.5, (H + 11) / 2, 0), t.wall, nil, false)
	g.Name, g.Transparency = "Grav", 1
	part(m, V(1, 1, 1), CF(dock + V(20, 30, 8)), t.trim, Mat.Neon, false).Name = "Beacon"

	-- где что лежит: заряд в самой дальней комнате, цели разнесены по станции
	local rooms = {}
	for _, c in list do if c.d > 0 and not c.hall and c.i ~= 1 or c.d > 0 and not c.hall and c.j ~= 0 then table.insert(rooms, c) end end
	local last = dark and { cf = used[key(3, 0)].cf, d = 3 } or rooms[#rooms]
	local goals = {}
	for i = #rooms - 1, 1, -1 do if #goals < 3 then table.insert(goals, rooms[i]) end end
	for _, c in hall do if #goals < 3 then table.insert(goals, c) end end
	local center = CF((hall[1].cf.Position + hall[#hall].cf.Position) / 2)
	St.cell(m, last.cf.Position, n)
	if job == "power" then
		for i, c in goals do gen(m, c.cf, t, i) end
	elseif job == "hack" then
		local q = last.cf * CF(9, 0, 9)
		part(m, V(6, 4.2, 3), q * CF(0, 2.1, 0), t.low, Mat.Metal)
		local s = part(m, V(5.4, 3.4, 0.2), q * CF(0, 6, 0.6) * A(-0.2, 0, 0), rgb(255, 90, 80), Mat.Neon, false)
		s.Name = "Term"
		for _, f in { "Front", "Back" } do
			local g = Instance.new("SurfaceGui")
			g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.Parent = Enum.NormalId[f], Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0, s
			local t = Instance.new("TextLabel")
			t.Size, t.BackgroundTransparency, t.TextSize, t.TextColor3, t.Text = UDim2.fromScale(1, 1), 1, 40, rgb(40, 14, 20), "ТЕРМИНАЛ\nдоступ закрыт"
			t.FontFace, t.Parent = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold), g
		end
		prompt(s, "Hack", "Взломать", "Терминал", 1.2, 13)
	elseif job == "cores" then
		for _, c in goals do mark(m, "Mob", c.cf.Position, { Stop = n, Kind = "core", Wave = 0 }) end
	elseif job == "haul" then
		for i, c in goals do
			local b = part(m, V(2.2, 3, 2.2), c.cf * CF(0, 1.9, 0), rgb(255, 206, 80), Mat.Neon, false)
			b.Name = "Battery"
			part(m, V(5, 0.8, 5), c.cf * CF(0, 0.2, 0), t.low, Mat.Metal, false)
			lamp(b, b.Color, 16, 1.6)
			prompt(b, "Grab", "Взять", "Батарея", 0.4, 11)
		end
		local x = cyl(m, 9, 2, center * CF(0, 1, 0), t.low, Mat.Metal)
		x.Name = "Machine"
		for i = 1, 3 do
			local a = i * 2.094
			local s = cyl(m, 2.2, 3.2, center * CF(math.cos(a) * 2.8, 3.4, math.sin(a) * 2.8), rgb(56, 50, 40), Mat.Metal, false)
			s.Name = "Slot"
			s:SetAttribute("I", i)
		end
	elseif job == "rescue" then
		for i, c in goals do
			local g_ = cyl(m, 6.4, 0.6, c.cf * CF(0, 0.3, 0), t.low, Mat.Metal)
			local cg = part(m, V(6.2, 9, 6.2), c.cf * CF(0, 5, 0), rgb(255, 120, 90), Mat.ForceField, false)
			cg.Name = "Cage"
			cg:SetAttribute("I", i)
			cyl(m, 6.4, 0.6, c.cf * CF(0, 9.8, 0), t.low, Mat.Metal, false)
			prompt(cg, "Free", "Освободить", "Пленник", 1.4, 12)
		end
	end
	-- обстановка по углам комнат: середина и проходы остаются свободными
	for _, c in list do
		if c.d == 0 then
			props.barrier(m, c.cf * CF(12, 0, 13), t, r)
			props.crates(m, c.cf * CF(-10, 0, -13), t, r)
			continue
		end
		for a = -1, 1, 2 do for b = -1, 1, 2 do
			if r:NextNumber() < (c.hall and 0.72 or 0.8) and not (c == last and job == "hack" and a == 1 and b == 1) then
				local id2 = c.hall and r:NextNumber() < 0.5 and "barrier" or t.props[r:NextInteger(1, #t.props)]
				props[id2](m, c.cf * CF(a * 12, 0, b * 12) * A(0, math.pi / 2 * r:NextInteger(0, 3), 0), t, r)
			end
		end end
		if c.hall then
			local x, z = (c.i - hall[1].i) * 2 - 1, (c.j - hall[1].j) * 2 - 1
			part(m, V(3.4, H + 11, 3.4), c.cf * CF(x * 17, (H + 11) / 2, z * 17), t.wall:Lerp(t.low, 0.5), Mat.Metal)
		end
	end
	-- враги: чем дальше комната, тем больше; волны задания приходят с дальних концов
	local function mobs(c, wave, k, off) mark(m, "Mob", (c.cf * CF(off)).Position, { Stop = n, Kind = k, Wave = wave }) end
	local spots = { V(6, 0, -6), V(-6, 0, 6), V(6, 0, 6), V(-6, 0, -6) }
	if job ~= "arena" then
		for _, c in list do
			if c.d > 0 then for i = 1, c.hall and 2 or math.min(3, 1 + c.d // 2) do mobs(c, 0, pickw(r, t.mobs), spots[i]) end end
		end
		for w = 1, 4 do
			for i = 1, 5 do local c = rooms[r:NextInteger(1, #rooms)] mobs(c, w, pickw(r, t.mobs), spots[i % 4 + 1] * 1.4) end
		end
		mobs(last, 5, t.boss, V(0, 0, 8))
	else
		for w = 1, 5 do
			for i = 1, 4 + w do local c = hall[r:NextInteger(1, #hall)] mobs(c, w, pickw(r, t.mobs), spots[i % 4 + 1] * 1.6) end
			if w == 3 or w == 5 then mobs(hall[#hall], w, "bastion", V(0, 0, 0)) end
		end
	end
	-- сундуки в тупиках, монеты где попало
	local top = Cfg.stops[n].danger
	for i = 1, math.min(5, #rooms) do
		local c = rooms[#rooms + 1 - i]
		local x = mark(m, "Chest", (c.cf * CF(r:NextNumber() < 0.5 and 16 or -16, 0, r:NextNumber(-4, 4))).Position, { Tier = math.clamp((i == 1 and 2 or 1) + (top >= 3 and 1 or 0), 1, 4) })
		x.CFrame = CFrame.lookAt(x.Position, c.cf.Position)
	end
	if dark then
		for i = -1, 1, 2 do local x = mark(m, "Chest", (last.cf * CF(i * 12, 0, 30)).Position, { Tier = 4, Lock = true }) x.CFrame = CFrame.lookAt(x.Position, last.cf.Position) end
	end
	for _, c in list do if c.d > 0 then mark(m, "Loot", (c.cf * CF(r:NextNumber(-7, 7), 0, r:NextNumber(-7, 7))).Position) end end
	m:SetAttribute("Job", job)
	return m
end
local soils = {
	{ rgb(196, 112, 66), rgb(150, 76, 48), Mat.Sand }, { rgb(214, 230, 244), rgb(140, 176, 206), Mat.Snow }, { rgb(96, 132, 72), rgb(120, 98, 70), Mat.Grass }, { rgb(128, 84, 160), rgb(84, 50, 112), Mat.Ground },
}
-- колония на планете: в центре щитовой генератор, враги идут от четырёх ворот
function St.outpost(n, dock, seed)
	local r = Random.new(seed)
	local s = soils[r:NextInteger(1, #soils)]
	local t = themes.lab
	local m = Instance.new("Model")
	m.Name = "S" .. n
	local d = part(m, V(1, 1, 1), CF(dock), rgb(0, 0, 0), nil, false)
	d.Name, d.Transparency = "Dock", 1
	d:SetAttribute("N", n)
	d:SetAttribute("Title", Cfg.stops[n].kind)
	m.PrimaryPart = d
	local R = 112
	local c = CF(dock + V(28 + R, 0, 8))
	local ball = part(m, V(1000, 1000, 1000), c * CF(0, -515, 0), s[2], s[3])
	ball.Shape, ball.Name = Enum.PartType.Ball, "Ground"
	cyl(m, R * 2, 16, c * CF(0, -8, 0), s[1], s[3])
	part(m, V(24, 1, 12), CF(dock + V(23, -0.5, 8)), rgb(80, 88, 106), Mat.DiamondPlate)
	for k = -1, 1, 2 do part(m, V(24, 0.4, 0.4), CF(dock + V(23, 0.4, 8 + k * 5.6)), t.trim, Mat.Neon, false) end
	-- скалы по краю, ворота на четырёх сторонах
	for i = 1, 44 do
		local a = i / 44 * 6.283
		local gate = math.abs(((a - 0.785) % 1.5708 + 0.785) % 1.5708 - 0.785) < 0.16
		if gate or math.cos(a) < -0.93 then continue end
		local k = rock(r:NextNumber(16, 26), s[2]:Lerp(s[1], r:NextNumber()))
		k:PivotTo(c * CF(math.cos(a) * (R - 5), 3, math.sin(a) * (R - 5)) * A(0, r:NextNumber(0, 6), 0))
		k.Parent = m
	end
	-- жилые купола
	for i = 0, 3 do
		local a = i * 1.5708 + 0.15
		local q = c * A(0, -a, 0) * CF(56, 0, 0)
		cyl(m, 30, 3, q * CF(0, 1.5, 0), rgb(206, 212, 222))
		cyl(m, 30.6, 0.5, q * CF(0, 2.4, 0), t.trim, Mat.Neon, false)
		local b = part(m, V(27, 27, 27), q * CF(0, 2, 0), i % 2 == 0 and rgb(120, 200, 255) or rgb(150, 255, 190), Mat.Glass)
		b.Shape, b.Transparency = Enum.PartType.Ball, 0.45
		props[i % 2 == 0 and "plants" or "desk"](m, q * CF(0, 3, 0), t, r)
		part(m, V(6, 7, 4), q * CF(-15, 3.5, 0) * A(0, math.pi / 2, 0), rgb(90, 98, 116), Mat.Metal)
		local l = part(m, V(0.6, 0.6, 0.6), q * CF(0, 12, 0), t.glow, Mat.Neon, false)
		lamp(l, t.glow, 34, 1.2)
		local mast = q * CF(8, 0, 17)
		part(m, V(0.8, 22, 0.8), mast * CF(0, 11, 0), rgb(150, 158, 174), Mat.Metal)
		lamp(part(m, V(2, 1, 2), mast * CF(0, 22, 0), rgb(255, 240, 200), Mat.Neon, false), rgb(255, 236, 200), 60, 1.6)
	end
	for i = 0, 7 do
		local a = i * 0.785 + 0.39
		props.barrier(m, c * A(0, -a, 0) * CF(27, 0, 0) * A(0, math.pi / 2, 0), t, r)
		if i % 2 == 0 then props.crates(m, c * A(0, -a - 0.3, 0) * CF(72, 0, 0), themes.cargo, r) end
	end
	-- щитовой генератор
	cyl(m, 16, 2, c * CF(0, 1, 0), rgb(70, 78, 98), Mat.Metal)
	cyl(m, 12, 1.4, c * CF(0, 2.7, 0), rgb(110, 118, 140), Mat.Metal)
	local core = part(m, V(5, 13, 5), c * CF(0, 10, 0) * A(0, 0.785, 0), rgb(90, 230, 255), Mat.Neon)
	core.Name = "Target"
	lamp(core, rgb(90, 230, 255), 40, 2)
	for i = 0, 3 do part(m, V(1.6, 15, 1.6), c * A(0, i * 1.5708, 0) * CF(5.4, 9, 0) * A(0, 0, 0.16), rgb(150, 158, 178), Mat.Metal) end
	local dome = part(m, V(34, 34, 34), c, rgb(90, 220, 255), Mat.ForceField, false)
	dome.Shape, dome.Name = Enum.PartType.Ball, "Dome"
	for i = 0, 2 do
		local a = i * 2.094 + 1.05
		local p = cyl(m, 6, 0.6, c * A(0, -a, 0) * CF(20, 0.3, 0), rgb(232, 176, 40), Mat.Metal)
		p.Name = "Pad"
		prompt(p, "Turret", "Поставить турель", "120 гаек", 0.6, 10)
	end
	local g = part(m, V(R * 2 + 70, 120, R * 2 + 20), c * CF(-22, 40, 0), t.wall, nil, false)
	g.Name, g.Transparency = "Grav", 1
	part(m, V(1, 1, 1), CF(dock + V(28 + R, 40, 8)), t.trim, Mat.Neon, false).Name = "Beacon"
	St.cell(m, (c * CF(-30, 0, 0)).Position, n)
	-- волны: чем дальше, тем злее
	local w = {
		{ "crawler", "crawler", "crawler", "spitter", "crawler" }, { "gunner", "raider", "crawler", "bomber", "crawler", "gunner" }, { "lynx", "spitter", "raider", "bomber", "crawler", "crawler", "grenadier" },
		{ "bot", "bot", "lynx", "raider", "shield", "gunner", "brute" }, { "bot", "lynx", "raider", "sniper", "grenadier", "bastion" },
	}
	for i, list in w do
		for k, id in list do
			local a = ((k + i) % 4) * 1.5708 + 0.785 + r:NextNumber(-0.12, 0.12)
			mark(m, "Mob", (c * CF(math.cos(a) * (R - 8), 0, math.sin(a) * (R - 8))).Position, { Stop = n, Kind = id, Wave = i })
		end
	end
	for i = 0, 2 do
		local x = mark(m, "Chest", (c * CF(-34, 0, (i - 1) * 9 + (i == 1 and 14 or 0))).Position, { Tier = i == 1 and 3 or 2, Lock = true })
		x.CFrame = CFrame.lookAt(x.Position, dock + V(0, 0, 8))
	end
	for i = 1, 9 do local a = i * 0.7 mark(m, "Loot", (c * CF(math.cos(a) * 44, 0, math.sin(a) * 44)).Position) end
	m:SetAttribute("Job", "guard")
	return m
end

-- флагман пиратов: заходим через корму, реакторы внутри, капитан на мостике
function St.flagship(n, dock, seed)
	local r = Random.new(seed)
	local t, K = themes.pirate, 1.6
	local m = game:GetService("ServerStorage").Corsair:Clone()
	m:ScaleTo(K)
	m.Name = "S" .. n
	local o = CF(dock + V(12.4 + 34, 0, 8))
	m:PivotTo(o)
	local d = part(m, V(1, 1, 1), CF(dock), rgb(0, 0, 0), nil, false)
	d.Name, d.Transparency = "Dock", 1
	d:SetAttribute("N", n)
	d:SetAttribute("Title", Cfg.stops[n].kind)
	m.PrimaryPart = d
	part(m, V(36, 1, 11), o * CF(-16.5, -0.5, 0), t.floor, Mat.DiamondPlate)
	for k = -1, 1, 2 do
		part(m, V(36, 1.4, 0.5), o * CF(-16.5, 0.7, k * 5.4), t.low, Mat.Metal)
		part(m, V(36, 0.3, 0.3), o * CF(-16.5, 1.5, k * 5.4), t.trim, Mat.Neon, false)
	end
	-- пол и борта, чтобы никто не выпал сквозь щели модели
	local L = 84 * K
	part(m, V(L, 1, 30 * K), o * CF(L / 2, -0.7, 0), t.floor, Mat.Metal)
	for k = -1, 1, 2 do part(m, V(L, 14, 1), o * CF(L / 2, 7, k * 14.6 * K), t.low).Transparency = 1 end
	part(m, V(1, 14, 30 * K), o * CF(L + 0.5, 7, 0), t.low).Transparency = 1
	part(m, V(L, 1, 30 * K), o * CF(L / 2, 14.4, 0), t.low).Transparency = 1
	for i = 0, 6 do
		local p = part(m, V(1, 0.2, 1), o * CF(10 + i * 19, 12.6, 0), t.glow, Mat.Neon, false)
		p.Transparency = 1
		lamp(p, i % 2 == 0 and rgb(255, 196, 150) or rgb(255, 120, 100), 38, 1.1)
	end
	local g = part(m, V(L + 40, 15, 30 * K), o * CF(L / 2 - 18, 7, 0), t.wall, nil, false)
	g.Name, g.Transparency = "Grav", 1
	part(m, V(1, 1, 1), CF(dock + V(60, 40, 8)), t.trim, Mat.Neon, false).Name = "Beacon"
	gen(m, o * CF(52, 0, -9), t, 1)
	gen(m, o * CF(88, 0, 7), t, 2)
	St.cell(m, (o * CF(L - 15, 0, 0)).Position, n)
	local function at(x, z) return (o * CF(x, 0, z)).Position end
	for i, q in { { 14, -3, "raider" }, { 24, 3, "gunner" }, { 46, -4, "shield" }, { 50, 5, "gunner" }, { 62, 0, "raider" }, { 70, -5, "grenadier" }, { 76, 5, "gunner" }, { 96, -4, "shield" }, { 100, 5, "raider" }, { 104, 0, "sniper" } } do
		mark(m, "Mob", at(q[1], q[2]), { Stop = n, Kind = q[3], Wave = 0 })
	end
	for i, q in { { 60, -5, "raider" }, { 64, 5, "gunner" }, { 70, 0, "shield" }, { 56, 0, "bomber" }, { 90, 4, "gunner" }, { 92, -4, "raider" } } do mark(m, "Mob", at(q[1], q[2]), { Stop = n, Kind = q[3], Wave = 1 }) end
	mark(m, "Mob", at(L - 28, 0), { Stop = n, Kind = "captain", Wave = 2 })
	for i, q in { { 42, -9, 2 }, { 58, 9, 3 }, { 90, -10, 3 }, { L - 18, 11, 4 } } do
		local x = mark(m, "Chest", at(q[1], q[2]), { Tier = q[3] })
		x.CFrame = CFrame.lookAt(x.Position, at(q[1], 0))
	end
	for i = 1, 10 do mark(m, "Loot", at(8 + i * 11, r:NextNumber(-4, 4))) end
	m:SetAttribute("Job", "flag")
	return m
end
return St
