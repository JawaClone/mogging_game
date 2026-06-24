--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GymConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GymConfig"))

local GymManager = {}
local GymDataStore: DataStore? = nil

-- Attempt to load Roblox DataStore
local dsSuccess, dsErr = pcall(function()
	GymDataStore = DataStoreService:GetDataStore("GymGameDataStore_v1")
end)

if not dsSuccess then
	warn("[GymManager] DataStore access failed. Player statistics will not save: " .. tostring(dsErr))
end

local lastActionTime = {}
local lastTrainTime = {}
local activeStations = {} -- userId -> station Model

-- Helper to safely get stats
local function getPlayerStat(player: Player, statName: string, defaultValue: number): number
	local val = player:GetAttribute(statName)
	return if typeof(val) == "number" then val else defaultValue
end

-- Update WalkSpeed based on Sprint Attribute (if not training)
local function updateWalkSpeed(player: Player)
	local char = player.Character
	if not char then return end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	-- If they are training at a station, they should not be walking
	if player:GetAttribute("IsTrainingAtStation") == true then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.Anchored = true
		end
		return
	end

	local isSprinting = player:GetAttribute("IsSprinting") == true
	humanoid.WalkSpeed = if isSprinting then GymConfig.SPRINT_SPEED else GymConfig.DEFAULT_SPEED
end

-- Helper to distribute the custom rusty_weight tool to the player (if needed)
local function getOrCreateWeightTool(player: Player): Tool?
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack then return nil end

	local tool = backpack:FindFirstChild("rusty_weight")
	if not tool and player.Character then
		tool = player.Character:FindFirstChild("rusty_weight")
	end

	if tool and tool:IsA("Tool") then
		return tool
	end

	-- Look for rusty_weight in ReplicatedStorage, StarterPack, or ServerStorage
	local sourceTool = ReplicatedStorage:FindFirstChild("rusty_weight") 
		or game:GetService("StarterPack"):FindFirstChild("rusty_weight")
		or game:GetService("ServerStorage"):FindFirstChild("rusty_weight")

	if sourceTool and sourceTool:IsA("Tool") then
		local backpackTool = sourceTool:Clone()
		backpackTool.Parent = backpack
		return backpackTool
	end

	return nil
end

-- Save player data
function GymManager.savePlayerData(player: Player)
	if not GymDataStore then return end

	local userId = player.UserId
	local strength = getPlayerStat(player, "Strength", GymConfig.DEFAULT_STRENGTH)
	local maxStamina = getPlayerStat(player, "MaxStamina", GymConfig.DEFAULT_MAX_STAMINA)

	local dataToSave = {
		Strength = strength,
		MaxStamina = maxStamina,
	}

	local success, err = pcall(function()
		(GymDataStore :: DataStore):SetAsync(tostring(userId), dataToSave)
	end)

	if success then
		print("[GymManager] Saved data for " .. player.Name)
	else
		warn("[GymManager] Failed to save data for " .. player.Name .. ": " .. tostring(err))
	end
end

-- Exit active station safely
local function exitStation(player: Player)
	local userId = player.UserId
	local char = player.Character
	
	if char then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.Anchored = false
		end
		-- Destroy Right Hand Dumbbell clone
		local rightDumbbell = char:FindFirstChild("RightDumbbell")
		if rightDumbbell then
			rightDumbbell:Destroy()
		end
		-- Destroy Left Hand Dumbbell clone
		local leftDumbbell = char:FindFirstChild("LeftDumbbell")
		if leftDumbbell then
			leftDumbbell:Destroy()
		end
	end

	player:SetAttribute("IsTrainingAtStation", false)
	activeStations[userId] = nil

	local gymRemote = ReplicatedStorage:FindFirstChild("GymRemote") :: RemoteEvent
	if gymRemote then
		gymRemote:FireClient(player, "ExitStation")
	end
end

-- Enter active station
local function enterStation(player: Player, prompt: ProximityPrompt, station: Instance)
	local userId = player.UserId
	
	if player:GetAttribute("IsTrainingAtStation") == true then
		return
	end

	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid then return end

	-- Find placement node or default to the interaction part
	local targetPart = station:FindFirstChild("CharacterPos") or prompt.Parent
	if not targetPart or not targetPart:IsA("BasePart") then return end

	-- Cancel sprinting
	player:SetAttribute("IsSprinting", false)
	updateWalkSpeed(player)

	-- Teleport and anchor character to face the station correctly
	local targetCFrame = targetPart.CFrame
	if not station:FindFirstChild("CharacterPos") then
		-- Raise the height by 2.5 studs so they stand on top of the mat/part instead of clipping into it
		targetCFrame = targetCFrame + Vector3.new(0, 2.5, 0)
	end
	
	hrp.CFrame = targetCFrame
	hrp.Anchored = true

	-- Clone the dumbbell mesh directly to BOTH hands (no Tool equipped)
	local sourceTool = ReplicatedStorage:FindFirstChild("rusty_weight") 
		or game:GetService("StarterPack"):FindFirstChild("rusty_weight")
		or game:GetService("ServerStorage"):FindFirstChild("rusty_weight")

	if sourceTool and sourceTool:IsA("Tool") and sourceTool:FindFirstChild("Handle") then
		local handleSource = sourceTool.Handle
		local grip = sourceTool.Grip

		local leftHand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
		local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")

		if leftHand and rightHand then
			-- Clean up existing dumbbells
			local oldRight = char:FindFirstChild("RightDumbbell")
			if oldRight then oldRight:Destroy() end
			local oldLeft = char:FindFirstChild("LeftDumbbell")
			if oldLeft then oldLeft:Destroy() end

			-- 1. Right Hand Dumbbell
			local rightDumbbell = handleSource:Clone()
			rightDumbbell.Name = "RightDumbbell"
			rightDumbbell.Parent = char

			for _, part in ipairs(rightDumbbell:GetDescendants()) do
				if part:IsA("BasePart") then
					part.Anchored = false
					part.CanCollide = false
				end
			end
			if rightDumbbell:IsA("BasePart") then
				rightDumbbell.Anchored = false
				rightDumbbell.CanCollide = false
			end

			rightDumbbell.CFrame = rightHand.CFrame * grip

			local rightWeld = Instance.new("WeldConstraint")
			rightWeld.Name = "RightDumbbellWeld"
			rightWeld.Part0 = rightHand
			rightWeld.Part1 = rightDumbbell
			rightWeld.Parent = rightDumbbell

			-- 2. Left Hand Dumbbell
			local leftDumbbell = handleSource:Clone()
			leftDumbbell.Name = "LeftDumbbell"
			leftDumbbell.Parent = char

			for _, part in ipairs(leftDumbbell:GetDescendants()) do
				if part:IsA("BasePart") then
					part.Anchored = false
					part.CanCollide = false
				end
			end
			if leftDumbbell:IsA("BasePart") then
				leftDumbbell.Anchored = false
				leftDumbbell.CanCollide = false
			end

			leftDumbbell.CFrame = leftHand.CFrame * grip

			local leftWeld = Instance.new("WeldConstraint")
			leftWeld.Name = "LeftDumbbellWeld"
			leftWeld.Part0 = leftHand
			leftWeld.Part1 = leftDumbbell
			leftWeld.Parent = leftDumbbell
		end
	end

	player:SetAttribute("IsTrainingAtStation", true)
	activeStations[userId] = station

	local gymRemote = ReplicatedStorage:FindFirstChild("GymRemote") :: RemoteEvent
	if gymRemote then
		gymRemote:FireClient(player, "EnterStation")
	end
end

-- Load player data
function GymManager.loadPlayerData(player: Player)
	local userId = player.UserId
	local loadedStrength = GymConfig.DEFAULT_STRENGTH
	local loadedMaxStamina = GymConfig.DEFAULT_MAX_STAMINA

	if GymDataStore then
		local data = nil
		local success, err = pcall(function()
			data = (GymDataStore :: DataStore):GetAsync(tostring(userId))
		end)

		if success and data then
			loadedStrength = data.Strength or GymConfig.DEFAULT_STRENGTH
			loadedMaxStamina = data.MaxStamina or GymConfig.DEFAULT_MAX_STAMINA
			print("[GymManager] Loaded stats for " .. player.Name .. " - Strength: " .. loadedStrength)
		elseif not success then
			warn("[GymManager] Failed to load data for " .. player.Name .. ": " .. tostring(err))
		end
	end

	-- Initialize attributes
	player:SetAttribute("Strength", loadedStrength)
	player:SetAttribute("MaxStamina", loadedMaxStamina)
	player:SetAttribute("Stamina", loadedMaxStamina) -- Start at full stamina
	player:SetAttribute("IsSprinting", false)
	player:SetAttribute("IsTrainingAtStation", false)

	-- Initialize cooldown trackers
	lastActionTime[userId] = 0
	lastTrainTime[userId] = 0

	-- Helper to clean up starting tools from backpack/character
	local function clearStarterTool()
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack then
			local tool = backpack:FindFirstChild("rusty_weight")
			if tool then tool:Destroy() end
		end
		if player.Character then
			local tool = player.Character:FindFirstChild("rusty_weight")
			if tool then tool:Destroy() end
		end
	end

	-- Clear starting tools immediately on load
	task.spawn(function()
		player:WaitForChild("Backpack", 5)
		clearStarterTool()
	end)

	-- Handle WalkSpeed setup when Character spawns/respawns
	player.CharacterAdded:Connect(function(char)
		-- Clear tool on spawn (in case it is in StarterPack)
		task.delay(0.1, clearStarterTool)

		local humanoid = char:WaitForChild("Humanoid", 5)
		if humanoid then
			player:SetAttribute("IsSprinting", false)
			player:SetAttribute("IsTrainingAtStation", false)
			updateWalkSpeed(player)
		end
	end)

	-- In case character is already loaded
	if player.Character then
		clearStarterTool()
		updateWalkSpeed(player)
	end
end

-- Starts loop to drain/regen stamina
local function startStaminaLoop()
	RunService.Heartbeat:Connect(function(dt: number)
		for _, player in ipairs(Players:GetPlayers()) do
			local userId = player.UserId
			local isSprinting = player:GetAttribute("IsSprinting") == true
			local stamina = getPlayerStat(player, "Stamina", GymConfig.DEFAULT_MAX_STAMINA)
			local maxStamina = getPlayerStat(player, "MaxStamina", GymConfig.DEFAULT_MAX_STAMINA)

			if isSprinting then
				-- Drain stamina while sprinting
				if stamina > 0 then
					local newStamina = math.max(0, stamina - GymConfig.SPRINT_STAMINA_COST * dt)
					player:SetAttribute("Stamina", newStamina)
					lastActionTime[userId] = os.clock()

					if newStamina <= 0 then
						player:SetAttribute("IsSprinting", false)
						updateWalkSpeed(player)
					end
				else
					player:SetAttribute("IsSprinting", false)
					updateWalkSpeed(player)
				end
			else
				-- Regenerate stamina
				local timeSinceAction = os.clock() - (lastActionTime[userId] or 0)
				if timeSinceAction >= GymConfig.REGEN_COOLDOWN and stamina < maxStamina then
					local newStamina = math.min(maxStamina, stamina + GymConfig.STAMINA_REGEN_RATE * dt)
					player:SetAttribute("Stamina", newStamina)
				end
			end
		end
	end)
end

-- Helper to check if a name matches station keywords
local function isStationName(name: string, isModel: boolean): boolean
	local nameLower = string.lower(name)
	if isModel then
		return string.find(nameLower, "weightstation") 
			or string.find(nameLower, "weight_station")
			or string.find(nameLower, "pesa")
			or string.find(nameLower, "gym")
			or string.find(nameLower, "entrenar")
			or string.find(nameLower, "mat")
			or string.find(nameLower, "tapete")
			or string.find(nameLower, "colchoneta")
			or string.find(nameLower, "plataforma")
	else
		-- For BaseParts, we exclude "pesa" and "gym" to avoid decorative dumbbells or gym walls getting prompts
		return string.find(nameLower, "weightstation") 
			or string.find(nameLower, "weight_station")
			or string.find(nameLower, "mat")
			or string.find(nameLower, "tapete")
			or string.find(nameLower, "colchoneta")
			or string.find(nameLower, "plataforma")
			or string.find(nameLower, "entrenar")
	end
end

-- Helper to check if a Model contains any descendant parts that are mats
local function hasMatDescendants(model: Model): boolean
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= model then
			if isStationName(desc.Name, false) then
				return true
			end
		end
	end
	return false
end

-- Configures a WeightStation model or part
local function setupStation(instance: Instance)
	local isModel = instance:IsA("Model")
	local isPart = instance:IsA("BasePart")
	
	if not isModel and not isPart then return end
	if not isStationName(instance.Name, isModel) then return end

	-- Defer execution to the next frame to ensure children are fully loaded
	task.defer(function()
		local interactionPart: BasePart? = nil
		local stationModel: Instance? = nil

		if isModel then
			-- If this Model contains individual mats inside it, we let the mats be configured individually
			-- instead of placing a single prompt on the Model itself (which might end up on the rack).
			if hasMatDescendants(instance :: Model) then
				return
			end

			stationModel = instance
			interactionPart = instance:FindFirstChild("InteractionPart", true) :: BasePart?
			if not interactionPart then
				for _, desc in ipairs(instance:GetDescendants()) do
					if desc:IsA("BasePart") then
						interactionPart = desc
						break
					end
				end
			end
		elseif isPart then
			interactionPart = instance :: BasePart
			-- Treat the part itself as the station model so each mat is configured independently
			stationModel = instance
		end

		if not interactionPart or not interactionPart:IsA("BasePart") then
			return
		end

		-- Create ProximityPrompt if it doesn't exist
		local prompt = interactionPart:FindFirstChildOfClass("ProximityPrompt")
		if not prompt then
			prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Entrenar"
			prompt.ObjectText = "Estación de Pesas"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 8
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.Parent = interactionPart
		end
		prompt.RequiresLineOfSight = false

		-- Clean up previous connections and connect to trigger event
		local targetModel = stationModel or instance
		prompt.Triggered:Connect(function(player)
			enterStation(player, prompt, targetModel)
		end)

		print("[GymManager] Configured ProximityPrompt inside: " .. interactionPart:GetFullName() .. " (Target Model: " .. targetModel.Name .. ")")
	end)
end

-- Initialize the manager
function GymManager.init()
	print("[GymManager] Initializing with Station support...")

	local gymRemote = ReplicatedStorage:WaitForChild("GymRemote") :: RemoteEvent

	-- Listen for joins and leaves
	Players.PlayerAdded:Connect(GymManager.loadPlayerData)
	Players.PlayerRemoving:Connect(function(player)
		GymManager.savePlayerData(player)
		-- Clean up state
		lastActionTime[player.UserId] = nil
		lastTrainTime[player.UserId] = nil
		activeStations[player.UserId] = nil
	end)

	-- Bind to close to save on shutdown
	game:BindToClose(function()
		print("[GymManager] Server shutting down, saving all player data...")
		for _, player in ipairs(Players:GetPlayers()) do
			GymManager.savePlayerData(player)
		end
	end)

	-- Handle current active players
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(GymManager.loadPlayerData, player)
	end

	-- Setup existing stations in Workspace
	for _, desc in ipairs(Workspace:GetDescendants()) do
		setupStation(desc)
	end

	-- Listen for new stations added dynamically
	Workspace.DescendantAdded:Connect(setupStation)

	-- Handle Network Events
	gymRemote.OnServerEvent:Connect(function(player: Player, action: string, value: any)
		local userId = player.UserId

		if action == "SetSprinting" then
			-- Can't sprint while training at a station
			if player:GetAttribute("IsTrainingAtStation") == true then
				player:SetAttribute("IsSprinting", false)
				updateWalkSpeed(player)
				return
			end

			local targetSprint = value == true
			local stamina = getPlayerStat(player, "Stamina", GymConfig.DEFAULT_MAX_STAMINA)

			if targetSprint and stamina <= 5 then
				player:SetAttribute("IsSprinting", false)
				updateWalkSpeed(player)
				return
			end

			player:SetAttribute("IsSprinting", targetSprint)
			updateWalkSpeed(player)

		elseif action == "Train" then
			-- Must be at a station to train now
			if player:GetAttribute("IsTrainingAtStation") ~= true then
				return
			end

			-- Verify cooldown
			local now = os.clock()
			if now - (lastTrainTime[userId] or 0) < GymConfig.TRAIN_COOLDOWN then
				return
			end

			local stamina = getPlayerStat(player, "Stamina", GymConfig.DEFAULT_MAX_STAMINA)
			local strength = getPlayerStat(player, "Strength", GymConfig.DEFAULT_STRENGTH)

			if stamina >= GymConfig.TRAIN_STAMINA_COST then
				player:SetAttribute("Stamina", stamina - GymConfig.TRAIN_STAMINA_COST)
				player:SetAttribute("Strength", strength + GymConfig.TRAIN_STRENGTH_GAIN)
				
				lastActionTime[userId] = now
				lastTrainTime[userId] = now

				gymRemote:FireClient(player, "TrainSuccess")
			else
				gymRemote:FireClient(player, "TrainFailed", "LowStamina")
			end

		elseif action == "ExitStation" then
			exitStation(player)
		end
	end)

	startStaminaLoop()
	print("[GymManager] Initialization completed!")
end

return GymManager
