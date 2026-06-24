--!strict
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local GymUI = {}
local hudGui: ScreenGui? = nil
local trainingOverlayFrame: Frame? = nil

-- UI References
local mainFrame: Frame
local strengthValueLabel: TextLabel
local staminaFill: Frame
local staminaTextLabel: TextLabel
local staminaBarStroke: UIStroke
local strengthScale: UIScale

-- Animations/Tweens
local lastStaminaPct = 1
local staminaTween: Tween? = nil
local flashTween: Tween? = nil

function GymUI.createHUD()
	local localPlayer = Players.LocalPlayer
	if not localPlayer then return end
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	-- Destroy existing HUD if Rojo reloads
	local existing = playerGui:FindFirstChild("GymHUD")
	if existing then
		existing:Destroy()
	end

	-- Create ScreenGui
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "GymHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui
	hudGui = screenGui

	-- Create Main Frame (Glassmorphic Stats Card)
	local frame = Instance.new("Frame")
	frame.Name = "MainStatsFrame"
	frame.Size = UDim2.new(0, 260, 0, 110)
	frame.Position = UDim2.new(0, 25, 1, -145) -- Bottom-left, above chat
	frame.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
	frame.BackgroundTransparency = 0.3 -- Semi-transparent glass
	frame.BorderSizePixel = 0
	frame.Parent = screenGui
	mainFrame = frame

	-- UICorner for rounded glass look
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, 10)
	uiCorner.Parent = frame

	-- UIStroke for glowing borders
	local uiStroke = Instance.new("UIStroke")
	uiStroke.Thickness = 1.5
	uiStroke.Color = Color3.fromRGB(255, 255, 255)
	uiStroke.Transparency = 0.85 -- Subtle white border
	uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	uiStroke.Parent = frame

	-- UIGradient for a subtle modern sheen on the background
	local backgroundGradient = Instance.new("UIGradient")
	backgroundGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(25, 25, 35)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 12, 18))
	})
	backgroundGradient.Rotation = 45
	backgroundGradient.Parent = frame

	-- Strength Header
	local strengthHeader = Instance.new("TextLabel")
	strengthHeader.Name = "StrengthHeader"
	strengthHeader.Size = UDim2.new(1, -30, 0, 18)
	strengthHeader.Position = UDim2.new(0, 15, 0, 12)
	strengthHeader.BackgroundTransparency = 1
	strengthHeader.Text = "💪 ESTADÍSTICAS DE FUERZA"
	strengthHeader.TextColor3 = Color3.fromRGB(180, 180, 190)
	strengthHeader.TextSize = 10
	strengthHeader.Font = Enum.Font.GothamBold
	strengthHeader.TextXAlignment = Enum.TextXAlignment.Left
	strengthHeader.Parent = frame

	-- Strength Value Label
	local strengthVal = Instance.new("TextLabel")
	strengthVal.Name = "StrengthValue"
	strengthVal.Size = UDim2.new(1, -30, 0, 36)
	strengthVal.Position = UDim2.new(0, 15, 0, 24)
	strengthVal.BackgroundTransparency = 1
	strengthVal.Text = "0"
	strengthVal.TextColor3 = Color3.fromRGB(255, 255, 255)
	strengthVal.TextSize = 32
	strengthVal.Font = Enum.Font.GothamBold
	strengthVal.TextXAlignment = Enum.TextXAlignment.Left
	strengthVal.Parent = frame
	strengthValueLabel = strengthVal

	-- Add Pop Scale Animation to Strength Value
	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = strengthVal
	strengthScale = scale

	-- UIGradient for Strength Text (adds premium sunset orange-red look)
	local textGradient = Instance.new("UIGradient")
	textGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 95, 109)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 195, 113))
	})
	textGradient.Parent = strengthVal

	-- Stamina Header
	local staminaHeader = Instance.new("TextLabel")
	staminaHeader.Name = "StaminaHeader"
	staminaHeader.Size = UDim2.new(0, 100, 0, 14)
	staminaHeader.Position = UDim2.new(0, 15, 0, 64)
	staminaHeader.BackgroundTransparency = 1
	staminaHeader.Text = "⚡ ENERGÍA"
	staminaHeader.TextColor3 = Color3.fromRGB(180, 180, 190)
	staminaHeader.TextSize = 10
	staminaHeader.Font = Enum.Font.GothamBold
	staminaHeader.TextXAlignment = Enum.TextXAlignment.Left
	staminaHeader.Parent = frame

	-- Stamina Numerical Value (Right-aligned above bar)
	local staminaText = Instance.new("TextLabel")
	staminaText.Name = "StaminaText"
	staminaText.Size = UDim2.new(0, 120, 0, 14)
	staminaText.Position = UDim2.new(1, -135, 0, 64)
	staminaText.BackgroundTransparency = 1
	staminaText.Text = "100/100"
	staminaText.TextColor3 = Color3.fromRGB(150, 150, 160)
	staminaText.TextSize = 10
	staminaText.Font = Enum.Font.GothamBold
	staminaText.TextXAlignment = Enum.TextXAlignment.Right
	staminaText.Parent = frame
	staminaTextLabel = staminaText

	-- Stamina Bar Container (Track)
	local barTrack = Instance.new("Frame")
	barTrack.Name = "StaminaTrack"
	barTrack.Size = UDim2.new(1, -30, 0, 12)
	barTrack.Position = UDim2.new(0, 15, 0, 82)
	barTrack.BackgroundColor3 = Color3.fromRGB(30, 30, 42)
	barTrack.BackgroundTransparency = 0.4
	barTrack.BorderSizePixel = 0
	barTrack.Parent = frame

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 6)
	trackCorner.Parent = barTrack

	local trackStroke = Instance.new("UIStroke")
	trackStroke.Thickness = 1
	trackStroke.Color = Color3.fromRGB(255, 255, 255)
	trackStroke.Transparency = 0.9 -- Very subtle track border
	trackStroke.Parent = barTrack
	staminaBarStroke = trackStroke

	-- Stamina Bar Fill (Active indicator)
	local barFill = Instance.new("Frame")
	barFill.Name = "StaminaFill"
	barFill.Size = UDim2.new(1, 0, 1, 0)
	barFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	barFill.BorderSizePixel = 0
	barFill.Parent = barTrack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = barFill
	staminaFill = barFill

	-- Stamina Fill Gradient (Electric Cyan/Teal)
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 242, 254)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(79, 172, 254))
	})
	fillGradient.Parent = barFill
end

-- Update Strength Value with Pop micro-animation
function GymUI.updateStrength(newStrength: number)
	if not strengthValueLabel or not strengthScale then return end
	strengthValueLabel.Text = tostring(math.floor(newStrength))

	-- Perform pop effect
	strengthScale.Scale = 1.35
	local popTween = TweenService:Create(
		strengthScale,
		TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	)
	popTween:Play()
end

-- Update Stamina Bar and text values with smooth transitions
function GymUI.updateStamina(current: number, max: number)
	if not staminaFill or not staminaTextLabel then return end

	staminaTextLabel.Text = string.format("%d/%d", math.floor(current), math.floor(max))

	local targetPct = math.clamp(current / max, 0, 1)
	if targetPct == lastStaminaPct then return end
	lastStaminaPct = targetPct

	-- Cancel active tween
	if staminaTween then
		staminaTween:Cancel()
	end

	-- Create smooth bar scale tween
	staminaTween = TweenService:Create(
		staminaFill,
		TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.new(targetPct, 0, 1, 0) }
	)
	staminaTween:Play()
end

-- Flash Stamina bar red on low stamina action attempt
function GymUI.flashLowStamina()
	if not staminaBarStroke or not staminaFill then return end

	-- If a flash is currently running, reset it
	if flashTween then
		flashTween:Cancel()
	end

	-- Temporarily make border and fill red
	staminaBarStroke.Color = Color3.fromRGB(255, 50, 50)
	staminaBarStroke.Transparency = 0.3

	-- Animate back to original
	flashTween = TweenService:Create(
		staminaBarStroke,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 0.9
		}
	)
	flashTween:Play()
end

-- Show/hide station training overlay HUD
function GymUI.showTrainingOverlay(show: boolean, onExitRequest: () -> ())
	if not hudGui then return end

	if show then
		if trainingOverlayFrame then return end

		local overlay = Instance.new("Frame")
		overlay.Name = "TrainingOverlay"
		overlay.Size = UDim2.new(0, 360, 0, 90)
		overlay.Position = UDim2.new(0.5, -180, 0, -110) -- Start offscreen (top)
		overlay.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
		overlay.BackgroundTransparency = 0.3 -- Glass look
		overlay.BorderSizePixel = 0
		overlay.Parent = hudGui
		trainingOverlayFrame = overlay

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = overlay

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 1.5
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Transparency = 0.85
		stroke.Parent = overlay

		-- Glow/Gradient on overlay
		local overlayGradient = Instance.new("UIGradient")
		overlayGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(25, 25, 35)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 12, 18))
		})
		overlayGradient.Rotation = 45
		overlayGradient.Parent = overlay

		-- Title Label
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0, 30)
		title.Position = UDim2.new(0, 0, 0, 10)
		title.BackgroundTransparency = 1
		title.Text = "🏋️ ENTRENANDO PESAS"
		title.TextColor3 = Color3.fromRGB(255, 255, 255)
		title.TextSize = 16
		title.Font = Enum.Font.GothamBold
		title.Parent = overlay

		local titleGradient = Instance.new("UIGradient")
		titleGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 195, 113)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 95, 109))
		})
		titleGradient.Parent = title

		-- Instructions Label
		local instructions = Instance.new("TextLabel")
		instructions.Size = UDim2.new(1, 0, 0, 20)
		instructions.Position = UDim2.new(0, 0, 0, 36)
		instructions.BackgroundTransparency = 1
		instructions.Text = "Haz clic en la pantalla para levantar"
		instructions.TextColor3 = Color3.fromRGB(200, 200, 210)
		instructions.TextSize = 12
		instructions.Font = Enum.Font.Gotham
		instructions.Parent = overlay

		-- Exit Key Label
		local exitText = Instance.new("TextLabel")
		exitText.Size = UDim2.new(1, 0, 0, 18)
		exitText.Position = UDim2.new(0, 0, 0, 56)
		exitText.BackgroundTransparency = 1
		exitText.Text = "Presiona [Espacio] para salir"
		exitText.TextColor3 = Color3.fromRGB(255, 90, 90)
		exitText.TextSize = 10
		exitText.Font = Enum.Font.GothamBold
		exitText.Parent = overlay

		-- Mobile Close Button
		local closeButton = Instance.new("TextButton")
		closeButton.Name = "CloseButton"
		closeButton.Size = UDim2.new(0, 24, 0, 24)
		closeButton.Position = UDim2.new(1, -34, 0, 10)
		closeButton.BackgroundColor3 = Color3.fromRGB(255, 75, 75)
		closeButton.BackgroundTransparency = 0.2
		closeButton.Text = "X"
		closeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		closeButton.TextSize = 12
		closeButton.Font = Enum.Font.GothamBold
		closeButton.Parent = overlay

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 12)
		btnCorner.Parent = closeButton

		closeButton.MouseButton1Click:Connect(function()
			if onExitRequest then
				onExitRequest()
			end
		end)

		-- Slide-down animation
		TweenService:Create(
			overlay,
			TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, -180, 0, 35) }
		):Play()

	else
		local overlay = trainingOverlayFrame
		if not overlay then return end
		trainingOverlayFrame = nil

		-- Slide-up and destroy
		local hideTween = TweenService:Create(
			overlay,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, -180, 0, -110) }
		)
		hideTween:Play()
		task.delay(0.35, function()
			overlay:Destroy()
		end)
	end
end

return GymUI
