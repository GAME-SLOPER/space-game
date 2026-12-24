-- общее состояние забега, чтобы модули не требовали друг друга по кругу
local Players = game:GetService("Players")
local Cfg = require(game:GetService("ReplicatedStorage").Cfg)
local G = { mode = "hangar", crew = Cfg.crew[1], stats = {} }

function G.root(p)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and h.RootPart or nil, h
end
function G.close(p, at, r)
	local root = G.root(p)
	return root and (root.Position - at).Magnitude < r
end
function G.class(p) return Cfg.classes[p:GetAttribute("class")] or Cfg.classes.assault end
-- прибавка за уровень класса
function G.lv(p) return 1 + Cfg.lvUp * ((p and p:GetAttribute("Lv") or 1) - 1) end
function G.count() return math.clamp(#Players:GetPlayers(), 1, #Cfg.crew) end
return G
