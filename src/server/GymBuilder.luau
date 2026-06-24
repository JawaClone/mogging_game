--!strict
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GymBuilder = {}

-- Constant offset to keep the gym completely separate from the lobby at (0,0,0)
local GYM_OFFSET = Vector3.new(0, 0, 250)

-- Helper to create parts quickly
local function createPart(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3, material: any, anchored: boolean, canCollide: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position + GYM_OFFSET
	part.Color = color
	part.Material = material
	part.Anchored = anchored
	part.CanCollide = canCollide
	part.Parent = parent
	return part
end

function GymBuilder.buildGym()
	print("[GymBuilder] Constructing raised gym map...")

	-- Clean up existing gym folder if it exists
	local existing = Workspace:FindFirstChild("GymMap")
	if existing then
		existing:Destroy()
	end

	-- Create Gym Folder
	local gymFolder = Instance.new("Folder")
	gymFolder.Name = "GymMap"
	gymFolder.Parent = Workspace

	-- 1. Floor (Position Y raised to 0.5 so it sits ON TOP of the baseplate)
	createPart(
		gymFolder, 
		"GymFloor", 
		Vector3.new(100, 1, 80), 
		Vector3.new(0, 0.5, 0), -- Center at Y=0.5, so top surface is at Y=1.0
		Color3.fromRGB(50, 50, 55), -- Lighter grey to distinguish from baseplate
		Enum.Material.DiamondPlate, -- Diamond plate texture for gym feel
		true, 
		true
	)

	-- 2. SpawnLocation inside the Gym (Y raised to 1.5)
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "GymSpawn"
	spawnLoc.Size = Vector3.new(8, 1, 8)
	spawnLoc.Position = Vector3.new(0, 1.5, 20) + GYM_OFFSET -- Sits on the floor
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.Anchored = true
	spawnLoc.Parent = gymFolder

	-- 3. Walls (Y raised to 10.0 to match the floor level)
	-- Back Wall
	createPart(
		gymFolder, 
		"BackWall", 
		Vector3.new(100, 18, 1), 
		Vector3.new(0, 10.0, -40), 
		Color3.fromRGB(45, 45, 50), 
		Enum.Material.Slate, 
		true, 
		true
	)
	-- Left Wall
	createPart(
		gymFolder, 
		"LeftWall", 
		Vector3.new(1, 18, 80), 
		Vector3.new(-50, 10.0, 0), 
		Color3.fromRGB(45, 45, 50), 
		Enum.Material.Slate, 
		true, 
		true
	)
	-- Right Wall
	createPart(
		gymFolder, 
		"RightWall", 
		Vector3.new(1, 18, 80), 
		Vector3.new(50, 10.0, 0), 
		Color3.fromRGB(45, 45, 50), 
		Enum.Material.Slate, 
		true, 
		true
	)

	-- 4. Cyber Neon Stripes (Y raised to 10.0)
	local neonCyan = Color3.fromRGB(0, 240, 255)
	local neonPink = Color3.fromRGB(255, 0, 128)

	-- Back Wall Neon vertical stripes
	local backStripePositions = {-40, -20, 20, 40}
	for i, x in ipairs(backStripePositions) do
		local color = if i % 2 == 0 then neonCyan else neonPink
		createPart(
			gymFolder, 
			"BackWallNeon", 
			Vector3.new(0.8, 16, 0.3), 
			Vector3.new(x, 10.0, -39.4), 
			color, 
			Enum.Material.Neon, 
			true, 
			false
		)
	end

	-- Left Wall Neon vertical stripes
	local sideStripePositions = {-30, -10, 10, 30}
	for i, z in ipairs(sideStripePositions) do
		local color = if i % 2 == 0 then neonCyan else neonPink
		createPart(
			gymFolder, 
			"LeftWallNeon", 
			Vector3.new(0.3, 16, 0.8), 
			Vector3.new(-49.4, 10.0, z), 
			color, 
			Enum.Material.Neon, 
			true, 
			false
		)
	end

	-- Right Wall Neon vertical stripes
	for i, z in ipairs(sideStripePositions) do
		local color = if i % 2 == 0 then neonPink else neonCyan
		createPart(
			gymFolder, 
			"RightWallNeon", 
			Vector3.new(0.3, 16, 0.8), 
			Vector3.new(49.4, 10.0, z), 
			color, 
			Enum.Material.Neon, 
			true, 
			false
		)
	end

	-- Giant Overhead Neon Horizontal Beam (Y raised to 16.5)
	createPart(
		gymFolder, 
		"OverheadNeonBeam", 
		Vector3.new(98, 1.2, 0.5), 
		Vector3.new(0, 16.5, -39.3), 
		neonPink, 
		Enum.Material.Neon, 
		true, 
		false
	)

	-- 5. Gym Lighting (Ambient spotlights, Y raised to 18.5)
	local lightPositions = {-30, 0, 30}
	for _, x in ipairs(lightPositions) do
		local lightPart = createPart(
			gymFolder,
			"GymLightSource",
			Vector3.new(2, 0.5, 2),
			Vector3.new(x, 18.5, 0),
			Color3.fromRGB(255, 255, 240),
			Enum.Material.SmoothPlastic,
			true,
			false
		)
		lightPart.Transparency = 1

		local spotLight = Instance.new("SpotLight")
		spotLight.Brightness = 2.5
		spotLight.Range = 60
		spotLight.Angle = 90
		spotLight.Face = Enum.NormalId.Bottom
		spotLight.Parent = lightPart
	end

	-- 6. Build 3 Interactive WeightStations (Workout Blue Mats, Y raised to 1.1)
	local stationPositions = {-20, 0, 20}
	for i, x in ipairs(stationPositions) do
		-- Create station Model
		local station = Instance.new("Model")
		station.Name = "WeightStation"
		station.Parent = gymFolder

		-- A. Interactive Blue Mat (InteractionPart, Y raised to 1.05)
		createPart(
			station,
			"InteractionPart",
			Vector3.new(8, 0.1, 8),
			Vector3.new(x, 1.05, -20),
			Color3.fromRGB(0, 120, 255),
			Enum.Material.SmoothPlastic,
			true,
			false
		)

		-- B. Character alignment node (CharacterPos, Y raised to 2.2)
		local characterPos = createPart(
			station,
			"CharacterPos",
			Vector3.new(2, 2, 2),
			Vector3.new(x, 2.2, -20),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic,
			true,
			false
		)
		characterPos.Transparency = 1
		characterPos.CFrame = (CFrame.new(x, 2.2, -20) + GYM_OFFSET) * CFrame.Angles(0, 0, 0)

		-- C. Decorative dumbbell rack on the side (Y raised to 2.25)
		local rackBase = createPart(
			station,
			"RackBase",
			Vector3.new(1.2, 2.5, 3.5),
			Vector3.new(x + 5.2, 2.25, -20),
			Color3.fromRGB(35, 35, 35),
			Enum.Material.Slate,
			true,
			true
		)

		-- Decorative Dumbbells lying on the rack (Y raised to 3.6)
		local dumbbellOffsets = {-1.2, 0, 1.2}
		for _, zOffset in ipairs(dumbbellOffsets) do
			-- Dumbbell bar
			createPart(
				station,
				"DecorDumbbellBar",
				Vector3.new(1.4, 0.15, 0.15),
				Vector3.new(x + 5.2, 3.6, -20 + zOffset),
				Color3.fromRGB(150, 150, 150),
				Enum.Material.Metal,
				true,
				false
			)
			-- Left weight plate
			createPart(
				station,
				"DecorDumbbellPlateLeft",
				Vector3.new(0.2, 0.9, 0.9),
				Vector3.new(x + 4.6, 3.6, -20 + zOffset),
				Color3.fromRGB(20, 20, 20),
				Enum.Material.SmoothPlastic,
				true,
				false
			)
			-- Right weight plate
			createPart(
				station,
				"DecorDumbbellPlateRight",
				Vector3.new(0.2, 0.9, 0.9),
				Vector3.new(x + 5.8, 3.6, -20 + zOffset),
				Color3.fromRGB(20, 20, 20),
				Enum.Material.SmoothPlastic,
				true,
				false
			)
		end
	end

	print("[GymBuilder] Construction completed successfully!")
end

return GymBuilder
