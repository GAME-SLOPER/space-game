-- управление и камера: пешком через плечо, за штурвалом мышью, в турели от первого лица
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS:WaitForChild("Cfg"))
local Me = require(RS:WaitForChild("Me"))
local Zones = require(RS:WaitForChild("Zones"))
local Net = RS:WaitForChild("Net")
local plr = game:GetService("Players").LocalPlayer
local ship = workspace:WaitForChild("Ship")
local core, helm, gunner, turret = ship:WaitForChild("Core"), ship:WaitForChild("Helm"), ship:WaitForChild("Gunner"), ship:WaitForChild("Turret")
local cam = workspace.CurrentCamera
local gui = plr:WaitForChild("PlayerGui")
local K = Enum.KeyCode
local V = Vector3.new
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

local function class() return Cfg.classes[plr:GetAttribute("class")] or Cfg.classes.assault end
local function gun()
	local s = Me.slot
	return s == 1 and (plr:GetAttribute("g1") or plr:GetAttribute("main") or "rifle") or s == 2 and (plr:GetAttribute("g2") or "pistol") or s == 3 and "sword" or nil
end
Me.gun = gun
local function body()
	local c = plr.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and h or nil, h and h.RootPart
end
local function fight()
	local m = ship:GetAttribute("Mode")
	return m ~= "hangar" and m ~= "end" and not Me.open and not Me.mini
end

plr:GetAttributeChangedSignal("Slot"):Connect(function()
	Me.slot = plr:GetAttribute("Slot") or 0
	Me.ads, Me.guard, Me.reloadAt = false, false, nil
end)
Me.slot = plr:GetAttribute("Slot") or 0
for _, k in { "g1", "g2" } do
	plr:GetAttributeChangedSignal(k):Connect(function() Me.ammo[plr:GetAttribute(k) or ""] = nil Me.reloadAt = nil end)
end

-- прицел: луч из середины экрана, начиная от самого игрока, чтобы не цеплять стену за спиной
local rp = RaycastParams.new()
local function look(from, dir, len, skipShip)
	local skip = { workspace:FindFirstChild("Fx"), workspace:FindFirstChild("Live") }
	for _, p in game.Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	if skipShip then table.insert(skip, ship) end
	rp.FilterDescendantsInstances = skip
	local h = workspace:Raycast(from, dir * len, rp)
	return h and h.Position or from + dir * len, h and h.Instance
end
local function foot(spread)
	local _, root = body()
	local cf = cam.CFrame
	if spread and spread > 0 then
		local a, r = math.random() * 6.283, math.rad(spread) * math.sqrt(math.random())
		cf *= CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)
	end
	local from = cf.Position
	if root then from += cf.LookVector * math.max(0, (root.Position - from):Dot(cf.LookVector)) end
	return look(from, cf.LookVector, 500)
end
Me.foot = foot
local function mouse(skipShip)
	local m = UIS:GetMouseLocation()
	local r = cam:ViewportPointToRay(m.X, m.Y)
	return look(r.Origin, r.Direction.Unit, 900, skipShip)
end

-- отдача камеры и толчки тела
local rec, off, yawRec = 0, 0, 0
local push
local firing, last = false, 0
local bloom = 0

local function reload()
	local id = gun()
	local g = id and Cfg.guns[id]
	if not g or Me.reloadAt or (Me.ammo[id] or g.mag) >= g.mag then return end
	Me.reloadAt = os.clock()
	Net.Reload:FireServer()
	Me.snd("click", nil, 0.5, 0.8)
	local at = Me.reloadAt
	task.delay(g.reload * (class().reload or 1), function()
		if Me.reloadAt ~= at then return end
		Me.reloadAt = nil
		Me.ammo[id] = g.mag
		Me.snd("click", nil, 0.7, 1.3)
	end)
end
local function slot(n)
	if not fight() or Me.seat or n == Me.slot or not body() then return end
	Me.slot, Me.reloadAt, Me.ads, Me.guard = n, nil, false, false
	Net.Slot:FireServer(n)
	Me.snd(n == 3 and "draw" or "click", nil, 0.5, n == 3 and 1 or 1.1)
end
local function guard(on)
	if Me.guard ~= on then Me.guard = on Net.Guard:FireServer(on) end
end
local function ability()
	local h, root = body()
	if not fight() or Me.seat or not h or workspace:GetServerTimeNow() < (plr:GetAttribute("AbAt") or 0) then return end
	local k = class().ab
	Net.Ability:FireServer(foot())
	Me.act(k == "nade" and "throw" or k == "turret" and "throw" or "cast", 1.5, "upper")
	if k == "pierce" then
		rec += 9
		Me.kick, Me.shake = 3.5, math.max(Me.shake, 0.5)
	end
end
local rollAt = 0
local function roll()
	local h, root = body()
	local now = os.clock()
	if not fight() or Me.seat or not h or now - rollAt < 1.15 or plr:GetAttribute("Float") then return end
	rollAt = now
	local d = h.MoveDirection.Magnitude > 0.1 and h.MoveDirection.Unit or root.CFrame.LookVector
	push = { v = d * 46, till = now + 0.44 }
	Me.reloadAt, Me.ads = nil, false
	Net.Roll:FireServer()
	Me.act("roll", 1.9)
	Me.snd("swing", nil, 0.4, 0.7)
end
local function stand()
	local h = body()
	if h and h.SeatPart then h.Sit = false end
end

local shipLast, side = 0, 6
local function shipFire()
	local g = Cfg.shipGuns[ship:GetAttribute("Gun")] or Cfg.shipGuns.laser
	local now = os.clock()
	if now - shipLast < g.cd then return end
	local mode = ship:GetAttribute("Mode")
	if mode ~= "fly" and mode ~= "docked" then return end
	local to, from
	if Me.seat == "gun" then
		to = look(cam.CFrame.Position + cam.CFrame.LookVector * 14, cam.CFrame.LookVector, 900, true)
		from = turret.Position
	else
		to = Me.touch and look(cam.CFrame.Position, ship:GetPivot().LookVector, 900, true) or mouse(true)
		from = ship:GetPivot() * V(0, 1, -58)
		if (to - from).Unit:Dot(ship:GetPivot().LookVector) < 0.4 then return end
	end
	shipLast = now
	side = -side
	Me.gunDir = (to - from).Unit
	Net.Shoot:FireServer(to)
	local d = (to - from)
	Me.cannonFx(from + (Me.seat == "gun" and d.Unit * 5 or ship:GetPivot():VectorToWorldSpace(V(side, 0, 4))), from + d.Unit * math.min(d.Magnitude, g.range), ship:GetAttribute("Gun"))
	Me.shake = math.max(Me.shake, g.dmg > 10 and 0.5 or 0.09)
end
local function swing()
	local _, root = body()
	local now = os.clock()
	if now - Me.swingAt < Cfg.sword.cd or not root then return end
	Me.swing = now - Me.swingAt < 0.85 and Me.swing % 3 + 1 or 1
	Me.swingAt = now
	Net.Swing:FireServer(Me.swing)
	Me.snd("swing", nil, 0.55, Me.swing == 3 and 0.8 or 1.1)
	local l = cam.CFrame.LookVector * V(1, 0, 1)
	push = { v = l.Unit * (Me.swing == 3 and 40 or 26), till = now + 0.12 }
	yawRec = Me.swing == 2 and 0.6 or -0.6
end
local function shoot()
	local id = gun()
	if not id or Me.guard then return end
	if id == "sword" then swing() return end
	local g = Cfg.guns[id]
	local now = os.clock()
	if now - last < g.cd or Me.reloadAt then return end
	local a = Me.ammo[id] or g.mag
	if a <= 0 then reload() return end
	last = now
	Me.ammo[id] = a - 1
	local sp = Me.ads and (g.aim or g.spread * 0.3) or g.spread + bloom
	local to = foot(g.n and 0 or sp)
	Net.Shoot:FireServer(to)
	-- свой выстрел рисуем сразу, не дожидаясь сервера
	local _, root = body()
	local held = plr.Character:FindFirstChild("Held")
	local mz = held and held:FindFirstChild("Muzzle", true)
	local from = mz and mz.WorldPosition or root.Position
	local ends = { to }
	if g.n then
		ends = {}
		local cf = CFrame.lookAt(from, to)
		for i = 1, g.n do
			local s = math.rad(g.spread)
			table.insert(ends, (look(from, (cf * CFrame.Angles((math.random() - 0.5) * 2 * s, (math.random() - 0.5) * 2 * s, 0)).LookVector, g.range)))
		end
	end
	Me.gunFx(plr, id, ends)
	Me.kick = math.min(3.5, Me.kick + 0.6 + g.kick * 0.5)
	rec += g.kick * (Me.ads and 0.6 or 1)
	yawRec += (math.random() - 0.5) * g.kick * 0.5
	bloom = math.min(3, bloom + g.kick * 0.35)
	if a - 1 <= 0 then task.delay(0.15, reload) end
end

-- ввод
local shift, up, down = false, false, false
local inside = false
local function press(n, on)
	if Me.mini then
		if on and (n == "fire" or n == "up") and Me.touch then Me.mini() end
		if n == "fire" then firing = false end
		return
	end
	if n == "fire" then
		firing = on
		if on and Me.seat == nil and fight() then shoot() end
	elseif n == "aim" then
		if Me.seat then return end
		if gun() == "sword" then guard(on) else Me.ads = on and gun() ~= nil end
	elseif n == "run" then shift = on
	elseif n == "up" then up = on
	elseif n == "down" then
		down = on
		if on and not Me.seat then roll() end
	elseif on then
		if n == "reload" then reload()
		elseif n == "ability" then ability()
		elseif n == "shop" then if Me.open then Me.openShop() elseif ship:GetAttribute("Mode") == "hangar" then Me.openShop("class") end
		elseif n == "stand" then stand()
		elseif n == "cam" then inside = not inside
		elseif n == "roll" then roll()
		elseif n == "warp" then if Me.seat == "helm" then Net.Warp:FireServer() end
		elseif n == "map" then Me.deck(n)
		elseif n == "help" then Me.help = not Me.help
		elseif n == "next" then slot(Me.slot % 3 + 1)
		elseif type(n) == "number" then slot(n) end
	end
end
Me.press = press
local keys = {
	[K.R] = "reload", [K.Q] = "ability", [K.LeftShift] = "run", [K.One] = 1, [K.Two] = 2, [K.Three] = 3, [K.X] = "stand", [K.V] = "cam", [K.H] = "help", [K.T] = "map", [K.J] = "warp", [K.M] = "shop",
	[K.Space] = "up", [K.C] = "down",
	[K.ButtonR2] = "fire", [K.ButtonL2] = "aim", [K.ButtonX] = "reload", [K.ButtonL1] = "ability", [K.ButtonR1] = "next", [K.ButtonL3] = "run", [K.DPadUp] = "up", [K.DPadDown] = "down", [K.DPadRight] = "stand", [K.ButtonB] = "roll", [K.DPadLeft] = "map", [K.ButtonSelect] = "help", [K.ButtonY] = "warp",
	[Enum.UserInputType.MouseButton1] = "fire", [Enum.UserInputType.MouseButton2] = "aim",
}
UIS.InputBegan:Connect(function(i, used)
	local n = keys[i.KeyCode] or keys[i.UserInputType]
	if n and (not used or i.KeyCode == K.Space or i.KeyCode == K.ButtonR2) then press(n, true) end
end)
UIS.InputEnded:Connect(function(i)
	local n = keys[i.KeyCode] or keys[i.UserInputType]
	if n == "fire" or n == "aim" or n == "run" or n == "up" or n == "down" then press(n, false) end
end)
local ty, tp, wheel = 0, 0, 0
UIS.InputChanged:Connect(function(i, used)
	if i.UserInputType == Enum.UserInputType.MouseWheel and not used and not Me.seat and Me.slot > 0 and os.clock() - wheel > 0.15 then
		wheel = os.clock()
		slot(i.Position.Z > 0 and (Me.slot - 2) % 3 + 1 or Me.slot % 3 + 1)
	end
	if Me.seat == "gun" and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
		ty -= i.Delta.X * 0.0035
		tp = math.clamp(tp - i.Delta.Y * 0.0035, -0.7, 1.2)
	end
end)
UIS.WindowFocusReleased:Connect(function() firing, shift, up, down = false, false, false, false end)

-- тело повёрнуто за камерой, пока в руках оружие
local face, faceRoot
local function turnTo(root, on)
	if faceRoot ~= root then
		faceRoot = root
		local at = Instance.new("Attachment")
		at.Name, at.Parent = "Face", root
		face = Instance.new("AlignOrientation")
		face.Name, face.Mode, face.Attachment0, face.RigidityEnabled, face.Enabled = "FaceCam", Enum.OrientationAlignmentMode.OneAttachment, at, true, false
		face.Parent = root
	end
	face.Enabled = on
	if on then
		local l = cam.CFrame.LookVector
		face.CFrame = CFrame.Angles(0, math.atan2(-l.X, -l.Z), 0)
	end
end
RunService.PreSimulation:Connect(function()
	local _, root = body()
	if push and root then
		if os.clock() > push.till then push = nil return end
		local v = push.v
		local s = core.AssemblyLinearVelocity
		if Zones.inShip(root.Position) then v += s end
		root.AssemblyLinearVelocity = push.full and v or V(v.X, root.AssemblyLinearVelocity.Y, v.Z)
	end
end)

local hidden = false
local cur, zoom, offset, fov = nil, 10, Vector3.zero, 70
local sent, aimSent, lastFly = 0, 0, ""
local function deadzone(x, d) return math.sign(x) * math.max(0, math.abs(x) - d) / (1 - d) end
RunService:BindToRenderStep("View", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local h, root = body()
	local part = h and h.SeatPart
	local seat = part == helm and "helm" or part == gunner and "gun" or nil
	Me.touch = UIS.PreferredInput == Enum.PreferredInput.Touch
	if seat ~= Me.seat then
		Me.seat = seat
		plr:SetAttribute("Post", seat or "")
		cam.CameraType = Enum.CameraType.Custom
		ty, tp, cur, inside, firing = 0, 0, nil, false, false
		if h then
			cam.CameraSubject = h
			-- иначе пробел выкидывает из кресла посреди полёта
			h:SetStateEnabled(Enum.HumanoidStateType.Jumping, seat == nil)
		end
	end
	local busy = not fight()
	local armed = h and not seat and not h.Sit and Me.slot > 0 and not busy
	local cf = ship:GetPivot()
	local want = 70
	local free = Me.open or ship:GetAttribute("Mode") == "end" or UIS:IsKeyDown(K.LeftAlt)
	-- в ангаре камера тоже идёт за мышью; Alt отпускает курсор
	local walk = h and not seat and ship:GetAttribute("Mode") == "hangar"
	UIS.MouseBehavior = (armed or walk or seat == "gun") and not free and not Me.touch and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = not (armed or walk or seat == "gun" or seat == "helm" and not inside) or free

	-- жёсткий поворот тела в кресле держал бы и весь корабль
	if face and (seat or not h or h.Sit) then face.Enabled = false end
	if seat == "helm" then
		cam.CameraType = Enum.CameraType.Scriptable
		-- поворот догоняет, а позиция нет: иначе на скорости корабль уезжает из кадра
		cur = (cur or cf.Rotation):Lerp(cf.Rotation, math.min(1, dt * 4.5))
		cam.CFrame = inside and cf * CFrame.new(-2.45, 5.9, -27) or CFrame.lookAt(cf.Position + cur * (ship:GetAttribute("Mode") == "hangar" and V(0, 30, 70) or V(0, 36, 92)), cf.Position + cur * V(0, 10, -80))
		local v = core.AssemblyLinearVelocity.Magnitude
		want = ship:GetAttribute("Mode") == "warp" and 72 + math.clamp(v / 420, 0, 1) * 34 or 70 + math.clamp(v / 90, 0, 1) * 16
		if v > 200 then Me.shake = math.max(Me.shake, 0.12) end
		local s, t, l = helm.SteerFloat, helm.ThrottleFloat, (up and 1 or 0) - (down and 1 or 0)
		if UIS.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and not free then
			local m, c = UIS:GetMouseLocation(), cam.ViewportSize / 2
			local x, y = (m.X - c.X) / (c.Y * 1.15), (m.Y - c.Y) / (c.Y * 0.95)
			s = math.clamp(s + deadzone(math.clamp(x, -1, 1), 0.1), -1, 1)
			-- стоящий корабль мышь не поднимает, иначе он уплывает от причала сам
			local go = (core.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude
			l = math.clamp(l - deadzone(math.clamp(y, -1, 1), 0.16) * math.clamp((go - 12) / 25, 0, 1), -1, 1)
		end
		Me.steer = Vector2.new(s, l)
		sent += dt
		if sent > 0.05 then
			sent = 0
			local k = ("%.2f %.2f %.2f %s"):format(s, l, t, tostring(shift))
			if k ~= lastFly then lastFly = k Net.Fly:FireServer(s, l, t, shift) end
		end
	elseif seat == "gun" then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.new(turret.Position + V(0, 4, 0)) * CFrame.Angles(0, ty, 0) * CFrame.Angles(tp, 0, 0) * CFrame.new(0, 3.5, 15)
		want = 72
	elseif h then
		if cam.CameraType == Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Custom end
		local id = gun()
		local g = id and Cfg.guns[id]
		if Me.reloadAt or not armed then Me.ads = false end
		local z = armed and (Me.ads and (g and g.zoom < 30 and 1.2 or 5) or 8.5) or nil
		if z then
			zoom += (z - zoom) * math.min(1, dt * 12)
			plr.CameraMinZoomDistance = math.min(zoom, plr.CameraMaxZoomDistance)
			plr.CameraMaxZoomDistance = zoom
			plr.CameraMinZoomDistance = zoom
		elseif plr.CameraMaxZoomDistance < 18 or plr.CameraMinZoomDistance > 4 then
			plr.CameraMinZoomDistance, plr.CameraMaxZoomDistance = 4, 18
		end
		offset = offset:Lerp(armed and (Me.ads and V(1.5, 0.7, 0) or V(2, 0.8, 0)) or Vector3.zero, math.min(1, dt * 12))
		h.CameraOffset = offset
		if Me.ads and g then want = g.zoom end
		local float = plr:GetAttribute("Float")
		Me.run = shift and h.MoveDirection.Magnitude > 0.1 and not Me.ads and not firing and not float
		h.WalkSpeed = (plr:GetAttribute("Walk") or Cfg.walk) * (Me.run and Cfg.sprint or Me.ads and 0.6 or Me.guard and 0.5 or 1) * (g and g.slow or 1) * (workspace:GetServerTimeNow() < (plr:GetAttribute("Haste") or 0) and 1.25 or 1)
		if Me.run and not Me.ads then want = 78 end
		h.AutoRotate = not armed
		if not h.Sit then turnTo(root, armed and not float) end
		Me.aim = armed and math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1)) or 0
		aimSent += dt
		if armed and aimSent > 0.12 then aimSent = 0 Net.Aim:FireServer(Me.aim) end
	end

	-- внутри корабля камера не вылезает за потолок и борта
	if h and not seat and root and Zones.inShip(root.Position) then
		local l = cf:PointToObjectSpace(cam.CFrame.Position)
		-- под балками над проходами камера пригибается
		local d = math.min(math.abs(l.Z + 22.7), math.abs(l.Z + 0.3), math.abs(l.Z - 15.3))
		local top = 6.5 + math.clamp((d - 1.8) / 2.4, 0, 1) * 1.4
		cam.CFrame = cam.CFrame.Rotation + cf * V(math.clamp(l.X, -11.4, 11.4), math.clamp(l.Y, 0.8, top), math.clamp(l.Z, -33.4, 37.4))
	end
	-- в оптику собственное плечо только мешает
	local bg = Me.ads and not seat and Cfg.guns[gun()]
	local bare = h ~= nil and bg ~= nil and bg ~= false and bg.zoom < 30
	if bare or hidden then
		hidden = bare
		for _, x in plr.Character and plr.Character:GetDescendants() or {} do if x:IsA("BasePart") then x.LocalTransparencyModifier = bare and 1 or 0 end end
	end
	fov += (want - fov) * math.min(1, dt * 11)
	cam.FieldOfView = fov

	-- отдача: рывок вверх и плавный возврат
	Me.kick *= math.exp(-dt * 13)
	bloom = math.max(0, bloom - dt * 5)
	Me.bloom = bloom
	rec *= math.exp(-dt * 9)
	yawRec *= math.exp(-dt * 11)
	local new = off + (rec - off) * math.min(1, dt * 30)
	if not seat then cam.CFrame *= CFrame.Angles(math.rad(new - off), math.rad(yawRec * dt * 12), 0) end
	off = new
	if Me.shake > 0.01 then
		cam.CFrame *= CFrame.new((math.random() - 0.5) * Me.shake, (math.random() - 0.5) * Me.shake, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * Me.shake * 0.02)
		Me.shake *= math.exp(-dt * 6)
	end
	if Me.bank then
		local v = core.AssemblyLinearVelocity.Magnitude
		Me.bank.engine.Volume = (ship:GetAttribute("Mode") == "hangar" and 0.04 or 0.1) + math.clamp(v / 90, 0, 1) * 0.4
		Me.bank.engine.PlaybackSpeed = 0.8 + math.clamp(v / 90, 0, 1) * 0.7
	end

	if firing and h and not Me.open then
		if seat then shipFire()
		elseif armed then
			local id = gun()
			if id == "sword" or id and Cfg.guns[id].auto or Me.touch then shoot() end
		end
	end
end)
plr.CharacterAdded:Connect(function()
	Me.ammo, Me.reloadAt, Me.ads, Me.guard, Me.swingAt = {}, nil, false, false, 0
	cam.CameraType = Enum.CameraType.Custom
end)
