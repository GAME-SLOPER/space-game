-- задания на станциях: что делать, какие волны приходят и когда снимается поле с заряда
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local G = require(script.Parent.G)
local Mobs = require(script.Parent.Mobs)
local Gear = require(script.Parent.Gear)
local Loot = require(script.Parent.Loot)
local fx = RS.Net.Fx
local ship = workspace.Ship

local Jobs = { all = {}, at = nil }
local all = Jobs.all
local red, green = Color3.fromRGB(255, 80, 64), Color3.fromRGB(90, 255, 140)

local function here(j) return G.mode == "docked" and Jobs.at == j.n end
local function inWave(j, w)
	local c = 0
	for _, e in Mobs.list do if e.stop == j.n and e.wave == w then c += 1 end end
	return c
end
local function unlock(j, s)
	if j.open then return end
	j.open = true
	if j.shield then j.shield.Transparency = 1 end
	fx:FireAllClients("rumble")
	Loot.unlock(j.m.Name)
	G.say(s or "Поле снято. Забирай заряд!")
end
-- ближайшая к игрокам невыполненная цель
local function nearest(list)
	local at, bd
	for _, x in list do
		if not x:GetAttribute("On") then
			local d = 1e9
			for _, p in Players:GetPlayers() do local r = G.root(p) if r then d = math.min(d, (r.Position - x.Position).Magnitude) end end
			if d < (bd or 1e10) then at, bd = x.Position, d end
		end
	end
	return at
end
local function count(list) local n = 0 for _, x in list do if x:GetAttribute("On") then n += 1 end end return n end
local function boss(j, s)
	j.boss = true
	G.say(s)
	fx:FireAllClients("roar", j.dock.Position)
	task.delay(1.4, function() if here(j) then G.place(j.n, 5) end end)
end

local K = {}
K.power = {
	hello = "Станция обесточена. Запусти генераторы",
	start = function(j) j.last = j.n == 8 and 4 or 5 end,
	text = function(j)
		local on = count(j.gens)
		if on < #j.gens then return "Запусти генераторы: " .. on .. " из " .. #j.gens, nearest(j.gens) end
		return "Победи охрану: " .. inWave(j, j.last), Mobs.last(j.n, j.last)
	end,
	gen = function(j, on)
		G.place(j.n, on)
		if on < #j.gens then G.say("Генератор запущен: " .. on .. " из " .. #j.gens .. ". На шум бегут враги!")
		else
			j.final = true
			G.place(j.n, j.last)
			G.say(j.n == 8 and "Башня под током. Заряд на крыше Совета, там ждут" or "Питание есть! Охрана проснулась")
		end
	end,
	dead = function(j) if j.final and inWave(j, j.last) == 0 then unlock(j) end end,
}
K.flag = {
	hello = "Флагман пиратов! Взорви два реактора и доберись до мостика",
	text = function(j)
		local on = count(j.gens)
		if on < 2 then return "Заминируй реакторы: " .. on .. " из 2", nearest(j.gens) end
		return "Победи капитана на мостике", Mobs.last(j.n, nil, "captain") or j.key.Position
	end,
	gen = function(j, on, g)
		if on < 2 then G.say("Заряд стоит. Остался второй реактор") return end
		fx:FireAllClients("boom", g.Position + Vector3.new(0, 4, 0), 18)
		G.place(j.n, 1)
		G.say("Реакторы взорваны, тревога!")
		task.delay(5, function() if here(j) then G.place(j.n, 2) fx:FireAllClients("roar", j.key.Position) G.say("Капитан Рваный Парус вышел в бой!") end end)
	end,
	dead = function(j, e) if e.k == "captain" then unlock(j, "Капитан повержен! Заряд в его рубке") end end,
}
K.purge = {
	hello = "Здесь всё кишит тварями. Зачисти станцию",
	text = function(j) return j.boss and "Убей вожака" or "Зачисти станцию: осталось " .. Mobs.left(j.n), Mobs.last(j.n) end,
	dead = function(j)
		if Mobs.left(j.n) > 0 then return end
		if not j.boss then boss(j, "Земля дрожит... Вожак идёт!") elseif not j.wait then unlock(j) end
	end,
}
K.cores = {
	hello = "Разбей три ядра, чтобы снять поле",
	text = function(j)
		local n, at = 0, nil
		for _, e in Mobs.list do if e.k == "core" and e.stop == j.n then n += 1 at = at or e.root.Position end end
		return "Разбей ядра: осталось " .. n, at
	end,
	dead = function(j, e)
		if e.k ~= "core" then return end
		local n = 0
		for _, o in Mobs.list do if o.k == "core" and o.stop == j.n then n += 1 end end
		G.place(j.n, 3 - n)
		if n > 0 then G.say("Осталось ядер: " .. n) else unlock(j, "Поле снято, но сюда идёт кто-то большой!") boss(j, "Поле снято, но сюда идёт кто-то большой!") end
	end,
}
K.haul = {
	hello = "Найди три батареи и принеси их к машине в зале",
	text = function(j)
		for _, p in Players:GetPlayers() do if p:GetAttribute("Carry") == "bat" then return "Отнеси батарею к машине", j.machine.Position + Vector3.new(0, 5, 0) end end
		return "Найди батареи: " .. (j.got or 0) .. " из " .. #j.bats, nearest(j.bats)
	end,
	fast = function(j)
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("Carry") ~= "bat" then continue end
			local r = G.root(p)
			if not r then
				-- погиб с батареей: она возвращается на место
				p:SetAttribute("Carry", nil)
				local b = j.held and j.held[p]
				if b then b.Transparency = 0 b:SetAttribute("On", nil) b.Grab.Enabled = true end
			elseif (r.Position - j.machine.Position).Magnitude < 11 then
				p:SetAttribute("Carry", nil)
				j.got = (j.got or 0) + 1
				local s = j.slots[j.got]
				if s then s.Material, s.Color = Enum.Material.Neon, Color3.fromRGB(255, 206, 80) end
				fx:FireAllClients("key", j.machine.Position)
				G.pay(30, p)
				if j.got >= #j.bats then unlock(j, "Машина работает, поле снято!") boss(j, "Машина работает, поле снято! Но на шум кто-то идёт")
				else G.place(j.n, j.got) G.say("Батарея на месте: " .. j.got .. " из " .. #j.bats) end
			end
		end
	end,
}
K.rescue = {
	hello = "Пираты держат здесь пленных. Освободи их",
	text = function(j) return "Освободи пленных: " .. count(j.cages) .. " из " .. #j.cages, nearest(j.cages) end,
}
K.hack = {
	hello = "Взломай терминал и продержись, пока идёт взлом",
	text = function(j) return j.t and "Держись у терминала: " .. math.floor(j.t * 100) .. "%" or "Взломай терминал", j.term.Position end,
	tick = function(j)
		if not j.t or j.open then return end
		local on = false
		for _, p in Players:GetPlayers() do on = on or G.close(p, j.term.Position, 26) end
		j.t = math.clamp(j.t + (on and 0.5 / 40 or -0.5 / 60), 0, 1)
		ship:SetAttribute("Hold", j.t)
		local w = math.floor(j.t * 4) + 1
		if w > (j.w or 0) then j.w = w G.place(j.n, math.min(w, 4)) end
		if j.t >= 1 then
			ship:SetAttribute("Hold", 0)
			unlock(j, "Терминал взломан! Хватай заряд")
		end
	end,
}
-- волны с передышками: оборона колонии и арена тёмного сектора
local function waves(j, pause, win)
	local now = os.clock()
	if j.open then return end
	if j.nextAt then
		if now >= j.nextAt then
			j.nextAt = nil
			j.w += 1
			G.place(j.n, j.w)
			G.say("Волна " .. j.w .. " из 5!")
			fx:FireAllClients("roar", j.dock.Position)
		end
	elseif inWave(j, j.w) == 0 then
		if j.w >= 5 then win() else j.nextAt = now + pause G.pay(20 + 10 * j.w) end
	end
end
local function wtext(j, s, at)
	if j.nextAt then return s .. ": волна " .. j.w + 1 .. " через " .. math.max(0, math.ceil(j.nextAt - os.clock())), at end
	return s .. ": волна " .. j.w .. " из 5, врагов " .. inWave(j, j.w), Mobs.last(j.n, j.w) or at
end
K.guard = {
	hello = "На колонию идёт орда! Защити щитовой генератор",
	start = function(j)
		j.w, j.nextAt, j.hp = 0, os.clock() + 14, 1
		j.max = 700 * (1 + 0.25 * (G.count() - 1)) * (1 + 0.1 * (G.level or 0))
		Mobs.target, Mobs.targetStop = j.target, j.n
		Mobs.onTarget = function(n)
			if j.open or not here(j) then return end
			j.hp = math.max(0, j.hp - n / j.max)
			ship:SetAttribute("Target", j.hp)
			j.target.Color = Color3.fromRGB(255, 90, 80):Lerp(Color3.fromRGB(90, 230, 255), j.hp)
			if j.hp <= 0 then
				-- поражение не тупик: волна повторяется, но часть гаек пропала
				Mobs.drop(j.n)
				j.hp, j.w, j.nextAt = 0.6, math.max(0, j.w - 1), os.clock() + 12
				ship:SetAttribute("Target", j.hp)
				ship:SetAttribute("Credits", math.floor(ship:GetAttribute("Credits") * 0.75))
				fx:FireAllClients("boom", j.target.Position, 26)
				G.say("Генератор пал! Его чинят, волна начнётся заново. Потеряно 25% гаек")
			end
		end
		ship:SetAttribute("Target", 1)
	end,
	text = function(j) return wtext(j, "Защити генератор", j.target.Position) end,
	tick = function(j) waves(j, 11, function()
		ship:SetAttribute("Target", nil)
		G.pay(150)
		unlock(j, "Колония спасена! Они открыли для тебя склад и отдали заряд")
	end) end,
	leave = function() Mobs.target = nil ship:SetAttribute("Target", nil) end,
}
K.arena = {
	hello = "Тёмный сектор. Продержись пять волн, и сокровищница твоя",
	start = function(j) j.w, j.nextAt = 0, os.clock() + 8 end,
	text = function(j) return wtext(j, "Продержись", j.key.Position) end,
	tick = function(j) waves(j, 8, function() unlock(j, "Сектор зачищен! Сокровищница открыта") end) end,
}

function Jobs.scan(n, m)
	local j = { n = n, m = m, kind = n == 8 and "power" or m:GetAttribute("Job"), gens = {}, bats = {}, slots = {}, cages = {} }
	for _, x in m:GetDescendants() do
		local k = x.Name
		if k == "Gen" and x:IsA("BasePart") then table.insert(j.gens, x)
		elseif k == "Battery" then table.insert(j.bats, x)
		elseif k == "Slot" and x:IsA("BasePart") then j.slots[x:GetAttribute("I")] = x
		elseif k == "Cage" then table.insert(j.cages, x)
		elseif k == "Machine" then j.machine = x elseif k == "Term" then j.term = x elseif k == "Target" then j.target = x
		elseif k == "Key" then j.key = x elseif k == "Shield" and x:IsA("BasePart") then j.shield = x elseif k == "Dock" then j.dock = x end
	end
	if j.shield then j.shield.Transparency = n == 8 and 0.45 or 0 end
	all[n] = j
	local h = K[j.kind]
	if not h then return j end
	local on = {}
	for _, g in j.gens do
		g:SetAttribute("On", nil)
		g.Power.Enabled = true
		local lamps = {}
		for _, x in g.Parent:GetChildren() do if x.Name == "GenLamp" and (x.Position - g.Position).Magnitude < 8 then x.Color = red table.insert(lamps, x) end end
		table.insert(on, g.Power.Triggered:Connect(function(p)
			if g:GetAttribute("On") or not here(j) or not G.close(p, g.Position, 15) then return end
			g:SetAttribute("On", true)
			g.Power.Enabled = false
			for _, x in lamps do x.Color = green end
			fx:FireAllClients("rumble")
			h.gen(j, count(j.gens), g)
		end))
	end
	for _, b in j.bats do
		b.Grab.Triggered:Connect(function(p)
			if b:GetAttribute("On") or p:GetAttribute("Carry") or not here(j) or not G.close(p, b.Position, 14) then return end
			b:SetAttribute("On", true)
			b.Transparency, b.Grab.Enabled = 1, false
			j.held = j.held or {}
			j.held[p] = b
			p:SetAttribute("Carry", "bat")
			fx:FireAllClients("coin", b.Position)
		end)
	end
	for _, c in j.cages do
		c.Free.Triggered:Connect(function(p)
			if c:GetAttribute("On") or not here(j) or not G.close(p, c.Position, 15) then return end
			c:SetAttribute("On", true)
			c.Free.Enabled = false
			c.Transparency = 1
			local d = j.dolls and j.dolls[c]
			if d then d:SetAttribute("Idle", "cheer") task.delay(3, function() fx:FireAllClients("ring", c.Position, 5, green) d:Destroy() end) end
			G.pay(45, p)
			local n_ = count(j.cages)
			fx:FireAllClients("coin", c.Position)
			if n_ >= #j.cages then unlock(j, "Все на свободе! Поле снято") boss(j, "Все на свободе, но хозяин логова в ярости!")
			else G.place(j.n, n_) G.say("Пленник свободен: " .. n_ .. " из " .. #j.cages .. ". Засада!") end
		end)
	end
	if j.kind == "rescue" and G.doll then
		j.dolls = {}
		for i, c in j.cages do
			local d = G.doll("Captive", ({ "medic", "engineer", "assault" })[i % 3 + 1], CFrame.new(c.Position - Vector3.new(0, 4.4, 0)) * CFrame.Angles(0, i * 2, 0))
			d:SetAttribute("Idle", "talk")
			j.dolls[c] = d
		end
	end
	if j.term then
		j.term.Hack.Triggered:Connect(function(p)
			if j.t or not here(j) or not G.close(p, j.term.Position, 15) then return end
			j.t = 0
			j.term.Hack.Enabled = false
			j.term.Color = Color3.fromRGB(255, 210, 90)
			for _, x in j.term:GetDescendants() do if x:IsA("TextLabel") then x.Text = "ВЗЛОМ ИДЁТ\nне отходи" end end
			G.say("Взлом пошёл! Держись рядом с терминалом")
		end)
	end
	for _, x in m:GetDescendants() do
		if x.Name == "Pad" and x:FindFirstChild("Turret") then
			x.Turret.Triggered:Connect(function(p)
				if not here(j) or not G.close(p, x.Position, 13) then return end
				if ship:GetAttribute("Credits") < 120 then fx:FireClient(p, "note", "Нужно 120 гаек") return end
				ship:SetAttribute("Credits", ship:GetAttribute("Credits") - 120)
				x.Turret.Enabled = false
				Gear.turret(nil, x.Position + Vector3.new(0, 0.3, 0), 900, 9)
				fx:FireAllClients("coin", x.Position)
			end)
		end
	end
	return j
end
function Jobs.clear()
	for n, j in all do if j.dolls then for _, d in j.dolls do d:Destroy() end end all[n] = nil end
	Mobs.target, Jobs.at = nil, nil
	ship:SetAttribute("Target", nil)
	ship:SetAttribute("Hold", 0)
end
function Jobs.dock(n)
	Jobs.at = n
	local j = all[n]
	local h = j and K[j.kind]
	if not h then return end
	if not j.begun then
		j.begun = true
		G.place(n, 0)
		if h.start then h.start(j) end
	elseif j.kind == "guard" and not j.open then
		Mobs.target = j.target
		if inWave(j, j.w) == 0 and not j.nextAt then j.nextAt = os.clock() + 10 end
	end
	G.say(h.hello)
end
function Jobs.leave()
	local j = all[Jobs.at]
	if j and K[j.kind] and K[j.kind].leave then K[j.kind].leave(j) end
	Jobs.at = nil
end
function Jobs.open(n) return all[n] and all[n].open end
function Jobs.text(n) local j = all[n] local h = j and K[j.kind] if h then return h.text(j) end end
function Jobs.fast() local j = all[Jobs.at] local h = j and K[j.kind] if h and h.fast and here(j) and not j.open then h.fast(j) end end
function Jobs.tick() local j = all[Jobs.at] local h = j and K[j.kind] if h and h.tick and here(j) then h.tick(j) end end
function Jobs.dead(e) local j = all[e.stop] local h = j and K[j.kind] if h and h.dead and not j.open and here(j) then h.dead(j, e) end end
return Jobs
