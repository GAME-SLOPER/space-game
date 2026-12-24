-- детали интерфейса на нарисованных текстурах; холст 1920x1080, координаты в его точках
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Art = require(game:GetService("ReplicatedStorage"):WaitForChild("Art"))
local cam = workspace.CurrentCamera
local rgb, O, V2 = Color3.fromRGB, UDim2.fromOffset, Vector2.new

local U = {}
local c = {
	ink = rgb(40, 10, 18), plate = rgb(122, 22, 32), plate2 = rgb(160, 40, 48), slab = rgb(44, 8, 16), line = rgb(196, 96, 84),
	cream = rgb(255, 245, 228), muted = rgb(236, 188, 168), orange = rgb(255, 150, 50),
	gold = rgb(255, 214, 90), mint = rgb(130, 224, 92), red = rgb(255, 80, 70), sky = rgb(110, 210, 255), violet = rgb(204, 150, 255),
}
U.c = c
U.rar = { rgb(214, 222, 236), rgb(96, 180, 255), rgb(206, 130, 255), rgb(255, 190, 60) }
U.modIcon = function(id) return "m_" .. id end
-- значок для каждого места на карте
U.place = { [1] = "bag", [2] = "medkit", [3] = "info", [5] = "gem", [6] = "skull", [8] = "breach", [9] = "crown", [11] = "shield", [12] = "warp", [4] = "shop", [10] = "shop", [7] = "chest" }
function U.small() return UIS.TouchEnabled and cam.ViewportSize.Y < 600 end

local osw = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local ubb = Font.new("rbxasset://fonts/families/Ubuntu.json", Enum.FontWeight.Bold)
local ubm = Font.new("rbxasset://fonts/families/Ubuntu.json", Enum.FontWeight.Medium)
U.osw, U.ub = osw, ubb
-- шрифт, кегль, межстрочная высота, во сколько раз крупнее на телефоне
local kinds = {
	huge = { osw, 120, 1.482, 1 }, win = { osw, 60, 1.482, 1 }, head = { osw, 42, 1.482, 1 }, sub = { osw, 30, 1.482, 1.18 }, num = { osw, 84, 1.482, 1 },
	bold = { ubb, 25, 1.149, 1.25 }, body = { ubm, 23, 1.149, 1.28 }, tiny = { ubb, 19, 1.149, 1.36 },
}

function U.mk(cls, par, props)
	local o = Instance.new(cls)
	for k, v in props do o[k] = v end
	o.Parent = par
	return o
end
local mk = U.mk
function U.round(o, n) mk("UICorner", o, { CornerRadius = UDim.new(0, n) }) return o end
function U.stroke(o, col, n) return mk("UIStroke", o, { Color = col, Thickness = n, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
function U.box(par, x, y, w, h, col, r, tr)
	local f = mk("Frame", par, { Position = O(x, y), Size = O(w, h), BackgroundColor3 = col or c.ink, BackgroundTransparency = col and (tr or 0) or 1, BorderSizePixel = 0 })
	if r and r > 0 then U.round(f, r) end
	return f
end
-- панель из атласа; углы тянутся по девяти частям
function U.look(o, name)
	local q = Art.panel[name]
	o.ImageRectOffset, o.ImageRectSize = V2(q[1], q[2]), V2(q[3], q[4])
	if q[5] > 0 then o.SliceCenter = Rect.new(q[5], q[5], q[3] - q[5], q[4] - q[5]) end
	return q
end
function U.img(par, name, x, y, w, h, k)
	local q = Art.panel[name]
	local o = mk("ImageLabel", par, { Position = O(x, y), Size = O(w, h), BackgroundTransparency = 1, Image = Art.panels, ScaleType = q[5] > 0 and Enum.ScaleType.Slice or Enum.ScaleType.Stretch })
	U.look(o, name)
	if q[5] > 0 then o.SliceScale = k or math.min(0.62, w / q[3], h / q[4]) end
	return o
end
function U.icon(par, name, x, y, s, col)
	local q = Art.icon[name] or Art.icon.star
	return mk("ImageLabel", par, { Position = O(x, y), Size = O(s, s), BackgroundTransparency = 1, Image = Art.icons[q[1]], ImageRectOffset = V2(q[2] * 170 + 4, q[3] * 170 + 4), ImageRectSize = V2(160, 160), ImageColor3 = col or Color3.new(1, 1, 1) })
end
function U.swap(o, name)
	local q = Art.icon[name] or Art.icon.star
	o.Image, o.ImageRectOffset = Art.icons[q[1]], V2(q[2] * 170 + 4, q[3] * 170 + 4)
end
local align = { l = Enum.TextXAlignment.Left, c = Enum.TextXAlignment.Center, r = Enum.TextXAlignment.Right }
function U.text(par, s, kind, col, x, y, w, al, h)
	local k = kinds[kind]
	local up = U.small() and k[4] or 1
	local size = k[2] * k[3] * up
	local z = math.max(1, size / 100)
	h = h or k[2] * (k[1] == osw and 1.1 or 1.3) * up
	local t = mk("TextLabel", par, { Position = O(x, y), Size = O((w or 600) / z, h / z), BackgroundTransparency = 1, FontFace = k[1], TextSize = size / z, TextColor3 = col, TextXAlignment = align[al or "l"], Text = s })
	if z > 1 then mk("UIScale", t, { Scale = z }) end
	if h > k[2] * 1.9 * up then t.TextWrapped, t.TextYAlignment = true, Enum.TextYAlignment.Top end
	-- тёмный контур, как у нарисованных значков
	if k[1] == osw and col ~= c.ink then mk("UIStroke", t, { Color = c.ink, Thickness = math.clamp(k[2] / 14, 2, 5) }) end
	return t
end
function U.out(t, n) if not t:FindFirstChildOfClass("UIStroke") then mk("UIStroke", t, { Color = c.ink, Thickness = n or 2.5 }) end return t end
function U.plate(par, x, y, w, h, name)
	local f = U.img(par, type(name) == "string" and name or "panel", x, y, w, h)
	return f, f
end
local looks = { orange = "orange", gold = "gold", dark = "dark", mint = "green", off = "gray", red = "red", blue = "blue", white = "white" }
function U.btn(par, look, x, y, w, h, s, fn, icon)
	local b = mk("TextButton", par, { Position = O(x, y), Size = O(w, h), BackgroundTransparency = 1, Text = "", AutoButtonColor = false })
	local f = U.img(b, looks[look], 0, 0, w, h)
	f.Size = UDim2.fromScale(1, 1)
	local t = U.text(f, s, "sub", c.cream, 0, 0, w, "c", 30)
	t.AnchorPoint, t.Position, t.Size = V2(0.5, 0.5), UDim2.new(0.5, icon and h * 0.32 or 0, 0.47, 0), UDim2.new(1, -20 - (icon and h * 0.7 or 0), 1, 0)
	local o = { b = b, f = f, t = t }
	if icon then o.i = U.icon(f, icon, h * 0.12, h * 0.08, h * 0.8) end
	function o.set(l, str)
		U.look(f, looks[l])
		t.TextColor3 = l == "off" and rgb(200, 190, 196) or c.cream
		if str then t.Text = str end
	end
	o.set(look)
	local sc = mk("UIScale", f, {})
	f.AnchorPoint, f.Position = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local function to(k) TweenService:Create(sc, TweenInfo.new(0.09), { Scale = k }):Play() end
	b.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then to(0.94) end end)
	b.InputEnded:Connect(function() to(1) end)
	b.MouseEnter:Connect(function() to(1.04) end)
	b.MouseLeave:Connect(function() to(1) end)
	if fn then b.Activated:Connect(fn) end
	return o
end
-- круглая кнопка со значком: крестик, карта, магазин
function U.dot(par, x, y, s, icon, fn, look)
	local b = mk("ImageButton", par, { AnchorPoint = V2(0.5, 0.5), Position = O(x, y), Size = O(s, s), BackgroundTransparency = 1, Image = Art.panels, AutoButtonColor = false })
	U.look(b, look or "round")
	local i = U.icon(b, icon, 0, 0, s * 0.66)
	i.AnchorPoint, i.Position = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	i.Size = UDim2.fromScale(0.66, 0.66)
	local sc = mk("UIScale", b, {})
	b.MouseEnter:Connect(function() TweenService:Create(sc, TweenInfo.new(0.09), { Scale = 1.08 }):Play() end)
	b.MouseLeave:Connect(function() TweenService:Create(sc, TweenInfo.new(0.09), { Scale = 1 }):Play() end)
	if fn then b.Activated:Connect(fn) end
	return b, i
end
function U.key(par, x, y, s, k)
	k = k or 1
	local n = utf8.len(s) or 1
	local w = math.max(54, 28 + n * 17) * k
	local b = U.img(par, "key", x, y, w, 56 * k)
	local t = mk("TextLabel", b, { Size = UDim2.new(1, 0, 0.9, 0), BackgroundTransparency = 1, FontFace = osw, TextSize = (n > 4 and 32 or 40) * k, TextColor3 = c.ink, Text = s })
	return b, t, w
end
function U.bar(par, x, y, w, h, col, seg)
	local b = U.img(par, "bar", x, y, w, h)
	local p = h * 0.17
	local hold = mk("Frame", b, { Position = O(p * 1.2, p), Size = UDim2.new(1, -p * 2.4, 1, -p * 2), BackgroundTransparency = 1 })
	local function lay(tint, z)
		local clip = mk("Frame", hold, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = z })
		local i = U.img(clip, "fill", 0, 0, w - p * 2.4, h - p * 2)
		i.ImageColor3 = tint
		return clip, i
	end
	local slow, si = lay(c.cream, 1)
	si.ImageTransparency = 0.35
	local f, fi = lay(col, 2)
	for i = 1, (seg or 1) - 1 do mk("Frame", hold, { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(i / seg, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = c.ink, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 3 }) end
	local was
	return function(r, col2)
		r = r == r and math.clamp(r, 0, 1) or 0
		fi.ImageColor3 = col2 or r < 0.3 and c.red or col
		if was and math.abs(was - r) < 0.001 then return end
		was = r
		TweenService:Create(f, TweenInfo.new(0.12), { Size = UDim2.fromScale(r, 1) }):Play()
		TweenService:Create(slow, TweenInfo.new(0.5), { Size = UDim2.fromScale(r, 1) }):Play()
	end, b
end
-- кристаллы и гайки
function U.star(par, x, y, s, col) return U.icon(par, "gem", x, y, s, col) end
function U.coin(par, x, y, s) return U.icon(par, "bolt", x, y, s) end
function U.num(n)
	local s = tostring(math.floor(n or 0))
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

-- окно на весь экран: ночь за стеклом, красная рама, лента с названием
function U.window(gui, title, icon)
	local back = mk("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(14, 4, 14), BackgroundTransparency = 0.18, Text = "", AutoButtonColor = false, Active = true, Modal = true, Visible = false })
	local w = mk("Frame", back, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = O(1920, 1080), BackgroundTransparency = 1 })
	local sc = mk("UIScale", w, {})
	local function fit() local v = cam.ViewportSize sc.Scale = math.min(v.X / 1920, v.Y / 1080) end
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	if title ~= "" then
		U.img(w, "panel", 36, 84, 1848, 976, 0.72)
		local n = utf8.len(title) * 34 + 262
		local r = U.img(w, "title", U.small() and 400 or 90, 22, n, 124, 1)
		if icon then U.icon(r, icon, 62, -6, 116) end
		U.text(r, title, "win", c.cream, icon and 184 or 80, 22, n)
	end
	return w, back, sc
end
function U.close(w, fn)
	local b = U.btn(w, "red", 1772, 44, 100, 96, "", fn)
	U.icon(b.f, "close", 22, 14, 56)
	if U.small() then mk("TextButton", b.b, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = O(170, 160), BackgroundTransparency = 1, Text = "" }).Activated:Connect(fn) end
	return b
end
-- кошелёк в углу окна: кристаллы или гайки
function U.purse(w, star)
	local f = U.img(w, "dark", 1420, 46, 320, 92, 0.8)
	U.icon(f, star and "gem" or "bolt", 10, -6, 100)
	return U.text(f, "0", "head", star and c.violet or c.gold, 114, 20, 200)
end
-- вкладки
function U.tab(w, x, y, wd, s, icon, fn)
	local b = mk("ImageButton", w, { Position = O(x, y), Size = O(wd, 84), BackgroundTransparency = 1, Image = Art.panels, ScaleType = Enum.ScaleType.Slice, SliceScale = 0.8, AutoButtonColor = false })
	U.look(b, "tab")
	U.icon(b, icon, 22, 8, 66)
	local t = U.text(b, s, "sub", c.cream, 96, 24, wd - 100)
	b.Activated:Connect(fn)
	return function(on) U.look(b, on and "tabon" or "tab") t.TextColor3 = on and c.cream or c.muted end
end

-- string.upper не знает кириллицу
local big = { ["ё"] = "Ё" }
for i = 0x430, 0x44F do big[utf8.char(i)] = utf8.char(i - 32) end
function U.up(s) return (s:upper():gsub("[\208\209][\128-\191]", big)) end
function U.pop(w, sc)
	local v = cam.ViewportSize
	local s = math.min(v.X / 1920, v.Y / 1080)
	sc.Scale = s * 0.92
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = s }):Play()
end
-- те же правила, что у сервера: цвет скина умножается на рисунок корпуса
local function tint(q, k)
	local m = math.max(q.R, q.G, q.B, 0.01)
	return Color3.new(1, 1, 1):Lerp(Color3.new(q.R / m, q.G / m, q.B / m), k)
end
-- корабль снаружи вместе с модулями; skin перекрашивает копию
function U.ship(par, x, y, w, h, ship, skin)
	local vp = mk("ViewportFrame", par, { Position = O(x, y), Size = O(w, h), BackgroundTransparency = 1, Ambient = rgb(170, 172, 190), LightColor = rgb(255, 248, 236), LightDirection = Vector3.new(-1, -1.4, -0.5) })
	local cf = ship:GetPivot():Inverse()
	for _, q in ship:GetDescendants() do
		if q:IsA("BasePart") and q.Transparency < 0.7 and not q:FindFirstAncestor("Inside") and not q:FindFirstAncestor("Solid") then
			local p = q:Clone()
			for _, z in p:GetChildren() do if not z:IsA("SpecialMesh") then z:Destroy() end end
			local k = q:GetAttribute("Tint")
			if skin and k then p.Color = k == "glow" and skin.glow or skin.name == "Стандарт" and Color3.new(1, 1, 1) or tint(skin[k == "dark" and "mid" or k], k == "hull" and 0.85 or 0.6) end
			p.Anchored, p.CFrame, p.Parent = true, cf * q.CFrame, vp
		end
	end
	local cm = mk("Camera", vp, { FieldOfView = 34 })
	vp.CurrentCamera = cm
	local far = 116 * math.max(1, 1.5 / (w / h))
	return function(t) local a = t * 0.35 cm.CFrame = CFrame.lookAt(Vector3.new(math.cos(a) * far, far * 0.42, math.sin(a) * far), Vector3.new(0, 4, 2)) end, vp
end

-- живая модель в рамке; возвращает функцию, которая крутит камеру
function U.view(par, x, y, w, h, src, how)
	local vp = mk("ViewportFrame", par, { Position = O(x, y), Size = O(w, h), BackgroundTransparency = 1, Ambient = rgb(190, 192, 206), LightColor = rgb(255, 248, 236), LightDirection = Vector3.new(-1, -1.2, -0.6) })
	if not src then return function() end, vp end
	local m = src:Clone()
	for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.Anchored = true elseif q:IsA("BillboardGui") or q:IsA("LuaSourceContainer") then q:Destroy() end end
	if m:IsA("BasePart") then m.Anchored, m.CFrame, m.Transparency = true, CFrame.new(), 0 end
	m.Parent = mk("WorldModel", vp, {})
	local cf, sz
	if m:IsA("Model") then cf, sz = m:GetBoundingBox() else cf, sz = m.CFrame, m.Size end
	local cm = mk("Camera", vp, { FieldOfView = 28 })
	vp.CurrentCamera = cm
	local face = m:IsA("Model") and m:GetPivot().Rotation or CFrame.new()
	local at, far, base, sway = cf.Position, sz.Magnitude * 1.5, math.pi / 2, 0.6
	if how == "hero" then
		-- меч и пушка смещают рамку, держимся за грудь
		local b = m:FindFirstChild("UpperTorso") or m:FindFirstChild("HumanoidRootPart")
		if b then at = Vector3.new(b.Position.X, b.Position.Y - 0.6, b.Position.Z) end
		far, base, sway = 14.5 * math.max(1, 1.02 / (w / h)), 0, 0.45
	elseif how == "head" then
		local hd = m:FindFirstChild("Head")
		at, far, base, sway = hd and hd.Position - Vector3.new(0, 0.2, 0) or at, 5.4, 0.35, 0
	elseif how == "gun" then
		-- оружие смотрят сбоку, размер задаёт длина
		far = math.max(sz.X, sz.Z) * math.max(1.15, 2.4 / math.max(0.6, w / h))
		sway = 0
	elseif how == "gunspin" then far = math.max(math.max(sz.X, sz.Z) * (2.4 / (w / h) + 0.2), sz.Y * 2.6) end
	local function turn(t)
		local a = base + math.sin(t * 0.8) * sway
		cm.CFrame = CFrame.lookAt(at + (face * CFrame.Angles(0, a, 0)).LookVector * far + Vector3.new(0, far * 0.08, 0), at)
	end
	turn(0)
	return turn, vp
end
return U
