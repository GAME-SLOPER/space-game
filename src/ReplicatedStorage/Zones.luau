-- где есть гравитация: корабль и объёмы Grav; снаружи невесомость
local ship = workspace:WaitForChild("Ship")
local zones = {}
local function add(g) if g.Name == "Grav" and g:IsA("BasePart") and not table.find(zones, g) then table.insert(zones, g) end end
-- на клиенте мир приезжает частями
local world = workspace:WaitForChild("World")
world.DescendantAdded:Connect(add)
for _, g in world:GetDescendants() do add(g) end
-- станции живут недолго: улетели, и объём пропал
world.DescendantRemoving:Connect(function(g) local i = g.Name == "Grav" and table.find(zones, g) if i then table.remove(zones, i) end end)

local Zones = {}
-- причалы по номеру места: станции создаёт сервер, на клиент они приходят позже
Zones.docks = {}
local function dock(x) if x.Name == "Dock" and x:IsA("BasePart") and x:GetAttribute("N") then Zones.docks[x:GetAttribute("N")] = x end end
world.DescendantAdded:Connect(dock)
world.DescendantRemoving:Connect(function(x) if x.Name == "Dock" and Zones.docks[x:GetAttribute("N")] == x then Zones.docks[x:GetAttribute("N")] = nil end end)
for _, x in world:GetDescendants() do dock(x) end
function Zones.inShip(p)
	local l = ship:GetPivot():PointToObjectSpace(p)
	return math.abs(l.X) < 12.6 and l.Y > -1 and l.Y < 9.5 and l.Z > -35 and l.Z < 39
end
function Zones.grav(p)
	if Zones.inShip(p) then return true end
	for _, g in zones do
		local l, h = g.CFrame:PointToObjectSpace(p), g.Size / 2
		if math.abs(l.X) < h.X and math.abs(l.Y) < h.Y and math.abs(l.Z) < h.Z then return true end
	end
	return false
end
return Zones
