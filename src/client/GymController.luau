--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GymConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GymConfig"))
local GymUI = require(script.Parent:WaitForChild("GymUI"))

local GymController = {}
local localPlayer = Players.LocalPlayer
local gymRemote: RemoteEvent

local isSprinting = false
local isTrainingAtStation = false

-- Get active Humanoid safely
local function getHumanoid(): Humanoid?
	local char = localPlayer.Character
	if not char then return nil end
	return char:FindFirstChildOfClass("Humanoid")
end

-- Update local walkspeed immediately for responsive feel
local function setLocalWalkSpeed(speed: number)
	local humanoid = getHumanoid()
	if humanoid then
		humanoid.WalkSpeed = speed
	end
end

-- Sync stat attributes to GUI
local function syncStats()
	local strength = localPlayer:GetAttribute("Strength") or GymConfig.DEFAULT_STRENGTH
	local stamina = localPlayer:GetAttribute("Stamina") or GymConfig.DEFAULT_MAX_STAMINA
	local maxStamina = localPlayer:GetAttribute("MaxStamina") or GymConfig.DEFAULT_MAX_STAMINA

	GymUI.updateStrength(strength)
	GymUI.updateStamina(stamina, maxStamina)
end

local lastClick = 0

local function setupTool(tool: Tool)
	if tool:GetAttribute("BoundToController") == true then return end
	tool:SetAttribute("BoundToController", true)

	print("[GymController] Setting up tool:", tool.Name)
	print("  - RequiresHandle:", tool.RequiresHandle)
	local handle = tool:FindFirstChild("Handle")
	if handle then
		print("  - Handle found! Anchored:", (handle :: BasePart).Anchored, "CanCollide:", (handle :: BasePart).CanCollide)
	else
		print("  - WARNING: No part named 'Handle' found in tool!")
	end

	-- Equipped diagnostics
	tool.Equipped:Connect(function()
		print("[GymController] Tool equipped!")
		task.wait(0.2) -- Wait briefly for Roblox to create the grip weld
		local char = localPlayer.Character
		if char then
			local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
			if rightHand then
				local grip = rightHand:FindFirstChild("RightGrip")
				if grip then
					print("    - RightGrip weld found! Connected to:", grip.Part1 and grip.Part1.Name)
				else
					print("    - WARNING: No RightGrip weld found in hand! Check if RequiresHandle is set to true on the Tool properties.")
				end
			else
				print("    - WARNING: Right Hand/Right Arm not found in Character model!")
			end
		end
	end)

	local activatedConnection
	local unequippedConnection

	activatedConnection = tool.Activated:Connect(function()
		local char = localPlayer.Character
		if not char or not tool.Parent or tool.Parent ~= char then
			activatedConnection:Disconnect()
			if unequippedConnection then unequippedConnection:Disconnect() end
			tool:SetAttribute("BoundToController", nil)
			return
		end

		local now = os.clock()
		if now - lastClick < GymConfig.TRAIN_COOLDOWN then
			return
		end

		local stamina = localPlayer:GetAttribute("Stamina") or 0
		if stamina < GymConfig.TRAIN_STAMINA_COST then
			gymRemote:FireServer("Train") -- Fire to server to let it process failure (flashing UI red)
			return
		end

		lastClick = now

		-- Play weight clang sound locally
		local clangSound = tool:FindFirstChild("ClangSound") :: Sound?
		if not clangSound then
			clangSound = Instance.new("Sound")
			clangSound.Name = "ClangSound"
			clangSound.SoundId = "rbxassetid://9125642845"
			clangSound.Volume = 0.5
			clangSound.Parent = tool
		end
		clangSound:Play()

		-- Play animation if set in GymConfig
		if GymConfig.TRAIN_ANIMATION_ID and GymConfig.TRAIN_ANIMATION_ID ~= "" then
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			if animator then
				local anim = tool:FindFirstChild("TrainAnim") :: Animation?
				if not anim then
					anim = Instance.new("Animation")
					anim.Name = "TrainAnim"
					anim.AnimationId = GymConfig.TRAIN_ANIMATION_ID
					anim.Parent = tool
				end
				local track = animator:LoadAnimation(anim)
				track:Play()
			end
		end

		gymRemote:FireServer("Train")
	end)

	unequippedConnection = tool.Unequipped:Connect(function()
		local char = localPlayer.Character
		if not char then return end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
				if track.Animation and (track.Animation.Name == "TrainAnim" or track.Animation.AnimationId == GymConfig.TRAIN_ANIMATION_ID) then
					track:Stop()
				end
			end
		end
	end)
end

local function setupCharacter(char)
	isSprinting = false
	task.wait(0.1)
	setLocalWalkSpeed(GymConfig.DEFAULT_SPEED)

	char.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child.Name == "rusty_weight" then
			setupTool(child)
		end
	end)

	-- Check if holding tool immediately
	local currentTool = char:FindFirstChildOfClass("Tool")
	if currentTool and currentTool.Name == "rusty_weight" then
		setupTool(currentTool)
	end
end

function GymController.init()
	print("[GymController] Initializing client...")

	gymRemote = ReplicatedStorage:WaitForChild("GymRemote") :: RemoteEvent

	-- Create HUD UI
	GymUI.createHUD()

	-- Monitor stat updates from the server (automatically replicated via player attributes)
	localPlayer.AttributeChanged:Connect(function(attributeName)
		if attributeName == "Strength" then
			local newStrength = localPlayer:GetAttribute("Strength") or 0
			GymUI.updateStrength(newStrength)
		elseif attributeName == "Stamina" or attributeName == "MaxStamina" then
			local stamina = localPlayer:GetAttribute("Stamina") or 100
			local maxStamina = localPlayer:GetAttribute("MaxStamina") or 100
			GymUI.updateStamina(stamina, maxStamina)
		elseif attributeName == "IsSprinting" then
			local serverSprint = localPlayer:GetAttribute("IsSprinting") == true
			if not serverSprint and isSprinting then
				-- Server forced sprint off (e.g. out of stamina)
				isSprinting = false
				setLocalWalkSpeed(GymConfig.DEFAULT_SPEED)
			end
		end
	end)

	-- Initial sync
	syncStats()

	-- Handle character spawning (reset speed, make sure backpack is active, listen to weights)
	localPlayer.CharacterAdded:Connect(function(char)
		pcall(function()
			game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
		end)
		setupCharacter(char)
	end)
	if localPlayer.Character then
		setupCharacter(localPlayer.Character)
	end

		-- Handle Input (Left Shift / Space to Exit Station / Clicking to train at station)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		-- Ignore inputs if the player is typing in chat or another text box
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		
		-- If training at a station, Space key exits training
		if input.KeyCode == Enum.KeyCode.Space and isTrainingAtStation then
			if gameProcessed then return end
			gymRemote:FireServer("ExitStation")
			return
		end

		-- If training at a station, clicking the screen triggers a training rep
		if isTrainingAtStation and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			print("[GymController] Click/Touch detected for training rep!")
			
			local now = os.clock()
			if now - lastClick < GymConfig.TRAIN_COOLDOWN then
				print("  - Cooldown active")
				return
			end

			local stamina = localPlayer:GetAttribute("Stamina") or 0
			if stamina < GymConfig.TRAIN_STAMINA_COST then
				print("  - Low stamina! Cost:", GymConfig.TRAIN_STAMINA_COST, "Current:", stamina)
				gymRemote:FireServer("Train") -- Fire to let server process failure/UI flash
				return
			end

			lastClick = now

			-- Play animation
			if GymConfig.TRAIN_ANIMATION_ID and GymConfig.TRAIN_ANIMATION_ID ~= "" then
				local humanoid = getHumanoid()
				local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
				if animator then
					local anim = localPlayer:FindFirstChild("TrainAnim") :: Animation?
					if not anim then
						anim = Instance.new("Animation")
						anim.Name = "TrainAnim"
						anim.AnimationId = GymConfig.TRAIN_ANIMATION_ID
						anim.Parent = localPlayer
					end
					local track = animator:LoadAnimation(anim)
					track:Play()
					print("  - Playing animation:", GymConfig.TRAIN_ANIMATION_ID)
				else
					print("  - WARNING: No animator found to play animation!")
				end
			end

			-- Play sound locally from character
			local char = localPlayer.Character
			if char then
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if hrp then
					local sound = hrp:FindFirstChild("ClangSound") :: Sound?
					if not sound then
						sound = Instance.new("Sound")
						sound.Name = "ClangSound"
						sound.SoundId = "rbxassetid://9125642845"
						sound.Volume = 0.5
						sound.Parent = hrp
					end
					sound:Play()
				end
			end

			gymRemote:FireServer("Train")
			return
		end

		if gameProcessed then return end

		if input.KeyCode == Enum.KeyCode.LeftShift then
			if isTrainingAtStation then return end -- Cannot sprint while training at a station
			local currentStamina = localPlayer:GetAttribute("Stamina") or 0
			if currentStamina > 5 then
				isSprinting = true
				setLocalWalkSpeed(GymConfig.SPRINT_SPEED)
				gymRemote:FireServer("SetSprinting", true)
			else
				-- Not enough stamina to start sprinting
				GymUI.flashLowStamina()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input, gameProcessed)
		-- We release sprinting even if gameProcessed, in case they opened chat while running
		if input.KeyCode == Enum.KeyCode.LeftShift then
			if isSprinting then
				isSprinting = false
				setLocalWalkSpeed(GymConfig.DEFAULT_SPEED)
				gymRemote:FireServer("SetSprinting", false)
			end
		end
	end)

		-- Handle Remote Event notifications from Server
	gymRemote.OnClientEvent:Connect(function(action: string, detail: string?)
		if action == "TrainSuccess" then
			-- Confirmation message
		elseif action == "TrainFailed" and detail == "LowStamina" then
			-- Flash UI red to warn player they are out of energy
			GymUI.flashLowStamina()
		elseif action == "EnterStation" then
			isTrainingAtStation = true
			
			-- Hide default inventory bar
			pcall(function()
				game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			
			-- Disable default Roblox animations (looks, idle fidgets)
			local char = localPlayer.Character
			if char then
				local animateScript = char:FindFirstChild("Animate")
				if animateScript and animateScript:IsA("LocalScript") then
					animateScript.Disabled = true
				end
				
				local humanoid = char:FindFirstChildOfClass("Humanoid")
				local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
				if animator then
					for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
						-- Stop active default tracks
						if track.Animation and track.Animation.AnimationId ~= GymConfig.TRAIN_ANIMATION_ID then
							track:Stop(0.1)
						end
					end
				end
			end
			
			GymUI.showTrainingOverlay(true, function()
				gymRemote:FireServer("ExitStation")
			end)
		elseif action == "ExitStation" then
			isTrainingAtStation = false
			
			-- Restore default inventory bar
			pcall(function()
				game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
			end)
			
			-- Re-enable default Roblox animations
			local char = localPlayer.Character
			if char then
				local animateScript = char:FindFirstChild("Animate")
				if animateScript and animateScript:IsA("LocalScript") then
					animateScript.Disabled = false
				end
			end
			
			GymUI.showTrainingOverlay(false)
		end
	end)

	print("[GymController] Initialization completed!")
end

return GymController
