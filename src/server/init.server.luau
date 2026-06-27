print("[Rojo Server] Server script initialized!")

local Workspace = game:GetService("Workspace")
local GymManager = require(script:WaitForChild("GymManager"))

-- Initialize the Gym system (Strength & Stamina, DataStore saving/loading)
GymManager.init()

-- List of model names to anchor and configure collisions (case-insensitive sub-string matches)
local TARGET_MODELS = {
	["lobby_island"] = true,
	["poor_world"] = true,
	["shop_back"] = true,
	["weightstation"] = true,
	["gym"] = true,
	["mat"] = true,
	["tapete"] = true,
	["colchoneta"] = true,
	["plataforma"] = true,
	["pesa"] = true,
	["shop_light"] = true,
	["shop light"] = true,
	["shoplight"] = true,
	["cave_store"] = true,
	["cave_shop"] = true,
	["cavestore"] = true,
	["caveshop"] = true,
}

local configuredCount = 0

-- Helper to check if an instance or any of its parents is a target model
local function isTarget(instance: Instance): boolean
	local current: Instance? = instance
	while current and current ~= Workspace do
		local nameLower = string.lower(current.Name)
		for target, _ in pairs(TARGET_MODELS) do
			if string.find(nameLower, string.lower(target)) then
				return true
			end
		end
		current = current.Parent
	end
	return false
end

-- Helper to configure anchoring and collisions for a specific BasePart
local function configurePart(part: BasePart)
	if not part.Anchored then
		part.Anchored = true
		configuredCount += 1
		print("[Rojo Server] Successfully Anchored: " .. part:GetFullName())
	end
	
	-- Enable collisions unless the name suggests it shouldn't collide
	local nameLower = string.lower(part.Name)
	if string.find(nameLower, "water") or string.find(nameLower, "trigger") or string.find(nameLower, "nocollide") or string.find(nameLower, "sensor") then
		part.CanCollide = false
	else
		part.CanCollide = true
	end
end

-- Helper to configure light emitters like shop_light bulbs
local function configureLightEmitter(part: BasePart)
	local nameLower = string.lower(part.Name)
	
	-- Only process parts named "bulb" or "light" or "lightsource"
	if string.find(nameLower, "bulb") or string.find(nameLower, "light") or string.find(nameLower, "source") then
		-- Verify it belongs to a shop_light or similar fixture
		local parent = part.Parent
		local isShopLight = false
		while parent and parent ~= Workspace do
			local parentNameLower = string.lower(parent.Name)
			-- Matches if the parent contains 'shop' and 'light', or 'shoplight'
			if (string.find(parentNameLower, "shop") and string.find(parentNameLower, "light")) 
				or string.find(parentNameLower, "shoplight") then
				isShopLight = true
				break
			end
			parent = parent.Parent
		end
		
		if isShopLight then
			print("[Rojo Server] Programming light for bulb: " .. part:GetFullName())
			
			-- 1. Visually make the bulb glow
			part.Material = Enum.Material.Neon
			part.Color = Color3.fromRGB(255, 255, 220) -- Warm light color
			part.CanCollide = false -- Bulb shouldn't block players if they jump into it
			
			-- 2. Clean up any existing light objects to avoid duplicates
			for _, child in ipairs(part:GetChildren()) do
				if child:IsA("Light") then
					child:Destroy()
				end
			end
			
			-- 3. Add SpotLight (directed downward light cone)
			local spotLight = Instance.new("SpotLight")
			spotLight.Name = "DownwardSpotLight"
			spotLight.Brightness = 8
			spotLight.Range = 60
			spotLight.Angle = 120
			spotLight.Face = Enum.NormalId.Bottom
			spotLight.Shadows = true
			spotLight.Color = Color3.fromRGB(255, 255, 235)
			spotLight.Parent = part
			
			-- 4. Add PointLight (soft ambient light around the fixture itself)
			local pointLight = Instance.new("PointLight")
			pointLight.Name = "SoftAmbientLight"
			pointLight.Brightness = 3
			pointLight.Range = 30
			pointLight.Shadows = false
			pointLight.Color = Color3.fromRGB(255, 255, 235)
			pointLight.Parent = part
			
			print("[Rojo Server] Light successfully programmed on " .. part.Name)
		end
	end
end

-- Monitor workspace descendants
local function checkAndConfigure(descendant: Instance)
	if descendant:IsA("BasePart") then
		if isTarget(descendant) then
			configurePart(descendant)
			configureLightEmitter(descendant)
		end
	end
end

-- Listen to name changes in case objects are renamed dynamically
local function setupNameListener(instance: Instance)
	instance:GetPropertyChangedSignal("Name"):Connect(function()
		checkAndConfigure(instance)
		for _, desc in ipairs(instance:GetDescendants()) do
			checkAndConfigure(desc)
		end
	end)
end

-- Monitor descendant addition and set up name change listener
local function onDescendantAdded(descendant: Instance)
	-- Debug helper to log any matching objects loaded dynamically
	local nameLower = string.lower(descendant.Name)
	if string.find(nameLower, "shop") or string.find(nameLower, "floor") or string.find(nameLower, "piso") 
		or string.find(nameLower, "pesa") or string.find(nameLower, "weight") or string.find(nameLower, "station")
		or string.find(nameLower, "gym") or string.find(nameLower, "mat")
		or string.find(nameLower, "tapete") or string.find(nameLower, "colchoneta") or string.find(nameLower, "plataforma") then
		local anchoredStatus = if descendant:IsA("BasePart") then ", Anchored: " .. tostring(descendant.Anchored) else ""
		print("[Rojo Server] Match added: " .. descendant:GetFullName() .. " (" .. descendant.ClassName .. anchoredStatus .. ")")
	end

	checkAndConfigure(descendant)
	setupNameListener(descendant)
end

-- Debug scan existing workspace objects on startup
print("[Rojo Server] Scanning workspace on startup...")
for _, desc in ipairs(Workspace:GetDescendants()) do
	local nameLower = string.lower(desc.Name)
	if string.find(nameLower, "shop") or string.find(nameLower, "floor") or string.find(nameLower, "piso") 
		or string.find(nameLower, "pesa") or string.find(nameLower, "weight") or string.find(nameLower, "station")
		or string.find(nameLower, "gym") or string.find(nameLower, "mat")
		or string.find(nameLower, "tapete") or string.find(nameLower, "colchoneta") or string.find(nameLower, "plataforma") then
		local anchoredStatus = if desc:IsA("BasePart") then ", Anchored: " .. tostring(desc.Anchored) else ""
		print("[Rojo Server] Match found: " .. desc:GetFullName() .. " (" .. desc.ClassName .. anchoredStatus .. ")")
	end
end

-- Process all existing descendants in Workspace
for _, descendant in ipairs(Workspace:GetDescendants()) do
	checkAndConfigure(descendant)
	setupNameListener(descendant)
end

-- Listen for new descendants added dynamically to Workspace
Workspace.DescendantAdded:Connect(onDescendantAdded)
