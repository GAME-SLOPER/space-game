-- ждём модели, чтобы герой и оружие не появлялись по частям
local RF = game:GetService("ReplicatedFirst")
local CP = game:GetService("ContentProvider")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local rgb, O, V2 = Color3.fromRGB, UDim2.fromOffset, Vector2.new
local cream, muted, ink = rgb(255, 245, 228), rgb(236, 188, 168), rgb(40, 10, 18)
local atlas, icons = "rbxassetid://92595248086199", "rbxassetid://119489204927126"
local function mk(cls, par, props)
	local o = Instance.new(cls)
	for k, v in props do o[k] = v end
	o.Parent = par
	return o
end
local function pic(par, img, rx, ry, rw, rh, x, y, w, h, s)
	local o = mk("ImageLabel", par, { Position = O(x, y), Size = O(w, h), BackgroundTransparency = 1, Image = img, ImageRectOffset = V2(rx, ry), ImageRectSize = V2(rw, rh) })
	if s then o.ScaleType, o.SliceCenter, o.SliceScale = Enum.ScaleType.Slice, Rect.new(s, s, rw - s, rh - s), math.min(1.6, h / rh) end
	return o
end
-- скрипт работает раньше всех, поэтому общий модуль Ui здесь ещё недоступен
local gui = mk("ScreenGui", nil, { Name = "Load", IgnoreGuiInset = true, DisplayOrder = 100, ResetOnSpawn = false })
local back = mk("CanvasGroup", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 })
mk("ImageLabel", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(6, 4, 14), BorderSizePixel = 0, ZIndex = 0, Image = "rbxassetid://74460714424867", ScaleType = Enum.ScaleType.Crop })
local page = mk("Frame", back, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = O(1920, 1080), BackgroundTransparency = 1 })
local view = workspace.CurrentCamera
local sc = mk("UIScale", page, {})
local function fit() local v = view.ViewportSize sc.Scale = math.max(0.2, math.min(v.X / 1920, v.Y / 1080)) end
view:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()
local globe = mk("ImageLabel", page, { Position = O(1010, 60), Size = O(1100, 1100), BackgroundTransparency = 1, Image = "rbxassetid://87053940742250" })
pic(page, atlas, 600, 480, 420, 110, 70, 270, 1190, 230, 54)
pic(page, icons, 4, 684, 160, 160, 150, 280, 200, 200)
local osw, ubu = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold), Font.new("rbxasset://fonts/families/Ubuntu.json", Enum.FontWeight.Bold)
local function text(x, y, size, font, col, s, w)
	-- кегль в Roblox не бывает больше ста
	local k = math.max(1, size / 100)
	local t = mk("TextLabel", page, { AnchorPoint = V2(0, 0.5), Position = O(x, y), Size = O((w or 1000) / k, size / k), BackgroundTransparency = 1, FontFace = font, TextSize = size / k, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Text = s })
	if k > 1 then mk("UIScale", t, { Scale = k }) end
	mk("UIStroke", t, { Color = ink, Thickness = math.clamp(size / 22, 2.5, 6) })
	return t
end
text(370, 378, 142, osw, cream, "ПЛАНЕТА КЛАД", 900)
text(120, 540, 34, ubu, cream, "Собери экипаж. Заряди реактор. Забери клад")
pic(page, atlas, 400, 600, 240, 64, 110, 760, 1020, 78, 30)
local clip = mk("Frame", page, { Position = O(128, 775), Size = O(0, 48), BackgroundTransparency = 1, ClipsDescendants = true })
pic(clip, atlas, 400, 670, 240, 44, 0, 0, 984, 48, 20).ImageColor3 = rgb(255, 170, 50)
local me = pic(page, icons, 514, 174, 160, 160, 0, 0, 120, 120)
me.AnchorPoint, me.Rotation = V2(0.5, 0.5), 90
local pct = text(1000, 712, 60, osw, cream, "0%", 160)
local tips = { "Совет: танк ставит щит, стреляйте из-за него", "Совет: стреляй в голову, урон там выше", "Совет: поломки чини сразу, огонь расползается", "Совет: в тёмном секторе самое редкое оружие", "Совет: модули ставят в мастерской на корабле", "Совет: точный удар ключом в середину засчитывается за два" }
local note = text(120, 880, 30, ubu, muted, tips[math.random(#tips)])
local function progress(r)
	clip.Size, me.Position, pct.Text = O(984 * r, 48), O(128 + 984 * r, 799), math.floor(r * 100) .. "%"
end
progress(0)
gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
RF:RemoveDefaultLoadingScreen()

local t0, done = os.clock(), false
task.spawn(function()
	if not game:IsLoaded() then game.Loaded:Wait() end
	local m = RS:WaitForChild("Models")
	-- по одной детали на каждую модель; ссылкой передавать нельзя, сервис примет её за картинку
	local seen, list = {}, {}
	for _, x in m:GetDescendants() do
		if x:IsA("MeshPart") and not seen[x.MeshId .. x.TextureID] then
			seen[x.MeshId .. x.TextureID] = true
			table.insert(list, x)
		end
	end
	local n, bad = 0, {}
	local function load(l)
		-- по одному в очереди сервис ждёт долго, пачками быстрее
		local left = 0
		for i = 1, #l, 6 do
			left += 1
			task.spawn(function()
				local ok = true
				pcall(CP.PreloadAsync, CP, { table.unpack(l, i, i + 5) }, function(_, st) if st ~= Enum.AssetFetchStatus.Success then ok = false end end)
				for k = i, math.min(i + 5, #l) do
					n += 1
					if not ok then table.insert(bad, l[k]) end
				end
				progress(math.clamp(n / #list, 0, 1))
				left -= 1
			end)
		end
		while left > 0 do task.wait() end
	end
	load(list)
	if #bad > 0 then
		note.Text = "Слабый интернет, пробуем ещё раз..."
		task.wait(1)
		local again = bad
		bad, n = {}, #list - #again
		load(again)
	end
	done = true
end)
while not done and os.clock() - t0 < 25 do task.wait(0.1) end
TweenService:Create(back, TweenInfo.new(0.5), { GroupTransparency = 1 }):Play()
task.wait(0.6)
gui:Destroy()
