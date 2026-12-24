-- починка: бегунок ходит по шкале, бей, когда он в зелёной зоне. Каждый удар зону двигает и сужает
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local Me = require(RS:WaitForChild("Me"))
local Ui = require(RS:WaitForChild("Ui"))
local Net = RS:WaitForChild("Net")
local plr = game:GetService("Players").LocalPlayer
local cam = workspace.CurrentCamera
local c, mk, text, img, icon = Ui.c, Ui.mk, Ui.text, Ui.img, Ui.icon
local O, V2 = UDim2.fromOffset, Vector2.new
local kinds = {
	hole = { "ЗАВАРИ ПРОБОИНУ", "breach", c.orange }, fire = { "ПОТУШИ ПОЖАР", "fire", c.sky },
	engine = { "ПЕРЕЗАПУСТИ ДВИГАТЕЛЬ", "m_engine", c.gold }, guns = { "ПОЧИНИ ОРУДИЯ", "shoot", c.red },
}

local gui = mk("ScreenGui", plr:WaitForChild("PlayerGui"), { Name = "Repair", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local box = mk("TextButton", gui, { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 0.93, 0), Size = O(900, 290), BackgroundTransparency = 1, Text = "", AutoButtonColor = false })
local sc = mk("UIScale", box, {})
local function fit() sc.Scale = Ui.small() and math.clamp(cam.ViewportSize.Y / 640, 0.55, 0.8) or math.clamp(cam.ViewportSize.Y / 1080, 0.5, 1.4) end
cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()
local panel = img(box, "panel", 0, 0, 900, 290)
local big = icon(panel, "wrench", -30, -36, 170)
local title = text(panel, "", "head", c.cream, 150, 22, 560)
local ticks = {}
for i = 1, 4 do ticks[i] = icon(panel, "check", 850 - i * 62, 14, 62) end
local track = img(panel, "bar", 40, 106, 820, 84)
local lane = Ui.box(track, 22, 16, 776, 52)
local zone = img(lane, "fill", 0, 0, 200, 52, 0.9)
zone.ImageColor3 = c.mint
local core = Ui.box(zone, 0, 6, 10, 40, c.cream, 5, 0.2)
core.AnchorPoint, core.Position = V2(0.5, 0), UDim2.new(0.5, 0, 0, 6)
local run = icon(lane, "wrench", 0, -26, 104)
run.AnchorPoint = V2(0.5, 0)
local note = text(panel, "", "bold", c.cream, 40, 212, 820, "c")

local job
local function stop(done)
	if not job then return end
	local j = job
	job = nil
	Me.mini, Me.fix, PPS.Enabled = nil, nil, true
	if done then
		Net.Fix:FireServer(j.id)
		note.Text = "Готово!"
		task.delay(0.45, function() if not job then gui.Enabled = false end end)
	else gui.Enabled = false end
end
local function zoneTo()
	job.w = job.zone * (1 - job.done * 0.09)
	job.at = math.random() * (1 - job.w)
	TweenService:Create(zone, TweenInfo.new(0.15), { Position = UDim2.fromScale(job.at, 0), Size = UDim2.fromScale(job.w, 1) }):Play()
end
local function hit()
	if not job or os.clock() < job.wait then return end
	local x = job.x
	if x > job.at - 0.012 and x < job.at + job.w + 0.012 then
		-- точно в середину засчитывается за два
		local perfect = math.abs(x - job.at - job.w / 2) < job.w * 0.16
		job.done += perfect and 2 or 1
		job.wait = os.clock() + 0.16
		for i, q in ticks do if i <= job.done then q.ImageColor3, q.ImageTransparency = Color3.new(1, 1, 1), 0 end end
		note.Text = perfect and "Идеально!" or "Есть!"
		note.TextColor3 = perfect and c.gold or c.mint
		Me.snd("clang", nil, 0.6, 1 + job.done * 0.15)
		Me.act("throw", 1.8, "upper")
		Me.shake = math.max(Me.shake or 0, perfect and 0.35 or 0.2)
		big.Rotation = -14
		TweenService:Create(big, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
		if job.done >= job.hits then
			-- сервер не верит слишком быстрым рукам
			local j = job
			job.wait = math.huge
			task.delay(math.max(0, j.t + 0.27 * j.hits - os.clock()), function() if job == j then stop(true) end end)
		else zoneTo() end
	else
		job.wait = os.clock() + 0.55
		note.Text, note.TextColor3 = "Мимо! Подожди зелёную зону", c.red
		Me.snd("click", nil, 0.6, 0.5)
		run.ImageColor3 = c.red
		task.delay(0.5, function() run.ImageColor3 = Color3.new(1, 1, 1) end)
	end
end
box.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then hit() end end)
UIS.InputBegan:Connect(function(i)
	if not job or UIS:GetFocusedTextBox() then return end
	local k = i.KeyCode
	if k == Enum.KeyCode.E or k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonX or k == Enum.KeyCode.ButtonA or i.UserInputType == Enum.UserInputType.MouseButton1 then hit()
	elseif k == Enum.KeyCode.X or k == Enum.KeyCode.ButtonB then stop() end
end)
Net:WaitForChild("Fx").OnClientEvent:Connect(function(k, id, kind, hits, zone_, speed)
	if k ~= "fix" then return end
	local q = kinds[kind] or kinds.hole
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local near, far
	for _, x in (workspace:FindFirstChild("Live") or workspace):GetChildren() do
		if x.Name == "Breach" then local d = (x.Position - root.Position).Magnitude if not far or d < far then near, far = x, d end end
	end
	if not near then return end
	job = { id = id, hits = hits, zone = zone_, speed = speed, done = 0, x = 0, t = os.clock(), wait = os.clock() + 0.3, part = near }
	-- пока чинишь, та же кнопка E не должна открывать починку заново
	Me.mini, Me.fix, PPS.Enabled = hit, near, false
	title.Text, title.TextColor3 = q[1], q[3]
	Ui.swap(big, q[2])
	for i, t in ticks do t.Visible, t.ImageColor3, t.ImageTransparency = i <= hits, c.ink, 0.5 end
	note.Text, note.TextColor3 = Me.touch and "Жми на панель, когда ключ в зелёной зоне" or "Бей: E, пробел или мышь, когда ключ в зелёной зоне", c.cream
	zoneTo()
	gui.Enabled = true
end)
RunService.PreRender:Connect(function(dt)
	if not job then return end
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root or not job.part.Parent or (job.part.Position - root.Position).Magnitude > 13 or Me.open or Me.seat then stop() return end
	local t = (os.clock() - job.t) * job.speed * 0.62
	-- туда и обратно, у краёв мягче
	job.x = 0.5 - 0.5 * math.cos(t * math.pi * 1.6)
	run.Position = UDim2.new(job.x, 0, 0, -26)
	if job.wait > os.clock() and job.wait < math.huge then run.Rotation = math.sin(os.clock() * 60) * 10 else run.Rotation = 0 end
end)
