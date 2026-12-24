local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local Cfg = require(RS:WaitForChild("Cfg"))
local plr = game:GetService("Players").LocalPlayer
local ship = workspace:WaitForChild("Ship")
local t = {}
for k, id in Cfg.music do
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.Looped, s.Volume, s.Parent = "M_" .. k, "rbxassetid://" .. id, true, 0, game:GetService("SoundService")
	t[k] = s
end
local loud = { hangar = 0.22, calm = 0.2, fight = 0.24, boss = 0.32 }
local hot, mute = 0, false
UIS.InputBegan:Connect(function(i, used) if not used and i.KeyCode == Enum.KeyCode.N then mute = not mute end end)
local function near()
	local mobs, c = workspace:FindFirstChild("Mobs"), plr.Character
	if (ship:GetAttribute("Foes") or 0) > 0 then return true end
	if not mobs or not c then return false end
	for _, m in mobs:GetChildren() do
		if m.PrimaryPart and m.Name ~= "core" and (m.PrimaryPart.Position - c:GetPivot().Position).Magnitude < 75 then return true end
	end
	return false
end
while true do
	if near() then hot = os.clock() + 5 end
	local mode = ship:GetAttribute("Mode")
	local k = mode == "hangar" and "hangar" or workspace:GetAttribute("Boss") and "boss" or os.clock() < hot and "fight" or "calm"
	for n, s in t do
		local v = n == k and not mute and mode ~= "end" and loud[n] or 0
		if v > 0 and not s.IsPlaying then s:Play() end
		s.Volume += (v - s.Volume) * 0.12
		if v == 0 and s.Volume < 0.004 and s.IsPlaying then s:Pause() end
	end
	task.wait(0.1)
end
