-- кристаллы, покупки и выбор игрока. Без публикации плейса работает в памяти
local Players = game:GetService("Players")
local DSS = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)

local LOCK = 180
local def = { v = 2, stars = 0, wins = 0, runs = 0, step = 0, day = 0, row = 0, paid = {}, xp = {}, class = "assault", main = "rifle", skin = "base", gun = "laser", own = { ["class/assault"] = true, ["main/rifle"] = true, ["skin/base"] = true, ["gun/laser"] = true } }
local store
if game.GameId ~= 0 then
	local ok, s = pcall(DSS.GetDataStore, DSS, "Crew1")
	store = ok and s or nil
end

local Data = { all = {}, changed = Instance.new("BindableEvent") }
local live = {}
local cat = { class = Cfg.classes, main = Cfg.guns, skin = Cfg.skins, gun = Cfg.shipGuns }

local function fill(d)
	for k, v in def do if d[k] == nil then d[k] = type(v) == "table" and table.clone(v) or v end end
	for k in cat do if not cat[k][d[k]] then d[k] = def[k] end end
	return d
end
local function try(fn)
	for i = 1, 4 do
		local ok, r = pcall(fn)
		if ok then return true, r end
		if i == 4 then return false, r end
		task.wait(2 ^ i)
	end
end
local function show(p)
	local d = Data.all[p]
	for _, k in { "stars", "class", "main", "skin", "gun" } do p:SetAttribute(k, d[k]) end
	p:SetAttribute("Xp", d.xp[d.class] or 0)
	p:SetAttribute("Lv", Cfg.level(d.xp[d.class]))
	local xs = {}
	for k, x in d.xp do table.insert(xs, k .. "=" .. x) end
	p:SetAttribute("XpAll", table.concat(xs, ","))
	p:SetAttribute("Wins", d.wins)
	local own = {}
	for k in d.own do table.insert(own, k) end
	p:SetAttribute("own", table.concat(own, ","))
	local l = p:FindFirstChild("leaderstats")
	if not l then
		l = Instance.new("Folder")
		l.Name = "leaderstats"
		for _, n in { "Клады", "Кристаллы" } do Instance.new("IntValue", l).Name = n end
		l.Parent = p
	end
	l["Клады"].Value, l["Кристаллы"].Value = d.wins, d.stars
	Data.changed:Fire(p)
end

-- воронка новичка и движение кристаллов видны в аналитике Creator Hub, работает после публикации
local AS = game:GetService("AnalyticsService")
function Data.step(p, i, name)
	local d = Data.all[p]
	if not d or d.runs > 0 or d.step >= i then return end
	d.step = i
	if store then pcall(AS.LogOnboardingFunnelStepEvent, AS, p, i, name) end
end
local function flow(p, n, why, sku)
	if not store or n == 0 then return end
	pcall(AS.LogEconomyEvent, AS, p, Enum.AnalyticsEconomyFlowType[n > 0 and "Source" or "Sink"], "Stars", math.abs(n), Data.all[p].stars, Enum.AnalyticsEconomyTransactionType[why].Name, sku)
end

local function save(p, bye)
	local d = Data.all[p]
	if not store or not d or not live[p] then return end
	local ok, e = try(function()
		return store:UpdateAsync("p" .. p.UserId, function(old)
			old = old or {}
			-- чужой живой сервер уже держит профиль, перетирать нельзя
			if old.lock and old.lock ~= game.JobId and os.time() - (old.at or 0) < LOCK then return nil end
			return { data = d, lock = not bye and game.JobId or nil, at = os.time() }
		end)
	end)
	if not ok then warn("сохранение", p.Name, e) end
	return ok and e ~= nil
end

local function join(p)
	if Data.all[p] then return end
	local d, held
	if store then
		local ok, e
		for i = 1, 6 do
			held = false
			ok, e = try(function()
				return store:UpdateAsync("p" .. p.UserId, function(old)
					old = old or {}
					if old.lock and old.lock ~= game.JobId and os.time() - (old.at or 0) < LOCK then held = true return nil end
					held = false
					d = old.data or {}
					return { data = d, lock = game.JobId, at = os.time() }
				end)
			end)
			if not ok or not held then break end
			task.wait(5)
		end
		live[p] = ok and not held
		if not live[p] then
			warn("профиль", p.Name, held and "занят другим сервером" or e)
			p:SetAttribute("NoSave", true)
			d = nil
		end
	end
	if not p.Parent then return end
	Data.all[p] = fill(d or {})
	-- в Studio без сохранений даём кристаллы, чтобы всё можно было попробовать
	if not store and game:GetService("RunService"):IsStudio() then Data.all[p].stars = 3000 end
	-- подарок за вход: каждый день подряд больше, пропуск сбрасывает ряд
	local d2 = Data.all[p]
	local today = os.time() // 86400
	if today > d2.day then
		d2.row = today == d2.day + 1 and math.min(d2.row + 1, #Cfg.daily) or 1
		d2.day = today
		d2.stars += Cfg.daily[d2.row]
		p:SetAttribute("Gift", Cfg.daily[d2.row])
		flow(p, Cfg.daily[d2.row], "TimedReward", "daily")
	end
	show(p)
	Data.step(p, 1, "Зашёл")
end

function Data.add(p, n, win)
	local d = Data.all[p]
	if not d then return end
	d.stars += n
	-- сколько заработал, столько же опыта получает класс
	d.xp[d.class] = (d.xp[d.class] or 0) + n
	if win then d.wins += 1 end
	d.runs += 1
	-- после первого рейса хватает на новый класс или ствол
	local gift = d.runs == 1 and Cfg.first or nil
	d.stars += gift or 0
	flow(p, n + (gift or 0), "Gameplay", win and "win" or "run")
	show(p)
	return gift
end
-- покупает, если ещё нет, и сразу выбирает
function Data.pick(p, k, id)
	local d, item = Data.all[p], cat[k] and cat[k][id]
	if not d or not item or not item.price then return false end
	local key = k .. "/" .. id
	if not d.own[key] then
		if d.stars < item.price then return false, "Не хватает кристаллов: нужно " .. item.price end
		d.stars -= item.price
		flow(p, -item.price, "Shop", key)
		d.own[key] = true
	end
	d[k] = id
	if k == "class" then
		-- оружие класса выдаётся вместе с ним
		local m = item.main
		d.own["main/" .. m] = true
		d.main = m
	end
	show(p)
	return true
end

-- покупка засчитывается только после записи профиля, номер чека хранится от повторной выдачи
function Data.receipt(r)
	local wait_ = Enum.ProductPurchaseDecision.NotProcessedYet
	local p = Players:GetPlayerByUserId(r.PlayerId)
	local d = p and Data.all[p]
	if not d or not live[p] then return wait_ end
	local item
	for _, x in Cfg.products do if x.id ~= 0 and x.id == r.ProductId then item = x end end
	if not item then return wait_ end
	local id = tostring(r.PurchaseId)
	if not table.find(d.paid, id) then
		table.insert(d.paid, id)
		if #d.paid > 60 then table.remove(d.paid, 1) end
		d.stars += item.stars
		flow(p, item.stars, "IAP", tostring(item.id))
		show(p)
	end
	return save(p) and Enum.ProductPurchaseDecision.PurchaseGranted or wait_
end
game:GetService("MarketplaceService").ProcessReceipt = Data.receipt

Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do task.spawn(join, p) end
Players.PlayerRemoving:Connect(function(p)
	save(p, true)
	Data.all[p], live[p] = nil, nil
end)
task.spawn(function()
	while task.wait(90) do for _, p in Players:GetPlayers() do task.spawn(save, p) end end
end)
game:BindToClose(function()
	local n = 0
	for _, p in Players:GetPlayers() do
		n += 1
		task.spawn(function() save(p, true) live[p] = nil n -= 1 end)
	end
	local t = os.clock()
	while n > 0 and os.clock() - t < 25 do task.wait() end
end)
return Data
