-- сундуки, находки на полу, модули шаттла, лавки и дроны-напарники
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local G = require(script.Parent.G)
local Mobs = require(script.Parent.Mobs)
local Gear = require(script.Parent.Gear)
local Works = require(script.Parent.Works)
local Net = RS.Net
local ship, world = workspace.Ship, workspace.World
local rng = Random.new()

local Loot = { apply = function() end }
local live, chests, stock = nil, {}, {}
G.mods, G.bag, G.slots = {}, {}, Cfg.slots

local function pick(w)
	local sum = 0
	for _, n in w do sum += n end
	local x = rng:NextNumber() * sum
	for k, n in w do x -= n if x <= 0 then return k end end
	return (next(w))
end
local function rarOf(tier) return pick(Cfg.tiers[tier].rar) end
-- редкость уже выпала, под неё выбирается ствол
local function gunOf(r)
	local w = {}
	for id, n in Cfg.lootGuns do
		local m = Cfg.guns[id].min or 1
		if m <= r then w[id] = n * (m == r and 3 or 1) end
	end
	return pick(w)
end
function G.mod(id) return table.find(G.mods, id) ~= nil end

local function show()
	ship:SetAttribute("Mods", table.concat(G.mods, ","))
	ship:SetAttribute("Bag", table.concat(G.bag, ","))
	ship:SetAttribute("Slots", G.slots)
	Loot.apply()
	Works.show()
end
local function modRoll()
	local w = {}
	for id, x in Cfg.mods do
		if not table.find(G.mods, id) and not table.find(G.bag, id) then w[id] = 5 - x.rar end
	end
	return next(w) and pick(w) or nil
end
-- модуль сам встаёт в свободный слот, иначе ждёт в трюме
function Loot.addMod(id)
	if table.find(G.mods, id) or table.find(G.bag, id) then return false end
	table.insert(#G.mods < G.slots and G.mods or G.bag, id)
	show()
	return true
end

local function name(kind, id, r)
	if kind == "gun" then return Cfg.guns[id].name, Cfg.rar[r].name .. " оружие" end
	if kind == "mod" then return Cfg.mods[id].name, "Модуль корабля" end
	if kind == "pal" then return Cfg.pals[id].name, "Напарник" end
	return "Аптечка", "Полное здоровье"
end
function Loot.drop(at, kind, id, r)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "Drop", Vector3.new(2.4, 2.4, 2.4), 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Position = at + Vector3.new(0, 2.2, 0)
	p:SetAttribute("Kind", kind)
	p:SetAttribute("Id", id or "")
	p:SetAttribute("Rar", r or 1)
	local q = Instance.new("ProximityPrompt")
	q.Name, q.ActionText, q.ObjectText = "Take", name(kind, id, r or 1)
	q.HoldDuration, q.MaxActivationDistance, q.RequiresLineOfSight, q.Style = 0.15, 9, false, Enum.ProximityPromptStyle.Custom
	q.Parent = p
	q.Triggered:Connect(function(plr)
		if not p.Parent or not G.close(plr, p.Position, 15) then return end
		if kind == "gun" then
			p:Destroy()
			local was, wr = Gear.give(plr, id, r)
			if was and not (was == "pistol" and wr == 1) then Loot.drop(at, "gun", was, wr) end
		elseif kind == "pal" then
			p:Destroy()
			local was = plr:GetAttribute("Pal")
			plr:SetAttribute("Pal", id)
			if was and was ~= id then Loot.drop(at, "pal", was) end
		elseif kind == "heal" then
			p:Destroy()
			local _, h = G.root(plr)
			if h then h.Health = h.MaxHealth end
		else
			p:Destroy()
			if Loot.addMod(id) then G.say("Модуль «" .. Cfg.mods[id].name .. "» " .. (table.find(G.mods, id) and "установлен на корабль" or "ждёт в мастерской на борту")) end
		end
		Net.Fx:FireAllClients("coin", p.Position)
	end)
	p.Parent = live
	return p
end

local function give(tier, at, face)
	local t = Cfg.tiers[tier]
	local n = 0
	local function put(kind)
		n += 1
		local spot = at + face * 4.5 + face:Cross(Vector3.yAxis) * (n == 2 and 3.4 or t.two and -3.4 or 0)
		if kind == "gun" then local r_ = rarOf(tier) Loot.drop(spot, "gun", gunOf(r_), r_)
		elseif kind == "pal" then Loot.drop(spot, "pal", Cfg.palOrder[rng:NextInteger(1, 3)])
		elseif kind == "heal" then Loot.drop(spot, "heal")
		elseif kind == "mod" then
			local id = modRoll()
			if id then Loot.drop(spot, "mod", id, Cfg.mods[id].rar) else G.pay(200) end
		end
	end
	G.pay(rng:NextInteger(t.cash[1], t.cash[2]))
	if t.two then put("gun") put("mod") else local k = pick(t.what) if k ~= "cash" then put(k) end end
end
local tint = { Color3.fromRGB(150, 120, 90), Color3.fromRGB(80, 170, 255), Color3.fromRGB(190, 100, 255), Color3.fromRGB(255, 176, 50) }
local function chest(mark)
	-- иногда попадается сундук получше
	local tier = math.min(4, mark:GetAttribute("Tier") + (rng:NextNumber() < 0.2 and 1 or 0))
	local m = RS.Models.Chest:Clone()
	m:ScaleTo(0.42 + tier * 0.06)
	local base, lid = m.chest_base, m.chest_lid
	local _, sz = m:GetBoundingBox()
	m:PivotTo(mark.CFrame)
	local cf = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + (mark.Position + Vector3.new(0, sz.Y / 2, 0) - cf.Position))
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then x.Anchored, x.CanQuery, x.CanTouch = true, false, false end
		if x:IsA("ProximityPrompt") then x:Destroy() end
	end
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Parent = tint[tier], 14, 1.6, base
	local g = Instance.new("Part")
	g.Name, g.Size, g.Color, g.Material = "Rim", Vector3.new(sz.X * 0.96, 0.12, sz.Z * 0.96), tint[tier], Enum.Material.Neon
	g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CFrame, g.Parent = true, false, false, false, CFrame.new(mark.Position + Vector3.new(0, 0.08, 0)) * mark.CFrame.Rotation, m
	local q = Instance.new("ProximityPrompt")
	q.Name, q.ActionText, q.ObjectText, q.HoldDuration = "OpenChest", "Открыть", Cfg.tiers[tier].name, 0.5
	q.MaxActivationDistance, q.RequiresLineOfSight, q.Style, q.Parent = 10, false, Enum.ProximityPromptStyle.Custom, base
	q.Triggered:Connect(function(plr)
		if not q.Enabled or not G.close(plr, base.Position, 16) then return end
		q.Enabled = false
		plr.Character:SetAttribute("Swing", "chest")
		local hinge = base.CFrame * CFrame.new(0, base.Size.Y / 2, base.Size.Z / 2)
		TweenService:Create(lid, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = hinge * CFrame.Angles(1.25, 0, 0) * hinge:ToObjectSpace(lid.CFrame) }):Play()
		Net.Fx:FireAllClients("chest", base.Position, tint[tier], tier)
		task.wait(0.5)
		local root = G.root(plr)
		local v = root and (root.Position - base.Position) * Vector3.new(1, 0, 1) or -base.CFrame.LookVector
		give(tier, mark.Position, v.Magnitude > 0.1 and v.Unit or Vector3.zAxis)
	end)
	m.Name, m.Parent = "Chest", live
	table.insert(chests, m)
	-- запертый сундук откроется после задания
	if mark:GetAttribute("Lock") then
		q.Enabled = false
		g.Color = Color3.fromRGB(255, 70, 60)
		m:SetAttribute("Rim", tier)
	end
	m:SetAttribute("Stop", mark:FindFirstAncestorOfClass("Model").Name)
end
function Loot.unlock(name)
	for _, m in chests do
		if m.Parent and m:GetAttribute("Stop") == name and m:GetAttribute("Rim") then
			m.chest_base.OpenChest.Enabled = true
			m.Rim.Color = tint[m:GetAttribute("Rim")]
			m:SetAttribute("Rim", nil)
		end
	end
end

-- лавка: набор товаров свой на каждый забег
local function newStock(n)
	local s = { { kind = "fix", price = 90, left = 3 }, { kind = "heal", price = 60, left = 5 } }
	local seen = {}
	for _ = 1, 3 do
		local r = pick({ 20, 46, 26, 8 })
		local id repeat id = gunOf(r) until not seen[id]
		seen[id] = true
		table.insert(s, { kind = "gun", id = id, rar = r, price = math.floor(110 * Cfg.rar[r].k ^ 2.6 / 10) * 10, left = 1 })
	end
	local mods = table.clone(Cfg.modOrder)
	rng:Shuffle(mods)
	for i = 1, 3 do table.insert(s, { kind = "mod", id = mods[i], price = Cfg.mods[mods[i]].price, left = 1 }) end
	local pal = Cfg.palOrder[rng:NextInteger(1, 3)]
	table.insert(s, { kind = "pal", id = pal, price = Cfg.pals[pal].price, left = 1 })
	stock[n] = s
end
local function sync(n) ship:SetAttribute("Stock" .. n, HttpService:JSONEncode(stock[n])) end
local shops = {}
for _, n in { "Lighthouse", "Market" } do
	local m = world:FindFirstChild(n)
	for _, x in m and m:GetDescendants() or {} do
		if x.Name == "Dock" then shops[x:GetAttribute("N")] = m end
	end
end
Net.Trade.OnServerEvent:Connect(function(p, n, i)
	if type(n) ~= "number" or type(i) ~= "number" or not stock[n] or G.mode == "hangar" or G.mode == "end" then return end
	local it = stock[n][i]
	local root = G.root(p)
	if not it or it.left < 1 or not root then return end
	-- бродячий торговец (номер 0) торгует, пока корабль рядом с ним
	if n == 0 then if not G.merchant or (ship:GetPivot().Position - G.merchant).Magnitude > 190 then return end
	elseif not shops[n] or (shops[n].Trader.Position - root.Position).Magnitude > 30 then return end
	if ship:GetAttribute("Credits") < it.price then Net.Fx:FireClient(p, "bought", false, "Не хватает гаек") return end
	if it.kind == "mod" and (table.find(G.mods, it.id) or table.find(G.bag, it.id)) then Net.Fx:FireClient(p, "bought", false, "Такой модуль уже есть") return end
	it.left -= 1
	ship:SetAttribute("Credits", ship:GetAttribute("Credits") - it.price)
	if it.kind == "gun" then
		local was, wr = Gear.give(p, it.id, it.rar)
		if was and n ~= 0 and not (was == "pistol" and wr == 1) then Loot.drop(root.Position - Vector3.new(0, 3, 0), "gun", was, wr) end
	elseif it.kind == "pal" then p:SetAttribute("Pal", it.id)
	elseif it.kind == "mod" then Loot.addMod(it.id)
	elseif it.kind == "fix" then G.patch()
	else local _, h = G.root(p) h.Health = h.MaxHealth end
	sync(n)
	Net.Fx:FireClient(p, "bought", true)
end)

-- сборка корабля: что стоит в слотах, решает экипаж
local function build(p, act, id)
	if G.mode == "hangar" or G.mode == "end" then return end
	if act == "slot" then
		local c = Cfg.slotPrice[G.slots - Cfg.slots + 1]
		if G.slots >= Cfg.slotMax or not c then return end
		if ship:GetAttribute("Credits") < c then Net.Fx:FireClient(p, "note", "Нужно гаек: " .. c) return end
		ship:SetAttribute("Credits", ship:GetAttribute("Credits") - c)
		G.slots += 1
	elseif type(id) ~= "string" then return
	elseif act == "on" then
		local i = table.find(G.bag, id)
		if not i then return end
		if #G.mods >= G.slots then Net.Fx:FireClient(p, "note", "Все слоты заняты. Сними модуль или купи слот") return end
		table.remove(G.bag, i)
		table.insert(G.mods, id)
	elseif act == "off" then
		local i = table.find(G.mods, id)
		if not i then return end
		table.remove(G.mods, i)
		table.insert(G.bag, id)
	else return end
	show()
	Net.Fx:FireAllClients("build", ship.Core.Position, act, id)
end
Net.Build.OnServerEvent:Connect(build)
Works.act = build

function Loot.reset(folder)
	live = folder
	table.clear(chests)
	G.mods, G.bag, G.slots = {}, {}, Cfg.slots
	G.merchant = nil
	for _, x in world:GetDescendants() do
		if x.Name == "Chest" and x:IsA("BasePart") and x:GetAttribute("Tier") then chest(x) end
	end
	for _, n in { 4, 10, 0 } do newStock(n) sync(n) end
	for _, p in Players:GetPlayers() do Gear.basic(p) end
	show()
end
function Loot.restock(n) newStock(n) sync(n) end

-- с врагов иногда что-то падает, с сильных всегда
local rich = { brute = 2, queen = 3, bastion = 3, captain = 4, frigate = 0, boss = 0 }
function Loot.kill(e)
	if e.fly or not live then return end
	local h = workspace:Raycast(e.pos, Vector3.new(0, -16, 0), Mobs.walls)
	if not h then return end
	local t = rich[e.k]
	if t and t > 0 then give(t, h.Position, Vector3.zAxis)
	elseif not t and rng:NextNumber() < 0.07 then
		if rng:NextNumber() < 0.5 then Loot.drop(h.Position, "heal") else local r_ = rarOf(1) Loot.drop(h.Position, "gun", gunOf(r_), r_) end
	end
end

-- дроны-напарники
task.spawn(function()
	while true do
		task.wait(0.55)
		for _, p in Players:GetPlayers() do
			local pal = p:GetAttribute("Pal")
			local root, h = G.root(p)
			if pal and root and G.mode ~= "hangar" then
				if pal == "med" then h.Health = math.min(h.MaxHealth, h.Health + h.MaxHealth * 0.011)
				elseif pal == "gun" and not h.SeatPart then
					local from = root.Position + Vector3.new(0, 3.5, 0)
					local best, bd
					for _, e in Mobs.list do
						local d = (e.root.Position - from).Magnitude
						if d < (bd or 60) and e.k ~= "mine" and not (e.c.front and e.root.CFrame.LookVector:Dot((from - e.root.Position).Unit) > 0.35) then
							local w = workspace:Raycast(from, (e.root.Position - from) * 0.94, Mobs.walls)
							if not w or not w.Instance.CanCollide then best, bd = e, d end
						end
					end
					if best then
						Net.Fx:FireAllClients("pal", p, best.root.Position)
						Mobs.dmg(best, 8 * (1 + 0.08 * (G.level or 0)), p)
					end
				end
			end
		end
	end
end)
return Loot
