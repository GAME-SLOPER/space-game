-- экраны корабля: карта рейса и лавка
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local PPS = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS:WaitForChild("Cfg"))
local Me = require(RS:WaitForChild("Me"))
local Ui = require(RS:WaitForChild("Ui"))
local Zones = require(RS:WaitForChild("Zones"))
local Net = RS:WaitForChild("Net")
local plr = game:GetService("Players").LocalPlayer
local ship = workspace:WaitForChild("Ship")
local models = RS:WaitForChild("Models")
local c, mk, text, img, icon = Ui.c, Ui.mk, Ui.text, Ui.img, Ui.icon
local O, V2 = UDim2.fromOffset, Vector2.new
local docks = Zones.docks

local gui = mk("ScreenGui", plr:WaitForChild("PlayerGui"), { Name = "Deck", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local open
local wins = {}
local function window(k, title, ic)
	local w, back, sc = Ui.window(gui, title, ic)
	Ui.close(w, function() Me.deck(open) end)
	wins[k] = { f = w, back = back, sc = sc, draw = function() end }
	return w
end
function Me.deck(k)
	if open then
		wins[open].back.Visible = false
		local was = open
		open, Me.open = nil, false
		if k == was or k == nil then return end
	end
	local mode = ship:GetAttribute("Mode")
	if not wins[k] or Me.open or mode == "end" then return end
	open, Me.open, Me.help = k, true, false
	local w = wins[k]
	w.draw()
	w.back.Visible = true
	Ui.pop(w.f, w.sc)
	Me.snd("click", nil, 0.5, 1.2)
end
local function clear(f) for _, x in f:GetChildren() do if x:IsA("GuiObject") then x:Destroy() end end end

-- карта рейса на пергаменте: путь слева направо, тёмный сектор отдельной петлёй
local map = window("map", "КАРТА РЕЙСА", "map")
local field = img(map, "paper", 80, 170, 1760, 560, 1.1)
local ink = Color3.fromRGB(96, 52, 34)
local info = img(map, "slab", 80, 748, 1010, 270)
local cellF = img(map, "slab", 1108, 748, 732, 270)
local badge = img(info, "round", 24, 24, 150, 150)
local badgeI = icon(badge, "map", 26, 24, 98)
local nameT, kindT = text(info, "", "head", c.cream, 196, 20, 790), text(info, "", "body", c.muted, 198, 78, 790)
local facts = {}
for i, n in { { "Опасность", "skull" }, { "Добыча", "chest" }, { "До места", "dock" } } do
	icon(info, n[2], 192 + (i - 1) * 268, 136, 76)
	text(info, n[1], "tiny", c.muted, 274 + (i - 1) * 268, 138, 190)
	facts[i] = text(info, "", "bold", c.cream, 274 + (i - 1) * 268, 164, 184, "l", 70)
end
text(cellF, "ЗАРЯДЫ РЕАКТОРА", "sub", c.cream, 28, 18, 500)
local cells = {}
for i = 1, Cfg.cells do cells[i] = icon(cellF, "cell", 24 + (i - 1) * 114, 62, 112) end
text(cellF, "Заряд даёт каждая станция. Лавки и тёмный сектор можно пролететь", "tiny", c.muted, 28, 192, 680, "l", 62)
local chosen
local function done(n) return ("," .. (ship:GetAttribute("Done") or "") .. ","):find("," .. n .. ",", 1, true) ~= nil end
local danger = { [0] = "безопасно", "слабая", "средняя", "высокая", "огромная", "смертельная" }
local function hidden() return ship:GetAttribute("Mode") == "hangar" end
local function tell()
	if hidden() then
		nameT.Text, kindT.Text = "СЛУЧАЙНЫЙ МАРШРУТ", "Каждый рейс новый порядок мест, новые станции и задания"
		for _, f in facts do f.Text, f.TextColor3 = "узнаешь на старте", c.muted end
		Ui.swap(badgeI, "map")
		return
	end
	local n = chosen or ship:GetAttribute("Goal") or 1
	local s, d = Cfg.stops[n], docks[n]
	if not s or not d then return end
	nameT.Text = Ui.up(d:GetAttribute("Title") or s.kind)
	local job = d.Parent and Cfg.jobs[d.Parent:GetAttribute("Job")]
	kindT.Text = (job or s.kind) .. (s.side and ", можно не залетать" or s.shop and ", можно пролететь мимо" or "")
	Ui.swap(badgeI, Ui.place[n])
	facts[1].Text, facts[1].TextColor3 = danger[s.danger], s.danger == 0 and c.mint or s.danger < 3 and c.gold or c.red
	facts[2].Text, facts[2].TextColor3 = s.loot, c.gold
	facts[3].Text = done(n) and "пройдено" or math.floor(math.max(0, ship:GetPivot().Position.Z - d.Position.Z) / 3) .. " м"
	facts[3].TextColor3 = done(n) and c.mint or c.sky
end
local nodes, dashes, spot, last = {}, {}, {}, 0
local me = icon(field, "play", 0, 0, 92)
me.AnchorPoint, me.Rotation, me.ZIndex = V2(0.5, 0.5), 90, 6
local function curve(i)
	return V2(110 + i * (1510 / last), 300 + math.sin(i * 1.9 + 0.6) * 92)
end
local function plot()
	Cfg:sync(ship:GetAttribute("Order"))
	for _, q in nodes do q.b:Destroy() end
	for _, q in dashes do q.f:Destroy() end
	table.clear(nodes) table.clear(dashes) table.clear(spot)
	last = #Cfg.order
	spot[0] = V2(110, 330)
	for i, n in Cfg.order do
		spot[i] = curve(i)
		if Cfg.stops[n].side then spot[i] = V2(spot[i].X, 96) end
		if i == last then spot[i] = V2(1660, 280) end
	end
	-- пунктир: мимо тёмного сектора дорога идёт прямо, к нему отдельный крюк
	local function dash(a, b, i, col)
		local d = b - a
		local m = math.max(1, math.floor(d.Magnitude / 34))
		for k = 0, m - 1 do
			local p = a + d * ((k + 0.5) / m)
			local f = mk("Frame", field, { AnchorPoint = V2(0.5, 0.5), Position = O(p.X, p.Y), Size = O(20, 8), Rotation = math.deg(math.atan2(d.Y, d.X)), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 2 })
			Ui.round(f, 4)
			table.insert(dashes, { f = f, i = i, x = (k + 0.5) / m, col = col })
		end
	end
	local prev = 0
	for i, n in Cfg.order do
		if Cfg.stops[n].side then
			dash(spot[i - 1], spot[i], i, Color3.fromRGB(128, 60, 170))
			if spot[i + 1] then dash(spot[i], spot[i + 1], i + 1, Color3.fromRGB(128, 60, 170)) end
		else
			dash(spot[prev], spot[i], i, Color3.fromRGB(190, 44, 40))
			prev = i
		end
	end
	local home = icon(field, "crew", spot[0].X - 60, spot[0].Y - 60, 120)
	home.ZIndex = 3
	nodes.home = { b = home }
	for i, n in Cfg.order do
		local s = Cfg.stops[n]
		local r = i == last and 176 or s.big and 124 or 106
		local b = mk("ImageButton", field, { AnchorPoint = V2(0.5, 0.5), Position = O(spot[i].X, spot[i].Y), Size = O(r, r), BackgroundTransparency = 1, Image = require(RS.Art).panels, AutoButtonColor = false, ZIndex = 3 })
		Ui.look(b, "round")
		local q = icon(b, Ui.place[n], r * 0.17, r * 0.16, r * 0.66)
		local t = text(b, "", "tiny", ink, 0, 0, 186, "c", 54)
		t.TextWrapped, t.AnchorPoint, t.Position, t.TextYAlignment = true, V2(0.5, 0), UDim2.new(0.5, 0, 1, -2), Enum.TextYAlignment.Top
		b.Activated:Connect(function() chosen = n tell() end)
		local m = text(b, "?", "win", c.cream, 0, 0, r, "c")
		m.AnchorPoint, m.Position, m.Size = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.48), UDim2.fromScale(1, 1)
		nodes[n] = { t = t, b = b, i = q, r = r, j = i, m = m }
	end
end
plot()
local function drawMap()
	local goal = ship:GetAttribute("Goal") or 1
	local hid = hidden()
	local i, k = Me.where()
	local a, b = spot[i - 1], spot[i]
	-- мимо тёмного сектора корабль летит по нижней дороге
	local skip = Cfg.order[i] and Cfg.stops[Cfg.order[i]].side and goal ~= Cfg.order[i]
	if skip then b = spot[i + 1] or b k *= 0.5 end
	if i > 1 and Cfg.stops[Cfg.order[i - 1]].side and not done(Cfg.order[i - 1]) then a = spot[i - 2] or a k = 0.5 + k * 0.5 end
	local p = hid and spot[0] or a:Lerp(b, k)
	me.Position = O(p.X, p.Y)
	me.Visible = not hid
	for j, n in Cfg.order do
		local q = nodes[n]
		if not q then continue end
		local fin = done(n)
		local veil = hid and j < last
		Ui.look(q.b, n == goal and not hid and "roundon" or "round")
		Ui.swap(q.i, veil and "info" or fin and "check" or Ui.place[n])
		q.i.Visible, q.m.Visible = not veil, veil
		q.t.Text = veil and "" or docks[n] and docks[n]:GetAttribute("Title") or Cfg.stops[n].kind
		q.t.TextTransparency = fin and 0.4 or 0
	end
	for _, d in dashes do
		local gone = not hid and (d.i < i or d.i == i and d.x < k)
		d.f.BackgroundTransparency = gone and 0.55 or 0
	end
	for j, x in cells do
		local has = j <= (ship:GetAttribute("Cells") or 0)
		x.ImageColor3, x.ImageTransparency = has and Color3.new(1, 1, 1) or c.ink, has and 0 or 0.4
	end
	tell()
end
wins.map.draw = function() chosen = nil drawMap() end

-- лавка
local shop = window("trade", "ЛАВКА", "shop")
local cashT = Ui.purse(shop)
local note = text(shop, "", "tiny", c.muted, 90, 1022, 1740)
local grid = mk("ScrollingFrame", shop, { Position = O(80, 170), Size = O(1772, 846), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 12, ScrollBarImageColor3 = c.cream, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y })
mk("UIGridLayout", grid, { CellSize = O(338, 412), CellPadding = O(14, 14), SortOrder = Enum.SortOrder.LayoutOrder })
local where = 4
local spin = {}
local function drawShop()
	local ok, items = pcall(function() return HttpService:JSONDecode(ship:GetAttribute("Stock" .. where) or "[]") end)
	if not ok then return end
	local cash = ship:GetAttribute("Credits") or 0
	cashT.Text = Ui.num(cash)
	clear(grid)
	table.clear(spin)
	for i, it in items do
		local rar = it.kind == "gun" and it.rar or it.kind == "mod" and Cfg.mods[it.id].rar or 1
		local f = img(grid, "r" .. rar, 0, 0, 338, 412)
		f.LayoutOrder = i
		local title, desc = "Ремонт", "Заделать все поломки и +25% корпуса"
		if it.kind == "gun" then
			local g, r = Cfg.guns[it.id], Cfg.rar[it.rar]
			title = g.name
			desc = ("%s, урон %s. %s"):format(r.name, math.floor(g.dmg * r.k * 10 + 0.5) / 10 .. (g.n and " x" .. g.n or ""), g.desc or "")
			table.insert(spin, (Ui.view(f, 16, 14, 306, 150, models.Guns:FindFirstChild(it.id) or models.Guns:FindFirstChild(g.look or ""), "gunspin")))
		elseif it.kind == "mod" then
			local m = Cfg.mods[it.id]
			title, desc = m.name, m.desc
			icon(f, "m_" .. it.id, 94, 14, 150)
		elseif it.kind == "pal" then
			local p = Cfg.pals[it.id]
			title, desc = p.name, p.desc
			table.insert(spin, (Ui.view(f, 16, 14, 306, 150, models.Drone8)))
		else
			if it.kind == "heal" then title, desc = "Аптечка", "Сразу полное здоровье" end
			icon(f, it.kind == "heal" and "medkit" or "wrench", 94, 14, 150)
		end
		local low = img(f, "dark", 10, 166, 318, 156, 0.6)
		text(low, Ui.up(title), "sub", c.cream, 0, 8, 318, "c")
		text(low, desc, "tiny", c.muted, 16, 50, 288, "l", 96)
		local can = it.left > 0 and cash >= it.price
		Ui.btn(f, can and "gold" or "off", 14, 326, 310, 74, it.left < 1 and "ПРОДАНО" or Ui.num(it.price), function() note.Text = "" Net.Trade:FireServer(where, i) end, it.left > 0 and "bolt" or nil)
	end
end
wins.trade.draw = function() note.Text, note.TextColor3 = "Новое оружие заменит стартовый пистолет, потом то, что в руках. Модули ставь в мастерской на корабле", c.muted drawShop() end
Net:WaitForChild("Fx").OnClientEvent:Connect(function(k, a, b)
	if k == "trade" then
		where = a
		if open then Me.deck(open) end
		Me.deck("trade")
	elseif k == "bought" and open == "trade" then
		note.Text, note.TextColor3 = a and "Куплено!" or b or "Сейчас нельзя", a and c.mint or c.red
		Me.snd(a and "coin" or "click", nil, 0.5, a and 1.2 or 0.6)
	end
end)
PPS.PromptTriggered:Connect(function(q) if q.Name == "Map" then Me.deck("map") end end)

local dirty = false
ship.AttributeChanged:Connect(function(k)
	if k == "Order" then plot() dirty = true end
	if k == "Mode" then
		local m = ship:GetAttribute("Mode")
		if open and (m == "end" or m == "launch" or m == "warp") then Me.deck(open) end
	end
	if k:match("^Stock") or k == "Credits" or k == "Goal" or k == "Done" or k == "Cells" then dirty = true end
end)
local acc = 0
RunService.PreRender:Connect(function(dt)
	if not open then dirty = false return end
	acc += dt
	if acc > 0.4 then
		acc = 0
		if open == "map" then drawMap() end
	end
	if dirty then dirty = false wins[open].draw() end
	if open == "trade" then local t = os.clock() for _, f in spin do f(t) end end
end)
