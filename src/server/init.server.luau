print("[Rojo Server] Server script initialized!")

local Workspace = game:GetService("Workspace")

-- List of model names to anchor and configure collisions
local TARGET_MODELS = {
	["lobby_island"] = true,
	["poor_world"] = true,
}

-- Function to configure Anchoring and Collisions
local function configureModelPhysics(instance)
	print("[Rojo Server] Configuring physics and collisions for: " .. instance.Name)
	for _, child in ipairs(instance:GetDescendants()) do
		if child:IsA("BasePart") then
			-- Anchor all parts so they don't fall or scatter due to gravity
			child.Anchored = true
			
			-- Enable collisions so players don't walk through solid elements
			local nameLower = string.lower(child.Name)
			if string.find(nameLower, "water") or string.find(nameLower, "trigger") or string.find(nameLower, "nocollide") or string.find(nameLower, "sensor") then
				child.CanCollide = false
			else
				child.CanCollide = true
			end
		end
	end
end

-- Monitor workspace for target models
local function checkAndConfigure(child)
	if TARGET_MODELS[child.Name] then
		configureModelPhysics(child)
	end
end

-- Process already existing children in Workspace
for _, child in ipairs(Workspace:GetChildren()) do
	checkAndConfigure(child)
end

-- Listen for new children added to Workspace
Workspace.ChildAdded:Connect(checkAndConfigure)
