-- отсеки ангара: до четырёх игроков, отсчёт и отдельный сервер на экипаж
local Players = game:GetService("Players")
local TS = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local G = require(script.Parent.G)
local Fx = RS.Net.Fx

local Bays = {}
-- сервер, куда улетел экипаж: ангар в нём пропускаем
G.private = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
local alone = RunService:IsStudio() or game.PlaceId == 0 or G.private
local WAIT = 12
local going, since = {}, {}
local dim, on = Color3.fromRGB(70, 80, 104), Color3.fromRGB(110, 240, 160)

local bays = {}
for _, m in workspace.World.Hangar.Bays:GetChildren() do
	local b = { m = m, pad = m.Pad, i = m.Pad:GetAttribute("I"), signs = {}, spots = {}, glass = {}, n = -1 }
	for _, x in m:GetChildren() do
		if x.Name == "Sign" then table.insert(b.signs, x.SurfaceGui)
		elseif x.Name == "Spot" then b.spots[x:GetAttribute("K")] = x
		elseif x.Name == "Glass" then table.insert(b.glass, x) end
	end
	table.insert(bays, b)
end

local function note(p, s) Fx:FireClient(p, "note", s) end
local function shut(b, yes)
	if b.shut == yes then return end
	b.shut = yes
	for _, x in b.glass do
		x.CanCollide = yes
		TweenService:Create(x, TweenInfo.new(0.5), { Transparency = yes and 0.55 or 1 }):Play()
	end
	if yes then Fx:FireAllClients("door", b.pad.Position) end
end
local function label(b, top, low)
	for _, s in b.signs do s.Top.Text, s.Low.Text = top, low end
end
local function inside(b, root)
	local l = b.pad.CFrame:PointToObjectSpace(root.Position)
	return math.abs(l.Y) < 6 and l.X * l.X + l.Z * l.Z < (b.pad.Size.X / 2 + 0.6) ^ 2
end

-- экран перелёта: с экипажем показать, без него убрать
function Bays.trip(who, back)
	if not who then Fx:FireAllClients("trip") return end
	local ids = {}
	for _, p in who do table.insert(ids, p.UserId) end
	for _, p in who do Fx:FireClient(p, "trip", ids, back) end
end
local busy = false
-- без публикации отдельного сервера нет, поэтому забег идёт прямо здесь, а экран тот же
local function here(who)
	busy = true
	Bays.trip(who)
	task.wait(2.6)
	busy = false
	Bays.start(who)
end

local function fly(who)
	for _, p in who do going[p] = true end
	Bays.trip(who)
	task.spawn(function()
		local o = Instance.new("TeleportOptions")
		o.ShouldReserveServer = true
		o:SetTeleportData({ crew = #who })
		local ok, e
		for _ = 1, 3 do
			for i = #who, 1, -1 do if not who[i].Parent then table.remove(who, i) end end
			if #who == 0 then return end
			ok, e = pcall(TS.TeleportAsync, TS, game.PlaceId, who, o)
			if ok then break end
			task.wait(2)
		end
		if not ok then warn("отсек", e) end
		task.wait(ok and 25 or 0)
		for _, p in who do
			going[p] = nil
			if p.Parent then Fx:FireClient(p, "trip") note(p, "Не получилось улететь, встань в отсек ещё раз") end
		end
	end)
end
TS.TeleportInitFailed:Connect(function(p, _, why)
	going[p] = nil
	warn("телепорт", p.Name, why)
	Fx:FireClient(p, "trip")
	note(p, "Не получилось улететь, встань в отсек ещё раз")
end)
Players.PlayerRemoving:Connect(function(p) going[p], since[p] = nil, nil end)

-- экипаж после забега возвращается в общий ангар
function Bays.home()
	return pcall(TS.TeleportAsync, TS, game.PlaceId, Players:GetPlayers())
end

local function tick_(b, dt)
	local who = {}
	for _, p in Players:GetPlayers() do
		local root = G.root(p)
		if root and not going[p] and inside(b, root) then
			if not since[p] or since[p].b ~= b then since[p] = { b = b, t = os.clock() } end
			table.insert(who, p)
		elseif since[p] and since[p].b == b then since[p] = nil end
	end
	table.sort(who, function(x, y) return since[x].t < since[y].t end)
	-- пятый лишний
	while #who > Cfg.party do
		local p = table.remove(who)
		since[p] = nil
		local root = G.root(p)
		local v = (root.Position - b.pad.Position) * Vector3.new(1, 0, 1)
		p.Character:PivotTo(CFrame.new(b.pad.Position + (v.Magnitude > 0.1 and v.Unit or Vector3.xAxis) * (b.pad.Size.X / 2 + 6) + Vector3.new(0, -2, 0)))
		note(p, "В этом отсеке уже четверо, выбери другой")
	end
	local n = #who
	if n == 0 then b.t = nil
	elseif not b.t then b.t = WAIT
	elseif n > b.n then b.t = math.max(b.t, 7) end
	if n == Cfg.party and b.t then b.t = math.min(b.t, 5) end
	if n ~= b.n then for k, s in b.spots do s.Color = k <= n and on or dim end end
	b.n = n
	local ids = {}
	for _, p in who do table.insert(ids, p.UserId) end
	b.m:SetAttribute("Who", table.concat(ids, ","))
	b.m:SetAttribute("T", math.max(0, math.ceil(b.t or 0)))
	if b.t then b.t -= dt end
	shut(b, b.t ~= nil and b.t < 2.5)
	label(b, "ОТСЕК " .. b.i .. "   " .. n .. "/" .. Cfg.party, b.t and "старт через " .. math.max(0, math.ceil(b.t)) or "встань на круг")
	if b.t and b.t <= 0 then
		b.t, b.n = nil, -1
		shut(b, false)
		if alone then task.spawn(here, who) else fly(who) end
	end
end
task.spawn(function()
	while true do
		local dt = task.wait(0.25)
		if G.mode == "hangar" and Bays.start and not busy then for _, b in bays do tick_(b, dt) end end
	end
end)
return Bays
