-- свой вид подсказок «E»: клавиша, действие и полоса удержания; на телефоне это кнопка
local PPS = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Ui"))
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local c = Ui.c
local pad = { [Enum.KeyCode.ButtonX] = "X", [Enum.KeyCode.ButtonB] = "B", [Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonY] = "Y" }
local icons = { Fix = "wrench", Mod = "m_engine", Slot = "gear", Trade = "shop", Buy = "shop", Open = "shop", Class = "crew", Map = "map", DockQ = "dock", Heal = "medkit" }

PPS.PromptShown:Connect(function(q, kind)
	if q.Style ~= Enum.ProximityPromptStyle.Custom then return end
	local tap = kind == Enum.ProximityPromptInputType.Touch
	local key = tap and "" or kind == Enum.ProximityPromptInputType.Gamepad and (pad[q.GamepadKeyCode] or "X") or UIS:GetStringForKeyCode(q.KeyboardKeyCode)
	local w = math.clamp(math.max((utf8.len(q.ActionText) or 8) * 13, (utf8.len(q.ObjectText) or 0) * 10.5) + 96, 190, 460)
	local b = Ui.mk("BillboardGui", gui, { Name = "Ask", Adornee = q.Parent, AlwaysOnTop = true, LightInfluence = 0, Active = true, Size = UDim2.fromOffset(w, 82), ResetOnSpawn = false })
	local all = Ui.mk("Frame", b, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local sc = Ui.mk("UIScale", all, { Scale = 0.6 })
	local f = Ui.img(all, "dark", 0, 4, w, 74, 0.62)
	local bar = Ui.mk("Frame", f, { Position = UDim2.fromOffset(9, 9), Size = UDim2.new(0, 0, 1, -18), BackgroundColor3 = c.orange, BackgroundTransparency = 0.25, BorderSizePixel = 0 })
	Ui.round(bar, 10)
	if tap then Ui.icon(f, icons[q.Name] or "hand", 6, 4, 64) else Ui.key(f, 12, 10, key, 0.94) end
	local function line(y, size, font, col, s) return Ui.mk("TextLabel", f, { Position = UDim2.fromOffset(78, y), Size = UDim2.new(1, -86, 0, size), BackgroundTransparency = 1, FontFace = font, TextSize = size, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Text = s }) end
	local act = Ui.out(line(q.ObjectText == "" and 24 or 13, 23, Ui.ub, c.cream, q.ActionText), 2)
	local obj = line(39, 17, Ui.ub, c.gold, q.ObjectText)
	local hit = Ui.mk("TextButton", f, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" })
	hit.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then q:InputHoldBegin() end end)
	hit.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then q:InputHoldEnd() end end)
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local run
	local cons = {
		q.PromptButtonHoldBegan:Connect(function()
			run = TweenService:Create(bar, TweenInfo.new(math.max(0.05, q.HoldDuration), Enum.EasingStyle.Linear), { Size = UDim2.new(1, -18, 1, -18) })
			run:Play()
		end),
		q.PromptButtonHoldEnded:Connect(function()
			if run then run:Cancel() end
			TweenService:Create(bar, TweenInfo.new(0.15), { Size = UDim2.new(0, 0, 1, -18) }):Play()
		end),
		q:GetPropertyChangedSignal("ActionText"):Connect(function() act.Text = q.ActionText end),
		q:GetPropertyChangedSignal("ObjectText"):Connect(function() obj.Text = q.ObjectText end),
	}
	q.PromptHidden:Wait()
	for _, x in cons do x:Disconnect() end
	b:Destroy()
end)
