-- мастерская на борту: стеллаж с найденными модулями, каждый видно, снимаешь и ставишь руками
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS.Cfg)
local G = require(script.Parent.G)
local ship = workspace.Ship
local core = ship.Core
local rgb, V, CF = Color3.fromRGB, Vector3.new, CFrame.new
local Works = { act = function() end }
local cells = {}

local function part(size, cf, col, mat, par)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, ship:GetPivot() * cf, col, mat or Enum.Material.Metal
	p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = core, p, p
	p.Parent = par
	return p
end
local function label(p, s, col)
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance, g.Parent = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60, 0, 60, p
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextScaled, t.TextColor3, t.Text = UDim2.fromScale(1, 1), 1, true, col, s
	t.FontFace, t.Parent = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold), g
	return t
end
-- уменьшенная копия того, что появится на корпусе; у парных модулей берём одну сторону
local function toy(id, cf, par)
	local src = ship.Mods[id]:Clone()
	local half = id == "wing" or id == "armor" or id == "rocket" or id == "med" or id == "magnet"
	local inv = ship:GetPivot():Inverse()
	for _, x in src:GetDescendants() do
		if x:IsA("WeldConstraint") or x:IsA("Weld") or x:IsA("ParticleEmitter") or x:IsA("Light") then x:Destroy()
		elseif x:IsA("BasePart") then
			if x.Name == "Bubble" or half and (inv * x.CFrame).X < 0 then x:Destroy() else
				x.Transparency = x:GetAttribute("T") or 0
				x.Anchored, x.Massless, x.CanCollide = false, true, false
			end
		end
	end
	local _, s = src:GetBoundingBox()
	src:ScaleTo(1.9 / math.max(s.X, s.Y, s.Z))
	local bc = src:GetBoundingBox()
	src:PivotTo(cf * CFrame.Angles(0, 0.7, 0) * bc:ToObjectSpace(src:GetPivot()))
	for _, x in src:GetDescendants() do
		if x:IsA("BasePart") then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = core, x, x
		end
	end
	src.Name, src.Parent = "Toy", par
	return src
end

local box = Instance.new("Model")
box.Name = "Workshop"
box.Parent = ship.Inside
part(V(0.5, 8, 13.6), CF(-11.6, 4, -6.8), rgb(40, 46, 62), nil, box)
local head = part(V(9, 0.95, 0.8), CF(-6, 7.75, -6.8) * CFrame.Angles(0, -math.pi / 2, 0), rgb(18, 22, 32), nil, box)
local title = label(head, "МАСТЕРСКАЯ", rgb(255, 214, 110))
for i, id in Cfg.modOrder do
	local c, r = (i - 1) % 5, (i - 1) // 5
	local at = CF(-10.4, 1.1 + r * 3.2, -12.2 + c * 2.7)
	part(V(2, 0.25, 2.5), at, rgb(86, 96, 120), nil, box)
	local edge = part(V(0.14, 0.2, 2.3), at * CF(1, 0.05, 0), rgb(70, 78, 98), Enum.Material.Neon, box)
	part(V(2, 3, 0.16), at * CF(0, 1.4, -1.3), rgb(58, 66, 86), nil, box)
	local tag = part(V(2.3, 0.45, 0.1), at * CF(1.05, -0.32, 0) * CFrame.Angles(0, -math.pi / 2, 0), rgb(18, 22, 32), nil, box)
	local t = label(tag, "пусто", rgb(120, 130, 156))
	local hub = part(V(0.4, 0.4, 0.4), at * CF(0.4, 1.4, 0), rgb(255, 255, 255), nil, box)
	hub.Transparency = 1
	local q = Instance.new("ProximityPrompt")
	q.Name, q.ObjectText, q.HoldDuration, q.MaxActivationDistance, q.RequiresLineOfSight, q.Style, q.Enabled, q.Parent = "Mod", Cfg.mods[id].name, 0.25, 6, false, Enum.ProximityPromptStyle.Custom, false, hub
	q.Triggered:Connect(function(p) if G.close(p, hub.Position, 12) then Works.act(p, G.mod(id) and "off" or "on", id) end end)
	cells[id] = { edge = edge, tag = t, q = q, hub = hub, at = at }
end
-- пульт слотов напротив
local desk = part(V(0.4, 3.4, 5), CF(11.4, 4.6, -10.6), rgb(26, 32, 46), nil, box)
local scr = part(V(4.6, 3, 0.1), CF(11.1, 4.6, -10.6) * CFrame.Angles(0, math.pi / 2, 0), rgb(18, 24, 40), nil, box)
local slotT = label(scr, "СЛОТЫ", rgb(120, 226, 255))
local buy = Instance.new("ProximityPrompt")
buy.Name, buy.ActionText, buy.ObjectText, buy.HoldDuration, buy.MaxActivationDistance, buy.RequiresLineOfSight, buy.Style, buy.Parent = "Slot", "Купить слот", "Слоты модулей", 0.6, 8, false, Enum.ProximityPromptStyle.Custom, scr
buy.Triggered:Connect(function(p) if G.close(p, scr.Position, 14) then Works.act(p, "slot") end end)

function Works.show()
	local n = 0
	for id, c in cells do
		local on, have = G.mod(id), table.find(G.bag, id) ~= nil
		if on then n += 1 end
		if (on or have) and not c.toy then c.toy = toy(id, ship:GetPivot() * c.at * CF(0, 1.35, 0), box)
		elseif not on and not have and c.toy then c.toy:Destroy() c.toy = nil end
		c.edge.Color = on and rgb(110, 255, 150) or have and Cfg.rar[Cfg.mods[id].rar].col or rgb(60, 68, 88)
		c.tag.Text = (on or have) and (on and "СТОИТ: " or "") .. Cfg.mods[id].name or "пусто"
		c.tag.TextColor3 = on and rgb(130, 255, 170) or have and rgb(255, 240, 210) or rgb(110, 120, 146)
		c.q.Enabled = on or have
		c.q.ActionText = on and "Снять" or "Установить"
	end
	slotT.Text = "СЛОТЫ " .. n .. "/" .. G.slots
	local p = Cfg.slotPrice[G.slots - Cfg.slots + 1]
	buy.Enabled = G.slots < Cfg.slotMax and p ~= nil
	buy.ActionText = p and "Купить слот: " .. p or ""
end
return Works
