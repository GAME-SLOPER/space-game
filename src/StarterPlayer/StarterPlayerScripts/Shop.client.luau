-- магазин ангара: классы, оружие, раскраски и пушки корабля. Решает сервер, здесь только витрина
local RunService = game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS:WaitForChild("Cfg"))
local Me = require(RS:WaitForChild("Me"))
local Ui = require(RS:WaitForChild("Ui"))
local Net = RS:WaitForChild("Net")
local plr = game:GetService("Players").LocalPlayer
local ship = workspace:WaitForChild("Ship")
local models = RS:WaitForChild("Models")
local c, mk, text, img, icon = Ui.c, Ui.mk, Ui.text, Ui.img, Ui.icon
local O = UDim2.fromOffset

local gui = mk("ScreenGui", plr:WaitForChild("PlayerGui"), { Name = "Shop", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local win, back, sc = Ui.window(gui, "МАГАЗИН", "shop")
back.Visible = true
local starT = Ui.purse(win, true)
local grid = mk("Frame", win, { Position = O(84, 262), Size = O(980, 740), BackgroundTransparency = 1 })
local side = mk("Frame", win, { Position = O(1086, 170), Size = O(760, 846), BackgroundTransparency = 1 })
local note = text(win, "", "tiny", c.muted, 90, 1022, 1740)

local tabs = { { "class", "КЛАССЫ", "crew", 236 }, { "main", "ОРУЖИЕ", "shoot", 236 }, { "skin", "ПОКРАСКА", "hull", 260 }, { "gun", "ТУРЕЛИ", "turret", 230 } }
local list = { class = { Cfg.classOrder, Cfg.classes }, main = { Cfg.gunOrder, Cfg.guns }, skin = { Cfg.skinOrder, Cfg.skins }, gun = { Cfg.shipOrder, Cfg.shipGuns } }
local packs = { {}, {} }
for i, x in Cfg.products do if x.id ~= 0 then table.insert(packs[1], i) packs[2][i] = { name = x.stars .. " кристаллов", desc = "Сразу на счёт", price = 0, id = x.id } end end
if packs[1][1] then
	for _, t in tabs do t[4] -= 40 end
	table.insert(tabs, { "buy", "ЕЩЁ", "gem", 170 })
	list.buy = packs
end
local btns, cards, tab, pick = {}, {}, "class", nil
local spin, big, buy = {}, {}, nil

local function hero(id) local d = workspace:FindFirstChild("Dolls") return d and d:FindFirstChild(id) end
local function xp(id)
	for k, v in (plr:GetAttribute("XpAll") or ""):gmatch("(%w+)=([%d%.]+)") do if k == id then return tonumber(v) end end
	return 0
end
local function preview(par, k, id, x, y, w, h, large)
	if k == "class" then return (Ui.view(par, x, y, w, h, hero(id), "hero")) end
	if k == "buy" then icon(par, "gem", x + w / 2 - 80, y + h / 2 - 80, 160) return end
	if k == "skin" then
		if large then return (Ui.ship(par, x, y, w, h, ship, Cfg.skins[id])) end
		local s = Cfg.skins[id]
		for i, col in { s.hull, s.mid, s.dark, s.trim, s.glow } do
			local q = img(par, "dot", x + w / 2 + (i - 3) * 44 - 34, y + h / 2 - 34 + (i % 2 == 0 and 24 or -18), 68, 68)
			q.ImageColor3 = c.ink
			img(q, "dot", 6, 6, 56, 56).ImageColor3 = col
		end
		return
	end
	local src = k == "main" and (models.Guns:FindFirstChild(id) or models.Guns:FindFirstChild(Cfg.guns[id].look or "")) or models.ShipGuns:FindFirstChild(id)
	return (Ui.view(par, x, y, w, h, src, "gunspin"))
end
local function has(id) return ("," .. (plr:GetAttribute("own") or "") .. ","):find("," .. tab .. "/" .. id .. ",", 1, true) ~= nil end
local function on(id)
	if tab == "skin" then return ship:GetAttribute("Skin") == id elseif tab == "gun" then return ship:GetAttribute("Gun") == id end
	return plr:GetAttribute(tab) == id
end
-- цена решает цвет рамки: дороже, значит реже
local function rank(p) return p >= 1400 and "r4" or p >= 500 and "r3" or p > 0 and "r2" or "r1" end
local function state()
	local cash = plr:GetAttribute("stars") or 0
	starT.Text = Ui.num(cash)
	for id, q in cards do
		local sel = id == pick
		q.e.Visible = sel
		local mine, now = tab ~= "buy" and has(id), tab ~= "buy" and on(id)
		q.gem.Visible = tab ~= "buy" and not mine
		q.ok.Visible = now
		q.lock.Visible = tab ~= "buy" and not mine and cash < q.item.price
		q.t.Text = tab == "buy" and "за Robux" or now and "ВЫБРАНО" or mine and "ТВОЁ" or Ui.num(q.item.price)
		q.t.TextColor3 = (mine or now) and c.mint or cash >= q.item.price and c.cream or c.muted
	end
	for k, set in btns do set(k == tab) end
	if not buy or not pick then return end
	local item = list[tab][2][pick]
	if tab == "buy" then buy.set("gold", "КУПИТЬ")
	elseif on(pick) then buy.set("mint", "ВЫБРАНО")
	elseif has(pick) then buy.set("orange", "ВЫБРАТЬ")
	elseif cash >= item.price then buy.set("gold", "КУПИТЬ ЗА " .. Ui.num(item.price))
	else buy.set("off", "НЕ ХВАТАЕТ " .. Ui.num(item.price - cash)) end
end
local function row(y, ic, name, val, r, col)
	icon(side, ic, 24, y - 12, 62)
	text(side, name, "bold", c.cream, 96, y, 250)
	Ui.bar(side, 330, y - 2, 270, 36, col or c.sky, 6)(math.max(0.06, math.min(1, r)), col or c.sky)
	text(side, val, "sub", c.cream, 606, y - 4, 130, "r")
end
local function detail()
	side:ClearAllChildren()
	table.clear(big)
	local k, id = tab, pick
	local item = list[k][2][id]
	img(side, "slab", 0, 0, 760, 846)
	if k == "class" then
		img(side, rank(item.price), 18, 18, 300, 400)
		big[#big + 1] = preview(side, k, id, 26, 26, 284, 384, true)
		text(side, Ui.up(item.name), "win", c.cream, 340, 16, 410)
		local tag = img(side, "red", 340, 92, 210, 56)
		text(tag, item.role, "sub", c.cream, 0, 8, 210, "c")
		text(side, item.desc, "bold", c.cream, 342, 164, 400, "l", 84)
		local lv = Cfg.level(xp(id))
		local a, b = 60 * (lv - 1) ^ 2, 60 * lv ^ 2
		text(side, lv >= Cfg.lvMax and "Уровень " .. lv .. ", высший" or "Уровень " .. lv, "sub", c.gold, 342, 262, 400)
		Ui.bar(side, 340, 304, 396, 32, c.gold)(lv >= Cfg.lvMax and 1 or math.max(0.03, (xp(id) - a) / (b - a)), c.gold)
		text(side, "Уровень растёт в рейсах: +1,5% к здоровью и урону", "tiny", c.muted, 342, 344, 400, "l", 60)
		local f = img(side, "slot", 18, 436, 724, 136)
		local d = img(f, "diaon", 10, 4, 126, 126)
		icon(d, item.icon, 30, 29, 66)
		text(f, Ui.up(item.act[1]), "sub", c.orange, 150, 14, 420)
		text(f, item.act[2], "body", c.cream, 150, 54, 556, "l", 74)
		text(f, item.cd .. " с", "sub", c.sky, 590, 14, 114, "r")
		row(596, "heart", "Здоровье", tostring(item.hp), item.hp / 200, c.mint)
		row(654, "shoot", "Урон", (item.dmg or 1) > 1 and "+20%" or (item.melee or 1) > 1 and "меч +60%" or "обычный", (item.dmg or 1) > 1 and 1 or (item.melee or 1) > 1 and 0.8 or 0.6, c.red)
		row(712, "run", "Скорость", (item.walk or 1) > 1 and "+14%" or (item.walk or 1) < 1 and "-10%" or "обычная", ((item.walk or 1) - 0.7) / 0.46, c.sky)
	else
		img(side, rank(item.price), 18, 18, 724, 330)
		big[#big + 1] = preview(side, k, id, 28, 28, 704, 310, true)
		text(side, Ui.up(item.name), "win", c.cream, 28, 352, 710)
		text(side, item.desc or "Новый цвет корпуса и сопел, видят все", "body", c.cream, 30, 432, 700, "l", 64)
		if k == "main" then
			row(520, "shoot", "Урон", item.dmg .. (item.n and " x" .. item.n or ""), item.dmg * (item.n or 1) / 100, c.red)
			row(584, "reload", "Темп стрельбы", ("%.1f/с"):format(1 / item.cd), 1 / item.cd / 15, c.gold)
			row(648, "scope", "Дальность", item.range // 3 .. " м", item.range / 520)
		elseif k == "gun" then
			row(520, "shoot", "Урон", tostring(item.dmg), item.dmg / 30, c.red)
			row(584, "reload", "Темп стрельбы", ("%.1f/с"):format(1 / item.cd), 1 / item.cd / 16, c.gold)
			row(648, "scope", "Дальность", item.range // 3 .. " м", item.range / 700)
		elseif k == "skin" then
			for i, q in { { "корпус", item.hull }, { "борта", item.mid }, { "низ", item.dark }, { "полосы", item.trim }, { "сопла", item.glow } } do
				local d = img(side, "dot", 30 + (i - 1) * 142, 524, 124, 124)
				d.ImageColor3 = c.ink
				img(d, "dot", 9, 9, 106, 106).ImageColor3 = q[2]
				text(side, q[1], "tiny", c.cream, 30 + (i - 1) * 142, 656, 124, "c")
			end
		end
	end
	buy = Ui.btn(side, "gold", 20, 756, 720, 82, "", function()
		note.Text = ""
		if k == "buy" and plr:GetAttribute("NoSave") then note.Text, note.TextColor3 = "Профиль ещё сохраняется на другом сервере, перезайди через пару минут", c.red return end
		if k == "buy" then game:GetService("MarketplaceService"):PromptProductPurchase(plr, item.id) return end
		Net.Shop:FireServer(k, id)
	end)
	state()
end
local function show(k)
	tab, pick = k, nil
	table.clear(spin)
	table.clear(cards)
	grid:ClearAllChildren()
	-- больше шести товаров встают в четыре колонки
	local cols = #list[k][1] > 6 and 4 or 3
	local w = cols == 4 and 234 or 312
	for i, id in list[k][1] do
		local item = list[k][2][id]
		if k ~= "buy" and on(id) then pick = id end
		local b = mk("TextButton", grid, { Position = O((i - 1) % cols * (w + 14), (i - 1) // cols * 376), Size = O(w, 362), BackgroundTransparency = 1, Text = "", AutoButtonColor = false })
		local e = img(b, "glow", -46, -46, w + 92, 454)
		e.ImageColor3, e.ImageTransparency = c.gold, 0.1
		local f = img(b, rank(item.price), 0, 0, w, 362)
		local turn = preview(f, k, id, 16, 16, w - 32, 240)
		if turn then table.insert(spin, turn) end
		local low = img(f, "dark", 10, 256, w - 20, 98, 0.6)
		text(low, Ui.up(item.name), "sub", c.cream, 0, 8, w - 20, "c")
		local t = text(low, "", "sub", c.gold, 0, 48, w - 20, "c")
		local q = { e = e, item = item, t = t, gem = icon(low, "gem", w / 2 - 106, 44, 46), ok = icon(f, "check", w - 84, 6, 74), lock = icon(f, "lock", w - 82, 8, 70) }
		if k == "class" then
			local lv = Cfg.level(xp(id))
			local n = img(f, "tag", 8, 10, 104, 46)
			text(n, "УР. " .. lv, "tiny", c.gold, 0, 10, 104, "c")
			icon(f, item.icon, 10, 186, 70)
		end
		cards[id] = q
		b.Activated:Connect(function()
			if pick == id then return end
			pick, note.Text = id, ""
			Me.snd("click", nil, 0.4, 1.3)
			detail()
		end)
	end
	pick = pick or list[k][1][1]
	detail()
end
local x = 84
for _, t in tabs do
	btns[t[1]] = Ui.tab(win, x, 168, t[4], t[2], t[3], function() note.Text = "" show(t[1]) end)
	x += t[4] + 6
end

local function close() Me.open = false gui.Enabled = false end
Ui.close(win, close)
function Me.openShop(k)
	if not k then close() return end
	if ship:GetAttribute("Mode") ~= "hangar" then return end
	Me.open, Me.help = true, false
	note.Text, note.TextColor3 = "Кристаллы дают за каждый рейс: за станции, врагов, тёмный сектор и клад", c.muted
	gui.Enabled = true
	show(k)
	Ui.pop(win, sc)
end
ship:GetAttributeChangedSignal("Mode"):Connect(function() if gui.Enabled and ship:GetAttribute("Mode") ~= "hangar" then close() end end)
PPS.PromptTriggered:Connect(function(q)
	if q.Name == "Open" then Me.openShop(q.Parent:GetAttribute("Tab")) elseif q.Name == "Class" then Me.openShop("class") end
end)
Net:WaitForChild("Fx").OnClientEvent:Connect(function(k, ok, why)
	if k ~= "bought" then return end
	note.Text, note.TextColor3 = ok and "Готово!" or why or "Сейчас нельзя", ok and c.mint or c.red
	Me.snd(ok and "coin" or "click", nil, 0.5, ok and 1.2 or 0.6)
	if gui.Enabled then state() end
end)
plr.AttributeChanged:Connect(function() if gui.Enabled then state() end end)
ship.AttributeChanged:Connect(function(k) if gui.Enabled and (k == "Skin" or k == "Gun") then state() end end)
RunService.PreRender:Connect(function()
	if not gui.Enabled then return end
	local t = os.clock()
	for _, f in spin do f(t) end
	for _, f in big do if f then f(t) end end
end)
