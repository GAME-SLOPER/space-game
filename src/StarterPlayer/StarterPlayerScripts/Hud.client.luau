-- игровой интерфейс: корабль, боец, оружие, задача, полёт, ангар, итог, справка
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS:WaitForChild("Cfg"))
local Me = require(RS:WaitForChild("Me"))
local Ui = require(RS:WaitForChild("Ui"))
local Zones = require(RS:WaitForChild("Zones"))
local Net = RS:WaitForChild("Net")
local plr = Players.LocalPlayer
local ship = workspace:WaitForChild("Ship")
local world = workspace:WaitForChild("World")
local models = RS:WaitForChild("Models")
local cam = workspace.CurrentCamera
for _, k in { "Health", "PlayerList" } do game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType[k], false) end

local c, mk, text, img, icon, key, bar = Ui.c, Ui.mk, Ui.text, Ui.img, Ui.icon, Ui.key, Ui.bar
local U, O, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local gui = mk("ScreenGui", plr:WaitForChild("PlayerGui"), { Name = "Hud", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local docks = Zones.docks
local function A(k) return ship:GetAttribute(k) end
local function class() return Cfg.classes[plr:GetAttribute("class")] or Cfg.classes.assault end

-- группы держатся за свой угол экрана и масштабируются вместе
local groups = {}
local function group(ax, ay, ox, oy, w, h, low)
	local f = mk("Frame", gui, { AnchorPoint = V2(ax, ay), Size = O(w, h), BackgroundTransparency = 1 })
	local g = { f = f, s = mk("UIScale", f, {}), ax = ax, ay = ay, ox = ox, oy = oy, low = low }
	table.insert(groups, g)
	return f, g
end
local function fit()
	local v = cam.ViewportSize
	-- на телефоне экран мал, но держат его близко
	local k = Ui.small() and math.clamp(v.Y / 740, 0.48, 0.64) or math.clamp(math.min(v.X / 1920, v.Y / 1080), 0.5, 1.4)
	for _, g in groups do
		g.s.Scale = k
		g.f.Position = U(g.ax, g.ox * k, g.ay, math.max(g.oy * k, g.low or -1e4))
	end
	Me.scale = k
end
cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- корабль
local left = group(0, 0, 34, 92, 500, 196, 62)
img(left, "panel", 0, 0, 500, 196)
icon(left, "hull", -14, -18, 104)
local shipT = text(left, "КОРАБЛЬ", "sub", c.cream, 98, 18, 240)
local hullT = text(left, "", "sub", c.cream, 270, 18, 204, "r")
local hull = bar(left, 94, 58, 384, 34, c.orange, 8)
local shB = Ui.box(left, 100, 92, 0, 6, c.violet, 5)
local boost1 = bar(left, 94, 100, 384, 22, c.sky)
icon(left, "bolt", 22, 124, 56)
local cash = text(left, "", "sub", c.gold, 84, 134, 130)
local cells = {}
for i = 1, Cfg.cells do cells[i] = icon(left, "cell", 196 + (i - 1) * 46, 128, 50) end
-- поломки и модули под панелью
local under = mk("Frame", left, { Position = O(4, 204), Size = O(760, 74), BackgroundTransparency = 1 })
mk("UIListLayout", under, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
local breakIcon = { hole = "breach", fire = "fire", engine = "m_engine", guns = "shoot" }
local underWas

-- экипаж: чужое здоровье
local crewF = group(0, 0, 34, 392, 300, 200, 210)
local mates = {}

-- боец
local me = group(0, 1, 34, -34, 560, 150)
img(me, "panel", 0, 0, 560, 150)
local face = img(me, "r2", 14, 12, 126, 126)
local faceWas
local nameT = text(me, "", "sub", c.cream, 156, 18, 240)
local lvT = text(me, "", "sub", c.gold, 380, 18, 156, "r")
local hp, hpB = bar(me, 176, 62, 364, 40, c.mint, 6)
icon(me, "heart", 142, 50, 62)
local hpT = text(hpB, "", "tiny", c.cream, 0, 9, 364, "c")
hpT.ZIndex = 5
Ui.out(hpT)
local oxyF = Ui.box(me, 0, 0, 560, 150)
local oxy = bar(oxyF, 176, 108, 364, 24, c.sky)
icon(oxyF, "air", 146, 96, 50)

-- оружие и способность
local arms = group(1, 1, -34, -34, 720, 270)
local ammoT = text(arms, "", "num", c.cream, 180, 6, 220, "r")
local magT = text(arms, "", "head", c.muted, 408, 44, 110)
local gunT = text(arms, "", "sub", c.cream, 0, 56, 250, "r")
local slots = {}
for i = 1, 3 do
	local f = img(arms, "r1", (i - 1) * 172, 136, 164, 124)
	slots[i] = { f = f, s = mk("UIScale", f, {}), vp = Ui.box(f, 12, 22, 140, 66), n = text(f, tostring(i), "tiny", c.cream, 14, 8, 40), t = text(f, "", "tiny", c.cream, 6, 88, 152, "c") }
	Ui.out(slots[i].n) Ui.out(slots[i].t)
end
-- ромб заполняется снизу вверх, пока способность остывает
local function skill(par, x, y, s, back, front)
	local f = Ui.box(par, x, y, s, s)
	local low = img(f, back, 0, 0, s, s)
	low.Size = UDim2.fromScale(1, 1)
	local clip = mk("Frame", f, { AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true })
	local top = img(clip, front, 0, 0, s, s)
	top.AnchorPoint, top.Position = V2(0, 1), UDim2.fromScale(0, 1)
	local i = icon(f, "grenade", s * 0.24, s * 0.23, s * 0.52)
	i.ZIndex = 3
	local t = text(f, "", "win", c.cream, 0, 0, s, "c")
	t.AnchorPoint, t.Position, t.ZIndex = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 4
	return function(rest, all, id)
		local r = math.clamp(1 - rest / all, 0, 1)
		clip.Size = UDim2.fromScale(1, r)
		Ui.swap(i, id)
		i.ImageTransparency, i.ImageColor3 = rest > 0 and 0.35 or 0, rest > 0 and Color3.fromRGB(150, 120, 130) or Color3.new(1, 1, 1)
		t.Text = rest > 0 and tostring(math.ceil(rest)) or ""
	end, f
end
local abQ, abF = skill(arms, 524, 78, 190, "dia", "diaon")
key(abF, 134, 134, "Q")
local carry = img(arms, "tag", 0, -48, 340, 66)
local carryI = icon(carry, "cell", 6, -6, 76)
local carryT = text(carry, "", "bold", c.cream, 90, 16, 240)

-- задача, босс, сообщения
local goal, goalG = group(0.5, 0, 0, 26, 640, 78)
local goalF = img(goal, "dark", 0, 0, 640, 78, 0.7)
icon(goal, "quest", -22, -12, 100)
local taskT = text(goal, "", "bold", c.cream, 88, 22, 520)
local holdF = Ui.box(goal, 0, 80, 640, 26)
local hold = bar(holdF, 60, 0, 520, 26, c.gold)
local boss = group(0.5, 0, 0, 124, 860, 100)
local bossT = text(boss, "", "sub", c.cream, 0, 0, 860, "c")
local bossB = bar(boss, 30, 42, 800, 42, c.red, 10)
local bossI = icon(boss, "skull", -20, 14, 96)
local msgF = group(0.5, 0, 0, 236, 1160, 110)
local msgB = img(msgF, "fade", 80, -6, 1000, 90)
msgB.ImageTransparency = 1
local msg = text(msgF, "", "bold", c.cream, 0, 0, 1160, "c", 90)
msg.TextSize *= 1.18
local msgE = mk("UIStroke", msg, { Color = c.ink, Thickness = 3.5, Transparency = 1 })

-- путь вперёд: видно в полёте
Cfg:sync(A("Order"))
ship:GetAttributeChangedSignal("Order"):Connect(function() Cfg:sync(A("Order")) end)
function Me.where()
	local z, last = ship:GetPivot().Position.Z, 0
	for j, n in Cfg.order do
		local q = docks[n] and docks[n].Position.Z or -2400 * j
		if z > q then return j, math.clamp((last - z) / (last - q), 0, 1) end
		last = q
	end
	return #Cfg.order, 1
end
local road = group(0.5, 0, 0, 20, 1160, 92)
img(road, "dark", 0, 6, 1160, 80, 0.7)
Ui.box(road, 60, 42, 1040, 10, c.ink, 5)
local past = Ui.box(road, 60, 42, 0, 10, c.mint, 5)
local stops = {}
for i = 1, #Cfg.order do
	local last = i == #Cfg.order
	local d = last and 88 or 62
	local e = img(road, "round", 60 + i * 104 - d / 2, 47 - d / 2, d, d)
	local q = icon(e, "info", d * 0.16, d * 0.16, d * 0.68)
	stops[i] = { e = e, i = q }
end
local here = icon(road, "play", 0, 0, 58)
here.AnchorPoint, here.Rotation, here.ZIndex = V2(0.5, 0.5), 90, 5

-- приборы пилота
local dash = group(0.5, 1, 0, -30, 660, 170)
img(dash, "panel", 0, 0, 660, 170)
local spdT = text(dash, "0", "num", c.cream, 14, 32, 176, "r")
text(dash, "м/с", "body", c.muted, 200, 92, 80)
icon(dash, "boost", 268, 16, 66)
local boost2 = bar(dash, 326, 32, 308, 36, c.sky, 10)
local shI = icon(dash, "shield", 268, 86, 66)
local sh2 = bar(dash, 326, 102, 308, 36, c.violet, 4)
local shT = text(dash, "модуль щита не найден", "tiny", c.muted, 340, 108, 300)
local jump = group(0.5, 1, 530, -30, 350, 170)
local jumpB = Ui.btn(jump, "gold", 0, 0, 350, 170, "", function() Net.Warp:FireServer() end)
icon(jumpB.f, "warp", 12, 24, 110)
key(jumpB.f, 268, 98, "J", 0.9)
local jumpT, jumpS = text(jumpB.f, "ПРЫЖОК", "head", c.cream, 126, 34, 230), Ui.out(text(jumpB.f, "", "tiny", c.cream, 126, 92, 160))
local fx_ = group(0.5, 1, -500, -30, 280, 170)
img(fx_, "panel", 0, 0, 280, 170)
key(fx_, 22, 24, "F") key(fx_, 22, 92, "X")
local dockT = text(fx_, "стыковка", "bold", c.cream, 92, 36, 180)
text(fx_, "встать", "bold", c.cream, 92, 104, 160)

-- развилка: свернуть в тёмный сектор или нет
local forkF = group(0.5, 1, 0, -230, 980, 250)
img(forkF, "panel", 0, 0, 980, 250)
icon(forkF, "warp", -26, -40, 190)
text(forkF, "РАЗВИЛКА: ТЁМНЫЙ СЕКТОР", "head", c.gold, 170, 22, 780)
text(forkF, "Самое тяжёлое место рейса. Внутри легендарное оружие и " .. Cfg.stars.side .. " кристаллов. Можно пролететь мимо", "body", c.cream, 172, 78, 780, "l", 70)
local yes = Ui.btn(forkF, "orange", 172, 152, 380, 82, "СВЕРНУТЬ", function() Net.Goal:FireServer(true) end, "skull")
local no = Ui.btn(forkF, "dark", 570, 152, 380, 82, "ЛЕТЕТЬ ДАЛЬШЕ", function() Net.Goal:FireServer(false) end)
if not Ui.small() then key(yes.f, 316, 12, "1", 0.9) key(no.f, 316, 12, "2", 0.9) no.t.Position = UDim2.new(0.44, 0, 0.47, 0) end
UIS.InputBegan:Connect(function(i, used)
	if used or not forkF.Visible then return end
	if i.KeyCode == Enum.KeyCode.One then Net.Goal:FireServer(true) elseif i.KeyCode == Enum.KeyCode.Two then Net.Goal:FireServer(false) end
end)

-- быстрые кнопки справа сверху
local quick = group(1, 0, -34, 24, 420, 130)
local qs = {}
for i, q in { { "H", "info", function() Me.help = not Me.help end }, { "T", "map", function() Me.deck("map") end }, { "J", "warp", function() Net.Warp:FireServer() end } } do
	local b = Ui.dot(quick, 420 - 50 - (i - 1) * 116, 50, 100, q[2], q[3])
	qs[i] = { b = b, k = key(b, 60, 60, q[1], 0.7) }
end

-- ангар
local wallet = group(0, 0, 34, 92, 460, 210, 62)
img(wallet, "panel", 0, 0, 460, 200)
icon(wallet, "gem", 6, -8, 118)
local starT = text(wallet, "", "win", c.cream, 126, 14, 320)
local lvN = text(wallet, "", "sub", c.gold, 30, 108, 400)
local lvB = bar(wallet, 26, 148, 408, 30, c.gold)
local menu = group(1, 0.5, -34, 0, 420, 420)
local menuI = {}
for i, q in { { "M", "МАГАЗИН", "red", function() Me.openShop("class") end, "shop" }, { "T", "МАРШРУТ", "dark", function() Me.deck("map") end, "map" }, { "H", "УПРАВЛЕНИЕ", "dark", function() Me.help = true end, "info" } } do
	local b = Ui.btn(menu, q[3], 40, (i - 1) * 140, 380, 116, q[2], q[4])
	icon(b.f, q[5], -40, -14, 140)
	b.t.TextXAlignment, b.t.Position = Enum.TextXAlignment.Left, U(0.5, 104, 0.47, 0)
	if not Ui.small() then key(b.f, 314, 30, q[1], 0.9) end
	menuI[i] = b
end
local bay = group(0.5, 1, 0, -30, 660, 226)
img(bay, "panel", 0, 0, 660, 226)
local bayT, bayW = text(bay, "", "head", c.sky, 30, 16, 280), text(bay, "", "bold", c.cream, 300, 30, 330, "r")
local seats, bayWas = {}, nil
for i = 1, Cfg.party do
	local f = img(bay, "slot", 26 + (i - 1) * 154, 74, 146, 132)
	seats[i] = { f = f, v = Ui.box(f, 28, 10, 90, 86), t = text(f, "", "tiny", c.cream, 4, 98, 138, "c") }
end
local bayCol = { c.sky, c.orange, c.mint, c.violet }

-- подсказки по клавишам: недолго в начале и всегда в невесомости
local hints = group(0.5, 1, 0, -26, 10, 56)
hints.AutomaticSize = Enum.AutomaticSize.X
mk("UIListLayout", hints, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18), HorizontalAlignment = Enum.HorizontalAlignment.Center })
local shown = ""
local function setHints(id, list)
	if shown == id then return end
	shown = id
	for _, x in hints:GetChildren() do if x:IsA("Frame") then x:Destroy() end end
	for i, h in list do
		local f = mk("Frame", hints, { LayoutOrder = i, BackgroundTransparency = 1 })
		local _, _, w = key(f, 0, 0, h[1], 0.78)
		Ui.out(text(f, h[2], "tiny", c.cream, w + 10, 9, utf8.len(h[2]) * 12 + 6))
		f.Size = O(w + 16 + utf8.len(h[2]) * 12, 48)
	end
end

-- прицел
local cross = mk("Frame", gui, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = O(0, 0), BackgroundTransparency = 1, Visible = false })
local ticks = {}
for i, a in { V2(0, -1), V2(0, 1), V2(-1, 0), V2(1, 0) } do
	ticks[i] = { mk("Frame", cross, { AnchorPoint = V2(0.5, 0.5), Size = a.X == 0 and O(4, 12) or O(12, 4), BackgroundColor3 = c.cream, BorderSizePixel = 0 }), a }
	mk("UIStroke", ticks[i][1], { Color = c.ink, Thickness = 1.5 })
end
local dot = Ui.round(mk("Frame", cross, { AnchorPoint = V2(0.5, 0.5), Size = O(5, 5), BackgroundColor3 = c.cream, BorderSizePixel = 0 }), 5)
local hits, hitAt = {}, { V2(-1, -1), V2(1, -1), V2(1, 1), V2(-1, 1) }
for i = 1, 4 do hits[i] = mk("Frame", cross, { AnchorPoint = V2(0.5, 0.5), Size = O(5, 16), Rotation = i % 2 == 0 and 45 or -45, BorderSizePixel = 0, BackgroundTransparency = 1 }) end
local reloadT = mk("TextLabel", cross, { AnchorPoint = V2(0.5, 0), Position = O(0, 34), Size = O(240, 24), BackgroundTransparency = 1, FontFace = Ui.ub, TextSize = 18, TextColor3 = c.cream, Text = "" })
Ui.out(reloadT)
local scope = mk("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 0 })
for _, q in { { 0, -1 }, { 0.5, 1 } } do
	local f = mk("Frame", scope, { Position = UDim2.fromScale(q[1], 0), Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.new(), BorderSizePixel = 0 })
	local N = NumberSequenceKeypoint.new
	mk("UIGradient", f, { Transparency = q[2] == 1 and NumberSequence.new({ N(0, 1), N(0.45, 1), N(0.75, 0.05), N(1, 0) }) or NumberSequence.new({ N(0, 0), N(0.25, 0.05), N(0.55, 1), N(1, 1) }) })
end
local ring = img(gui, "hoop", 0, 0, 54, 54)
ring.AnchorPoint, ring.ImageColor3 = V2(0.5, 0.5), c.orange
local nose = img(gui, "dot", 0, 0, 14, 14)
nose.AnchorPoint, nose.ImageTransparency = V2(0.5, 0.5), 0.2

local vig = mk("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = c.red, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0 })
local from = mk("Frame", gui, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = O(0, 0), BackgroundTransparency = 1 })
local fromA = Ui.round(mk("Frame", from, { AnchorPoint = V2(0.5, 0.5), Position = O(0, -120), Size = O(100, 10), BackgroundColor3 = c.red, BackgroundTransparency = 1, BorderSizePixel = 0 }), 10)

local mark = mk("Frame", gui, { AnchorPoint = V2(0.5, 0.5), Size = O(220, 74), BackgroundTransparency = 1, Visible = false })
local mark1 = img(mark, "diaon", 0, 0, 40, 40)
mark1.AnchorPoint, mark1.Position = V2(0.5, 0.5), U(0.5, 0, 0, 18)
local markT = mk("TextLabel", mark, { Position = O(0, 38), Size = U(1, 0, 0, 24), BackgroundTransparency = 1, FontFace = Ui.osw, TextSize = 27, TextColor3 = c.cream, Text = "" })
Ui.out(markT, 3)

local foes = {}
local function foe(i)
	if foes[i] then return foes[i] end
	local f = mk("Frame", gui, { AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, Visible = false })
	for _, q in { V2(0, 0), V2(1, 0), V2(0, 1), V2(1, 1) } do
		mk("Frame", f, { AnchorPoint = q, Position = UDim2.fromScale(q.X, q.Y), Size = O(14, 4), BackgroundColor3 = c.red, BorderSizePixel = 0 })
		mk("Frame", f, { AnchorPoint = q, Position = UDim2.fromScale(q.X, q.Y), Size = O(4, 14), BackgroundColor3 = c.red, BorderSizePixel = 0 })
	end
	local t = mk("TextLabel", f, { AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 1, 2), Size = O(120, 18), BackgroundTransparency = 1, FontFace = Ui.osw, TextSize = 21, TextColor3 = c.red, Text = "" })
	Ui.out(t)
	foes[i] = { f, t }
	return foes[i]
end
local flying = { mine = 8, drone = 10, fighter = 14, frigate = 70 }
local function edge(v, size, mid, px, top, low)
	local p = V2(v.X, v.Y)
	if v.Z >= 0 and p.X > px and p.X < size.X - px and p.Y > top and p.Y < size.Y - low then return p, false end
	-- за спиной проекция зеркальная
	local dir = (p - mid) * (v.Z < 0 and -1 or 1)
	if dir.Magnitude < 1 then dir = V2(0, 1) end
	return mid + dir * math.min((mid.X - px - 10) / math.max(1, math.abs(dir.X)), (mid.Y - top - 10) / math.max(1, math.abs(dir.Y))), true
end
local function hunt(size, mid)
	local n = 0
	local mobs = workspace:FindFirstChild("Mobs")
	if mobs and A("Mode") == "fly" and Me.seat then
		for _, m in mobs:GetChildren() do
			local r = flying[m.Name]
			local at = r and m.PrimaryPart and m.PrimaryPart.Position
			local d = at and (at - cam.CFrame.Position).Magnitude
			if at and (m.Name ~= "mine" or d < 500) then
				n += 1
				local f = foe(n)
				local p, out = edge(cam:WorldToViewportPoint(at), size, mid, 40, 110, 60)
				local s = out and 18 or math.clamp(r / d * size.Y * 1.1, 28, 260)
				f[1].Position, f[1].Size, f[1].Visible = O(p.X, p.Y), O(s, s), true
				f[2].Text = s > 20 and d // 3 .. " м" or ""
			end
		end
	end
	for i = n + 1, #foes do foes[i][1].Visible = false end
end

-- справка
local helpW, helpB = Ui.window(gui, "УПРАВЛЕНИЕ", "info")
helpB.ZIndex = 8
Ui.close(helpW, function() Me.help = false end)
for i, col in {
	{ "ПЕШКОМ", "run", { { "WASD", "идти" }, { "SHIFT", "бежать" }, { "ЛКМ", "огонь, удар мечом" }, { "ПКМ", "прицел, блок мечом" }, { "R", "перезарядка" }, { "1 2 3", "сменить оружие" }, { "Q", "способность класса" }, { "C", "перекат" }, { "E", "взять, открыть, чинить" }, { "Пробел", "прыжок, удар при починке" } } },
	{ "ЗА ШТУРВАЛОМ", "hull", { { "Мышь", "куда смотришь, туда летишь" }, { "W S", "газ и тормоз" }, { "SHIFT", "форсаж" }, { "Пробел", "выше" }, { "C", "ниже" }, { "ЛКМ", "стрелять вперёд" }, { "J", "гиперпрыжок к цели" }, { "F", "стыковка, держать" }, { "V", "вид из кабины" }, { "X", "встать" } } },
} do
	local f = img(helpW, "slab", 80 + (i - 1) * 890, 176, 870, 840)
	icon(f, col[2], 24, 12, 90)
	text(f, col[1], "head", c.orange, 124, 28, 600)
	for j, h in col[3] do
		key(f, 34, 112 + (j - 1) * 71, h[1])
		text(f, h[2], "bold", c.cream, 220, 122 + (j - 1) * 71, 620)
	end
end
helpB.Activated:Connect(function() Me.help = false end)
Me.help = false

-- итог забега
local resW, resB = Ui.window(gui, "")
resB.ZIndex = 9
img(resW, "panel", 330, 190, 1260, 780, 0.72)
local resR = img(resW, "title", 430, 90, 1060, 200, 1.7)
local resT = text(resR, "", "huge", c.gold, 0, 26, 1060, "c")
local stat = {}
for i, n in { { "ВРЕМЯ", "clock" }, { "ОСТАНОВОК", "map" }, { "ВРАГОВ", "skull" } } do
	local f = img(resW, "slab", 400 + (i - 1) * 380, 320, 360, 180)
	icon(f, n[2], 12, 34, 116)
	text(f, n[1], "tiny", c.muted, 140, 34, 200)
	stat[i] = text(f, "", "win", c.cream, 138, 66, 220)
end
local gold = img(resW, "r3", 400, 526, 1120, 190, 1)
icon(gold, "gem", 24, 10, 170)
local resN = text(gold, "+0", "huge", c.cream, 220, 24, 400)
local resX = text(gold, "", "bold", c.cream, 620, 40, 470)
local resB2 = bar(gold, 620, 100, 460, 40, c.gold)
local crewR = mk("Frame", resW, { Position = O(400, 744), Size = O(1120, 190), BackgroundTransparency = 1 })
local function hero(id)
	local d = workspace:FindFirstChild("Dolls")
	return d and d:FindFirstChild(id or "assault")
end
-- доля пути до следующего уровня класса
local function xpPart()
	local lv, x = plr:GetAttribute("Lv") or 1, plr:GetAttribute("Xp") or 0
	if lv >= Cfg.lvMax then return lv, 1, 0 end
	local a, b = 60 * (lv - 1) ^ 2, 60 * lv ^ 2
	return lv, math.clamp((x - a) / (b - a), 0, 1), math.max(0, math.ceil(b - x))
end
Net:WaitForChild("Fx").OnClientEvent:Connect(function(k, win, t, n, kills, s)
	if k ~= "result" then return end
	resT.Text, resT.TextColor3 = win and "КЛАД ВАШ!" or "КОРАБЛЬ РАЗБИТ", win and c.gold or c.cream
	stat[1].Text, stat[2].Text, stat[3].Text = ("%d:%02d"):format(t // 60, t % 60), n .. " из 7", tostring(kills)
	for _, x in crewR:GetChildren() do x:Destroy() end
	for i, p in Players:GetPlayers() do
		if i > 4 then break end
		local id = p:GetAttribute("class") or "assault"
		local f = img(crewR, "slot", (i - 1) * 284, 0, 268, 170)
		Ui.view(f, 8, 24, 110, 120, hero(id), "head")
		text(f, p == plr and "Ты" or p.DisplayName, "bold", c.cream, 124, 44, 136)
		text(f, (Cfg.classes[id] or Cfg.classes.assault).name, "tiny", c.muted, 124, 82, 136)
	end
	resB.Visible = true
	for i = 0, 24 do
		resN.Text = "+" .. Ui.num(s * i / 24)
		task.wait(0.05)
	end
	local lv, r, need = xpPart()
	resX.Text = lv >= Cfg.lvMax and class().name .. ": высший уровень" or ("%s, уровень %d. До следующего %d"):format(class().name, lv, need)
	resB2(r, c.gold)
end)

local said = 0
local function say(s, t)
	said += 1
	local my = said
	msg.Text, msg.TextTransparency, msgE.Transparency, msgB.ImageTransparency = s, 0, 0, 0.15
	task.delay(t or 5, function()
		if my ~= said then return end
		TweenService:Create(msg, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		TweenService:Create(msgE, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		TweenService:Create(msgB, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play()
	end)
end
Me.say = say

local pilotNow = false
local function draw()
	local a = ship:GetAttributes()
	if not a.HullMax or not a.Hull or a.Task == nil then return end
	local tight = Ui.small()
	hull(a.Hull / a.HullMax)
	hullT.Text = math.ceil(a.Hull) .. " / " .. a.HullMax
	boost1(a.Boost or 0, c.sky)
	boost2(a.Boost or 0, c.sky)
	cash.Text = Ui.num(a.Credits)
	shipT.Text, shipT.TextColor3 = (a.Breaks or "") ~= "" and "ПОЛОМКА!" or "КОРАБЛЬ", (a.Breaks or "") ~= "" and c.red or c.cream
	for i, q in cells do
		local on = i <= (a.Cells or 0)
		q.ImageColor3, q.ImageTransparency = on and Color3.new(1, 1, 1) or c.ink, on and 0 or 0.45
	end
	local sm = a.ShMax or 0
	shB.Size = O(sm > 0 and 372 * (a.Sh or 0) / sm or 0, 6)
	sh2(sm > 0 and (a.Sh or 0) / sm or 0, c.violet)
	shT.Visible = sm == 0
	local now = (a.Breaks or "") .. "|" .. (a.Mods or "")
	if now ~= underWas then
		underWas = now
		for _, x in under:GetChildren() do if x:IsA("GuiObject") then x:Destroy() end end
		local n = 0
		for id in (a.Breaks or ""):gmatch("%a+") do n += 1 icon(img(under, "red", 0, 0, 74, 74), breakIcon[id], 7, 4, 60).Name = "Hot" end
		for id in (a.Mods or ""):gmatch("%a+") do
			n += 1
			local f = img(under, "r" .. Cfg.mods[id].rar, 0, 0, 62, 62)
			f.LayoutOrder = 10 + n
			icon(f, "m_" .. id, 6, 5, 50)
		end
	end
	local hang, fin = a.Mode == "hangar", a.Mode == "end"
	local pilot = Me.seat == "helm" and not hang and not fin
	pilotNow = pilot
	local play = not hang and not fin
	left.Visible, crewF.Visible, wallet.Visible, menu.Visible = play, play, hang, hang and not Me.open
	arms.Visible = play and not Me.seat
	me.Visible = play and not (Me.touch and Me.seat)
	road.Visible = pilot and a.Mode ~= "docked" and not tight
	dash.Visible = pilot and not Me.touch and a.Mode ~= "docked"
	jump.Visible = dash.Visible
	fx_.Visible = dash.Visible
	forkF.Visible = a.Fork ~= nil and play and not Me.open and (Me.seat == "helm" or Me.seat == "gun")
	goalG.oy = road.Visible and 124 or tight and pilot and 24 or 26
	if not fin then resB.Visible = false end
	goal.Visible = a.Task ~= "" and not fin
	local s = Me.touch and (a.Task:gsub("удерживай F", "держи кнопку"):gsub("Удерживай F", "Держи кнопку"):gsub("J: г", "Г")) or a.Task
	if taskT.Text ~= s then
		taskT.Text = s
		local w = math.clamp(utf8.len(s) * (tight and 18 or 14.4) + 130, 380, 1060)
		goal.Size, goalF.Size, taskT.Size = O(w, 78), O(w, 78), O(w - 100, taskT.Size.Y.Offset)
	end
	holdF.Visible = a.Hold ~= nil and a.Hold > 0
	if holdF.Visible then hold(a.Hold, c.gold) holdF.Position = O(goal.Size.X.Offset / 2 - 320, 80) end
	-- кнопки справа сверху
	quick.Visible = play and not Me.open
	for i, q in qs do
		q.b.Visible = i ~= 3 or Me.touch == true and pilot
		q.k.Visible = not Me.touch
	end
	-- на телефоне плашка цели обходит соседей
	local mid, half = gui.AbsoluteSize.X / 2, goal.Size.X.Offset * Me.scale / 2
	if tight and play then
		local l, r = game:GetService("GuiService").TopbarInset.Min.X - gui.AbsolutePosition.X + 22, gui.AbsoluteSize.X - (qs[3].b.Visible and 350 or 240) * Me.scale - 20
		mid = math.clamp(mid, l + half, math.max(l + half, r - half))
	end
	goal.Position = O(mid, goalG.oy * Me.scale)
end
local was = 1
local modeAt = os.clock()
ship.AttributeChanged:Connect(function(k)
	if k == "Mode" then
		modeAt = os.clock()
		if A("Mode") == "fly" then Me.help = false end
	end
	if k == "MsgId" then say(A("Msg")) end
	if k == "Hull" then
		local h = A("Hull") / (A("HullMax") or 100)
		if h < was - 0.02 and Me.seat then Me.hullAt = os.clock() end
		was = h
	end
	if k ~= "GunDir" then draw() end
end)

local guns = {}
local function prof()
	local k = class()
	nameT.Text = Ui.up(k.name)
	local lv, r, need = xpPart()
	lvT.Text = "УР. " .. lv
	starT.Text = Ui.num(plr:GetAttribute("stars"))
	lvN.Text = lv >= Cfg.lvMax and k.name .. ": высший уровень" or k.name .. ", уровень " .. lv
	lvB(math.max(0.02, r), c.gold)
	for i = 1, 3 do
		local g = i == 3 and "sword" or plr:GetAttribute("g" .. i) or i == 1 and plr:GetAttribute("main") or i == 1 and "rifle" or "pistol"
		local rar = i == 3 and 5 or plr:GetAttribute("r" .. i) or 1
		slots[i].t.Text = i == 3 and "Меч" or Cfg.guns[g].name
		slots[i].col = i == 3 and c.red or Ui.rar[rar]
		Ui.look(slots[i].f, "r" .. rar)
		if guns[i] ~= g then
			guns[i] = g
			slots[i].vp:ClearAllChildren()
			Ui.view(slots[i].vp, 0, 0, 140, 66, models.Guns:FindFirstChild(g) or models.Guns:FindFirstChild(Cfg.guns[g] and Cfg.guns[g].look or "rifle"), "gun")
		end
	end
	local w = plr:GetAttribute("Carry")
	carry.Visible = w ~= nil
	Ui.swap(carryI, w == "bat" and "bolt3" or "cell")
	carryT.Text = w == "bat" and "Несёшь батарею" or "Несёшь заряд"
end
-- герой в портрете появляется, когда сервер расставит манекены
local function portrait()
	local id = plr:GetAttribute("class") or "assault"
	local d = hero(id)
	if faceWas == id or not d or not d:FindFirstChild("Suit") then return end
	faceWas = id
	for _, x in face:GetChildren() do if x:IsA("ViewportFrame") then x:Destroy() end end
	Ui.view(face, 6, 6, 114, 112, d, "head")
end
plr.AttributeChanged:Connect(prof)
local function gift() local g = plr:GetAttribute("Gift") if g then say("Подарок за вход: +" .. g .. " кристаллов", 6) end end
plr:GetAttributeChangedSignal("Gift"):Connect(gift)
task.delay(4, gift)
prof()

-- отсек, в котором стоит игрок
local function party()
	local my = tostring(plr.UserId)
	local hit
	for _, b in world.Hangar.Bays:GetChildren() do
		if ("," .. (b:GetAttribute("Who") or "") .. ","):find("," .. my .. ",", 1, true) then hit = b end
	end
	bay.Visible = hit ~= nil and A("Mode") == "hangar" and not Me.open
	if not hit then bayWas = nil return end
	local i, who = hit.Pad:GetAttribute("I"), hit:GetAttribute("Who")
	bayT.Text, bayT.TextColor3 = "ОТСЕК " .. i, bayCol[i]
	bayW.Text = "старт через " .. (hit:GetAttribute("T") or 0)
	if bayWas == who then return end
	bayWas = who
	local ids = who:split(",")
	for k, s in seats do
		for _, x in s.v:GetChildren() do x:Destroy() end
		local p = ids[k] and Players:GetPlayerByUserId(tonumber(ids[k]) or 0)
		Ui.look(s.f, p and "r2" or "slot")
		s.t.Text, s.t.TextColor3 = p and (p == plr and "Ты" or p.DisplayName) or "свободно", p and c.cream or c.muted
		if p then Ui.view(s.v, 0, 0, 90, 86, hero(p:GetAttribute("class")), "head") end
	end
end
local function team()
	local n = 0
	for _, p in Players:GetPlayers() do
		local h = p ~= plr and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if h then
			n += 1
			local m = mates[n]
			if not m then
				local f = img(crewF, "slab", 0, (n - 1) * 88, 320, 80)
				m = { b = f, i = icon(f, "crew", 4, 4, 70), t = text(f, "", "tiny", c.cream, 78, 10, 230), set = bar(f, 78, 40, 226, 26, c.mint) }
				mates[n] = m
			end
			m.b.Visible = true
			local k = Cfg.classes[p:GetAttribute("class")] or Cfg.classes.assault
			Ui.swap(m.i, k.icon)
			m.t.Text = p.DisplayName
			m.set(h.Health / math.max(1, h.MaxHealth))
		end
	end
	for i = n + 1, #mates do mates[i].b.Visible = false end
end
local function row()
	local mode = A("Mode")
	local fresh = os.clock() - modeAt < 25
	hints.Visible = not Me.touch and not Me.open and not Me.help and not Me.mini and (plr:GetAttribute("Float") == true or fresh and not Me.seat and mode ~= "hangar" and mode ~= "end" or fresh and mode == "hangar" and not bay.Visible or Me.seat == "gun" or Me.seat == "helm" and mode == "docked")
	if not hints.Visible then return end
	if Me.seat == "helm" then setHints("h1", { { "X", "встать и выйти в шлюз" }, { "F", "держи: отстыковаться" } })
	elseif Me.seat == "gun" then setHints("g", { { "Мышь", "прицел" }, { "ЛКМ", "огонь" }, { "X", "встать" } })
	elseif plr:GetAttribute("Float") then setHints("f", { { "WASD", "лететь по взгляду" }, { "Пробел", "вверх" }, { "C", "вниз" } })
	elseif mode == "hangar" then setHints("a", { { "WASD", "идти" }, { "Мышь", "смотреть" }, { "E", "открыть" }, { "Alt", "курсор" } })
	else setHints("w", { { "SHIFT", "бег" }, { "C", "перекат" }, { "Q", "способность" }, { "H", "всё управление" } }) end
end
local tapQ
local acc, warm = 1, false
RunService.PreRender:Connect(function(dt)
	acc += dt
	local size = gui.AbsoluteSize
	local mid = size / 2
	local char = plr.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	local mode = A("Mode")
	if acc > 0.15 then
		acc = 0
		row() draw() portrait() party() team()
		helpB.Visible = Me.help and not Me.open
		if h then
			hp(h.Health / math.max(1, h.MaxHealth))
			hpT.Text = math.ceil(h.Health) .. " / " .. math.floor(h.MaxHealth)
		end
		local o = plr:GetAttribute("O2") or Cfg.oxygen
		oxy(o / Cfg.oxygen)
		oxyF.Visible = o < Cfg.oxygen or plr:GetAttribute("Float") == true
		local bn, tg = workspace:GetAttribute("Boss"), A("Target")
		boss.Visible = (bn ~= nil or tg ~= nil) and not road.Visible and mode ~= "end"
		if tg then
			bossT.Text = "ГЕНЕРАТОР КОЛОНИИ"
			Ui.swap(bossI, "shield")
			bossB(tg, c.mint)
		elseif bn then
			bossT.Text = Ui.up(bn)
			Ui.swap(bossI, "skull")
			bossB(workspace:GetAttribute("BossHp") or 1, c.red)
		end
		if dash.Visible then
			spdT.Text = tostring(math.floor(ship.Core.AssemblyLinearVelocity.Magnitude / 3))
			local d = docks[A("Goal") or 1]
			local far = d and (d.Position - ship:GetPivot().Position).Magnitude or 0
			local can = far > 560 and (A("Foes") or 0) == 0
			jumpB.set(mode == "warp" and "orange" or can and "gold" or "off")
			jumpT.Text = mode == "warp" and "СТОП" or "ПРЫЖОК"
			jumpS.Text = (A("Foes") or 0) > 0 and "отбей атаку" or far <= 560 and "уже рядом" or ("%d м"):format(far // 3)
			local near = (A("Near") or 0) ~= 0
			dockT.TextColor3, dockT.Text = near and c.gold or c.muted, (A("Near") or 0) < 0 and "торговать" or "стыковка"
		end
		if road.Visible then
			local i, k = Me.where()
			local x = 60 + (i - 1 + k) * 104
			local fin = "," .. (A("Done") or "") .. ","
			here.Position, past.Size = O(x, 47), O(x - 60, 10)
			for j, e in stops do
				local n = Cfg.order[j]
				Ui.look(e.e, n == A("Goal") and "roundon" or "round")
				Ui.swap(e.i, fin:find("," .. n .. ",", 1, true) and "check" or Ui.place[n] or "info")
			end
		end
		-- враг под прицелом красит перекрестие
		warm = false
		if cross.Visible and Me.foot then
			local mobs = workspace:FindFirstChild("Mobs")
			local r = RaycastParams.new()
			r.FilterDescendantsInstances = { char, workspace:FindFirstChild("Fx"), workspace:FindFirstChild("Live") }
			local x = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 400, r)
			warm = x ~= nil and mobs ~= nil and x.Instance:IsDescendantOf(mobs)
		end
	end
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 7)
	for _, x in under:GetDescendants() do if x.Name == "Hot" then x.ImageTransparency = pulse * 0.6 end end
	local id = Me.gun and Me.gun()
	local g = id and Cfg.guns[id]
	local foot = h and not Me.seat and Me.slot > 0 and mode ~= "hangar" and mode ~= "end" and not Me.open and not Me.mini and h.Health > 0
	cross.Visible = foot or Me.seat == "gun"
	for i, s in slots do
		local on = i == Me.slot
		s.f.ImageColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(150, 140, 146)
		s.s.Scale += ((on and 1.06 or 0.94) - s.s.Scale) * math.min(1, dt * 14)
	end
	if g then
		local a = Me.ammo[id] or g.mag
		ammoT.Text, magT.Text = Me.reloadAt and "..." or tostring(a), "/ " .. g.mag
		ammoT.TextColor3 = a <= g.mag * 0.25 and c.red or c.cream
		gunT.Text = Ui.up(g.name)
	else ammoT.Text, magT.Text, gunT.Text = "", "", id == "sword" and "ЭНЕРГОМЕЧ" or "" end
	gunT.TextColor3 = slots[Me.slot] and slots[Me.slot].col or c.cream
	reloadT.Text = foot and (Me.reloadAt and "перезарядка" or g and (Me.ammo[id] or g.mag) == 0 and "R: перезарядка" or "") or ""
	local eye = Me.ads and g ~= nil and g.zoom < 30
	local gap = 7 + (g and (Me.ads and 1 or g.spread * 5 + (Me.bloom or 0) * 6) or 5)
	for _, t in ticks do
		t[1].Position = O(t[2].X * gap, t[2].Y * gap)
		t[1].BackgroundColor3 = warm and c.red or c.cream
		t[1].Visible = not eye
	end
	dot.BackgroundColor3 = warm and c.red or c.cream
	scope.Visible = foot and eye or false
	local t = os.clock() - (Me.hitAt or -9)
	for i, x in hits do
		x.BackgroundTransparency = math.clamp(t / 0.28, 0, 1)
		x.BackgroundColor3 = Me.hitDead and c.red or Me.hitCrit and c.gold or c.cream
		local d = 12 + (Me.hitDead and 5 or 0) + t * 12
		x.Position = O(hitAt[i].X * d, hitAt[i].Y * d)
	end
	local k = class()
	local rest = (plr:GetAttribute("AbAt") or 0) - workspace:GetServerTimeNow()
	abF.Visible = not Me.touch
	abQ(rest, k.cd, k.icon)
	if tapQ then tapQ(rest, k.cd, k.icon) end

	local hurt = os.clock() - (Me.hurtAt or -9)
	vig.BackgroundTransparency = Me.seat and math.min(1, 0.8 + (os.clock() - (Me.hullAt or -9)) * 0.5) or math.min(0.78 + hurt * 0.7, h and mode ~= "hangar" and h.Health < h.MaxHealth * 0.25 and 0.88 + math.sin(os.clock() * 5) * 0.04 or 1)
	fromA.BackgroundTransparency = math.clamp(0.1 + hurt, 0, 1)
	if hurt < 1 and Me.hurtFrom and h and h.RootPart then
		local l = cam.CFrame:VectorToObjectSpace(Me.hurtFrom - h.RootPart.Position)
		from.Rotation = math.deg(math.atan2(l.X, -l.Z))
	end
	ring.Visible = Me.seat == "helm" and mode ~= "hangar" and not Me.touch and not Me.open
	nose.Visible = ring.Visible
	if ring.Visible then
		local m = UIS:GetMouseLocation()
		ring.Position = O(m.X, m.Y)
		local v = cam:WorldToViewportPoint(ship:GetPivot() * Vector3.new(0, 4, -400))
		nose.Position = O(v.X, v.Y)
	end
	hunt(size, mid)
	local at = A("TaskAt")
	mark.Visible = at ~= nil and mode ~= "end" and not Me.open
	if at then
		if mode == "docked" or mode == "hangar" then at += Vector3.new(0, 4, 0) end
		local p = edge(cam:WorldToViewportPoint(at), size, mid, 80, 140, 160)
		mark.Position = O(p.X, p.Y)
		mark1.Size = O(36 + pulse * 8, 36 + pulse * 8)
		markT.Text = (at - cam.CFrame.Position).Magnitude // 3 .. " м"
	end
end)

-- сенсорные кнопки: координаты в точках экрана высотой 400, от правого нижнего угла
if UIS.TouchEnabled then
	local pad = mk("Frame", gui, { AnchorPoint = V2(1, 1), Position = UDim2.fromScale(1, 1), Size = O(420, 330), BackgroundTransparency = 1 })
	local ps = mk("UIScale", pad, {})
	local function size() ps.Scale = math.clamp(cam.ViewportSize.Y / 400, 0.85, 1.7) end
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(size)
	size()
	local set = {}
	local function hook(b, act, face_)
		b.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then Me.press(act, true) if face_ then face_.Size = UDim2.fromScale(0.92, 0.92) end end end)
		b.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then Me.press(act, false) if face_ then face_.Size = UDim2.fromScale(1, 1) end end end)
	end
	local function btn(x, y, r, ic, act, who, look)
		local b = mk("TextButton", pad, { AnchorPoint = V2(0.5, 0.5), Position = O(420 - x, 330 - y), Size = O(r, r), BackgroundTransparency = 1, Text = "" })
		local f = img(b, look or "round", 0, 0, r, r)
		f.AnchorPoint, f.Position, f.Size, f.ImageTransparency = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 0.08
		local q = icon(f, ic, 0, 0, r * 0.62)
		q.AnchorPoint, q.Position = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		hook(b, act, f)
		table.insert(set, { b, who })
	end
	-- правый нижний угол занят кнопкой прыжка
	btn(152, 72, 96, "shoot", "fire", "fhg", "roundon")
	btn(192, 152, 58, "aim", "aim", "f") btn(238, 102, 54, "reload", "reload", "f") btn(234, 40, 54, "swap", "next", "f") btn(298, 60, 58, "roll", "roll", "f")
	btn(72, 146, 62, "up", "up", "h") btn(72, 72, 62, "down", "down", "h") btn(238, 74, 66, "boost", "run", "h") btn(150, 158, 56, "hand", "stand", "hg")
	local q, qf = skill(pad, 420 - 74 - 45, 330 - 134 - 45, 90, "dia", "diaon")
	tapQ = q
	hook(mk("TextButton", qf, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }), "ability")
	table.insert(set, { qf, "f" })
	RunService.Heartbeat:Connect(function()
		pad.Visible = Me.touch == true and not Me.open and not Me.mini
		local k = Me.seat == "helm" and "h" or Me.seat == "gun" and "g" or A("Mode") ~= "hangar" and A("Mode") ~= "end" and "f" or "-"
		for _, s in set do s[1].Visible = s[2]:find(k, 1, true) ~= nil end
		-- слева внизу джойстик, поэтому здоровье и оружие уезжают наверх
		local s = Me.scale
		if Me.touch or Ui.small() then
			-- ряд оружия меньше обычного, иначе он ложится под кнопки
			arms.AnchorPoint, arms.Position = V2(1, 0), U(1, 196 * s * 0.8 - 12, 0, 118 * s * 0.8 + 8)
			arms.UIScale.Scale = s * 0.8
			-- сообщения внизу между джойстиком и кнопками
			msgF.AnchorPoint, msgF.Position, msgF.Size = V2(0.5, 1), U(0.37, 0, 1, -10), O(660, 104)
			msgB.Position, msgB.Size, msg.Size = O(-20, -6), O(700, 104), O(660, 100)
			me.AnchorPoint, me.Position = V2(0, 0), U(0, 34 * s, 0, 66 + 284 * s)
			crewF.Position = U(0, 34 * s, 0, 70 + 440 * s)
		end
	end)
end
fit()
draw()
if A("Msg") then say(A("Msg"), 7) end
