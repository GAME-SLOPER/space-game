-- экран перелёта между ангаром и забегом
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local TS = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS:WaitForChild("Cfg"))
local Me = require(RS:WaitForChild("Me"))
local Ui = require(RS:WaitForChild("Ui"))
local Art = require(RS:WaitForChild("Art"))
local plr = Players.LocalPlayer
local ship = workspace:WaitForChild("Ship")
local cam = workspace.CurrentCamera
local c, mk, text, img, icon = Ui.c, Ui.mk, Ui.text, Ui.img, Ui.icon
local O, V2 = UDim2.fromOffset, Vector2.new

local gui = mk("ScreenGui", plr:WaitForChild("PlayerGui"), { Name = "Trip", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 90, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local all = mk("CanvasGroup", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Active = true })
mk("ImageLabel", all, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, ZIndex = 0, Image = Art.sky[1].Ft, ScaleType = Enum.ScaleType.Crop })
local rays = {}
for i = 1, 46 do
	local col = i % 5 == 0 and c.violet or i % 3 == 0 and c.sky or c.cream
	rays[i] = { f = mk("Frame", all, { BackgroundColor3 = col, BackgroundTransparency = 0.35 + math.random() * 0.4, BorderSizePixel = 0 }), x = math.random(), y = math.random(), v = 0.5 + math.random() * 1.6 }
end
local page = mk("Frame", all, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = O(1920, 1080), BackgroundTransparency = 1, ZIndex = 2 })
local sc = mk("UIScale", page, {})
local function fit() local v = cam.ViewportSize sc.Scale = math.min(v.X / 1920, v.Y / 1080) end
cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()
local ball = mk("ImageLabel", page, { Position = O(1130, -160), Size = O(900, 900), BackgroundTransparency = 1, Image = Art.planet[8] })
local rib = img(page, "title", 150, 190, 1150, 190, 1.6)
icon(rib, "warp", 84, 4, 180)
local title = text(rib, "", "huge", c.cream, 280, 20, 900)
local note = Ui.out(text(page, "", "bold", c.cream, 190, 400, 1300), 3)
local road = img(page, "panel", 150, 474, 1620, 170)
Ui.box(road, 110, 78, 1400, 14, c.ink, 7)
local past = Ui.box(road, 110, 78, 0, 14, c.mint, 7)
for i = 0, 10 do
	local d = i == 10 and 150 or 86
	local f = img(road, "round", 110 + i * 140 - d / 2, 85 - d / 2, d, d)
	if i > 0 and i < 10 then text(f, "?", "head", c.cream, 0, 12, d, "c") else icon(f, i == 10 and "chest" or "crew", d * 0.16, d * 0.15, d * 0.68) end
end
local me = icon(road, "play", 0, 0, 100)
me.AnchorPoint, me.Rotation, me.ZIndex = V2(0.5, 0.5), 90, 5
text(page, "ЭКИПАЖ", "head", c.cream, 160, 672, 400)
local wait_ = text(page, "", "sub", c.gold, 1150, 684, 600, "r")
local row = mk("Frame", page, { Position = O(150, 736), Size = O(1620, 190), BackgroundTransparency = 1 })

local on, back, t0, run = false, false, 0, 0
local function hero(p)
	local d = workspace:FindFirstChild("Dolls")
	return d and d:FindFirstChild(p:GetAttribute("class") or "assault")
end
local function crew(ids)
	row:ClearAllChildren()
	for i = 1, Cfg.party do
		local p = ids[i] and Players:GetPlayerByUserId(ids[i])
		local f = img(row, p and "r2" or "slot", (i - 1) * 408, 0, 392, 180)
		if p then
			Ui.view(f, 14, 14, 150, 152, hero(p), "head")
			text(f, p == plr and "Ты" or p.DisplayName, "bold", c.cream, 176, 50, 206)
			text(f, (Cfg.classes[p:GetAttribute("class")] or Cfg.classes.assault).name, "tiny", c.cream, 176, 90, 206)
		else
			icon(f, "lock", 30, 46, 88).ImageTransparency = 0.5
			text(f, "свободно", "bold", c.muted, 134, 72, 240)
		end
	end
end
local function show(ids, home)
	run += 1
	local my = run
	back = home == true
	title.Text = back and "ДОМОЙ, В АНГАР" or "ГИПЕРПРЫЖОК"
	note.Text = back and "Кристаллы уже на счету, трать их в магазине" or "Маршрут каждый раз новый. Прокладываем дорогу к планете Клад"
	crew(ids)
	if not on then
		on, t0 = true, os.clock()
		gui.Enabled, all.GroupTransparency = true, 1
		TweenService:Create(all, TweenInfo.new(0.35), { GroupTransparency = 0 }):Play()
		if Me.snd then Me.snd("jet", nil, 0.5, 1) end
		if Me.openShop then Me.openShop() end
	end
	-- эта же картинка держится, пока Roblox меняет сервер
	task.delay(0.5, function() if on and my == run then pcall(function() TS:SetTeleportGui(gui:Clone()) end) end end)
	task.delay(60, function() if my == run and not workspace:GetAttribute("Gather") then Me.tripOff() end end)
end
function Me.tripOff()
	if not on then return end
	on = false
	run += 1
	local my = run
	TweenService:Create(all, TweenInfo.new(0.6), { GroupTransparency = 1 }):Play()
	task.delay(0.65, function() if my == run then gui.Enabled = false end end)
end
RS:WaitForChild("Net"):WaitForChild("Fx").OnClientEvent:Connect(function(k, ids, home)
	if k ~= "trip" then return end
	if type(ids) == "table" then show(ids, home) else Me.tripOff() end
end)
ship:GetAttributeChangedSignal("Mode"):Connect(function() if ship:GetAttribute("Mode") == "launch" then task.delay(1.1, Me.tripOff) end end)

-- на сервере экипажа ждём остальных на этом же экране
local function gather()
	local g = workspace:GetAttribute("Gather")
	wait_.Text = g and g ~= "" and "на месте " .. g or ""
	if not g or ship:GetAttribute("Mode") ~= "hangar" then return end
	local ids = {}
	for _, p in Players:GetPlayers() do table.insert(ids, p.UserId) end
	show(ids)
end
workspace:GetAttributeChangedSignal("Gather"):Connect(gather)
gather()

RunService.PreRender:Connect(function(dt)
	if not gui.Enabled then return end
	local t = os.clock() - t0
	local fast = math.min(1, t / 1.2)
	for _, r in rays do
		r.x -= dt * r.v * (0.15 + fast * 1.1) * (back and -1 or 1)
		if r.x < -0.3 then r.x = 1.05 elseif r.x > 1.05 then r.x = -0.3 end
		r.f.Position, r.f.Size = UDim2.fromScale(r.x, r.y), UDim2.new(0.02 + 0.22 * fast * r.v / 2, 0, 0, 2)
	end
	local k = (t * 0.32) % 1.15
	k = math.min(1, k)
	if back then k = 1 - k end
	me.Position, past.Size = O(110 + 1400 * k, 85), O(1400 * k, 14)
	ball.Position = O(1130 - 40 * k, -160 + math.sin(t * 0.5) * 12)
end)
